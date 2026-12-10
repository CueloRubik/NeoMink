import std/[os, posix, strutils, sysrand, tempfiles]
import ./document

{.compile: "source_files_linux.c".}

type
  ExternalChange* = object of CatchableError
  EditorFile* = object
    relativePath*: string
    document*: Document

proc openDirectory(path: cstring): cint {.importc: "editor_open_directory", cdecl.}
proc openSubdirectory(directory: cint; name: cstring): cint {.importc: "editor_open_subdirectory", cdecl.}
proc openSource(directory: cint; name: cstring): cint {.importc: "editor_open_source", cdecl.}
proc createStaged(directory: cint; name: cstring): cint {.importc: "editor_create_staged", cdecl.}
proc removeStaged(directory: cint; name: cstring): cint {.importc: "editor_remove_staged", cdecl.}
proc replaceSource(directory: cint; staged, name: cstring; source: ptr Stat): cint
  {.importc: "editor_replace_source", cdecl.}

proc openParent(root, relative: string; sourceOnly = true): tuple[fd: cint, name: string] =
  let parts = relative.split('/')
  if relative.isAbsolute or relative.contains('\0') or
      (sourceOnly and relative.splitFile.ext.toLowerAscii() != ".nim"):
    raise newException(IOError, "Choose a path inside the project.")
  for part in parts:
    if part.len == 0 or part in [".", ".."] or (not sourceOnly and part[0] == '.'):
      raise newException(IOError, "Choose a visible path inside the project.")
  result.fd = openDirectory(root.cstring)
  if result.fd < 0: raiseOSError(osLastError(), root)
  for i in 0..<parts.high:
    let current = result.fd
    result.fd = openSubdirectory(current, parts[i].cstring)
    let error = osLastError()
    discard posix.close(current)
    if result.fd < 0: raiseOSError(error, relative)
  result.name = parts[^1]

proc openInput(directory: cint; name: string): tuple[input: File, mode: Mode] =
  let fd = openSource(directory, name.cstring)
  if fd < 0: raiseOSError(osLastError(), name)
  var info: Stat
  if fstat(fd, info) != 0 or not S_ISREG(info.st_mode):
    discard posix.close(fd)
    raise newException(IOError, "Choose a regular project file.")
  if not result.input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    raise newException(IOError, "Could not read the source file.")
  result.mode = info.st_mode and Mode(0o777)

proc readText(input: File): string =
  result = newString(documentLimit + 1)
  result.setLen(input.readBuffer(addr result[0], result.len))

proc readProjectFile*(root, relative: string; limit: int; prefix = false): string =
  let (directory, name) = openParent(root, relative, sourceOnly = false)
  defer: discard posix.close(directory)
  let (input, _) = openInput(directory, name)
  defer: input.close()
  result = newString(if prefix: limit else: limit + 1)
  result.setLen(input.readBuffer(addr result[0], result.len))
  if result.len > limit:
    raise newException(IOError, "This file exceeds the editor's preview limit.")

proc loadSource*(root, relative: string): EditorFile =
  EditorFile(relativePath: relative, document: initDocument(readProjectFile(root, relative, documentLimit)))

proc createSource*(root, relative: string): EditorFile =
  let (directory, name) = openParent(root, relative)
  defer: discard posix.close(directory)
  let fd = createStaged(directory, name.cstring)
  if fd < 0: raiseOSError(osLastError(), relative)
  discard posix.close(fd)
  EditorFile(relativePath: relative, document: initDocument(""))

proc writeSource*(file: var EditorFile; root: string) =
  if not file.document.dirty(): return
  let (directory, name) = openParent(root, file.relativePath, sourceOnly = false)
  defer: discard posix.close(directory)
  let (input, originalMode) = openInput(directory, name)
  defer: input.close()
  let original = cint(input.getFileHandle())
  var nonce: array[12, byte]
  if not urandom(nonce): raise newException(IOError, "Could not create a temporary file.")
  var staged = ".minkify-"
  for part in nonce: staged.add(part.toHex(2))
  let outputFd = createStaged(directory, staged.cstring)
  if outputFd < 0: raiseOSError(osLastError(), file.relativePath)
  defer: discard removeStaged(directory, staged.cstring)
  var output: File
  if not output.open(FileHandle(outputFd), fmWrite):
    discard posix.close(outputFd)
    raise newException(IOError, "Could not write a temporary file.")
  try:
    output.write(file.document.text())
    output.flushFile()
    if fchmod(outputFd, originalMode) != 0 or fsync(outputFd) != 0:
      raiseOSError(osLastError(), file.relativePath)
  finally:
    output.close()

  var before, after: Stat
  if fstat(original, before) != 0:
    raiseOSError(osLastError(), file.relativePath)
  if readText(input) != file.document.savedText():
    raise newException(ExternalChange, "The file changed on disk. Save was canceled.")
  if fstat(original, after) != 0:
    raiseOSError(osLastError(), file.relativePath)
  if before.st_mtim != after.st_mtim or before.st_ctim != after.st_ctim:
    raise newException(ExternalChange, "The file changed on disk. Save was canceled.")
  case replaceSource(directory, staged.cstring, name.cstring, addr after)
  of 0: file.document.markSaved()
  of 1: raise newException(ExternalChange, "The file changed on disk. Save was canceled.")
  else: raiseOSError(osLastError(), file.relativePath)

proc createFolderAt(parent: cint; name: cstring): cint {.importc: "editor_create_folder", cdecl.}
proc moveEntryAt(parent: cint; name: cstring; destination: cint; target: cstring): cint
  {.importc: "editor_move_entry", cdecl.}
proc copyEntryAt(parent: cint; name: cstring; destination: cint; target: cstring): cint
  {.importc: "editor_copy_entry", cdecl.}
proc removeEntryAt(parent: cint; name: cstring): cint {.importc: "editor_remove_entry", cdecl.}

proc newFolder*(root, relative: string) =
  let (parent, name) = openParent(root, relative, sourceOnly = false)
  defer: discard posix.close(parent)
  if createFolderAt(parent, name.cstring) != 0: raiseOSError(osLastError(), relative)

proc renameEntry*(root, relative, destination: string) =
  let (parent, name) = openParent(root, relative, sourceOnly = false)
  defer: discard posix.close(parent)
  let (target, newName) = openParent(root, destination, sourceOnly = false)
  defer: discard posix.close(target)
  if moveEntryAt(parent, name.cstring, target, newName.cstring) != 0:
    raiseOSError(osLastError(), destination)

proc duplicateEntry*(root, relative, destination: string) =
  let (parent, name) = openParent(root, relative, sourceOnly = false)
  defer: discard posix.close(parent)
  let (target, newName) = openParent(root, destination, sourceOnly = false)
  defer: discard posix.close(target)
  if destination == relative or destination.startsWith(relative & "/"):
    raise newException(IOError, "Choose a destination outside the selected item.")
  let staging = createTempDir(".neomink-copy-", "", "/proc/self/fd" / $target)
  defer: removeDir(staging)
  let fd = openDirectory(staging.cstring)
  if fd < 0: raiseOSError(osLastError(), destination)
  defer: discard posix.close(fd)
  if copyEntryAt(parent, name.cstring, fd, "copy") != 0 or
      moveEntryAt(fd, "copy", target, newName.cstring) != 0:
    raiseOSError(osLastError(), destination)

proc deleteEntry*(root, relative: string) =
  let (parent, name) = openParent(root, relative, sourceOnly = false)
  defer: discard posix.close(parent)
  if removeEntryAt(parent, name.cstring) != 0:
    if osLastError() == OSErrorCode(ENOTEMPTY):
      raise newException(IOError, "Empty the folder before deleting it.")
    raiseOSError(osLastError(), relative)
