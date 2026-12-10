import std/[json, os, strutils]
import neomink/desktop/[launcher, library, recent, workspace]
import neomink/install/doctor
import neomink/platform/display
import neomink/project/[application_spec, config, packages, package_writer, portable_export, portable_format, portable_import, probe, templates]
import neomink/runtime/[audio, loop, script, session, worker]

const
  version = "NeoMink " & staticRead("../VERSION").strip()
  usage = """
Usage:
  mink --help
  mink --version
  mink --welcome
  mink new [--app | --template NAME] <folder>
  mink new --list-templates
  mink pack <folder|main.nim> [-o <file.mink>]
  mink build <project> -o <new-directory|file.zip|file.deb> [options]
  mink export <folder|main.nim|file.mink> -o <new-file.zip>
  mink verify-export [--json] <file.zip>
  mink extract-export [--json] <file.zip> -o <new-directory>
  mink verify <file.mink>
  mink info <folder|main.nim|file.mink>
  mink doctor [--json] [--project <path>] [--sandbox]
  mink check [--json] <folder|main.nim|file.mink>
  mink run --trusted [--timeout SECONDS] [--memory-mib MIB] <folder|main.nim|file.mink>
  mink run --trusted --isolated <project>
  mink smoke --trusted [--windowed] [--timeout SECONDS] <project>
  mink versions [--json]
  mink use <installed-version|--latest>
  mink rollback

Only run trusted local Nim projects.
"""

proc fail(code: int; message: string): int =
  stderr.writeLine("NF0" & $code & " " & message)
  code

proc checkManifest(format: string): int =
  if format notin ["default", "neomink", "neoferret"]:
    return fail(2, "Unknown project manifest format")
  var project = defaultProject()
  try:
    if format != "default":
      var source = newString(manifestLimit + 1)
      source.setLen(stdin.readBuffer(addr source[0], source.len))
      project.applyManifest(source, format)
    echo $project.projectMetadata()
    return 0
  except CatchableError as err:
    return fail(3, err.msg)

proc launcherIcon(): string =
  const filename = "neomink-app-008-128.png"
  let base = getAppDir().parentDir
  for path in [base / "Linux" / filename, base / "packaging" / "linux" / filename]:
    if fileExists(path): return path

proc main(args: seq[string]): int =
  if args.len > 0 and args[0] in ["--welcome", "--notice-error", "--confirm-run", "--prompt-path", "--prompt-text", "--choose-path", "--choose-template", "--native-home", "--native-open", "--workspace", "--example-catalog", "--example-preview", "--new-dialog", "--run-worker"]:
    let font = getAppDir() / "fonts" / "DejaVuSans.ttf"
    if fileExists(font) and not registerFont(font.cstring):
      return fail(6, "Could not register the bundled font")
  if args.len == 0 or args in [@["--help"], @["-h"]]:
    stdout.write(usage)
  elif args == @["--version"]:
    echo version
  elif args == @["--audio-drivers"]:
    for name in availableAudioDrivers(): echo name
  elif args[0] == "doctor":
    try:
      return runDoctor(args[1..^1], getAppFilename(), version)
    except DoctorUsageError as err:
      return fail(2, err.msg)
  elif args[0] == "info":
    if args.len != 2:
      return fail(2, "Usage: mink info <folder|main.nim|file.mink>")
    try:
      echo inspectProject(args[1]).pretty()
    except CatchableError as err:
      return fail(3, err.msg)
  elif args[0] == "check":
    let machine = args.len == 3 and args[1] == "--json"
    if args.len < 2 or (not machine and args.len != 2) or args[^1].len == 0 or
        (args[^1].len >= 2 and args[^1][0..1] == "--"):
      return fail(2, "Usage: mink check [--json] <folder|main.nim|file.mink>")
    let report = checkProject(args[^1])
    let passed = report["ok"].getBool()
    if machine:
      echo report.pretty()
    elif passed:
      let project = report["project"]
      echo project["title"].getStr(), " (", project["kind"].getStr(), ", ",
           project["width"].getInt(), " × ", project["height"].getInt(), ")"
      echo "Checked ", report["files"].getInt(), " files. Guest code was not executed."
    else:
      return fail(3, report["diagnostic"].getStr())
    return if passed: 0 else: 3
  elif args[0] == "pack":
    if args.len notin [2, 4] or (args.len == 4 and (args[2] != "-o" or args[3].len == 0)):
      return fail(2, "Usage: mink pack <folder|main.nim> [-o <file.mink>]")
    try:
      echo packProject(args[1], if args.len == 4: args[3] else: "")
    except CatchableError as err:
      return fail(3, err.msg)
  elif args[0] == "build":
    try:
      let build = parseBuildArguments(args[1..^1])
      if build.help: echo buildUsage
      else: echo writePortable(build.source, build.destination, getAppDir().parentDir, version, build)
    except BuildUsageError as err:
      return fail(2, err.msg)
    except CatchableError as err:
      return fail(3, err.msg)
  elif args == @["--run-built-application"]:
    try:
      let bundle = getAppDir().parentDir
      let descriptor = open(bundle / "export.json", fmRead)
      defer: descriptor.close()
      var encoded = newString(metadataLimit + 1)
      encoded.setLen(descriptor.readBuffer(addr encoded[0], encoded.len))
      if encoded.len > metadataLimit: return fail(3, "Application metadata exceeds 64 KiB.")
      let metadata = parseJson(encoded)
      let spec = readApplication(metadata)
      let package = metadata{"package"}.getStr()
      if package notin packageNames: return fail(3, "Invalid bundled project path.")
      return runTrusted(bundle / package, applicationId = spec.id,
                        applicationName = spec.name, icon = bundle / applicationIcon)
    except CatchableError as err:
      return fail(3, err.msg)
  elif args[0] == "export":
    if args == @["export", "--help"] or args == @["export", "-h"]:
      echo exportUsage
    elif args.len != 4 or args[2] != "-o" or args[3].splitFile.ext.toLowerAscii() != ".zip":
      return fail(2, exportUsage)
    else:
      try:
        echo writePortable(args[1], args[3], getAppFilename().parentDir.parentDir, version)
      except CatchableError as err:
        return fail(3, err.msg)
  elif args[0] in ["verify-export", "extract-export"]:
    let extract = args[0] == "extract-export"
    var flags: PortableArguments
    try:
      flags = parsePortableArguments(args[1..<args.len], extract)
    except PortableUsageError as err:
      return fail(2, err.msg)
    if flags.help:
      echo portableUsage(extract)
      return 0
    let report = checkPortable(flags)
    let passed = report["ok"].getBool()
    if flags.jsonOutput:
      echo report.pretty()
    elif not passed:
      return fail(3, report["diagnostic"].getStr())
    elif extract:
      echo "Verified portable export extracted to ", report["destination"].getStr()
    else:
      echo "Valid portable export. Files: ", report["entries"].getInt(),
        ". Runtime: ", report["export"]["runtimeVersion"].getStr(), "."
    return if passed: 0 else: 3
  elif args[0] == "verify":
    if args.len != 2 or not isPackagePath(args[1]):
      return fail(2, "Usage: mink verify <file.mink>")
    try:
      echo "Valid package. Files: ", verifyPackage(args[1])
    except CatchableError as err:
      return fail(3, err.msg)
  elif args[0] == "new":
    if args == @["new", "--help"] or args == @["new", "-h"]:
      echo newUsage
    else:
      try:
        let created = newProject(args[1..<args.len])
        if created.len > 0: echo created
      except TemplateError as err:
        return fail(2, err.msg)
      except CatchableError as err:
        return fail(3, err.msg)
  elif args.len == 2 and args[0] == "--remember-recent":
    rememberRecent(args[1])
  elif args == @["--new-dialog"]:
    try:
      stdout.write(newProjectDialog())
    except DisplayError as err:
      return fail(6, err.msg)
    except IOError as err:
      return fail(3, err.msg)
    except OSError as err:
      return fail(3, err.msg)
  elif args.len == 2 and args[0] == "--native-open":
    try:
      return launchSelection(args[1])
    except DisplayError as err:
      return fail(6, err.msg)
  elif args == @["--graphics-lab"]:
    try:
      graphicsLab(launcherIcon())
      return 0
    except CatchableError as err:
      return fail(6, err.msg)
  elif args == @["--example-catalog"] or (args.len == 3 and args[0] == "--example-preview"):
    try:
      if args.len == 1: return libraryWindow(launcherIcon())
      return libraryWindow(launcherIcon(), parseInt(args[1]), parseInt(args[2]))
    except ValueError as err:
      return fail(2, err.msg)
    except CatchableError as err:
      return fail(6, err.msg)
  elif args == @["--native-home"] or (args.len in 1..2 and args[0] == "--workspace"):
    try:
      return workspaceHome(version[8..^1], launcherIcon(),
                           if args.len == 1: "" else: args[1])
    except DisplayError as err:
      return fail(6, err.msg)
    except CatchableError as err:
      try:
        showNotice(err.msg, error = true)
      except DisplayError:
        discard
      return fail(6, err.msg)
  elif args.len == 2 and args[0] == "--check-manifest":
    return checkManifest(args[1])
  elif args.len == 2 and args[0] == "--prompt-path" and args[1] in ["file", "folder"]:
    try:
      stdout.write(promptProjectPath(args[1] == "folder"))
    except DisplayError as err:
      return fail(6, err.msg)
  elif args[0] == "--choose-template":
    if args.len notin 2..9:
      return fail(2, "Expected between one and eight templates")
    try:
      let choice = chooseTemplate(args[1..^1])
      if choice > 0:
        stdout.write($choice)
    except DisplayError as err:
      return fail(6, err.msg)
  elif args.len == 2 and args[0] == "--choose-path" and args[1] in ["open-text", "save-text"]:
    try:
      stdout.write(choosePath(if args[1] == "save-text": saveTextFile else: openTextFile))
    except DisplayError:
      return 6
  elif args.len == 3 and args[0] == "--prompt-text":
    try:
      stdout.write(promptText(args[1], args[2]))
    except DisplayError as err:
      return fail(6, err.msg)
  elif args[0] == "--welcome" or
      (args.len == 2 and args[0] in ["--notice-error", "--confirm-run"]):
    try:
      if args[0] == "--welcome":
        let recent = args[1..<args.len]
        if recent.len > 4:
          return fail(2, "The launcher accepts up to four recent project labels")
        for label in recent:
          if label.len notin 2..150 or label[0] notin {'D', 'P'} or '\0' in label:
            return fail(2, "Invalid recent project label")
        stdout.write(chooseProject(version[8..^1], launcherIcon(), recent))
      elif args[0] == "--notice-error":
        showNotice(args[1], error = true)
      elif not confirmRun(args[1]):
        return 1
    except DisplayError as err:
      return fail(6, err.msg)
  elif args[0] == "run":
    if args == @["run", "--help"] or args == @["run", "-h"]:
      echo runUsage
      return 0
    try:
      let flags = parseRunOptions(args[1..<args.len])
      return runTrusted(flags.source, flags.limits)
    except RunArgumentError as err:
      return fail(2, err.msg)
    except CatchableError as err:
      return fail(3, err.msg)
  elif args.len in [3, 4, 6] and args[0] == "--run-worker" and args[1] == "--trusted":
    var project: Project
    let application = args.len == 6
    try:
      project = loadProject(args[2], if args.len >= 4: args[3] else: "")
      if application: configureBuiltApplication(project, args[3], args[4])
    except CatchableError as err:
      return fail(3, err.msg)
    try:
      if application: runProject(project, applicationId = args[4], icon = args[5])
      else: runProject(project)
    except ScriptError as err:
      return fail(4, err.msg)
    except GameError as err:
      return fail(5, err.msg)
    except DisplayError as err:
      return fail(6, err.msg)
  else:
    return fail(2, "Use mink --help")

when isMainModule:
  # Nim's POSIX quit clamps to a signed byte. Preserve the exit status bits.
  quit(cast[int8](main(commandLineParams()) and 0xff).int)
