import neomink, neomink_ui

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
  for i in 0..<clips.len:
    clips[i] = neomink.loadSound(files[i])

proc volume(): float = neomink.toFloat(level) / 10.0

proc play(pad: int) =
  for slot in 0..<voices.len:
    if not neomink.voicePlaying(voices[slot].id):
      let voice = neomink.playSound(clips[pad], volume())
      unavailable = voice == neomink.noVoice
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
      discard neomink.setVoiceVolume(voice.id, volume())
  of "space":
    for voice in voices:
      neomink.stopVoice(voice.id)
  of "escape": neomink.quit()
  else: discard

proc draw*() =
  neomink.clear(paper.r, paper.g, paper.b, 255)
  label("Sound Desk", 32, 28, 3, ink)
  var playing: array[3, bool]
  for voice in voices:
    if neomink.voicePlaying(voice.id): playing[voice.pad] = true
  for i in 0..<clips.len:
    let x = 32 + i * 168
    area((x, 108, 160, 74), if playing[i]: active else: (222, 216, 200))
    label(names[i], x + 14, 136, 1, ink)
  label("Volume  " & $(level * 10) & "%", 32, 206, 1, ink)
  label("Up / Down   ·   Space stops playback", 32, 254, 1, ink)
  if unavailable: label("Playback unavailable", 32, 280, 1, ink)
