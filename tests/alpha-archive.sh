#!/usr/bin/env bash
set -euo pipefail

archive="$(realpath -- "$1")"
version="$2"
(cd -- "$(dirname -- "$archive")" && sha256sum --check SHA256SUMS)
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
cd -- "$fixture"
export HOME="$fixture/Fresh Home"
export XDG_DATA_HOME=relative-data
export XDG_CONFIG_HOME="$HOME/.config"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software
mkdir -p -- "$HOME" 'Extracted Alpha'
tar -xzf "$archive" -C 'Extracted Alpha'
bundle="$fixture/Extracted Alpha/NeoMink"
test -x "$bundle/Install-NeoMink"
test -x "$bundle/motor/neomink"
test -x "$bundle/NeoMink-Desktop"
test -x "$bundle/NeoMink-Dispatch"
PATH=/nonexistent "$bundle/NeoMink-Desktop" --version | grep -Fx "NeoMink $version"
native_project="$fixture/Proyecto Café"
PATH=/nonexistent "$bundle/NeoMink-Desktop" new --template pages "$native_project"
test -f "$native_project/assets/resources.txt"
test ! -e "$native_project/neomink.json"
printf 'keep me\n' > "$native_project/main.nim"
status=0
PATH=/nonexistent "$bundle/NeoMink-Desktop" new --app "$native_project" || status=$?
test "$status" -eq 3
grep -Fx 'keep me' "$native_project/main.nim"
test -z "$(find "$fixture" -name '.neomink-project-*' -print -quit)"
PATH=/nonexistent "$bundle/Install-NeoMink"
test ! -e "$fixture/relative-data"
test -f "$HOME/.local/share/applications/neomink.desktop"
motor="$HOME/.local/share/neomink/$version/motor"
linked="$(env -u LD_LIBRARY_PATH -u LD_PRELOAD -u LD_AUDIT LC_ALL=C ldd "$motor/neomink")"
for soname in libSDL3.so.0 libpng16.so.16 libturbojpeg.so.0 libwebp.so.7 \
    libsharpyuv.so.0 libvorbisfile.so.3 libvorbis.so.0 libogg.so.0 libmpg123.so.0 libFLAC.so.12; do
    printf '%s\n' "$linked" | grep -F "$soname => $motor/lib/$soname ("
done
test -s "$motor/licenses/libpng16-16t64.txt"
test -s "$motor/licenses/libturbojpeg.txt"
test -s "$motor/licenses/ubuntu-codecs.tsv"
test -s "$motor/fonts/DejaVuSans.ttf"
test -s "$motor/licenses/DejaVu.txt"
launcher="$HOME/.local/bin/neomink"
PATH=/nonexistent "$launcher" --version | grep -Fx "NeoMink $version"
mkdir project
cat > project/neomink.json <<'JSON'
{"neomink":"0.1.0","kind":"app","id":"alpha-archive","title":"Alpha archive","width":320,"height":240}
JSON
cat > project/main.nim <<'NIM'
import mink

proc load*() =
  mink.saveState("installed archive verified")
  mink.quit()
NIM
PATH=/nonexistent "$launcher" doctor --project "$fixture/project"
PATH=/nonexistent "$launcher" pack "$fixture/project" -o "$fixture/archive-test.mink"
native="$HOME/.local/share/neomink/$version/NeoMink-Desktop"
PATH=/nonexistent "$native" pack "$fixture/project/main.nim" -o "$fixture/native-pack.mink"
cmp "$fixture/archive-test.mink" "$fixture/native-pack.mink"
status=0
PATH=/nonexistent "$native" pack "$fixture/project" -o "$fixture/native-pack.mink" || status=$?
test "$status" -eq 3
cmp "$fixture/archive-test.mink" "$fixture/native-pack.mink"
PATH=/nonexistent "$native" verify "$fixture/archive-test.mink" | grep -Fx 'Valid package. Files: 2'
mkdir "$fixture/native-tmp"
PATH=/nonexistent TMPDIR="$fixture/native-tmp" "$native" info "$fixture/archive-test.mink" \
    > "$fixture/native-info.json"
PATH=/nonexistent TMPDIR="$fixture/native-tmp" "$native" check --json "$fixture/archive-test.mink" \
    > "$fixture/native-check.json"
python3 - "$fixture" <<'PYTEST'
import json
from pathlib import Path
from sys import argv

root = Path(argv[1])
info = json.loads((root / 'native-info.json').read_text())
check = json.loads((root / 'native-check.json').read_text())
assert info['kind'] == 'package' and info['files'] == 2
assert info['manifest']['title'] == 'Alpha archive'
assert check['ok'] and check['executed'] is False
assert check['checks'] == {'layout': True, 'packageIntegrity': True, 'manifest': True}
PYTEST
test -z "$(find "$fixture/native-tmp" -mindepth 1 -print -quit)"
timeout 20s env PATH=/nonexistent TMPDIR="$fixture/native-tmp" \
    "$native" run --trusted "$fixture/archive-test.mink"
test -z "$(find "$fixture/native-tmp" -mindepth 1 -print -quit)"
timeout 20s env PATH=/nonexistent "$launcher" run --trusted "$fixture/archive-test.mink"
grep -Fx 'installed archive verified' "$HOME/.local/share/neomink/state/alpha-archive/state.txt"
