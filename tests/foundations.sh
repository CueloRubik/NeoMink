#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

export SDL_VIDEODRIVER="${SDL_VIDEODRIVER:-dummy}"
export SDL_RENDER_DRIVER="${SDL_RENDER_DRIVER:-software}"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT

for example in examples/{foundations,shapes}/[0-9][0-9]-*; do
    test -s "$example/README.md"
    build/neomink check "$example"
    cp -- "$example/main.nim" "$fixture/main.nim"
    # Probe draw once through the real runtime and close through the SDK.
    # Renaming the callback leaves the checked-in lesson available interactively.
    sed -i -e 's/^proc draw\*()/proc lessonDraw()/' \
        -e 's/^proc update\*(/proc lessonUpdate(/' "$fixture/main.nim"
    cat >> "$fixture/main.nim" <<'NIM'

var rendered = false

proc update*(dt: float) =
  if rendered:
    mink.log("Example rendered")
    mink.quit()
  else:
    when declared(lessonUpdate):
      lessonUpdate(dt)

proc draw*() =
  lessonDraw()
  rendered = true
NIM
    if ! timeout 20s build/neomink run --trusted "$fixture" > "$fixture/runtime.log" 2>&1; then
        cat "$fixture/runtime.log" >&2
        exit 1
    fi
    grep -Fx 'Example rendered' "$fixture/runtime.log"
done
