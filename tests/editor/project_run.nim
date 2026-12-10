import std/[monotimes, os, posix, strutils, tempfiles, times]
import neomink/desktop/execution

proc waitFor(run: var ProjectRun; message: string) =
  let deadline = getMonoTime() + initDuration(seconds = 10)
  while message notin run.output and run.running() and getMonoTime() < deadline:
    discard run.poll()
    sleep(10)
  doAssert message in run.output, run.output

proc finishWithDeadline(run: var ProjectRun) =
  let deadline = getMonoTime() + initDuration(seconds = 8)
  while run.running() and getMonoTime() < deadline:
    discard run.poll()
    sleep(10)
  doAssert not run.running(), run.output

if paramCount() > 0 and paramStr(1) == "run":
  let binary = getCurrentDir() / "build" / "neomink"
  let args = allocCStringArray(@[binary] & commandLineParams())
  discard execv(binary.cstring, args)
  raiseOSError(osLastError(), binary)

proc runTest() =
  let root = createTempDir("neomink-project-run-", "")
  defer: removeDir(root)
  let source = root / "main.nim"
  putEnv("SDL_VIDEODRIVER", "dummy")
  putEnv("SDL_RENDER_DRIVER", "software")
  var run: ProjectRun
  defer: run.finish()

  writeFile(source, "import mink\nproc load*() = mink.log(\"project started\")\n")
  putEnv("SDL_AUDIO_DRIVER", "dummy")
  run.beginRun(root)
  run.waitFor("project started")
  run.stop()
  run.finishWithDeadline()
  doAssert run.status == 143

  writeFile(source, "import mink\nproc load*() = mink.quit()\n")
  run.beginRun(root)
  run.finishWithDeadline()
  doAssert run.status == 0

  writeFile(source, "proc draw*() = missingFunction()\n")
  run.beginRun(root)
  run.finishWithDeadline()
  doAssert run.status == 4
  doAssert "missingFunction" in run.output

runTest()
