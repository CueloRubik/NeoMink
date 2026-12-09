import std/os
import neomink/install/installer

when isMainModule:
  let args = commandLineParams()
  if args == @["--help"] or args == @["-h"]:
    echo "Usage: Install-NeoMink"
  elif args.len != 0:
    stderr.writeLine("Usage: Install-NeoMink")
    quit(2)
  else:
    try:
      install(getAppFilename().parentDir)
    except CatchableError as err:
      stderr.writeLine("NeoMink: ", err.msg)
      quit(1)
