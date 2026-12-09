import std/[json, os, posix, strutils, tables, tempfiles, unicode]
import ./[application_spec, package_format, packages, portable_format, probe, publication, stored_zip, zip_reader]

type
  PortableArguments* = object
    source*, destination*: string
    jsonOutput*, help*: bool
  PortableUsageError* = object of CatchableError

proc portableUsage*(extract: bool): string =
  if extract: "Usage: neomink extract-export [--json] <file.zip> -o <new-directory>"
  else: "Usage: neomink verify-export [--json] <file.zip>"

proc parsePortableArguments*(args: openArray[string]; extract: bool): PortableArguments =
  if args.len == 1 and args[0] in ["--help", "-h"]:
    result.help = true
    return
  var positional = false
  var index = 0
  while index < args.len:
    let arg = args[index]
    inc index
    if not positional and arg == "--":
      positional = true
    elif not positional and arg == "--json":
      result.jsonOutput = true
    elif not positional and extract and arg in ["-o", "--output"]:
      if index >= args.len or args[index].startsWith("-"):
        raise newException(PortableUsageError, portableUsage(extract))
      result.destination = args[index]
      inc index
    elif not positional and extract and arg.startsWith("--output="):
      result.destination = arg["--output=".len..^1]
    elif (positional or not arg.startsWith("-")) and result.source.len == 0:
      result.source = arg
    else:
      raise newException(PortableUsageError, portableUsage(extract))
  if result.source.len == 0 or (extract and result.destination.len == 0):
    raise newException(PortableUsageError, portableUsage(extract))

proc readPortableEntries(input: File; size: int): Table[string, ZipEntry] =
  let directory = archiveDirectory(input, size, runtimeEntryLimit + portableFiles.len + 2,
                                   allowPackagePrefix = false)
  var position = directory.first
  var entries: seq[ZipEntry]
  var total: int64
  for unused in 0..<directory.count:
    let entry = input.readEntry(directory, position, 4096, 0x0808, {0'u8})
    let name = entry.name
    let parts = name.split('/')
    if parts.len > 32 or validateUtf8(name) != -1 or runeLen(name) > 1024 or
        name.contains('\\') or
        name.find({'\x00'..'\x1f', '\x7f'}) >= 0:
      reject("Portable export contains an invalid file path.")
    for part in parts:
      if part in ["", ".", ".."]: reject("Portable export contains an invalid file path.")
    if name in result: reject("Duplicate portable export entry: " & name)
    if name notin portableFiles and name notin packageNames and name notin bundleFiles and
        name != legacyHelper and (parts.len == 1 or parts[0] notin ["motor", "Linux"]):
      reject("Unexpected portable export entry: " & name)
    if (entry.mode and 0xf000) != 0x8000:
      reject("Unsupported portable export entry: " & name)
    if entry.compressed != entry.expanded:
      reject("Inconsistent portable export entry size: " & name)
    if name in executableFiles and (entry.mode and 0x40) == 0:
      reject("Missing executable permission: " & name)
    total += int64(entry.expanded)
    if total > archiveLimit: reject("Portable export exceeds 512 MiB.")
    entries.add(entry)
    result[name] = entry
  entries.checkEntryRanges(position, directory)

  for name in @portableFiles & @runtimeFiles & @["NeoMink", "neomink_package.py"]:
    if name notin result: reject("Missing portable export entry: " & name)
  if "NeoMink-Desktop" notin result and legacyHelper notin result:
    reject("Missing portable export launcher.")
  for entry in entries:
    var parent = entry.name.rsplit('/', 1)
    while parent.len == 2:
      if parent[0] in result:
        reject("Portable export file collides with a directory: " & parent[0])
      parent = parent[0].rsplit('/', 1)

proc smallEntry(input: File; entry: ZipEntry; limit: int; diagnostic: string): string =
  if entry.expanded > uint32(limit): reject(diagnostic)
  result = newString(entry.expanded.int)
  let capture = if result.len != 0: addr result[0] else: nil
  input.copyZipEntry(entry, capture = capture)

proc readMetadata(input: File; entries: Table[string, ZipEntry]): JsonNode =
  let encoded = input.smallEntry(entries["export.json"], metadataLimit,
                                 "Portable export metadata exceeds 64 KiB.")
  if validateUtf8(encoded) != -1: reject("Invalid portable export metadata.")
  let meta = parseJson(encoded)
  if meta.kind != JObject or meta{"format"}.getInt() notin [1, 2]:
    reject("Unsupported portable export format.")
  let version = meta{"runtimeVersion"}.getStr()
  let package = meta{"package"}.getStr()
  let digest = meta{"packageSha256"}.getStr()
  let project = meta{"project"}
  if version.len == 0 or project.isNil or project.kind != JObject:
    reject("Invalid portable export metadata.")
  if digest.len != 64 or digest.find(AllChars - {'0'..'9', 'a'..'f'}) >= 0:
    reject("Invalid portable export package digest.")
  if package notin packageNames or package notin entries:
    reject("Portable export package does not match its metadata.")
  for name in packageNames:
    if name != package and name in entries:
      reject("Portable export package does not match its metadata.")
  if entries[package].expanded > maxArchive.uint32: reject("Package exceeds 256 MiB.")
  result = %*{"format": meta["format"], "runtimeVersion": version, "package": package,
              "packageSha256": digest, "project": project}
  if meta["format"].getInt() == 2:
    let application = readApplication(meta)
    result["application"] = %*{"name": application.name, "id": application.id}

proc writeEntry(input: File; entry: ZipEntry; target: string) =
  createDir(target.parentDir)
  var output = open(target, fmWrite)
  try:
    input.copyZipEntry(entry, output)
  finally:
    output.close()
  var permissions = {fpUserRead, fpUserWrite, fpGroupRead, fpOthersRead}
  if entry.name in executableFiles:
    permissions = permissions + {fpUserExec, fpGroupExec, fpOthersExec}
  setFilePermissions(target, permissions)

proc inspectPortable(source, staged: string; extract: bool; report: JsonNode): JsonNode =
  let path = absolutePath(source)
  let parent = expandFilename(path.parentDir)
  let root = openRoot(parent.cstring)
  if root < 0: raiseOSError(osLastError(), parent)
  defer: discard posix.close(root)
  let fd = openAsset(root, path.extractFilename)
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    reject("Could not open the portable export.")
  defer: input.close()
  var stat: Stat
  if fstat(fd, stat) != 0 or not S_ISREG(stat.st_mode) or stat.st_size < 0:
    reject("Portable export must be a regular file.")
  if stat.st_size > archiveLimit: reject("Portable export exceeds 512 MiB.")
  let entries = input.readPortableEntries(stat.st_size.int)
  result = input.readMetadata(entries)

  let package = result["package"].getStr()
  let application = result["format"].getInt() == 2
  if application:
    if "NeoMink-Desktop" notin entries or applicationIcon notin entries:
      reject("Missing application launcher or icon.")
    validateApplicationIcon(input.smallEntry(entries[applicationIcon], applicationIconLimit,
                                              "Application icon exceeds 2 MiB."))
  let launcher = if application: applicationLauncher()
                 else: launcherScript(package, native = "NeoMink-Desktop" in entries)
  let mismatch = "Portable launcher does not match its package."
  if input.smallEntry(entries["Run-NeoMink"], launcher.len, mismatch) != launcher:
    reject(mismatch)

  let snapshot = staged / package
  input.writeEntry(entries[package], snapshot)
  if packageDigest(snapshot) != result["packageSha256"].getStr():
    reject("Portable export package SHA-256 does not match.")
  for name, entry in entries:
    if name == package: continue
    if extract: input.writeEntry(entry, staged / name)
    elif name notin ["export.json", "Run-NeoMink"]: input.copyZipEntry(entry)
  report["entries"] = %entries.len
  let project = checkProject(snapshot)
  if not project["ok"].getBool(): reject(project["diagnostic"].getStr())
  if project["project"] != result["project"]:
    reject("Portable export project metadata does not match the package.")
  if application:
    discard chooseApplication(readApplication(result), project["project"], "")
  result["project"] = project["project"]

proc checkPortable*(args: PortableArguments): JsonNode =
  result = %*{"ok": false, "source": args.source, "entries": nil, "export": nil,
              "executed": false, "diagnostic": nil}
  let extract = args.destination.len != 0
  const existsError = "Portable extraction destination already exists."
  try:
    var destination = ""
    if extract:
      let absolute = absolutePath(args.destination)
      destination = expandFilename(absolute.parentDir) / absolute.extractFilename
      result["destination"] = %destination
      if dirExists(destination) or fileExists(destination) or symlinkExists(destination):
        reject(existsError)
    let parent = if extract: destination.parentDir else: getTempDir()
    let staged = createTempDir(".neomink-portable-", "", parent)
    var published = false
    defer:
      if not published: cleanupPackage(staged)
    let metadata = inspectPortable(args.source, staged, extract, result)
    if extract:
      if publishDirectory(staged.cstring, destination.cstring) != 0:
        let error = osLastError()
        if error == OSErrorCode(EEXIST): reject(existsError)
        raiseOSError(error, destination)
      published = true
    result["export"] = metadata
    result["ok"] = %true
  except CatchableError as err:
    result["diagnostic"] = %err.msg
