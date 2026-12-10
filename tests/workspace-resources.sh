#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

fixture="$(mktemp -d)"
pid=
cleanup() {
    if [[ -n "$pid" ]]; then
        cat "$fixture/workspace.log" >&2
        kill "$pid" 2>/dev/null || true
    fi
    rm -rf -- "$fixture"
}
trap cleanup EXIT
export XDG_CONFIG_HOME="$fixture/config"
export SDL_VIDEODRIVER=x11 SDL_RENDER_DRIVER=software SDL_AUDIO_DRIVER=dummy
printf 'import mink\n' > "$fixture/main.nim"
printf '{"title":"Árbol"}\n' > "$fixture/data.json"
cp examples/vector-plate/assets/compass.svg "$fixture/image.svg"
cp examples/animation/27-audio-target/assets/blip.wav "$fixture/audio.wav"
cp examples/png-gallery/assets/neomink.png "$fixture/image.png"
cp /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf "$fixture/font.ttf"

build/neomink --workspace "$fixture" > "$fixture/workspace.log" 2>&1 &
pid=$!
window="$(timeout 10s xdotool search --sync --onlyvisible --all --pid "$pid" --name '^NeoMink$' | head -n 1)"
xdotool windowfocus --sync "$window"
sleep 0.3

control_key() {
    xdotool keydown Control_L sleep 0.12 key "$1" sleep 0.12 keyup Control_L
}

open_file() {
    local prompt
    control_key p
    prompt="$(timeout 8s xdotool search --sync --onlyvisible --all --pid "$pid" --name '^Quick open$' | head -n 1)"
    xdotool windowfocus --sync "$prompt"
    xdotool type --delay 20 "$1"
    xdotool sleep 0.15 key Return
    for attempt in {1..100}; do
        if ! xdotool getwindowname "$prompt" >/dev/null 2>&1; then break; fi
        sleep 0.05
    done
    if xdotool getwindowname "$prompt" >/dev/null 2>&1; then return 1; fi
    sleep 0.45
    xdotool windowfocus --sync "$window"
}

open_file data.json
control_key End
xdotool type --delay 25 ' '
control_key s
grep -Fx ' ' "$fixture/data.json"
grep -F 'Árbol' "$fixture/data.json"

# Open each resource from the project panel. The sorted rows are 30 pixels high.
click_at() {
    xdotool mousemove --window "$window" "$1" "$2" sleep 0.13 mousedown 1 sleep 0.13 mouseup 1
    sleep 0.45
}
click_at 80 295  # image.png
click_at 80 265  # font.ttf
click_at 80 205  # audio.wav
click_at 500 24  # Play audio
click_at 80 325  # image.svg
click_at 500 24  # Edit SVG
control_key End
xdotool key Return
xdotool type --delay 20 '<!-- saved in Minkify -->'
control_key s
grep -Fx '<!-- saved in Minkify -->' "$fixture/image.svg"
xdotool key Escape sleep 0.2 key Escape
for attempt in {1..100}; do
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 0.05
done
if kill -0 "$pid" 2>/dev/null; then exit 1; fi
wait "$pid"
pid=
test ! -s "$fixture/workspace.log"
echo 'Opened project resources and edited JSON and SVG without evaluating Nim.'
