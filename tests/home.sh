#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
sdl="${NEOMINK_SDL_ROOT:-$PWD/.deps/sdl3}"
test_dir="$(mktemp -d)"
trap 'rm -r -- "$test_dir"' EXIT
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Isrc/neomink/platform -I"$sdl/include" \
    tests/home.c src/neomink/platform/sdl_bridge.c src/neomink/platform/text_linux.c \
    src/neomink/platform/gamepads_linux.c src/neomink/platform/home_linux.c -L"$sdl/lib" \
    -Wl,-rpath,"$sdl/lib" -lSDL3 -Wl,-l:libpng16.so.16 -Wl,-l:libpangocairo-1.0.so.0 -Wl,-l:libpango-1.0.so.0 -Wl,-l:libpangoft2-1.0.so.0 -Wl,-l:libcairo.so.2 -Wl,-l:libgobject-2.0.so.0 -lfontconfig -o "$test_dir/home"
if [[ "${1:-}" == --launcher-only ]]; then
    timeout 20s "$test_dir/home" --launcher-only
    printf 'Verified graphical launcher using %s.\n' "$SDL_VIDEODRIVER"
else
    SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software timeout 15s "$test_dir/home"
    echo "Verified launcher, drop, input events, clipping and clipboard."
fi
