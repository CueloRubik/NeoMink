import std/[os, osproc, streams, strutils]
import ./package_format

const
  archiveLimit* = 512 * 1024 * 1024
  runtimeEntryLimit* = 8192
  metadataLimit* = 64 * 1024
  bundleFiles* = ["NeoMink", "NeoMink-Desktop", "neomink_package.py",
                 "neomink_worker.py"]
  runtimeFiles* = ["motor/neomink", "motor/lib/libSDL3.so.0",
                  "motor/runtime/nim/system.nim", "motor/runtime/guest/mink.nim",
                  "Linux/neomink-app-008-128.png"]
  executableFiles* = ["Run-NeoMink", "NeoMink", "NeoMink-Desktop", "motor/neomink"]
  legacyHelper* = "neomink_export.py"
  portableFiles* = ["README.txt", "Run-NeoMink", "export.json"]
  packageNames* = ["project/project.mink", "project/project.nfapp",
                   "project/project.nfp", "project/project.nfgame"]

proc launcherScript*(package: string; native = true): string =
  let launcher = if native: "NeoMink-Desktop" else: "NeoMink"
  "#!/bin/sh\nset -eu\n" &
    "base=$(CDPATH= cd -- \"$(dirname -- \"$0\")\" && pwd)\n" &
    "exec \"$base/" & launcher & "\" \"$base/" & package & "\"\n"

proc applicationLauncher*(): string =
  "#!/bin/sh\nset -eu\n" &
    "case \"$0\" in */*) location=${0%/*} ;; *) location=. ;; esac\n" &
    "base=$(CDPATH= cd -P -- \"${location:-/}\" && pwd -P)\n" &
    "exec \"$base/NeoMink-Desktop\" --run-built-application\n"

proc packageDigest*(snapshot: string): string =
  let executable = findExe("sha256sum")
  if executable.len == 0:
    reject("Portable archives require sha256sum from GNU coreutils.")
  let checksum = startProcess(absolutePath(executable), workingDir = snapshot.parentDir,
    args = ["--", snapshot.extractFilename], options = {poStdErrToStdOut})
  defer: checksum.close()
  let output = checksum.outputStream.readAll()
  if checksum.waitForExit() != 0 or output.len <= 64 or output[64] != ' ' or
      output[0..<64].find(AllChars - {'0'..'9', 'a'..'f'}) >= 0:
    reject("Could not calculate the package SHA-256.")
  output[0..<64]
