import std/[json, os, strutils]
import ./[config, image_png, package_format]

type
  ApplicationSpec* = object
    name*, id*: string
  BuildArguments* = object
    source*, destination*, icon*, version*: string
    application*: ApplicationSpec
    help*, deb*: bool
  BuildUsageError* = object of CatchableError

const
  applicationIcon* = "Linux/neomink-application.png"
  applicationIconLimit* = 2 * 1024 * 1024
  buildUsage* = "Usage: neomink build <project> -o <new-directory|file.zip|file.deb> [--name <name>] [--id <id>] [--icon <file.png>] [--deb] [--version <version>]"

proc parseBuildArguments*(args: openArray[string]): BuildArguments =
  if args.len == 1 and args[0] in ["--help", "-h"]:
    result.help = true
    return
  var index = 0
  var positional = false
  while index < args.len:
    let flag = args[index]
    inc index
    if not positional and flag == "--":
      positional = true
    elif not positional and flag == "--deb":
      result.deb = true
    elif not positional and flag in ["-o", "--name", "--id", "--icon", "--version"]:
      if index == args.len or args[index].len == 0 or args[index].startsWith("-"):
        raise newException(BuildUsageError, buildUsage)
      let value = args[index]
      inc index
      case flag
      of "-o": result.destination = value
      of "--name": result.application.name = value
      of "--id": result.application.id = value
      of "--icon": result.icon = value
      of "--version": result.version = value
      else: discard
    elif result.source.len == 0 and (positional or not flag.startsWith("-")):
      result.source = flag
    else:
      raise newException(BuildUsageError, buildUsage)
  if result.source.len == 0 or result.destination.len == 0:
    raise newException(BuildUsageError, buildUsage)
  let debOutput = result.destination.splitFile.ext.toLowerAscii() == ".deb"
  if (result.deb or result.version.len != 0) and not debOutput:
    raise newException(BuildUsageError, "--deb and --version require a .deb output path.")
  result.deb = debOutput

proc validateApplication*(application: ApplicationSpec) =
  var appearance = defaultProject()
  appearance.title = application.name
  appearance.validateWindow()
  validateProjectId(application.id, "Invalid application ID. Use lowercase letters, digits and hyphens.")

proc chooseApplication*(options: ApplicationSpec; project: JsonNode;
                        basename: string): ApplicationSpec =
  result = options
  let configuredId = project["id"].getStr()
  if project["kind"].getStr() == "app":
    if result.id.len == 0: result.id = configuredId
    elif result.id != configuredId:
      reject("The build ID must match the application's existing ID.")
  elif project{"persistentState"}.getBool():
    reject("This project uses a game state ID. Migrate its state identity before building it as an application.")
  if result.id.len == 0:
    reject("Specify --id for a project without an application ID in its manifest. Match any ID set by configure().")
  if result.name.len == 0:
    result.name = if project["kind"].getStr() == "app": project["title"].getStr()
                  else: windowTitle(basename)
  result.validateApplication()

proc readApplication*(metadata: JsonNode): ApplicationSpec =
  if metadata.kind != JObject or metadata{"format"}.getInt() != 2:
    reject("Unsupported application bundle format.")
  let info = metadata{"application"}
  if info.isNil or info.kind != JObject: reject("Missing application metadata.")
  result = ApplicationSpec(name: info{"name"}.getStr(), id: info{"id"}.getStr())
  result.validateApplication()

proc validateApplicationIcon*(contents: string) =
  if contents.len > applicationIconLimit: reject("Application icon exceeds 2 MiB.")
  try:
    discard decodePng(contents, 256)
  except CatchableError:
    reject("Application icon must be a PNG up to 256 × 256 pixels.")
