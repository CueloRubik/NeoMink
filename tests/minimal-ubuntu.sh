#!/usr/bin/env bash
set -euo pipefail

archive="$(realpath -- "$1")"
version="$2"
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
install -m 644 -- "$archive" "$(dirname -- "$archive")/SHA256SUMS" \
    "$(dirname -- "$archive")/dependencies.json" tests/alpha-archive.sh "$fixture/"
install -m 644 -- examples/png-gallery/assets/neomink.png examples/photo-study/assets/ridge.jpg \
    examples/webp-swatch/assets/mint.webp "$fixture/"
oggenc -Q -o "$fixture/tone.ogg" examples/sound-desk/assets/wood.wav
flac --silent -o "$fixture/tone.flac" examples/sound-desk/assets/wood.wav
python3 - "$fixture/silence.mp3" <<'PY'
from pathlib import Path
from sys import argv

# MPEG-1 Layer III at 128 kbps and 44.1 kHz, with silent granules.
frame = bytes.fromhex("ff fb 90 00") + bytes(413)
Path(argv[1]).write_bytes(frame * 48)
PY

# The graphics stack can install OS copies of PNG and WebP transitively.
# Remove the SONAME links and payloads from this disposable test image.
docker build --tag neomink-minimal-ubuntu:24.04 - <<'DOCKERFILE'
FROM ubuntu:24.04
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      python3 libcairo2 libpango-1.0-0 libpangocairo-1.0-0 \
      librsvg2-2 fonts-dejavu-core \
    && find /usr/lib \( -name 'libpng16.so.16*' -o -name 'libwebp.so.7*' \
      -o -name 'libsharpyuv.so.0*' -o -name 'libvorbisfile.so.3*' \
      -o -name 'libvorbis.so.0*' -o -name 'libogg.so.0*' \
      -o -name 'libmpg123.so.0*' -o -name 'libFLAC.so.12*' \) -delete \
    && ldconfig \
    && rm -rf /var/lib/apt/lists/*
DOCKERFILE

docker run --rm --network none --user "$(id -u):$(id -g)" \
    --mount "type=bind,src=$fixture,dst=/fixture,readonly" \
    --workdir /tmp --interactive neomink-minimal-ubuntu:24.04 \
    bash -s -- "/fixture/$(basename -- "$archive")" "$version" <<'VERIFY'
set -euo pipefail
test "$(id -u)" -ne 0
for tool in nim cc gcc clang zenity bwrap; do
    if command -v "$tool" >/dev/null; then
        printf 'Unexpected host tool: %s\n' "$tool" >&2
        exit 1
    fi
done
system_libs="$(/sbin/ldconfig -p)"
if grep -E 'lib(SDL3|png16|turbojpeg|webp|sharpyuv|vorbisfile|vorbis|ogg|mpg123|FLAC)\.so\.' <<< "$system_libs"; then
    echo 'Unexpected system copy of a bundled library.' >&2
    exit 1
fi

bash /fixture/alpha-archive.sh "$1" "$2"

export HOME="$(mktemp -d)"
export XDG_DATA_HOME="$HOME/.local/share" XDG_CONFIG_HOME="$HOME/.config"
export SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software SDL_AUDIO_DRIVER=dummy
trap 'rm -rf -- "$HOME"' EXIT
cd -- "$HOME"
tar -xzf "$1"
./NeoMink/Install-NeoMink
launcher="$HOME/.local/bin/neomink"
mkdir -p project/assets
cp /fixture/neomink.png /fixture/ridge.jpg /fixture/mint.webp /fixture/tone.ogg \
    /fixture/tone.flac /fixture/silence.mp3 project/assets/
cat > project/main.nim <<'NIM'
import mink

proc configure*() =
  mink.setWindowSize(360, 240)

proc load*() =
  doAssert mink.width() == 360
  let logo = mink.loadTexture("neomink.png")
  let photo = mink.loadTexture("ridge.jpg")
  doAssert mink.textureWidth(logo) > 0
  doAssert mink.textureWidth(photo) == 320
  let swatch = mink.loadTexture("mint.webp")
  doAssert mink.textureWidth(swatch) > 0
  for path in ["tone.ogg", "tone.flac", "silence.mp3"]:
    let sound = mink.loadSound(path)
    let voice = mink.playSound(sound, 0.1)
    doAssert voice != mink.noVoice
    mink.stopVoice(voice)
  mink.log("PNG, JPEG, WebP, Vorbis, MP3 and FLAC verified")
  mink.quit()
NIM

"$launcher" doctor --project "$HOME/project/main.nim"
"$launcher" run --trusted "$HOME/project/main.nim" 2>&1 | grep -Fx 'PNG, JPEG, WebP, Vorbis, MP3 and FLAC verified'
"$launcher" pack "$HOME/project" -o "$HOME/project.mink"
"$launcher" export "$HOME/project.mink" -o "$HOME/portable.zip"
"$launcher" verify-export "$HOME/portable.zip"
"$launcher" extract-export "$HOME/portable.zip" -o "$HOME/portable"
"$HOME/portable/NeoMink" run --trusted "$HOME/portable/project/project.mink" 2>&1 |
    grep -Fx 'PNG, JPEG, WebP, Vorbis, MP3 and FLAC verified'
VERIFY
