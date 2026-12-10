import std/[os, osproc, posix]

const
  consoleLimit = 64 * 1024
  drainLimit = 32 * 1024

type ProjectRun* = object
  process: Process
  output*: string
  status*: int
  stopping*: bool
  exporting*: bool

proc running*(run: ProjectRun): bool =
  run.process != nil

proc append(run: var ProjectRun; data: string) =
  run.output.add(data)
  if run.output.len > consoleLimit:
    run.output = run.output[run.output.len - consoleLimit..^1]

proc drain(run: var ProjectRun): int =
  let fd = cint(run.process.outputHandle())
  var buffer = newString(4096)
  while result < drainLimit:
    let count = posix.read(fd, addr buffer[0], buffer.len)
    if count <= 0:
      if count < 0 and osLastError() == OSErrorCode(EINTR): continue
      when defined(linux):
        if count < 0 and osLastError() notin [OSErrorCode(EAGAIN), OSErrorCode(EWOULDBLOCK)]:
          run.append("\nCould not read the project output.\n")
      break
    run.append(buffer[0..<count])
    result += count

proc begin(run: var ProjectRun; args: openArray[string]; exporting = false; cwd = "") =
  if run.running(): return
  run = ProjectRun(status: -1, exporting: exporting)
  let child = startProcess(getAppFilename(), workingDir = cwd, args = args,
                           options = {poStdErrToStdOut})
  let fd = cint(child.outputHandle())
  let flags = fcntl(fd, F_GETFL)
  if flags < 0 or fcntl(fd, F_SETFL, flags or O_NONBLOCK) < 0:
    let failure = osLastError()
    child.terminate()
    discard child.waitForExit()
    child.close()
    raiseOSError(failure)
  run.process = child

proc beginRun*(run: var ProjectRun; source: string) =
  # The CLI supervisor owns package extraction, the process group and cleanup.
  run.begin(["run", "--trusted", "--", source])

proc beginExport*(run: var ProjectRun; source, destination: string) =
  run.begin(["export", source, "-o", destination], exporting = true)

proc beginCommand*(run: var ProjectRun; args: openArray[string]; cwd, command: string) =
  if run.running(): return
  # Packaging commands finish atomically and must not be interrupted by Stop.
  let packaging = args.len > 0 and args[0] in ["build", "pack", "export", "extract-export"]
  run.begin(args, exporting = packaging, cwd = cwd)
  run.append("$ " & command & "\n")

proc poll*(run: var ProjectRun): bool =
  if not run.running(): return false
  let count = run.drain()
  let status = run.process.peekExitCode()
  if status == -1: return count > 0
  # The leader has exited and the supervisor has closed its group, so drain the tail.
  discard run.drain()
  run.process.close()
  run.process = nil
  run.status = status
  run.stopping = false
  true

proc stop*(run: var ProjectRun) =
  if run.running() and not run.stopping and not run.exporting:
    run.process.terminate()
    run.stopping = true

proc finish*(run: var ProjectRun) =
  run.stop()
  while run.running():
    discard run.poll()
    if run.running(): sleep(15)
