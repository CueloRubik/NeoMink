import std/strutils
import ./[pcm, wav]

{.compile: "mp3_linux.c".}
{.compile: "vorbis_linux.c".}
{.compile: "flac_linux.c".}
{.passL: "-lFLAC".}
{.passL: "-lvorbisfile".}
# FLAC and Vorbis share libogg. Resolve it directly through the engine RUNPATH.
{.passL: "-Wl,--push-state,--no-as-needed,-l:libogg.so.0,--pop-state".}
{.passL: "-lmpg123".}

const
  encodedSoundLimit* = 2 * 1024 * 1024
  decodedSoundLimit = 16 * 1024 * 1024

proc decodeMp3(data: pointer; length, limit: csize_t; channels, frequency: ptr cint;
               size: ptr csize_t): pointer {.importc: "neomink_decode_mp3", cdecl.}
proc decodeVorbis(data: pointer; length, limit: csize_t; channels, frequency: ptr cint;
                  size: ptr csize_t): pointer {.importc: "neomink_decode_vorbis", cdecl.}
proc decodeFlac(data: pointer; length, limit: csize_t; channels, frequency: ptr cint;
                size: ptr csize_t): pointer {.importc: "neomink_decode_flac", cdecl.}
proc releaseSamples(samples: pointer) {.importc: "free", header: "<stdlib.h>", cdecl.}

type SoundFormat = enum wave, mp3, vorbis, flac

proc detectSound(data, path: string): SoundFormat =
  if data.startsWith("RIFF"): return wave
  if data.startsWith("OggS"): return vorbis
  if data.startsWith("fLaC"): return flac
  let frameSync = data.len >= 2 and data[0] == '\xFF' and (ord(data[1]) and 0xE0) == 0xE0
  if frameSync or data.startsWith("ID3"): return mp3
  let lowerPath = path.toLowerAscii()
  if lowerPath.endsWith(".flac"): flac
  elif lowerPath.endsWith(".ogg") or lowerPath.endsWith(".oga"): vorbis
  elif lowerPath.endsWith(".mp3"): mp3
  else: wave

proc decodeSound*(data, path: string): PcmClip =
  let format = detectSound(data, path)
  if format == wave: return decodeWave(data)

  if data.len > 0:
    let bytes = unsafeAddr data[0]
    let length = csize_t(data.len)
    let limit = csize_t(decodedSoundLimit)
    var channels, frequency: cint
    var size: csize_t
    let decoded = case format
      of mp3: decodeMp3(bytes, length, limit, addr channels, addr frequency, addr size)
      of vorbis: decodeVorbis(bytes, length, limit, addr channels, addr frequency, addr size)
      of flac: decodeFlac(bytes, length, limit, addr channels, addr frequency, addr size)
      of wave: nil
    if decoded != nil:
      defer: releaseSamples(decoded)
      result.channels = int(channels)
      result.frequency = int(frequency)
      result.samples = newString(int(size))
      copyMem(addr result.samples[0], decoded, int(size))
      return
  let label = case format
    of mp3: "MP3"
    of vorbis: "Ogg Vorbis"
    of flac: "FLAC"
    of wave: "WAV"
  raise newException(AudioError, "Invalid " & label & " or decoded audio exceeds 16 MiB")
