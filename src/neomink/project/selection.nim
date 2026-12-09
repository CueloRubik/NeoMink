import std/os
import ./packages

proc projectFolder*(source: string): string =
  if dirExists(source) and fileExists(source / "main.nim"):
    return source
  if source.extractFilename == "main.nim" and fileExists(source) and not symlinkExists(source):
    return source.parentDir

proc projectSelection*(source: string): string =
  result = projectFolder(source)
  if result.len == 0 and isPackagePath(source) and fileExists(source):
    result = source
