#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

fixture="$(mktemp -d)"
workspace_pid=
cleanup() {
    if [[ -n "$workspace_pid" ]]; then
        cat "$fixture/workspace.log" "$fixture/main.nim" >&2
        kill "$workspace_pid" 2>/dev/null || true
    fi
    rm -rf -- "$fixture"
}
trap cleanup EXIT
export SDL_VIDEODRIVER=x11 SDL_RENDER_DRIVER=software XDG_CONFIG_HOME="$fixture/config"

printf 'import mink\n# before\n# línea intacta\n' > "$fixture/main.nim"
build/neomink --workspace "$fixture" > "$fixture/workspace.log" 2>&1 &
workspace_pid=$!
find_window() {
    timeout 10s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name "^$1$" | head -n 1
}
workspace="$(find_window NeoMink)"
xdotool windowfocus --sync "$workspace"
sleep 0.3

open_replacement() {
    xdotool windowfocus --sync "$workspace"
    xdotool keydown Control_L sleep 0.15 key h sleep 0.15 keyup Control_L
    local dialog
    dialog="$(find_window 'Find to replace')"
    xdotool windowfocus --sync "$dialog"
    sleep 0.3
    xdotool type --delay 30 before
    xdotool key Return
    dialog="$(find_window 'Replace match')"
    xdotool windowfocus --sync "$dialog"
    sleep 0.3
}

open_replacement
xdotool key Escape
grep -Fx '# before' "$fixture/main.nim"

open_replacement
xdotool type --delay 30 after
xdotool key Return
for attempt in {1..100}; do
    if ! xdotool search --onlyvisible --all --pid "$workspace_pid" --name '^Replace match$' >/dev/null; then break; fi
    sleep 0.05
done
xdotool windowfocus --sync "$workspace"
xdotool mousemove --window "$workspace" 485 27 sleep 0.12 mousedown 1 sleep 0.10 mouseup 1
for attempt in {1..100}; do
    if grep -Fxq '# after' "$fixture/main.nim"; then break; fi
    sleep 0.05
done
grep -Fx '# after' "$fixture/main.nim"
grep -Fx '# línea intacta' "$fixture/main.nim"
xdotool key Escape sleep 0.15 key Escape
for attempt in {1..100}; do
    if ! kill -0 "$workspace_pid" 2>/dev/null; then break; fi
    sleep 0.05
done
if kill -0 "$workspace_pid" 2>/dev/null; then exit 1; fi
wait "$workspace_pid"
workspace_pid=
test ! -s "$fixture/workspace.log"
echo "Canceled one replacement, then saved the next without losing adjacent Unicode text."
