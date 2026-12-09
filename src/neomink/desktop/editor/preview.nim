import std/[os, posix, strutils, unicode]
import ../../platform/private_file

const previewLimit = 1024 * 1024

proc readPreview*(root: string): seq[string] =
  let path = expandFilename(root) / "main.nim"
  let fd = openPrivateFile(path)
  if fd < 0:
    raise newException(IOError, "Could not open main.nim as a regular file.")
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    raise newException(IOError, "Could not read main.nim.")
  defer: input.close()
  var source = newString(previewLimit + 1)
  source.setLen(input.readBuffer(addr source[0], source.len))
  if source.len > previewLimit:
    raise newException(IOError, "The preview supports source files up to 1 MiB.")
  if validateUtf8(source) != -1 or '\0' in source:
    raise newException(IOError, "main.nim must be UTF-8 text.")
  for line in source.splitLines():
    var visible = ""
    var columns = 0
    for rune in line.runes:
      if columns == 160: break
      case rune.int
      of 9:
        let spaces = min(4 - columns mod 4, 160 - columns)
        visible.add(repeat(' ', spaces))
        columns += spaces
      of 0..8, 10..31, 127..159: discard
      else:
        visible.add($rune)
        inc columns
    result.add(visible)
