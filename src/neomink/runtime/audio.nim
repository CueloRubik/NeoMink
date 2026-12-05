import std/tables
import ../project/wav

{.compile: "../platform/audio_linux.c".}

type
  AudioState* = object
    initialized: bool
    sounds: Table[int, Wave]
    voices: Table[int, pointer]
    nextSound, nextVoice, soundBytes: int

const
  soundLimit* = 2 * 1024 * 1024
  totalSoundLimit = 32 * 1024 * 1024
  voiceLimit = 16

proc initNative(): bool {.importc: "neomink_audio_init", cdecl.}
proc quitNative() {.importc: "neomink_audio_quit", cdecl.}
proc playNative(channels, frequency: cint; samples: pointer; length: cint; gain: cfloat): pointer
    {.importc: "neomink_audio_play", cdecl.}
proc playingNative(stream: pointer): bool {.importc: "neomink_audio_playing", cdecl.}
proc gainNative(stream: pointer; gain: cfloat): bool {.importc: "neomink_audio_gain", cdecl.}
proc stopNative(stream: pointer) {.importc: "neomink_audio_stop", cdecl.}

proc addSound*(audio: var AudioState; wave: sink Wave): int =
  let bytes = wave.samples.len
  if audio.sounds.len >= 32 or audio.nextSound == high(int) or audio.soundBytes + bytes > totalSoundLimit:
    raise newException(WaveError, "Sound resource limit reached")
  inc audio.nextSound
  result = audio.nextSound
  audio.sounds[result] = wave
  audio.soundBytes += bytes

proc removeSound*(audio: var AudioState; id: int) =
  if not audio.sounds.hasKey(id): raise newException(WaveError, "Invalid or freed sound")
  audio.soundBytes -= audio.sounds[id].samples.len
  audio.sounds.del(id)

proc stopVoice*(audio: var AudioState; id: int) =
  let stream = audio.voices.getOrDefault(id)
  if stream != nil:
    stopNative(stream)
    audio.voices.del(id)

proc collectVoices*(audio: var AudioState) =
  var completed: seq[int]
  for id, stream in audio.voices:
    if not playingNative(stream): completed.add(id)
  for id in completed:
    audio.stopVoice(id)

proc playSound*(audio: var AudioState; id: int; gain: float): int =
  if not audio.sounds.hasKey(id): raise newException(WaveError, "Invalid or freed sound")
  audio.collectVoices()
  if audio.voices.len >= voiceLimit or audio.nextVoice == high(int): return 0
  if not audio.initialized:
    audio.initialized = initNative()
    if not audio.initialized: return 0
  let wave = audio.sounds[id]
  let stream = playNative(cint(wave.channels), cint(wave.frequency), unsafeAddr wave.samples[0],
                          cint(wave.samples.len), cfloat(gain))
  if stream == nil: return 0
  inc audio.nextVoice
  result = audio.nextVoice
  audio.voices[result] = stream

proc voicePlaying*(audio: AudioState; id: int): bool =
  let stream = audio.voices.getOrDefault(id)
  stream != nil and playingNative(stream)

proc setVoiceVolume*(audio: AudioState; id: int; gain: float): bool =
  let stream = audio.voices.getOrDefault(id)
  stream != nil and playingNative(stream) and gainNative(stream, cfloat(gain))

proc closeAudio*(audio: var AudioState) =
  for stream in audio.voices.values:
    stopNative(stream)
  audio.voices.clear()
  audio.sounds.clear()
  audio.soundBytes = 0
  if audio.initialized:
    quitNative()
    audio.initialized = false
