#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

fixture="$(mktemp -d)"
workspace_pid=
cleanup() {
    if [[ -n "$workspace_pid" ]]; then
        cat "$fixture/workspace.log" >&2
        kill "$workspace_pid" 2>/dev/null || true
    fi
    rm -rf -- "$fixture"
}
trap cleanup EXIT

export SDL_VIDEODRIVER=x11 SDL_RENDER_DRIVER=software
export XDG_CONFIG_HOME="$fixture/config"
project="$fixture/Proyecto ñ"
mkdir -p "$project"

cat > "$project/main.nim" <<'NIM'
import mink

# Código UTF-8 que el escritorio debe mostrar sin evaluar.
proc load*() =
  mink.log("guest executed")
  mink.quit()
NIM

binary="$PWD/build/neomink"
timeout 20s "$binary" run --trusted "$project" > "$fixture/run.log" 2>&1
grep -Fx "guest executed" "$fixture/run.log"
"$binary" pack "$project" -o "$fixture/project.mink"

open_workspace() {
    "$binary" --workspace "$@" > "$fixture/workspace.log" 2>&1 &
    workspace_pid=$!
    window="$(timeout 10s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name '^NeoMink$' | head -n 1)"
    xdotool windowfocus --sync "$window"
    # SDL maps the window before starting text input and painting the first frame.
    sleep 0.3
}

close_workspace() {
    xdotool key Escape Escape
    for attempt in {1..100}; do
        if ! kill -0 "$workspace_pid" 2>/dev/null; then break; fi
        sleep 0.05
    done
    if kill -0 "$workspace_pid" 2>/dev/null; then
        cat "$fixture/workspace.log" >&2
        return 1
    fi
    wait "$workspace_pid"
    workspace_pid=
    test ! -s "$fixture/workspace.log"
}

control_key() {
    # Give SDL a frame to observe each modifier transition under X11.
    xdotool keydown Control_L sleep 0.15 key "$1" sleep 0.15 keyup Control_L
}

open_workspace "$project/main.nim"
control_key End
xdotool type --delay 25 --clearmodifiers '# edited in Minkify'
xdotool key Return
control_key s
for attempt in {1..100}; do
    if grep -q 'edited in Minkify' "$project/main.nim"; then break; fi
    sleep 0.05
done
grep -Fx '# edited in Minkify' "$project/main.nim"
grep -F 'Código UTF-8' "$project/main.nim"
close_workspace
open_workspace "$project/main.nim"
control_key End
# A new comment line makes the round-trip assertion independent of cursor placement.
xdotool key Return
xdotool type --delay 25 --clearmodifiers '# second save'
xdotool key Return
# The right-hand toolbar follows the drawable size.
xdotool windowsize "$window" 1120 700
sleep 0.25
xdotool mousemove --window "$window" 962 72 click 1
for attempt in {1..100}; do
    if grep -q 'second save' "$project/main.nim"; then break; fi
    sleep 0.05
done
grep -Fx '# second save' "$project/main.nim"
grep -Fx '# edited in Minkify' "$project/main.nim"
# The command prompt uses the project as its working directory and preserves quoted arguments.
xdotool windowsize "$window" 960 620
sleep 0.25
xdotool mousemove --window "$window" 508 72 click 1
sleep 0.15
xdotool mousemove --window "$window" 383 435 click 1
sleep 0.15
xdotool mousemove --window "$window" 375 571 click 1
sleep 0.15
xdotool type --delay 25 'mink pack . -o "../console test.mink"'
xdotool key Return
for attempt in {1..100}; do
    if [[ -s "$fixture/console test.mink" ]]; then break; fi
    sleep 0.05
done
"$binary" verify "$fixture/console test.mink"
xdotool key Escape
close_workspace
open_workspace "$fixture/project.mink"
close_workspace
python3 - "$XDG_CONFIG_HOME/neomink/recent-projects.json" "$fixture/project.mink" "$project" <<'PY'
import json
from pathlib import Path
import sys

assert json.loads(Path(sys.argv[1]).read_text()) == sys.argv[2:]
PY

open_workspace
xdotool mousemove --window "$window" 243 465 sleep 0.1 mousedown 1 sleep 0.1 mouseup 1
lab="$(timeout 10s xdotool search --sync --onlyvisible --name '^NeoMink Graphics Lab$' | head -n 1)"
xdotool windowfocus --sync "$lab"
xdotool sleep 0.3 key p space sleep 0.2 key Escape
xdotool windowfocus --sync "$window"
sleep 0.2
# Opening the catalog and preview must leave the welcome window and recent history intact.
cp "$XDG_CONFIG_HOME/neomink/recent-projects.json" "$fixture/recents-before"
xdotool mousemove --window "$window" 385 387 click 1
catalog="$(timeout 10s xdotool search --sync --onlyvisible --name '^NeoMink Examples$' | head -n 1)"
xdotool windowfocus --sync "$catalog"
sleep 0.2
xdotool mousemove --window "$catalog" 90 99 sleep 0.1 mousedown 1 sleep 0.1 mouseup 1
sleep 0.15
xdotool mousemove --window "$catalog" 90 65 sleep 0.1 mousedown 1 sleep 0.1 mouseup 1
sleep 0.15
xdotool mousemove --window "$catalog" 90 99 sleep 0.1 mousedown 1 sleep 0.1 mouseup 1
sleep 0.15
xdotool mousemove --window "$catalog" 90 99 sleep 0.1 mousedown 1 sleep 0.1 mouseup 1
example="$(timeout 10s xdotool search --sync --onlyvisible --name '^01 First canvas.*NeoMink Example$' | head -n 1)"
xdotool windowfocus --sync "$example"
sleep 0.2
cmp "$fixture/recents-before" "$XDG_CONFIG_HOME/neomink/recent-projects.json"
xdotool mousemove --window "$example" 185 70 click 1
xdotool key Page_Down
xdotool mousemove --window "$example" 806 70 sleep 0.1 mousedown 1 sleep 0.1 mouseup 1
prompt="$(timeout 10s xdotool search --sync --onlyvisible --name '^Save example copy$' | head -n 1)"
xdotool windowfocus --sync "$prompt"
xdotool type "$fixture/example-copy"
xdotool key Return
for attempt in {1..100}; do
    if [[ -f "$fixture/example-copy/main.nim" ]]; then break; fi
    sleep 0.05
done
cmp examples/foundations/01-first-canvas/main.nim "$fixture/example-copy/main.nim"
cmp examples/foundations/01-first-canvas/README.md "$fixture/example-copy/README.md"
copy=
for attempt in {1..70}; do
    copy="$(xdotool search --onlyvisible --name '^NeoMink$' | awk -v workspace="$window" '$0 != workspace { print; exit }')"
    if [[ -n "$copy" ]]; then break; fi
    sleep 0.05
done
xdotool windowfocus --sync "$copy"
xdotool key Escape Escape
xdotool windowfocus --sync "$example"
xdotool key Escape
xdotool windowfocus --sync "$catalog"
xdotool key Escape Escape
xdotool windowfocus --sync "$window"
close_workspace

echo "Workspace opened source and packages without evaluation and copied a built-in example."
