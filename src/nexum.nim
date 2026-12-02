import std/os
import nexum/platform/display
import nexum/project/config
import nexum/runtime/[loop, script, session]

const
  version = "Nexum 0.0.2 Pre-Alfa"
  usage = """
Uso:
  nexum --help
  nexum --version
  nexum --welcome
  nexum run --trusted <carpeta>

Ejecuta únicamente proyectos Nim locales de confianza.
"""

proc fail(code: int; message: string): int =
  stderr.writeLine("NX0" & $code & " " & message)
  code

proc main(args: seq[string]): int =
  if args.len == 0 or args == @["--help"]:
    stdout.write(usage)
  elif args == @["--version"]:
    echo version
  elif args == @["--welcome"] or
      (args.len == 2 and args[0] in ["--notice-error", "--confirm-run"]):
    try:
      if args.len == 1:
        showNotice("No hay ningún archivo abierto.\n\nAbre un proyecto Nexum o un archivo .nexum.")
      elif args[0] == "--notice-error":
        showNotice(args[1], error = true)
      elif not confirmRun(args[1]):
        return 1
    except DisplayError as err:
      return fail(6, err.msg)
  else:
    if args.len != 3 or args[0] != "run" or args[1] != "--trusted":
      return fail(2, "Usa nexum run --trusted <carpeta> o nexum --help")
    var project: Project
    try:
      project = loadProject(args[2])
    except CatchableError as err:
      return fail(3, err.msg)
    try:
      runProject(project)
    except ScriptError as err:
      return fail(4, err.msg)
    except GameError as err:
      return fail(5, err.msg)
    except DisplayError as err:
      return fail(6, err.msg)

when isMainModule:
  quit(main(commandLineParams()))
