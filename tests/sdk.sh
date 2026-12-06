#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
binary="$PWD/build/neomink"
fixture="$(mktemp -d)"
trap 'rm -r -- "$fixture"' EXIT
export SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software

for module in mink_assets mink_csv mink_input mink_minimap mink_replay mink_sprites mink_tiles mink_timing mink_ui mink_zones; do
    printf 'import mink, %s\nproc load*() = mink.quit()\n' "$module" > "$fixture/main.nim"
    echo "Loading $module in the embedded VM"
    timeout 20s "$binary" run --trusted "$fixture"
done
cat > "$fixture/main.nim" <<'NIM'
import std/math
import mink, mink_input

proc load*() =
  doAssert not compiles(mink.width(1))
  let value = mink.toFloat(mink.width())
  doAssert sqrt(value * value) == value
  let controls = parseActions("action,source,control\nmove,key,a\nmove,axis,leftx-")
  doAssert controls.actionCount() == 1 and controls.hasAction("move")
  mink.quit()
NIM
timeout 20s "$binary" run --trusted "$fixture"
