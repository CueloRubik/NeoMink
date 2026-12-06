#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

if [[ $# -ne 1 || ( "$1" != x11 && "$1" != wayland ) ]]; then
    echo "Usage: $0 x11|wayland" >&2
    exit 2
fi
export SDL_VIDEODRIVER="$1" SDL_RENDER_DRIVER="${SDL_RENDER_DRIVER:-software}"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT

bash tests/home.sh --launcher-only

cat > "$fixture/main.nim" <<'NIM'
import mink

var drew = false

proc update*(dt: float) =
  if drew:
    mink.log("Graphical project rendered")
    mink.quit()

proc draw*() =
  mink.clear(36, 25, 58, 255)
  mink.drawText("NeoMink desktop verification", 20.0, 20.0, 1, 255, 255, 255, 255)
  drew = true
NIM

timeout 20s build/neomink run --trusted "$fixture" > "$fixture/runtime.log" 2>&1 ||
    { cat "$fixture/runtime.log" >&2; exit 1; }
grep -Fx 'Graphical project rendered' "$fixture/runtime.log"
