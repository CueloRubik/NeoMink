import std/[os, osproc]
import ../platform/display
import ../project/[packages, templates]

proc execute(command: string; args: seq[string]): int =
  let process = startProcess(command, args = args, options = {poParentStreams})
  defer: process.close()
  process.waitForExit()

proc projectFolder*(source: string): string =
  if dirExists(source) and fileExists(source / "main.nim"):
    return source
  if source.extractFilename == "main.nim" and fileExists(source):
    return source.parentDir

proc launchSelection*(selection: string): int =
  if selection.len == 0: return 0
  let source = absolutePath(expandTilde(selection))
  var project = projectFolder(source)
  if project.len == 0 and isPackagePath(source) and fileExists(source):
    project = source
  if project.len == 0:
    showNotice("Choose a project folder, its main.nim, or a NeoMink package.", error = true)
    return 3
  if not confirmRun("Run “" & source.extractFilename & "”?\n\nOnly open projects you trust."):
    return 0
  result = execute(getAppFilename(), @["run", "--trusted", project])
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
