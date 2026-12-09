import std/[os, osproc]
import ../platform/display
import ../project/templates

proc execute(command: string; args: seq[string]): int =
  let process = startProcess(command, args = args, options = {poParentStreams})
  defer: process.close()
  process.waitForExit()

proc legacyLauncher(): string =
  if findExe("python3").len == 0:
    raise newException(IOError, "This operation still requires Python 3 in Alpha 14.")
  getAppDir().parentDir / "NeoMink"

proc projectFolder(source: string): string =
  if dirExists(source) and fileExists(source / "main.nim"):
    return source
  if source.extractFilename == "main.nim" and fileExists(source):
    return source.parentDir

proc launchSelection*(selection: string): int =
  if selection.len == 0: return 0
  let source = absolutePath(expandTilde(selection))
  let folder = projectFolder(source)
  if folder.len == 0:
    if fileExists(source) and source.splitFile.ext in [".mink", ".nfapp", ".nfp", ".nfgame"]:
      # The existing CLI still handles package verification and extraction.
      return execute(legacyLauncher(), @[source])
    showNotice("Choose a project folder, its main.nim, or a NeoMink package.", error = true)
    return 3
  if not confirmRun("Run “" & source.extractFilename & "”?\n\nOnly open projects you trust."):
    return 0
  result = execute(getAppFilename(), @["run", "--trusted", folder])
  if result != 0 and result notin [130, 143]:
    showNotice("The project closed with an error. Check the terminal output.", error = true)

proc newProjectDialog*(): string =
  let choice = chooseTemplate(templateLabels())
  if choice == 0: return
  let path = promptText("New project destination", "Enter the path to a new project folder")
  if path.len != 0: result = createProject(choice - 1, path)

proc nativeHome*(version, icon: string): int =
  while true:
    try:
      let selection = chooseProject(version, icon, [])
      case selection
      of "":
        return 0
      of "::new":
        discard launchSelection(newProjectDialog())
      of "::file", "::folder":
        discard launchSelection(promptProjectPath(selection == "::folder"))
      else:
        discard launchSelection(selection)
    except IOError as error:
      showNotice(error.msg, error = true)
    except OSError as error:
      showNotice(error.msg, error = true)
