#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
engine="$PWD/build/neomink"
root="$(mktemp -d)"
fixture="$root/project"
trap 'rm -r -- "$root"' EXIT
mkdir -p "$fixture/assets"
export SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software
"$engine" --audio-drivers | grep -Ex 'pipewire|pulseaudio|alsa|jack|sndio|oss'
python3 - "$fixture/assets/room.wav" <<'PY'
import math
import struct
import sys
import wave

with wave.open(sys.argv[1], "wb") as output:
    output.setparams((1, 2, 32000, 0, "NONE", "not compressed"))
    output.writeframes(b"".join(struct.pack("<h", round(4000 * math.sin(2 * math.pi * i / 80)))
                                for i in range(8000)))
PY

cat > "$fixture/main.nim" <<'NIM'
import mink

var elapsed: float

proc load*() =
  let room = mink.loadSound("room.wav")
  doAssert room != mink.noSound
  let voice = mink.playSound(room, 0.5)
  doAssert voice != mink.noVoice and mink.voicePlaying(voice)

proc update*(dt: float) =
  elapsed += dt
  if elapsed > 0.4: mink.quit()
NIM

"$engine" pack "$fixture" -o "$root/audio.mink"
# SDL's disk driver captures PCM after playback conversion and volume mixing.
status=0
timeout 15s env SDL_AUDIO_DRIVER=disk SDL_AUDIO_DISK_OUTPUT_FILE="$fixture/playback.raw" \
    "$engine" run --trusted "$root/audio.mink" || status=$?
test "$status" -eq 0
python3 - "$fixture/playback.raw" <<'PY'
from pathlib import Path
from sys import argv
assert any(Path(argv[1]).read_bytes()), "Playback produced no audible samples"
PY

cat > "$fixture/main.nim" <<'NIM'
import mink

proc load*() =
  let clip = mink.loadSound("room.wav")
  doAssert clip != mink.noSound
  for attempt in 1..3:
    doAssert mink.playSound(clip) == mink.noVoice
  mink.quit()
NIM
timeout 15s env SDL_AUDIO_DRIVER=neomink-missing-driver \
    "$engine" run --trusted "$fixture" 2>"$fixture/audio-error"
test "$(grep -c '^NeoMink audio:' "$fixture/audio-error")" -eq 1
