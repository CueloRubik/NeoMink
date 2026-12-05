import mink, mink_ui

const
  files = ["wood.wav", "chime.wav", "bell.wav"]
  names = ["1   Wood", "2   Chime", "3   Bell"]
  paper: Color = (243, 236, 218)
  ink: Color = (44, 51, 48)
  active: Color = (156, 212, 176)

var
  clips: array[3, Sound]
  voices: array[16, tuple[id: Voice, pad: int]]
  level = 5
  unavailable: bool

proc load*() =
  let assets = mink.loadJson("clips.json")
  for i in 0..<clips.len:
    clips[i] = mink.loadSound(mink.jsonString(assets, "/clips/" & $i, files[i]))
  mink.freeJson(assets)

proc volume(): float = mink.toFloat(level) / 10.0

proc play(pad: int) =
  for slot in 0..<voices.len:
    if not mink.voicePlaying(voices[slot].id):
      let voice = mink.playSound(clips[pad], volume())
      unavailable = voice == mink.noVoice
      voices[slot] = (voice, pad)
      break

proc keyPressed*(key: string) =
  case key
  of "1": play(0)
  of "2": play(1)
  of "3": play(2)
  of "up", "down":
    level = clamp(level + (if key == "up": 1 else: -1), 0, 10)
    for voice in voices:
      discard mink.setVoiceVolume(voice.id, volume())
  of "p":
    var pause = false
    for voice in voices:
      if mink.voicePlaying(voice.id) and not mink.voicePaused(voice.id):
        pause = true
    for voice in voices:
      if pause: discard mink.pauseVoice(voice.id)
      else: discard mink.resumeVoice(voice.id)
  of "space":
    for voice in voices:
      mink.stopVoice(voice.id)
  of "escape": mink.quit()
  else: discard

proc draw*() =
  mink.clear(paper.r, paper.g, paper.b, 255)
  label("Sound Desk", 32, 28, 3, ink)
  var playing, paused: array[3, bool]
  for voice in voices:
    if mink.voicePaused(voice.id): paused[voice.pad] = true
    elif mink.voicePlaying(voice.id): playing[voice.pad] = true
  for i in 0..<clips.len:
    let x = 32 + i * 168
    let color = if playing[i]: active elif paused[i]: (238, 190, 123) else: (222, 216, 200)
    area((x, 108, 160, 74), color)
    label(names[i], x + 14, 136, 1, ink)
  label("Volume  " & $(level * 10) & "%", 32, 206, 1, ink)
  label("Up / Down volume   ·   P pause/resume   ·   Space stop", 32, 254, 1, ink)
  if unavailable: label("Playback unavailable", 32, 280, 1, ink)
