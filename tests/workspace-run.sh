#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fixture="$(mktemp -d)"
export XDG_CONFIG_HOME="$fixture/config"
export SDL_VIDEODRIVER=x11 SDL_RENDER_DRIVER=software
workspace_pid=
cleanup() {
    if [[ -n "$workspace_pid" ]]; then
        cat "$fixture/workspace.log" >&2
        kill "$workspace_pid" 2>/dev/null || true
        for _ in {1..20}; do
            if ! kill -0 "$workspace_pid" 2>/dev/null; then break; fi
            sleep 0.05
        done
        kill -KILL "$workspace_pid" 2>/dev/null || true
        wait "$workspace_pid" 2>/dev/null || true
    fi
    rm -rf -- "$fixture"
}
trap cleanup EXIT

cat > "$fixture/main.nim" <<'NIM'
import mink
proc configure*() =
  mink.setTitle("NeoMink worker test")
proc draw*() =
  mink.clear(27, 31, 36, 255)
NIM

build/neomink --workspace "$fixture" > "$fixture/workspace.log" 2>&1 &
workspace_pid=$!
workspace="$(timeout 10s xdotool search --sync --onlyvisible --all --pid "$workspace_pid" --name '^NeoMink$' | head -n 1)"

wait_for_dialog() {
    for attempt in {1..150}; do
        while read -r window; do
            if [[ "$window" != "$workspace" ]]; then
                printf '%s\n' "$window"
                return
            fi
        done < <(xdotool search --onlyvisible --name '^NeoMink$' || true)
        sleep 0.05
    done
    return 1
}

start_project() {
    xdotool windowfocus --sync "$workspace"
    xdotool keydown Control_L sleep 0.08 key Return sleep 0.08 keyup Control_L
    local dialog geometry width height
    dialog="$(wait_for_dialog)"
    geometry="$(xdotool getwindowgeometry --shell "$dialog")"
    width="$(awk -F= '$1 == "WIDTH" { print $2 }' <<< "$geometry")"
    height="$(awk -F= '$1 == "HEIGHT" { print $2 }' <<< "$geometry")"
    # SDL's X11 dialog places the explicit Run button to the right of Cancel.
    xdotool mousemove --window "$dialog" "$((width / 2 + 42))" "$((height - 24))" click 1
    timeout 12s xdotool search --sync --onlyvisible --name '^NeoMink worker test$' >/dev/null
}

stop_project() {
    xdotool windowfocus --sync "$workspace"
    xdotool keydown Shift_L sleep 0.08 key Escape sleep 0.08 keyup Shift_L
    for attempt in {1..100}; do
        if ! xdotool search --onlyvisible --name '^NeoMink worker test$' >/dev/null; then
            # The supervisor keeps the group reserved for 500 ms after signaling it.
            sleep 0.8
            return
        fi
        sleep 0.06
    done
    return 1
}

sleep 0.3
if xdotool search --onlyvisible --name '^NeoMink worker test$' >/dev/null; then exit 1; fi
start_project
stop_project
start_project
stop_project

xdotool key Escape Escape
for attempt in {1..100}; do
    if ! kill -0 "$workspace_pid" 2>/dev/null; then break; fi
    sleep 0.05
done
if kill -0 "$workspace_pid" 2>/dev/null; then exit 1; fi
wait "$workspace_pid"
workspace_pid=
test ! -s "$fixture/workspace.log"
echo "Started, stopped and restarted the supervised desktop project."
