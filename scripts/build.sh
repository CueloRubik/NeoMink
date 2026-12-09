#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
root="$PWD"
nim_root="${NEOMINK_NIM_ROOT:-$root/.deps/nim-2.2.4}"
nim="$nim_root/bin/nim"
sdl_root="${NEOMINK_SDL_ROOT:-$root/.deps/sdl3}"
if [[ ! -x "$nim" || ! -f "$nim_root/compiler/nimeval.nim" ]]; then
    echo "Set NEOMINK_NIM_ROOT to a Nim 2.2.4 distribution." >&2
    exit 1
fi
nim_version="$("$nim" --version)"
if [[ "$nim_version" != 'Nim Compiler Version 2.2.4 '* ]]; then
    echo "NeoMink requires Nim 2.2.4." >&2
    exit 1
fi

if [[ -f "$sdl_root/include/SDL3/SDL.h" && -f "$sdl_root/lib/libSDL3.so" ]]; then
    sdl_flags=("--passC:-I\"$sdl_root/include\"" "--passL:-L\"$sdl_root/lib\"" \
               "--passL:-Wl,-rpath,'\$ORIGIN/lib'" "--passL:-lSDL3")
    mkdir -p -- "$root/build"
    ln -sfnT -- "$(realpath --relative-to="$root/build" "$sdl_root/lib")" "$root/build/lib"
else
    if ! command -v pkg-config >/dev/null || ! pkg-config --atleast-version=3.2.0 sdl3; then
        echo "Install SDL3 >= 3.2.0 or set NEOMINK_SDL_ROOT." >&2
        exit 1
    fi
    sdl_flags=("--passC:$(pkg-config --cflags sdl3)" "--passL:$(pkg-config --libs sdl3)")
fi

if ! command -v pkg-config >/dev/null || ! pkg-config --atleast-version=2.46 librsvg-2.0; then
    echo "Install pkg-config and librsvg >= 2.46 development files." >&2
    exit 1
fi
svg_flags=("--passC:$(pkg-config --cflags librsvg-2.0)" "--passL:$(pkg-config --libs librsvg-2.0)")

runtime="$root/build/runtime"
mkdir -p -- "$runtime"
ln -sfnT -- "$(realpath --relative-to="$runtime" "$nim_root/lib")" "$runtime/nim"
ln -sfnT -- "$(realpath --relative-to="$runtime" "$root/guest")" "$runtime/guest"

"$nim" c -d:release "--opt:${NEOMINK_OPT:-speed}" --hints:off --warnings:off --path:"$nim_root" \
    --nimcache:"$root/build/cache" --out:"$root/build/neomink" \
    "${sdl_flags[@]}" "${svg_flags[@]}" src/neomink.nim

"$nim" c -d:release "--opt:${NEOMINK_OPT:-speed}" --hints:off --warnings:off \
    --nimcache:"$root/build/dispatch-cache" --out:"$root/build/neomink-dispatch" src/neomink_dispatch.nim

"$nim" c -d:release "--opt:${NEOMINK_OPT:-speed}" --hints:off --warnings:off \
    --nimcache:"$root/build/install-cache" --out:"$root/build/neomink-install" src/neomink_install.nim
