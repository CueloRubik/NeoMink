import std/[json, os, posix, sequtils, strutils]
import ../project/probe
import ../runtime/audio

const
  doctorUsage* = "Usage: mink doctor [--json] [--project <path>] [--sandbox]"
  codecs = ["libpng16.so.16", "libturbojpeg.so.0", "libwebp.so.7", "libsharpyuv.so.0",
            "libvorbisfile.so.3", "libvorbis.so.0", "libogg.so.0", "libmpg123.so.0", "libFLAC.so.12"]

type DoctorUsageError* = object of CatchableError

proc reportInstallation*(engine, version, project: string): tuple[status: int, report: JsonNode] =
  let motor = engine.parentDir
  let bundle = motor.parentDir
  let engineAvailable = fileExists(engine) and access(engine.cstring, X_OK) == 0
  var dependencies = newJObject()
  var completeCodecs = true
  for library in codecs:
    let available = fileExists(motor / "lib" / library)
    dependencies[library] = %available
    completeCodecs = completeCodecs and available
  let drivers = availableAudioDrivers()
  let hasPlayback = drivers.anyIt(it in playbackDrivers)
  let checks = %*{
    "engine": engineAvailable, "nimRuntime": fileExists(motor / "runtime/nim/system.nim"),
    "guestApi": fileExists(motor / "runtime/guest/mink.nim"), "sdl3": fileExists(motor / "lib/libSDL3.so.0"),
    "worker": fileExists(bundle / "neomink_worker.py"), "exporter": fileExists(bundle / "NeoMink-Desktop"),
    "launcherIcon": fileExists(bundle / "Linux/neomink-app-008-128.png"),
    "fallbackFont": fileExists(motor / "fonts/DejaVuSans.ttf"),
    "runtimeNotices": fileExists(motor / "licenses/Nim.txt") and
      fileExists(motor / "licenses/SDL3.txt") and fileExists(motor / "licenses/DejaVu.txt"),
    "mediaCodecs": completeCodecs, "audioPlayback": hasPlayback
  }
  for _, check in checks:
    if not check.getBool(): result.status = 6
  let detail = if engineAvailable: newJNull() else: %"Could not access the NeoMink engine."
  let currentVersion = if engineAvailable: %version else: newJNull()
  result.report = %*{
    "version": currentVersion, "checks": checks, "detail": detail, "mediaLibraries": dependencies,
    "audio": {"drivers": drivers, "requestedDriver": getEnv("SDL_AUDIO_DRIVER")},
    "desktop": {"x11Session": existsEnv("DISPLAY") and getEnv("DISPLAY").len != 0,
                "waylandSession": existsEnv("WAYLAND_DISPLAY") and getEnv("WAYLAND_DISPLAY").len != 0,
                "zenity": findExe("zenity").len != 0}
  }
  if project.len != 0:
    let check = checkProject(project)
    result.report["project"] = check
    if result.status == 0 and not check["ok"].getBool(): result.status = 3
  result.report["ok"] = %(result.status == 0)

proc runDoctor*(args: openArray[string]; engine, version: string): int =
  if args.len == 1 and args[0] in ["--help", "-h"]:
    echo doctorUsage
    return 0
  var jsonOutput = false
  var project = ""
  var index = 0
  while index < args.len:
    let arg = args[index]
    inc index
    if arg == "--json":
      jsonOutput = true
    elif arg == "--project" and index < args.len and not args[index].startsWith("-"):
      project = args[index]
      inc index
    elif arg.startsWith("--project=") and arg.len > "--project=".len:
      project = arg["--project=".len..^1]
    else:
      raise newException(DoctorUsageError, doctorUsage)
    if arg != "--json" and project.len == 0: raise newException(DoctorUsageError, doctorUsage)

  let (status, report) = reportInstallation(engine, version, project)
  if jsonOutput:
    echo report.pretty()
    return status
  echo report["version"].getStr("NeoMink")
  for name, available in report["checks"]:
    echo name, ": ", (if available.getBool(): "ok" else: "missing or unavailable")
  let desktop = report["desktop"]
  let session = if desktop["waylandSession"].getBool(): "Wayland"
                elif desktop["x11Session"].getBool(): "X11" else: "not detected"
  echo "Desktop session: ", session
  let audio = report["audio"]
  let drivers = audio["drivers"].getElems().mapIt(it.getStr())
  echo "SDL audio drivers: ", drivers.join(", ")
  if audio["requestedDriver"].getStr().len != 0:
    echo "Audio override: ", audio["requestedDriver"].getStr()
  if report["detail"].kind != JNull: echo report["detail"].getStr()
  if project.len != 0:
    let check = report["project"]
    echo "Project: ", project
    echo (if check["ok"].getBool(): "Project checks passed. Guest code was not executed."
          else: check["diagnostic"].getStr("Project check failed."))
  status
