import std/[os, posix, strutils]
import neomink/install/versions

proc usage(message: string): int =
  stderr.writeLine("Usage: mink " & message)
  2

proc main(args: seq[string]): int =
  let root = getAppFilename().parentDir
  let command = if args.len > 0: args[0] else: ""
  case command
  of "versions":
    if args.len != 1 and args != @["versions", "--json"]:
      return usage("versions [--json]")
    showVersions(root, args.len == 2)
  of "use":
    if args.len != 2: return usage("use <installed-version|--latest>")
    echo "NeoMink ", activateRuntime(root, args[1]), " is active."
  of "rollback":
    if args.len != 1: return usage("rollback")
    echo "NeoMink ", activateRuntime(root, "", older = true), " is active."
  else:
    let runtime = activeRuntime(root)
    const nativeCommands = ["--version", "--help", "-h", "new", "pack", "verify", "info", "check",
                            "export", "build", "verify-export", "extract-export", "run", "doctor"]
    let workspace = command == "--workspace" and args.len in 1..2
    let openDesktop = workspace or args.len == 0 or
      (args.len == 1 and (command == "--welcome" or
        (not command.startsWith("-") and command notin ["doctor", "smoke"])))
    let native = (runtime.nativeCli and command in nativeCommands) or
                 (runtime.nativeDesktop and openDesktop)
    let launcher = if native:
                     runtime.launcher.parentDir / "NeoMink-Desktop"
                   else: runtime.launcher
    # Older installed runtimes accept the original desktop command line.
    let forwarded = if workspace and not runtime.workspace: args[1..^1] else: args
    let arguments = allocCStringArray(@[launcher] & forwarded)
    defer: deallocCStringArray(arguments)
    discard execv(launcher.cstring, arguments)
    raiseOSError(osLastError(), launcher)

when isMainModule:
  try:
    quit(main(commandLineParams()))
  except InstallationError as err:
    stderr.writeLine("NeoMink: " & err.msg)
    quit(3)
  except CatchableError as err:
    stderr.writeLine("NeoMink: " & err.msg)
    quit(6)
