#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
root="$PWD"
nim_root="${NEXUM_NIM_ROOT:-$root/.deps/nim-2.2.4}"
nim="$nim_root/bin/nim"
sdl_root="${NEXUM_SDL_ROOT:-$root/.deps/sdl3}"
if [[ ! -x "$nim" || ! -f "$nim_root/compiler/nimeval.nim" ]]; then
    echo "Configura NEXUM_NIM_ROOT con la distribución de Nim 2.2.4." >&2
    exit 1
fi
nim_version="$("$nim" --version)"
if [[ "$nim_version" != 'Nim Compiler Version 2.2.4 '* ]]; then
    echo "Nexum requiere Nim 2.2.4." >&2
    exit 1
fi

if [[ -f "$sdl_root/include/SDL3/SDL.h" && -f "$sdl_root/lib/libSDL3.so" ]]; then
    sdl_flags=("--passC:-I\"$sdl_root/include\"" "--passL:-L\"$sdl_root/lib\"" \
               "--passL:-Wl,-rpath,\"$sdl_root/lib\"" "--passL:-lSDL3")
else
    if ! command -v pkg-config >/dev/null || ! pkg-config --atleast-version=3.2.0 sdl3; then
        echo "Instala SDL3 >= 3.2.0 o configura NEXUM_SDL_ROOT." >&2
        exit 1
    fi
    sdl_flags=("--passC:$(pkg-config --cflags sdl3)" "--passL:$(pkg-config --libs sdl3)")
fi

"$nim" c -d:release --hints:off --warnings:off --path:"$nim_root" \
    --nimcache:"$root/build/cache" --out:"$root/build/nexum" \
    "${sdl_flags[@]}" src/nexum.nim
