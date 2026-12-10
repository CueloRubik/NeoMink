#!/usr/bin/env bash
set -euo pipefail

previous="$(realpath "$1")"
candidate="$(realpath "$2")"
version="$3"
previous_version="${4:-1.0.0}"
(
    cd -- "$(dirname -- "$previous")"
    sha256sum --check --strict SHA256SUMS
)

fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/previous" "$fixture/home" "$fixture/project"
export HOME="$fixture/home"
export XDG_DATA_HOME="$fixture/data"
export XDG_CONFIG_HOME="$fixture/config"
export SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software SDL_AUDIO_DRIVER=dummy

tar --extract --gzip --file "$previous" --directory "$fixture/previous"
"$fixture/previous/NeoMink/Install-NeoMink"
launcher="$HOME/.local/bin/mink"
"$launcher" --version | grep -Fx "NeoMink $previous_version"

cat > "$fixture/project/main.nim" <<'NIM'
import mink
proc configure*() =
  mink.setApplicationId("neomink-rollback-fixture")
  mink.setPersistentState(true)
proc load*() =
  let old = mink.loadState()
  if old == "":
    mink.saveState("retained")
  else:
    doAssert old == "retained"
    mink.log("retained project state")
  mink.quit()
NIM

"$launcher" run --trusted "$fixture/project"
"$candidate/Install-NeoMink"
"$launcher" --version | grep -Fx "NeoMink $version"
"$launcher" run --trusted "$fixture/project" 2>&1 | grep -Fx 'retained project state'

# Restore the actual earlier installation, then select the candidate again.
"$launcher" rollback
"$launcher" --version | grep -Fx "NeoMink $previous_version"
"$launcher" run --trusted "$fixture/project" 2>&1 | grep -Fx 'retained project state'
"$launcher" use "$version"
"$launcher" --version | grep -Fx "NeoMink $version"
"$launcher" run --trusted "$fixture/project" 2>&1 | grep -Fx 'retained project state'
