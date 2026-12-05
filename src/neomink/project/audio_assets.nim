import std/strutils
import ./[pcm, wav]

{.compile: "mp3_linux.c".}
{.passL: "-lmpg123".}

const
  encodedSoundLimit* = 2 * 1024 * 1024
  decodedSoundLimit = 16 * 1024 * 1024

proc decodeMp3(data: pointer; length, limit: csize_t; channels, frequency: ptr cint;
               size: ptr csize_t): pointer {.importc: "neomink_decode_mp3", cdecl.}
proc releaseMp3(samples: pointer) {.importc: "neomink_release_mp3", cdecl.}

proc decodeSound*(data, path: string): PcmClip =
  let frameSync = data.len >= 2 and data[0] == '\xFF' and (ord(data[1]) and 0xE0) == 0xE0
  if data.startsWith("RIFF") or not (frameSync or data.startsWith("ID3") or
                                      path.toLowerAscii().endsWith(".mp3")):
    return decodeWave(data)

  if data.len > 0:
    var channels, frequency: cint
    var size: csize_t
    let decoded = decodeMp3(unsafeAddr data[0], csize_t(data.len), csize_t(decodedSoundLimit),
                            addr channels, addr frequency, addr size)
    if decoded != nil:
      defer: releaseMp3(decoded)
      result.channels = int(channels)
      result.frequency = int(frequency)
      result.samples = newString(int(size))
      copyMem(addr result.samples[0], decoded, int(size))
      return
  raise newException(AudioError, "Invalid MP3 or decoded audio exceeds 16 MiB")
