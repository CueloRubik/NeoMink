#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
sdl="${NEOFERRET_SDL_ROOT:-$PWD/.deps/sdl3}"
test_dir="$(mktemp -d)"
trap 'rm -r -- "$test_dir"' EXIT
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Isrc/neoferret/platform -I"$sdl/include" \
    tests/home.c src/neoferret/platform/sdl_bridge.c src/neoferret/platform/text_linux.c -L"$sdl/lib" \
    -Wl,-rpath,"$sdl/lib" -lSDL3 -Wl,-l:libpangocairo-1.0.so.0 -Wl,-l:libpango-1.0.so.0 -Wl,-l:libcairo.so.2 -Wl,-l:libgobject-2.0.so.0 -o "$test_dir/home"
SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software timeout 15s "$test_dir/home"
echo "Ventana de inicio, arrastre, cierre y eventos SDL de teclado, ratón y texto verificados."
