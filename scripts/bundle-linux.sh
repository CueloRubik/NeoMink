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

# Keep the private codecs explicit and carry the notices from their
# installed Ubuntu packages. Leave the OS ABI and graphics stack to the host.
architecture="$(dpkg --print-architecture)"
copy_codec() {
    local package="$1" soname="$2" source version
    source="$(dpkg-query -L "$package:$architecture" | awk -F / -v name="$soname" '$NF == name { print }')"
    if [[ ! -f "$source" ]]; then
        printf 'Missing %s in runtime package %s.\n' "$soname" "$package" >&2
        return 1
    fi
    version="$(dpkg-query -W -f='${Version}' "$package:$architecture")"
    install -m 644 -- "$source" "$target/motor/lib/$soname"
    install -m 644 -- "/usr/share/doc/$package/copyright" "$target/motor/licenses/$package.txt"
    printf '%s\t%s\t%s\n' "$soname" "$package:$architecture" "$version" >> "$target/motor/licenses/ubuntu-codecs.tsv"
}
printf 'SONAME\tPackage\tVersion\n' > "$target/motor/licenses/ubuntu-codecs.tsv"
copy_codec libpng16-16t64 libpng16.so.16
copy_codec libturbojpeg libturbojpeg.so.0

copy_codec libwebp7 libwebp.so.7
copy_codec libsharpyuv0 libsharpyuv.so.0
copy_codec libvorbisfile3 libvorbisfile.so.3
copy_codec libvorbis0a libvorbis.so.0
copy_codec libogg0 libogg.so.0

# RUNPATH on the engine covers its direct links. These codec libraries
# also need to find their own links beside them after relocation.
for soname in libwebp.so.7 libvorbisfile.so.3 libvorbis.so.0; do
    patchelf --set-rpath '$ORIGIN' "$target/motor/lib/$soname"
done
