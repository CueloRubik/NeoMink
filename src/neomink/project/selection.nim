import std/os
import ./packages

type SourceKind* = enum missingSource, folderSource, packageSource
type ProjectSource* = tuple[path: string, kind: SourceKind]

proc projectFolder(source: string): string =
  if dirExists(source) and fileExists(source / "main.nim"):
    return source
  if source.extractFilename == "main.nim" and fileExists(source) and not symlinkExists(source):
    return source.parentDir

proc locateProject*(source: string): ProjectSource =
  if source.len == 0 or '\0' in source: return
  let path = absolutePath(expandTilde(source))
  let folder = projectFolder(path)
  if folder.len != 0: return (folder, folderSource)
  if isPackagePath(path) and fileExists(path): return (path, packageSource)
  (path, missingSource)

proc projectSelection*(source: string): string =
  let project = locateProject(source)
  if project.kind != missingSource: project.path else: ""
