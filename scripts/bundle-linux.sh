#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
if [[ $# != 1 ]]; then
    echo "Usage: $0 <new-directory>" >&2
    exit 2
fi
root="$PWD"
nim="${NEOMINK_NIM_ROOT:-$root/.deps/nim-2.2.4}"
sdl="${NEOMINK_SDL_ROOT:-$root/.deps/sdl3}"
target="$1"
if [[ ! -f "$sdl/LICENSE.txt" || ! -f "$sdl/lib/libSDL3.so.0" ]]; then
    echo "NEOMINK_SDL_ROOT must contain lib/libSDL3.so.0 and LICENSE.txt." >&2
    exit 1
fi
mkdir -- "$target"
mkdir -p -- "$target/motor/runtime/nim" "$target/motor/runtime/guest" \
    "$target/motor/lib" "$target/Linux" "$target/motor/licenses"
install -m 755 build/neomink "$target/motor/neomink"
install -m 755 packaging/linux/neomink "$target/NeoMink"
install -m 644 packaging/linux/neomink_package.py packaging/linux/neomink_export.py packaging/linux/neomink_worker.py "$target/"
install -m 755 packaging/linux/installer.py "$target/Install-NeoMink"
install -m 755 packaging/linux/neomink_dispatch.py "$target/neomink_dispatch.py"
cp -a -- "$nim/lib/." "$target/motor/runtime/nim/"
cp -a -- guest/. "$target/motor/runtime/guest/"
cp -L -- "$sdl/lib/libSDL3.so.0" "$target/motor/lib/libSDL3.so.0"
cp -- "$nim/copying.txt" "$target/motor/licenses/Nim.txt"
cp -- "$sdl/LICENSE.txt" "$target/motor/licenses/SDL3.txt"
cp -- packaging/linux/neomink.xml packaging/linux/neomink-*.png "$target/Linux/"
