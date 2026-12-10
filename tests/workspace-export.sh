#!/usr/bin/env bash
set -euo pipefail

bundle="$(realpath "$1")"
fixture="$(mktemp -d)"
workspace_pid=
cleanup() {
    if [[ -n "$workspace_pid" ]]; then
        cat "$fixture/workspace.log" >&2
        kill "$workspace_pid" 2>/dev/null || true
        wait "$workspace_pid" 2>/dev/null || true
    fi
    rm -rf -- "$fixture"
}
trap cleanup EXIT

export SDL_VIDEODRIVER=x11 SDL_RENDER_DRIVER=software
export XDG_CONFIG_HOME="$fixture/config"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$fixture/missing-portal"
mkdir -p "$fixture/project"
cat > "$fixture/project/main.nim" <<'NIM'
import mink
proc draw*() =
  mink.clear(27, 31, 36, 255)
NIM

"$bundle/NeoMink-Desktop" --workspace "$fixture/project" > "$fixture/workspace.log" 2>&1 &
workspace_pid=$!
window="$(timeout 12s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name '^NeoMink$' | head -n 1)"
xdotool windowfocus --sync "$window"
sleep 0.3

# Verify persistent preferences, then open and close the help pane offline.
xdotool mousemove --window "$window" 845 26 click 1
sleep 0.15
xdotool mousemove --window "$window" 760 90 click 1
for attempt in {1..80}; do
    if [[ -f "$XDG_CONFIG_HOME/neomink/theme" ]]; then break; fi
    sleep 0.05
done
grep -Fx light "$XDG_CONFIG_HOME/neomink/theme"
xdotool mousemove --window "$window" 845 26 click 1
sleep 0.15
xdotool mousemove --window "$window" 760 120 click 1
sleep 0.15
xdotool mousemove --window "$window" 845 26 click 1
sleep 0.15
xdotool mousemove --window "$window" 760 180 click 1
sleep 0.15
grep -Fx '1 0' "$XDG_CONFIG_HOME/neomink/editor"
xdotool key F1 sleep 0.15 key Escape

xdotool mousemove --window "$window" 227 27 click 1
prompt="$(timeout 10s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name '^Export project$' | head -n 1)"
xdotool windowfocus --sync "$prompt"
xdotool type --delay 18 "$fixture/Output.zip"
xdotool key Return
for attempt in {1..200}; do
    if [[ -f "$fixture/Output.zip" ]]; then break; fi
    sleep 0.05
done
"$bundle/NeoMink-Desktop" verify-export "$fixture/Output.zip"

xdotool windowfocus --sync "$window"
sleep 0.25
xdotool mousemove --window "$window" 183 27 click 1
prompt="$(timeout 10s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name '^Build application$' | head -n 1)"
xdotool windowfocus --sync "$prompt"
xdotool type --delay 18 'Built App.zip'
xdotool key Return
prompt="$(timeout 10s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name '^Application ID$' | head -n 1)"
xdotool windowfocus --sync "$prompt"
xdotool type --delay 18 'workspace-build-test'
xdotool key Return
for attempt in {1..200}; do
    if [[ -f "$fixture/Built App.zip" ]]; then break; fi
    sleep 0.05
done
"$bundle/NeoMink-Desktop" verify-export "$fixture/Built App.zip"

xdotool windowfocus --sync "$window"
xdotool key Escape sleep 0.2 key Escape
for attempt in {1..100}; do
    if ! kill -0 "$workspace_pid" 2>/dev/null; then break; fi
    sleep 0.05
done
if kill -0 "$workspace_pid" 2>/dev/null; then exit 1; fi
wait "$workspace_pid"
workspace_pid=
test ! -s "$fixture/workspace.log"
echo "Persisted theme, opened offline help and verified desktop export and application build."
