#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

export SDL_VIDEODRIVER="${SDL_VIDEODRIVER:-dummy}"
export SDL_AUDIO_DRIVER=dummy
export SDL_RENDER_DRIVER="${SDL_RENDER_DRIVER:-software}"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT

checked=0
for example in examples/{foundations,shapes,animation,interfaces,administration}/[0-9][0-9]-*; do
    test -s "$example/README.md"
    build/neomink check "$example"
    rm -rf -- "$fixture/assets" "$fixture/neomink.json"
    if [[ -f "$example/neomink.json" ]]; then cp -- "$example/neomink.json" "$fixture/"; fi
    cp -- "$example/main.nim" "$fixture/main.nim"
    if [[ -d "$example/assets" ]]; then cp -r -- "$example/assets" "$fixture/"; fi
    # Probe draw once through the real runtime and close through the SDK.
    # Renaming the callback leaves the checked-in lesson available interactively.
    sed -i -e 's/^proc draw\*()/proc lessonDraw()/' \
        -e 's/^proc update\*(/proc lessonUpdate(/' "$fixture/main.nim"
    cat >> "$fixture/main.nim" <<'NIM'

var probeRenderedFrames = 0

proc update*(dt: float) =
  if probeRenderedFrames >= 3:
    mink.log("Example rendered")
    mink.quit()
  else:
    when declared(lessonUpdate):
      lessonUpdate(dt)

proc draw*() =
  lessonDraw()
  inc probeRenderedFrames
NIM
    if ! timeout 20s build/neomink run --trusted "$fixture" > "$fixture/runtime.log" 2>&1; then
        cat "$fixture/runtime.log" >&2
        exit 1
    fi
    grep -Fx 'Example rendered' "$fixture/runtime.log"
    ((checked += 1))
done
test "$checked" -eq 45
printf 'Verified %s catalog examples.\n' "$checked"
