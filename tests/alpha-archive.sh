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
"$bundle/Install-NeoMink"
test ! -e "$fixture/relative-data"
test -f "$HOME/.local/share/applications/neomink.desktop"
launcher="$HOME/.local/bin/neomink"
"$launcher" --version | grep -Fx "NeoMink $version"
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
"$launcher" doctor --project "$fixture/project"
"$launcher" pack "$fixture/project" -o "$fixture/archive-test.mink"
timeout 20s "$launcher" run --trusted "$fixture/archive-test.mink"
grep -Fx 'installed archive verified' "$HOME/.local/share/neomink/state/alpha-archive/state.txt"
