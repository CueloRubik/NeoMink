import std/tables
import ../project/pcm

{.compile: "../platform/audio_linux.c".}

type
  VoiceEntry = object
    stream: pointer
    bytes: int
  AudioState* = object
    initialized, warned: bool
    sounds: Table[int, PcmClip]
    voices: Table[int, VoiceEntry]
    nextSound, nextVoice, soundBytes, voiceBytes: int

const
  voiceByteLimit = 32 * 1024 * 1024
  totalSoundLimit = 32 * 1024 * 1024
  voiceLimit = 16

const playbackDrivers* = ["pipewire", "pulseaudio", "alsa", "jack", "sndio", "oss"]

proc nativeDriverCount(): cint {.importc: "SDL_GetNumAudioDrivers", cdecl.}
proc nativeDriver(index: cint): cstring {.importc: "SDL_GetAudioDriver", cdecl.}
proc nativeError(): cstring {.importc: "SDL_GetError", cdecl.}

proc availableAudioDrivers*(): seq[string] =
  for index in 0..<nativeDriverCount():
    let name = nativeDriver(index)
    if name != nil: result.add($name)

proc warnAudio(audio: var AudioState) =
  if not audio.warned:
    audio.warned = true
    stderr.writeLine("NeoMink audio: " & $nativeError())

proc initNative(): bool {.importc: "neomink_audio_init", cdecl.}
proc quitNative() {.importc: "neomink_audio_quit", cdecl.}
proc playNative(channels, frequency: cint; samples: pointer; length: cint; gain: cfloat): pointer
    {.importc: "neomink_audio_play", cdecl.}
proc playingNative(stream: pointer): bool {.importc: "neomink_audio_playing", cdecl.}
proc gainNative(stream: pointer; gain: cfloat): bool {.importc: "neomink_audio_gain", cdecl.}
proc pausedNative(stream: pointer): bool {.importc: "neomink_audio_paused", cdecl.}
proc setPausedNative(stream: pointer; paused: bool): bool {.importc: "neomink_audio_set_paused", cdecl.}
proc stopNative(stream: pointer) {.importc: "neomink_audio_stop", cdecl.}

proc addSound*(audio: var AudioState; wave: sink PcmClip): int =
  let bytes = wave.samples.len
  if audio.sounds.len >= 32 or audio.nextSound == high(int) or audio.soundBytes + bytes > totalSoundLimit:
    raise newException(AudioError, "Sound resource limit reached")
  inc audio.nextSound
  result = audio.nextSound
  audio.sounds[result] = wave
  audio.soundBytes += bytes

proc removeSound*(audio: var AudioState; id: int) =
  if not audio.sounds.hasKey(id): raise newException(AudioError, "Invalid or freed sound")
  audio.soundBytes -= audio.sounds[id].samples.len
  audio.sounds.del(id)

proc stopVoice*(audio: var AudioState; id: int) =
  let voice = audio.voices.getOrDefault(id)
  if voice.stream != nil:
    stopNative(voice.stream)
    audio.voiceBytes -= voice.bytes
    audio.voices.del(id)

proc collectVoices*(audio: var AudioState) =
  var completed: seq[int]
  for id, voice in audio.voices:
    if not playingNative(voice.stream): completed.add(id)
  for id in completed:
    audio.stopVoice(id)

proc playSound*(audio: var AudioState; id: int; gain: float): int =
  if not audio.sounds.hasKey(id): raise newException(AudioError, "Invalid or freed sound")
  audio.collectVoices()
  let clip = audio.sounds[id]
  if audio.voices.len >= voiceLimit or audio.nextVoice == high(int) or
      audio.voiceBytes + clip.samples.len > voiceByteLimit: return 0
  if not audio.initialized:
    audio.initialized = initNative()
    if not audio.initialized:
      audio.warnAudio()
      return 0
  let stream = playNative(cint(clip.channels), cint(clip.frequency), unsafeAddr clip.samples[0],
                          cint(clip.samples.len), cfloat(gain))
  if stream == nil:
    audio.warnAudio()
    return 0
  inc audio.nextVoice
  result = audio.nextVoice
  audio.voices[result] = VoiceEntry(stream: stream, bytes: clip.samples.len)
  audio.voiceBytes += clip.samples.len

proc voicePlaying*(audio: AudioState; id: int): bool =
  let stream = audio.voices.getOrDefault(id).stream
  stream != nil and playingNative(stream)

proc setVoiceVolume*(audio: AudioState; id: int; gain: float): bool =
  let stream = audio.voices.getOrDefault(id).stream
  stream != nil and playingNative(stream) and gainNative(stream, cfloat(gain))

proc voicePaused*(audio: AudioState; id: int): bool =
  let stream = audio.voices.getOrDefault(id).stream
  stream != nil and playingNative(stream) and pausedNative(stream)

proc setVoicePaused*(audio: AudioState; id: int; paused: bool): bool =
  let stream = audio.voices.getOrDefault(id).stream
  stream != nil and playingNative(stream) and setPausedNative(stream, paused)

proc closeAudio*(audio: var AudioState) =
  for voice in audio.voices.values:
    stopNative(voice.stream)
  audio.voices.clear()
  audio.sounds.clear()
  audio.soundBytes = 0
  audio.voiceBytes = 0
  if audio.initialized:
    quitNative()
    audio.initialized = false
