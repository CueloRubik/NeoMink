import std/os
import ../platform/display
import ../project/[selection, templates]
import ../runtime/worker
import ./recent

proc launchSelection*(selection: string): int =
  if selection.len == 0: return 0
  let source = absolutePath(expandTilde(selection))
  let project = projectSelection(source)
  if project.len == 0:
    showNotice("Choose a project folder, its main.nim, or a NeoMink package.", error = true)
    return 3
  if not confirmRun("Run “" & project.extractFilename & "”?\n\nOnly open projects you trust."):
    return 0
  try:
    result = runTrusted(project)
  except CatchableError as err:
    showNotice(err.msg, error = true)
    return 3
  if result == 0:
    rememberRecent(project)
  elif result notin [130, 143]:
    showNotice("The project closed with an error. Check the terminal output.", error = true)

proc newProjectDialog*(): string =
  let choice = chooseTemplate(templateLabels())
  if choice == 0: return
  let path = promptText("New project destination", "Enter the path to a new project folder")
  if path.len != 0: result = createProject(choice - 1, path)

proc nativeHome*(version, icon: string): int =
  while true:
    try:
      let projects = readRecent()
      let selection = chooseProject(version, icon, recentLabels(projects))
      case selection
      of "":
        return 0
      of "::new":
        discard launchSelection(newProjectDialog())
      of "::file", "::folder":
        let folder = selection == "::folder"
        let chosen = choosePath(if folder: projectDirectory else: projectFile)
        if chosen.len != 0:
          let path = expandTilde(chosen)
          if (folder and dirExists(path)) or (not folder and fileExists(path)):
            discard launchSelection(path)
          else:
            showNotice("The selected path does not match the requested file or folder.", error = true)
      of "::recent:0", "::recent:1", "::recent:2", "::recent:3":
        let index = ord(selection[^1]) - ord('0')
        if index < projects.len: discard launchSelection(projects[index])
      else:
        discard launchSelection(selection)
    except IOError, OSError, TemplateError:
      showNotice(getCurrentExceptionMsg(), error = true)
