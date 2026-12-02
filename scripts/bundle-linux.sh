#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
if [[ $# != 1 ]]; then
    echo "Uso: $0 <directorio-nuevo>" >&2
    exit 2
fi
root="$PWD"
nim="${NEXUM_NIM_ROOT:-$root/.deps/nim-2.2.4}"
sdl="${NEXUM_SDL_ROOT:-$root/.deps/sdl3}"
target="$1"
if [[ ! -f "$sdl/LICENSE.txt" || ! -f "$sdl/lib/libSDL3.so.0" ]]; then
    echo "NEXUM_SDL_ROOT debe contener lib/libSDL3.so.0 y LICENSE.txt." >&2
    exit 1
fi
mkdir -- "$target"
mkdir -p -- "$target/motor/runtime/nim" "$target/motor/runtime/guest" \
    "$target/motor/lib" "$target/Linux" "$target/motor/licenses"
install -m 755 build/nexum "$target/motor/nexum"
install -m 755 packaging/linux/nexum "$target/Nexum"
install -m 644 packaging/linux/nexum_package.py "$target/nexum_package.py"
install -m 755 packaging/linux/installer.py "$target/Instalar-Nexum"
cp -a -- "$nim/lib/." "$target/motor/runtime/nim/"
cp -a -- guest/. "$target/motor/runtime/guest/"
cp -L -- "$sdl/lib/libSDL3.so.0" "$target/motor/lib/libSDL3.so.0"
cp -- "$nim/copying.txt" "$target/motor/licenses/Nim.txt"
cp -- "$sdl/LICENSE.txt" "$target/motor/licenses/SDL3.txt"
cp -- packaging/linux/{nexum.xml,nexum.svg,application-x-nexum.svg} "$target/Linux/"
