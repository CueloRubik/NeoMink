import mink

type RunTimer* = object
  elapsed: float
  running: bool

const
  maximumRunMillis* = 86_400_000
  recordPrefix = "mink-time-v1:"

proc startRun*(timer: var RunTimer) =
  timer = RunTimer(running: true)

proc advanceRun*(timer: var RunTimer; dt: float) =
  doAssert dt >= 0.0 and dt <= 60.0, "Timer delta must be between zero and 60 seconds"
  if timer.running:
    timer.elapsed = min(86400.0, timer.elapsed + dt)

proc stopRun*(timer: var RunTimer) =
  timer.running = false

proc runMillis*(timer: RunTimer): int =
  mink.toInt(timer.elapsed * 1000.0 + 0.5)

proc formatRunTime*(milliseconds: int): string =
  doAssert milliseconds >= 0 and milliseconds <= maximumRunMillis, "Run time is out of range"
  let seconds = (milliseconds div 1000) mod 60
  let centis = (milliseconds div 10) mod 100
  $(milliseconds div 60000) & ":" &
    (if seconds < 10: "0" else: "") & $seconds & "." &
    (if centis < 10: "0" else: "") & $centis

proc parseTimeRecord*(text: string): int =
  if system.len(text) <= system.len(recordPrefix) or system.len(text) > system.len(recordPrefix) + 8:
    return 0
  if text[0 ..< system.len(recordPrefix)] != recordPrefix:
    return 0
  for index in system.len(recordPrefix) ..< system.len(text):
    let ch = text[index]
    if ch notin {'0'..'9'}:
      return 0
    result = result * 10 + ord(ch) - ord('0')
  if result > maximumRunMillis:
    result = 0

proc loadTimeRecord*(): int =
  parseTimeRecord(mink.loadState())

proc saveTimeRecord*(milliseconds: int) =
  doAssert milliseconds > 0 and milliseconds <= maximumRunMillis, "Time record is out of range"
  mink.saveState(recordPrefix & $milliseconds)
