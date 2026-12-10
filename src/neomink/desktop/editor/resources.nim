import std/[os, strutils, tempfiles]
import ../../platform/display
import ../../project/[audio_assets, config, images]
import ../../runtime/audio
import ../palette
import ./[document, source_files, view]

type
  ResourceKind* = enum textFile, picture, typeface, recording, binary
  ResourcePreview* = object
    path*: string
    kind*: ResourceKind
    texture: ptr NativeTexture
    face: ptr NativeFont
    snapshot: string
    width, height: int
    length: float
    frequency, channels: int
    peaks: seq[int]
    audio: AudioState
    sound, voice: int
    bytes: Document
    view*: EditorView

proc resourceKind*(path: string): ResourceKind =
  case path.splitFile.ext.toLowerAscii
  of ".png", ".jpg", ".jpeg", ".webp", ".bmp", ".svg": picture
  of ".ttf", ".otf": typeface
  of ".wav", ".mp3", ".ogg", ".oga", ".flac": recording
  else: textFile

proc openBytes*(root, path: string): ResourcePreview =
  let data = readProjectFile(root, path, 8193, prefix = true)
  var output = ""
  for offset in countup(0, min(data.len, 8192) - 1, 16):
    output.add(offset.toHex(6) & "   ")
    let last = min(offset + 16, min(data.len, 8192))
    for index in offset..<last: output.add(ord(data[index]).toHex(2) & " ")
    output.add(repeat(' ', (offset + 16 - last) * 3) & "  ")
    for index in offset..<last:
      output.add(if data[index] in {' '..'~'}: data[index] else: '.')
    output.add('\n')
  if data.len > 8192: output.add("\nShowing the first 8 KiB.")
  ResourcePreview(path: path, kind: binary, bytes: initDocument(output))

proc playing*(preview: ResourcePreview): bool =
  preview.voice != 0 and preview.audio.voicePlaying(preview.voice)

proc toggleAudio*(preview: var ResourcePreview): bool =
  if preview.sound == 0: return false
  if preview.playing():
    preview.audio.stopVoice(preview.voice)
    preview.voice = 0
    return true
  preview.voice = preview.audio.playSound(preview.sound, 0.75)
  preview.voice != 0

proc release*(preview: var ResourcePreview; display: ptr Display) =
  preview.audio.closeAudio()
  if preview.texture != nil: preview.texture.destroy()
  if preview.face != nil: display.destroyFont(preview.face)
  if preview.snapshot.len > 0: discard tryRemoveFile(preview.snapshot)
  preview = ResourcePreview()

proc loadPreview*(display: ptr Display; root, path: string): ResourcePreview =
  result = ResourcePreview(path: path, kind: resourceKind(path))
  case result.kind
  of picture:
    let data = readProjectFile(root, path, 8 * 1024 * 1024)
    let image = if path.splitFile.ext.toLowerAscii == ".svg":
                  rasterizeSvg(data, 768, 768)
                else: decodeImage(data)
    result.texture = display.uploadTexture(image.width, image.height, image.pixels, image.hasAlpha)
    result.width = image.width
    result.height = image.height
  of typeface:
    let data = readProjectFile(root, path, 4 * 1024 * 1024)
    if data.len < 12 or data[0..<4] notin ["OTTO", "\x00\x01\x00\x00"]:
      raise newException(IOError, "Choose a supported single-face font.")
    let (file, snapshot) = createTempFile("minkify-font-", path.splitFile.ext)
    try:
      try: file.write(data)
      finally: file.close()
      let fallback = getAppDir() / "fonts" / "DejaVuSans.ttf"
      result.face = loadNativeFont(snapshot.cstring, (if fileExists(fallback): fallback else: "").cstring)
      if result.face == nil: raise newException(IOError, "Could not load the font.")
      result.snapshot = snapshot
    finally:
      if result.snapshot.len == 0: discard tryRemoveFile(snapshot)
  of recording:
    let clip = decodeSound(readProjectFile(root, path, encodedSoundLimit), path)
    result.channels = clip.channels
    result.frequency = clip.frequency
    result.length = clip.samples.len.float / (2 * clip.channels * clip.frequency).float
    let samples = clip.samples.len div 2
    let buckets = min(260, samples)
    result.peaks = newSeq[int](buckets)
    for bucket in 0..<buckets:
      for index in (bucket * samples div buckets)..<((bucket + 1) * samples div buckets):
        let sample = ord(clip.samples[index * 2]) or (ord(clip.samples[index * 2 + 1]) shl 8)
        let signed = if sample >= 32768: sample - 65536 else: sample
        result.peaks[bucket] = max(result.peaks[bucket], abs(signed))
    result.sound = result.audio.addSound(clip)
  of textFile, binary:
    result = openBytes(root, path)

proc scroll*(preview: var ResourcePreview; amount, rows: int) =
  if preview.kind == binary:
    preview.view.top = clamp(preview.view.top - amount, 0, max(0, preview.bytes.lineCount() - rows))

proc render*(display: ptr Display; preview: ResourcePreview; area: EditorArea) =
  display.setClip(area.x, area.y, area.width, area.height)
  let x = area.x + 24
  let y = area.y + 18
  let caption = case preview.kind
    of picture:
      if preview.path.toLowerAscii.endsWith(".svg"): "SVG preview"
      else: $preview.width & " × " & $preview.height & " px"
    of recording:
      preview.length.formatFloat(ffDecimal, 2) & " s  ·  " & $preview.frequency & " Hz  ·  " &
        $preview.channels & (if preview.channels == 1: " channel" else: " channels")
    of typeface: preview.path.splitFile.ext.toUpperAscii[1..^1] & " font specimen"
    else: "Hexadecimal view"
  display.drawText(windowTitle(preview.path.extractFilename), x.float, y.float, 1, ink)
  display.drawText(caption, x.float, (y + 25).float, 1, secondary)
  case preview.kind
  of picture:
    let w = area.width - 48
    let h = area.height - 92
    let scale = min(w.float / preview.width.float, h.float / preview.height.float)
    let imageW = max(1, int(preview.width.float * scale))
    let imageH = max(1, int(preview.height.float * scale))
    let left = x + (w - imageW) div 2
    let top = y + 58 + (h - imageH) div 2
    for row in countup(0, imageH - 1, 16):
      for col in countup(0, imageW - 1, 16):
        display.fill([(left + col).cfloat, (top + row).cfloat, min(16, imageW - col).cfloat,
                      min(16, imageH - row).cfloat],
                     if (row div 16 + col div 16) mod 2 == 0: panel else: border)
    display.drawTexture(preview.texture, [left.cfloat, top.cfloat, imageW.cfloat, imageH.cfloat])
  of typeface:
    display.drawFont(preview.face, "Minkify Aa Bb Cc", x.float, (y + 66).float, 40, ink)
    display.drawFont(preview.face, "ABCDEFGHIJKLMNOPQRSTUVWXYZ", x.float, (y + 135).float, 24, ink)
    display.drawFont(preview.face, "abcdefghijklmnopqrstuvwxyz", x.float, (y + 174).float, 24, ink)
    display.drawFont(preview.face, "0123456789  ¿¡!? @#%&", x.float, (y + 219).float, 32, accent)
    display.drawFont(preview.face, "El veloz murciélago hindú comía feliz cardillo y kiwi.",
                     x.float, (y + 273).float, 18, ink)
  of recording:
    let step = (area.width - 48).float / max(1, preview.peaks.len).float
    let center = y + min(145, (area.height - 30) div 2)
    let amplitude = min(78, max(1, center - y - 36))
    display.fill([x.cfloat, center.cfloat, (area.width - 48).cfloat, 1.cfloat], border)
    for index, peak in preview.peaks:
      let bar = max(1.0, peak.float / 32768.0 * amplitude.float)
      display.fill([(x.float + index.float * step).cfloat, (center.float - bar).cfloat,
                    max(1.0, step - 1).cfloat, (2 * bar).cfloat], accent)
  else:
    display.resetClip()
    display.render(preview.view, preview.bytes,
                   (area.x, y + 58, area.width, area.height - 76), false, "", false)
  display.resetClip()
