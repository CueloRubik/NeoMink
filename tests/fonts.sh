#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software
mkdir -p "$fixture/project/assets"
install -m 644 /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf "$fixture/project/assets/test.ttf"
cat > "$fixture/project/main.nim" <<'NIM'
import mink

var font = mink.noFont
var frames = 0

proc load*() =
  font = mink.loadFont("test.ttf")
  doAssert font != mink.noFont
  let small = mink.measureFont(font, "Café ☃", 12)
  let large = mink.measureFont(font, "Café ☃", 24)
  doAssert small > 0 and large > small

proc update*(dt: float) =
  if frames > 0: mink.quit()

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawFont(font, "Café ☃", 32, 24, 24, 255, 255, 255, 255)
  mink.drawText("Default font", 32, 64, 1, 255, 255, 255, 255)
  inc frames

proc shutdown*() =
  mink.freeFont(font)
  mink.log("Project font rendered")
NIM

build/neomink pack "$fixture/project" -o "$fixture/packaged.mink"
timeout 20s build/neomink run --trusted "$fixture/packaged.mink" > "$fixture/runtime.log" 2>&1 ||
    { cat "$fixture/runtime.log" >&2; exit 1; }
grep -Fx 'Project font rendered' "$fixture/runtime.log"

printf 'bad font\n' > "$fixture/project/assets/test.ttf"
if timeout 20s build/neomink run --trusted "$fixture/project" > "$fixture/runtime.log" 2>&1; then
    exit 1
fi
grep -F 'Invalid single-face TTF or OTF font.' "$fixture/runtime.log"
