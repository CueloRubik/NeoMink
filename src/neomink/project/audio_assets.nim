import std/strutils
import ./[pcm, wav]

{.compile: "mp3_linux.c".}
{.compile: "vorbis_linux.c".}
{.passL: "-lvorbisfile".}
{.passL: "-lmpg123".}

const
  encodedSoundLimit* = 2 * 1024 * 1024
  decodedSoundLimit = 16 * 1024 * 1024

proc decodeMp3(data: pointer; length, limit: csize_t; channels, frequency: ptr cint;
               size: ptr csize_t): pointer {.importc: "neomink_decode_mp3", cdecl.}
proc decodeVorbis(data: pointer; length, limit: csize_t; channels, frequency: ptr cint;
                  size: ptr csize_t): pointer {.importc: "neomink_decode_vorbis", cdecl.}
proc releaseSamples(samples: pointer) {.importc: "free", header: "<stdlib.h>", cdecl.}

proc decodeSound*(data, path: string): PcmClip =
  let lowerPath = path.toLowerAscii()
  let frameSync = data.len >= 2 and data[0] == '\xFF' and (ord(data[1]) and 0xE0) == 0xE0
  let vorbis = data.startsWith("OggS") or lowerPath.endsWith(".ogg") or lowerPath.endsWith(".oga")
  if data.startsWith("RIFF") or not (vorbis or frameSync or data.startsWith("ID3") or
                                      lowerPath.endsWith(".mp3")):
    return decodeWave(data)

  if data.len > 0:
    let bytes = unsafeAddr data[0]
    let length = csize_t(data.len)
    let limit = csize_t(decodedSoundLimit)
    var channels, frequency: cint
    var size: csize_t
    let decoded = if vorbis: decodeVorbis(bytes, length, limit, addr channels, addr frequency, addr size)
                  else: decodeMp3(bytes, length, limit, addr channels, addr frequency, addr size)
    if decoded != nil:
      defer: releaseSamples(decoded)
      result.channels = int(channels)
      result.frequency = int(frequency)
      result.samples = newString(int(size))
      copyMem(addr result.samples[0], decoded, int(size))
      return
  let format = if vorbis: "Ogg Vorbis" else: "MP3"
  raise newException(AudioError, "Invalid " & format & " or decoded audio exceeds 16 MiB")
