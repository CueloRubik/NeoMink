#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
export NEOMINK_TEST_VERSION="$(cat VERSION)"
temporary="$(mktemp -d)"
trap 'rm -r -- "$temporary"' EXIT
bundle="$temporary/NeoMink with spaces"
./scripts/bundle-linux.sh "$bundle"
mkdir -p "$temporary/"{home,data,config,project/assets}

export HOME="$temporary/home"
export XDG_DATA_HOME="$temporary/data"
export XDG_CONFIG_HOME="$temporary/config"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

mkdir -p "$temporary/conflict-home/.local/bin"
printf 'existing command\n' > "$temporary/conflict-home/.local/bin/mink"
status=0
env HOME="$temporary/conflict-home" XDG_DATA_HOME="$temporary/conflict-data" \
    PATH=/nonexistent "$bundle/Install-NeoMink" > "$temporary/conflict.log" 2>&1 || status=$?
test "$status" -eq 1
grep -F 'A different executable already exists' "$temporary/conflict.log"
grep -Fx 'existing command' "$temporary/conflict-home/.local/bin/mink"

PATH=/nonexistent "$bundle/Install-NeoMink"
"$bundle/Install-NeoMink"
launcher="$HOME/.local/bin/mink"
PATH=/nonexistent "$launcher" --version | grep -Fx "NeoMink $NEOMINK_TEST_VERSION"
PATH=/nonexistent "$HOME/.local/bin/neomink" --version | grep -Fx "NeoMink $NEOMINK_TEST_VERSION"
PATH=/nonexistent "$launcher" --help | grep -F "mink build"
icons="$XDG_DATA_HOME/icons/hicolor/48x48"
cmp packaging/linux/neomink-app-008-48.png "$icons/apps/neomink-app-008.png"
cmp packaging/linux/neomink-project-014-48.png "$icons/mimetypes/neomink-project-014.png"
grep -Fx 'Icon=neomink-app-008' "$XDG_DATA_HOME/applications/neomink.desktop"
if command -v desktop-file-validate >/dev/null; then
    desktop-file-validate "$XDG_DATA_HOME/applications/neomink.desktop"
fi
if command -v xdg-mime >/dev/null; then
    xdg-mime query default application/x-neomink-app | grep -Fx "neomink.desktop"
fi

cat > "$temporary/project/main.nim" <<'NIM'
import mink

proc load*() =
  doAssert mink.toInt(-3.75) == -3
  doAssert mink.readText("mapa.txt") == "mapa\n"
  mink.log("Motor incluido")

proc update*(dt: float) =
  doAssert mink.mouseWheelX() == 0.0
  doAssert mink.mouseWheelY() == 0.0
  mink.quit()
NIM
printf 'mapa\n' > "$temporary/project/assets/mapa.txt"

python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(argv[1])
with ZipFile(root / "anterior.mink", "w", compression=ZIP_DEFLATED) as package:
    package.write(root / "project/main.nim", "main.nim")
    package.write(root / "project/assets/mapa.txt", "assets/mapa.txt")
with ZipFile(root / "invalido.mink", "w") as package:
    package.writestr("../main.nim", "discard")
PY

"$launcher" pack "$temporary/project" -o "$temporary/juego.mink"
"$launcher" pack "$temporary/project" -o "$temporary/repetido.mink"
test "$(head -c 8 "$temporary/juego.mink")" = NEOMINK1
if command -v gio >/dev/null; then
    gio info -a standard::content-type,standard::icon "$temporary/juego.mink" |
      grep -F 'standard::icon: neomink-project-014'
fi
cmp "$temporary/juego.mink" "$temporary/repetido.mink"
python3 - "$temporary" <<'LEGACY'
from pathlib import Path
from zipfile import ZipFile
import sys
root = Path(sys.argv[1])
package = (root / "juego.mink").read_bytes()
(root / "migracion.nfp").write_bytes(b"NEOPRJ14" + package[8:])
(root / "migracion.nfgame").write_bytes(b"NFGAME08" + package[8:])
(root / "legacy.nfapp").write_bytes(b"NFAPP015" + package[8:])
with ZipFile(root / "old-project.nfapp", "w") as archive:
    archive.writestr("neoferret.json", '{"neoferret":"0.1.0","title":"Legacy project","width":320,"height":240}')
    archive.writestr("main.nim", "import neoferret\nproc load*() = neoferret.quit()\n")
LEGACY
"$launcher" verify "$temporary/migracion.nfgame" | grep -Fx "Valid package. Files: 2"

"$launcher" verify "$temporary/juego.mink" | grep -Fx "Valid package. Files: 2"
"$launcher" verify "$temporary/anterior.mink" | grep -Fx "Valid package. Files: 2"
python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
root = Path(argv[1])
data = (root / "juego.mink").read_bytes()
assert data.count(b"mapa\n") == 1
(root / "danado.mink").write_bytes(data.replace(b"mapa\n", b"MAPA\n"))
PY
status=0
"$launcher" verify "$temporary/danado.mink" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "CRC does not match" "$temporary/error.log"

native="$bundle/NeoMink-Desktop"
for package in juego.mink anterior.mink legacy.nfapp migracion.nfp migracion.nfgame; do
    PATH=/nonexistent "$native" verify "$temporary/$package" | grep -Fx 'Valid package. Files: 2'
done
status=0
PATH=/nonexistent "$native" verify "$temporary/danado.mink" > "$temporary/native-error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "CRC does not match" "$temporary/native-error.log"
status=0
PATH=/nonexistent "$native" verify "$temporary/invalido.mink" > "$temporary/native-error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "Package contains an unsupported path." "$temporary/native-error.log"

status=0
"$launcher" pack "$temporary/project" -o "$temporary/juego.mink" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
cmp "$temporary/juego.mink" "$temporary/repetido.mink"

for project in "$temporary/legacy.nfapp" "$temporary/migracion.nfp" "$temporary/project/main.nim" "$temporary/project" "$temporary/juego.mink" "$temporary/anterior.mink"; do
    timeout 30s "$launcher" run --trusted "$project" > "$temporary/game.log" 2>&1
    grep -Fx "Motor incluido" "$temporary/game.log"
done
status=0
"$launcher" run --trusted "$temporary/invalido.mink" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "NF03 Package contains an unsupported path." "$temporary/error.log"
echo "Instalación y ejecución del paquete verificadas."

"$launcher" new "$temporary/My game"
"$launcher" new --list-templates > "$temporary/templates.txt"
grep -Fx 'targets: Target Trail' "$temporary/templates.txt"
grep -Fx 'pages: Read Pages' "$temporary/templates.txt"
"$launcher" new --template targets "$temporary/Target Trail"
"$launcher" new --template pages "$temporary/x"
"$launcher" check "$temporary/Target Trail"
"$launcher" check "$temporary/x"
"$launcher" pack "$temporary/x" -o "$temporary/pages.mink"
"$launcher" verify "$temporary/pages.mink" | grep -Fx 'Valid package. Files: 5'
for source in "$temporary/Target Trail/main.nim" "$temporary/x/main.nim"; do
    grep -Fx 'import mink' "$source"
    cat >> "$source" <<'NIM'

proc shutdown*() =
  mink.log("Starter closed")
NIM
done
cat >> "$temporary/Target Trail/main.nim" <<'NIM'

proc load*() =
  keyPressed("r")
  doAssert score == 0
  keyPressed("escape")
NIM
cat >> "$temporary/x/main.nim" <<'NIM'

proc update*(dt: float) =
  doAssert pages[0] == "Use the arrow keys to explore this project."
  keyPressed("left")
  doAssert page == 2
  keyPressed("right")
  doAssert page == 0
  mink.quit()
NIM
"$launcher" pack "$temporary/x" -o "$temporary/pages-test.mink"
for source in "$temporary/Target Trail" "$temporary/pages-test.mink"; do
    timeout 30s "$launcher" run --trusted "$source"
done
for project in "$temporary/My game" "$temporary/Target Trail" "$temporary/x"; do
    test ! -e "$project/neomink.json"
done
printf 'discard\n' > "$temporary/project/module.nim"
status=0
"$launcher" check "$temporary/project/module.nim" > "$temporary/module.log" 2>&1 || status=$?
test "$status" -eq 3
rm -- "$temporary/project/module.nim"
"$launcher" info "$temporary/My game/main.nim" | grep -F '"manifest": null'
"$launcher" pack "$temporary/My game/main.nim" -o "$temporary/nuevo.mink"
"$launcher" verify "$temporary/nuevo.mink" | grep -Fx 'Valid package. Files: 1'
status=0
"$launcher" new "$temporary/My game" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -Fx 'import mink' "$temporary/My game/main.nim"

"$launcher" info "$temporary/old-project.nfapp" | grep -F '"title": "Legacy project"'
timeout 20s "$launcher" run --trusted "$temporary/old-project.nfapp"

"$launcher" pack examples/field-log -o "$temporary/field-log.mink"
"$launcher" verify "$temporary/field-log.mink" | grep -Fx "Valid package. Files: 2"

cp -R examples/png-gallery "$temporary/PNG Gallery"
cat >> "$temporary/PNG Gallery/main.nim" <<'NIM'

var frame = 0
proc update*(dt: float) =
  doAssert mink.textureWidth(mark) == 48
  doAssert mink.textureHeight(mark) == 48
  if frame == 1: mink.quit()
  inc frame
NIM
"$launcher" pack "$temporary/PNG Gallery" -o "$temporary/gallery.mink"
timeout 30s "$launcher" run --trusted "$temporary/gallery.mink"

cp -R examples/sound-desk "$temporary/Sound Desk"
cat >> "$temporary/Sound Desk/main.nim" <<'NIM'

var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  let a = mink.playSound(clips[0], 0.2)
  let b = mink.playSound(clips[1], 0.2)
  doAssert a != mink.noVoice and b != mink.noVoice and a != b
  doAssert mink.setVoiceVolume(b, 0.3)
  mink.stopVoice(a)
  doAssert not mink.voicePlaying(a)
  doAssert not mink.setVoiceVolume(a, 0.3)
  mink.freeSound(clips[1])
  mink.stopVoice(b)
  doAssert not mink.voicePlaying(b)
  checked = true
NIM
"$launcher" pack "$temporary/Sound Desk" -o "$temporary/sound-desk.mink"
SDL_AUDIO_DRIVER=dummy timeout 30s "$launcher" run --trusted "$temporary/sound-desk.mink"

mkdir "$temporary/Namespace check"
cat > "$temporary/Namespace check/main.nim" <<'NIM'
import mink, neomink, neoferret
import mink_ui, neomink_ui, neoferret_ui

proc load*() =
  let canonical: mink.Texture = neomink.noTexture
  let compatible: neoferret.Texture = canonical
  let box: mink_ui.Bounds = (0, 0, 80, 40)
  let legacyBox: neomink_ui.Bounds = box
  let oldBox: neoferret_ui.Bounds = legacyBox
  doAssert int(compatible) == int(mink.noTexture) and oldBox.w == box.w
  doAssert mink.width() == neomink.width()
  doAssert mink.height() == neoferret.height()
  mink.quit()
NIM
"$launcher" pack "$temporary/Namespace check" -o "$temporary/namespaces.mink"
timeout 30s "$launcher" run --trusted "$temporary/namespaces.mink"

cp -R examples/photo-study "$temporary/Photo Study"
cp "$temporary/Photo Study/assets/ridge.jpg" "$temporary/Photo Study/assets/ridge.jpeg"
cat >> "$temporary/Photo Study/main.nim" <<'NIM'

var verified = false
proc update*(dt: float) =
  if verified:
    mink.quit()
    return
  doAssert mink.textureWidth(landscape) == 320
  doAssert mink.textureHeight(landscape) == 176
  let alternate = mink.loadTexture("ridge.jpeg")
  doAssert mink.textureWidth(alternate) == 320
  mink.freeTexture(alternate)
  keyPressed("right")
  doAssert cropX == 136
  verified = true
NIM
"$launcher" pack "$temporary/Photo Study" -o "$temporary/photo-study.mink"
timeout 30s "$launcher" run --trusted "$temporary/photo-study.mink"

cp -R examples/sound-desk "$temporary/Mixed Audio"
python3 - "$temporary/Mixed Audio/assets/silence.mp3" <<'PY'
from pathlib import Path
from sys import argv

# MPEG-1 Layer III, 128 kbps, 44.1 kHz stereo. Empty granules produce silence.
frame = bytes.fromhex("ff fb 90 00") + bytes(413)
Path(argv[1]).write_bytes(frame * 48)
PY
cat >> "$temporary/Mixed Audio/main.nim" <<'NIM'

var frameChecked = false
proc update*(dt: float) =
  if frameChecked:
    mink.quit()
    return

  let clip = mink.loadSound("silence.mp3")
  let music = mink.playSound(clip, 0.1)
  let effect = mink.playSound(clips[0], 0.1)
  doAssert music != mink.noVoice and effect != mink.noVoice
  doAssert mink.pauseVoice(music)
  doAssert mink.voicePaused(music) and mink.voicePlaying(music)
  doAssert not mink.voicePaused(effect)
  doAssert mink.resumeVoice(music)
  doAssert not mink.voicePaused(music)
  mink.stopVoice(music)
  doAssert not mink.resumeVoice(music)
  mink.stopVoice(effect)
  mink.freeSound(clip)
  frameChecked = true
NIM
"$launcher" pack "$temporary/Mixed Audio" -o "$temporary/mixed-audio.mink"
SDL_AUDIO_DRIVER=dummy timeout 30s "$launcher" run --trusted "$temporary/mixed-audio.mink"

cp -R examples/trail-profile "$temporary/Trail Profile"
cat >> "$temporary/Trail Profile/main.nim" <<'NIM'

var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  doAssert elevations.len == 64 and interval == 50
  doAssert elevations[0] == 864
  keyPressed("right")
  doAssert selected == 1
  keyPressed("end")
  doAssert selected == 63
  mink.log("Verified Trail Profile binary asset")
  checked = true
NIM
"$launcher" pack "$temporary/Trail Profile" -o "$temporary/trail-profile.mink"
timeout 30s "$launcher" run --trusted "$temporary/trail-profile.mink" 2>&1 |
    grep -Fx "Verified Trail Profile binary asset"

cp -R examples/workshop-board "$temporary/Workshop Board"
cat >> "$temporary/Workshop Board/main.nim" <<'NIM'

var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  doAssert boardTitle == "Workshop Board"
  doAssert tasks.len == 4 and tasks[0].ready
  keyPressed("down")
  doAssert selected == 1 and tasks[selected].minutes == 25
  checked = true
NIM
"$launcher" pack "$temporary/Workshop Board" -o "$temporary/workshop-board.mink"
timeout 30s "$launcher" run --trusted "$temporary/workshop-board.mink"

cp -R examples/observatory-log "$temporary/Observatory Log"
cat >> "$temporary/Observatory Log/main.nim" <<'NIM'

var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  doAssert message == "" and heading == "Observatory Log"
  doAssert table.rowCount() == 17 and rows.len == 16 and pageSize == 8
  doAssert table.cell(1, 3) == "Limb sharp, low haze"
  doAssert table.cell(10, 3) == "Compare the edge of \"Plato\""
  keyPressed("pagedown")
  doAssert page == 1
  keyPressed("space")
  doAssert page == 0 and reviewOnly and rows.len == 5
  doAssert table.cell(rows[0], 1) == "Ring Nebula"
  keyPressed("space")
  doAssert not reviewOnly and rows.len == 16
  mink.log("Verified Observatory Log paging and filter")
  checked = true
NIM
"$launcher" pack "$temporary/Observatory Log" -o "$temporary/observatory-log.mink"
timeout 30s "$launcher" run --trusted "$temporary/observatory-log.mink" > "$temporary/observatory.log" 2>&1 ||
    { cat "$temporary/observatory.log" >&2; exit 1; }
grep -Fx "Verified Observatory Log paging and filter" "$temporary/observatory.log" ||
    { cat "$temporary/observatory.log" >&2; exit 1; }

cp -R examples/pad-lab "$temporary/Pad Lab"
python3 - "$temporary/Pad Lab/main.nim" <<'PY'
from pathlib import Path
from sys import argv

source = Path(argv[1])
text = source.read_text()
source.write_text(text.replace("proc update*(dt: float) =", "proc inspectPads(dt: float) =") + """
var frame = 0
proc update*(dt: float) =
  inspectPads(dt)
  if frame == 1: mink.quit()
  inc frame
""")
PY
"$launcher" pack "$temporary/Pad Lab" -o "$temporary/pad-lab.mink"
timeout 30s "$launcher" run --trusted "$temporary/pad-lab.mink"

cp -R examples/webp-swatch "$temporary/WebP Swatch"
cat >> "$temporary/WebP Swatch/main.nim" <<'NIM'

var frame = 0
proc update*(dt: float) =
  doAssert mink.textureWidth(swatch) == 24
  doAssert mink.textureHeight(swatch) == 24
  if frame == 1: mink.quit()
  inc frame
NIM
"$launcher" pack "$temporary/WebP Swatch" -o "$temporary/webp-swatch.mink"
timeout 30s "$launcher" run --trusted "$temporary/webp-swatch.mink"

python3 - "$bundle" "$temporary" <<'PY'
from pathlib import Path
from sys import argv, path
from types import SimpleNamespace
from unittest.mock import patch
import os
import runpy

bundle, temporary = map(Path, argv[1:])
path.insert(0, str(bundle))
home = runpy.run_path(str(bundle / "NeoMink"))["home"]
api = home.__globals__
# This test imports the launcher directly, bypassing its runtime environment setup.
libraries = str(bundle / "motor" / "lib")
os.environ["LD_LIBRARY_PATH"] = os.pathsep.join(
    item for item in (libraries, os.environ.get("LD_LIBRARY_PATH")) if item
)
first = temporary / "project"
second = temporary / "webp-swatch.mink"
# Seed the existing JSON format and let the native writer update it.
history = api["recent_file"]()
history.parent.mkdir(parents=True, exist_ok=True)
history.write_text(api["json"].dumps([str(second), str(first / "main.nim")]))
api["remember_recent"](first)
assert api["read_recent"]() == [first, second]

with patch.dict(api, {"launch": lambda source, graphical: launched.append((source, graphical))}):
    launched = []
    with patch.object(api["subprocess"], "run", side_effect=[
        SimpleNamespace(stdout=b"::recent:1", returncode=0),
        SimpleNamespace(stdout=b"", returncode=0),
    ]) as engine:
        assert home() == 0
        assert engine.call_args_list[0].args[0][1:] == ["--welcome", "Dproject", "Pwebp-swatch.mink"]
    assert launched == [(second, True)]

with patch.object(api["shutil"], "which", return_value=None), \
     patch.object(api["subprocess"], "run", return_value=SimpleNamespace(
         stdout=os.fsencode(first), returncode=0)) as engine:
    assert api["choose_path"](folder=True) == str(first)
    assert engine.call_args.args[0][1:] == ["--prompt-path", "folder"]

with patch.object(api["shutil"], "which", return_value="/usr/bin/zenity"), \
     patch.object(api["subprocess"], "run", side_effect=[
         OSError("chooser unavailable"),
         SimpleNamespace(stdout=os.fsencode(second), returncode=0),
     ]) as engine:
    assert api["choose_path"](folder=False) == str(second)
    assert engine.call_args.args[0][1:] == ["--prompt-path", "file"]

with patch.object(api["shutil"], "which", return_value="/usr/bin/zenity"), \
     patch.object(api["subprocess"], "run", return_value=SimpleNamespace(
         stdout=b"", returncode=1)) as dialog:
    assert api["choose_path"](folder=False) == ""
    assert dialog.call_count == 1

created = temporary / "Created from home"
with patch.object(api["subprocess"], "run", return_value=SimpleNamespace(
    stdout=os.fsencode(created), returncode=0,
)) as engine:
    assert api["create_project_from_home"]() == str(created)
    assert engine.call_args.args[0][1:] == ["--new-dialog"]

with patch.object(api["subprocess"], "run", return_value=SimpleNamespace(
    stdout=b"", returncode=0,
)) as engine:
    assert api["create_project_from_home"]() == ""
    assert engine.call_count == 1

with patch.object(api["subprocess"], "run", return_value=SimpleNamespace(
    stdout=b"", returncode=3,
)) as engine, patch.dict(api, {"report": lambda *args, **kwargs: 3}):
    assert api["create_project_from_home"]() == ""
    assert engine.call_count == 1

second.unlink()
assert api["read_recent"]() == [first]
PY

if command -v oggenc >/dev/null; then
    cp -R examples/sound-desk "$temporary/Vorbis Desk"
    oggenc -Q -o "$temporary/Vorbis Desk/assets/wood.ogg" \
        "$temporary/Vorbis Desk/assets/wood.wav"
    printf '%s\n' '{"clips":["wood.ogg","chime.wav","bell.wav"]}' \
        > "$temporary/Vorbis Desk/assets/clips.json"
    cat >> "$temporary/Vorbis Desk/main.nim" <<'NIM'

var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  let voice = mink.playSound(clips[0], 0.1)
  doAssert voice != mink.noVoice
  mink.stopVoice(voice)
  checked = true
NIM
    "$launcher" pack "$temporary/Vorbis Desk" -o "$temporary/vorbis-desk.mink"
    SDL_AUDIO_DRIVER=dummy timeout 30s "$launcher" run --trusted "$temporary/vorbis-desk.mink"
fi

if command -v flac >/dev/null; then
    cp -R examples/sound-desk "$temporary/FLAC Desk"
    python3 - "$temporary/FLAC Desk/assets" <<'PY'
from pathlib import Path
from struct import iter_unpack
from sys import argv
import wave

assets = Path(argv[1])
with wave.open(str(assets / "chime.wav"), "rb") as source:
    assert source.getsampwidth() == 2
    channels, rate = source.getnchannels(), source.getframerate()
    data = source.readframes(source.getnframes())
with wave.open(str(assets / "chime24.wav"), "wb") as target:
    target.setnchannels(channels)
    target.setsampwidth(3)
    target.setframerate(rate)
    target.writeframes(b"".join((value * 256).to_bytes(3, "little", signed=True)
                               for (value,) in iter_unpack("<h", data)))
PY
    flac --silent -o "$temporary/FLAC Desk/assets/wood.flac" \
        "$temporary/FLAC Desk/assets/wood.wav"
    flac --silent -o "$temporary/FLAC Desk/assets/chime.flac" \
        "$temporary/FLAC Desk/assets/chime24.wav"
    rm "$temporary/FLAC Desk/assets/chime24.wav"
    printf '%s\n' '{"clips":["wood.flac","chime.flac","bell.wav"]}' \
        > "$temporary/FLAC Desk/assets/clips.json"
    cat >> "$temporary/FLAC Desk/main.nim" <<'NIM'

var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  let first = mink.playSound(clips[0], 0.1)
  let second = mink.playSound(clips[1], 0.1)
  doAssert first != mink.noVoice and second != mink.noVoice and first != second
  mink.stopVoice(first)
  mink.stopVoice(second)
  checked = true
NIM
    "$launcher" pack "$temporary/FLAC Desk" -o "$temporary/flac-desk.mink"
    SDL_AUDIO_DRIVER=dummy timeout 30s "$launcher" run --trusted "$temporary/flac-desk.mink"
fi

cp -R examples/vector-plate "$temporary/Vector Plate"
cat >> "$temporary/Vector Plate/main.nim" <<'NIM'

var frame = 0
proc update*(dt: float) =
  doAssert mink.textureWidth(small) == 80 and mink.textureHeight(small) == 80
  doAssert mink.textureWidth(large) == 200 and mink.textureHeight(large) == 200
  if frame == 1:
    mink.log("Verified packaged Vector Plate")
    mink.quit()
  inc frame
NIM
"$launcher" pack "$temporary/Vector Plate" -o "$temporary/vector-plate.mink"
timeout 30s "$launcher" run --trusted "$temporary/vector-plate.mink" 2>&1 |
    grep -Fx "Verified packaged Vector Plate"

"$launcher" check --json "$temporary/My game/main.nim" > "$temporary/check-folder.json"
"$launcher" check --json "$temporary/nuevo.mink" > "$temporary/check-package.json"
"$launcher" check --json "$temporary/old-project.nfapp" > "$temporary/check-legacy.json"
status=0
"$launcher" check --json "$temporary/danado.mink" > "$temporary/check-damaged.json" || status=$?
test "$status" -eq 3

mkdir "$temporary/Preflight"
printf '%s\n' 'this deliberately is not valid Nim !!!' > "$temporary/Preflight/main.nim"
"$launcher" check --json "$temporary/Preflight/main.nim" > "$temporary/check-default.json"
printf '%s\n' '{"neomink":"0.1.0","title":"Invalid preflight","width":0,"height":240}' \
    > "$temporary/Preflight/neomink.json"
"$launcher" pack "$temporary/Preflight" -o "$temporary/preflight.mink"
for source in "$temporary/Preflight" "$temporary/preflight.mink"; do
    status=0
    "$launcher" check --json "$source" > "$temporary/check-invalid.json" || status=$?
    test "$status" -eq 3
    python3 - "$temporary/check-invalid.json" <<'PY'
from json import loads
from pathlib import Path
from sys import argv
report = loads(Path(argv[1]).read_text())
assert report["ok"] is False and report["executed"] is False
assert report["checks"]["layout"] is True and report["checks"]["manifest"] is False
assert report["diagnostic"] == "Dimensions must be between 1 and 4096"
PY
done
python3 - "$temporary" <<'PY'
from json import loads
from pathlib import Path
from sys import argv
root = Path(argv[1])
def read(name):
    return loads((root / ("check-" + name + ".json")).read_text())
folder, package, legacy, damaged, default = map(read, ("folder", "package", "legacy", "damaged", "default"))
assert all(x["ok"] and not x["executed"] for x in (folder, package, legacy, default))
assert folder["project"] == package["project"]
assert folder["manifestName"] is None and package["manifestName"] is None
assert folder["checks"]["packageIntegrity"] is None
assert package["checks"]["packageIntegrity"] is True
assert legacy["manifestName"] == "neoferret.json"
assert default["manifestName"] is None and default["project"]["width"] == 800
assert damaged["checks"]["packageIntegrity"] is False and "CRC" in damaged["diagnostic"]
PY

"$launcher" export "$temporary/project/main.nim" -o "$temporary/Project-Linux.zip"
mkdir "$temporary/export-tools"
ln -s "$(command -v sha256sum)" "$temporary/export-tools/sha256sum"
env PATH="$temporary/export-tools" "$bundle/NeoMink-Desktop" \
    export "$temporary/project" -o "$temporary/Project-repeat.zip"
cmp "$temporary/Project-Linux.zip" "$temporary/Project-repeat.zip"
status=0
"$launcher" export "$temporary/project" -o "$temporary/Project-Linux.zip" \
    > "$temporary/export-error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F 'Export destination already exists.' "$temporary/export-error.log"
cmp "$temporary/Project-Linux.zip" "$temporary/Project-repeat.zip"

status=0
"$launcher" export "$temporary/danado.mink" -o "$temporary/damaged-export.zip" \
    > "$temporary/export-error.log" 2>&1 || status=$?
test "$status" -eq 3
test ! -e "$temporary/damaged-export.zip"
grep -F 'CRC' "$temporary/export-error.log"

status=0
"$launcher" export "$temporary/project" -o "$temporary/project/inside.zip" \
    > "$temporary/export-error.log" 2>&1 || status=$?
test "$status" -eq 3
test ! -e "$temporary/project/inside.zip"

"$launcher" export "$temporary/old-project.nfapp" -o "$temporary/Legacy-Linux.zip"
python3 - "$temporary" <<'PY'
from os import environ
from hashlib import sha256
from json import loads
from pathlib import Path
from sys import argv
from zipfile import ZipFile

root = Path(argv[1])
with ZipFile(root / "Project-Linux.zip") as archive:
    assert archive.testzip() is None
    assert "neomink_export.py" not in archive.namelist()
    data = loads(archive.read("export.json"))
    assert data["format"] == 1 and data["runtimeVersion"] == "NeoMink " + environ["NEOMINK_TEST_VERSION"]
    assert data["project"]["width"] == 800
    assert data["package"] == "project/project.mink"
    assert sha256(archive.read(data["package"])).hexdigest() == data["packageSha256"]
    assert {"Run-NeoMink", "motor/neomink", "motor/licenses/Nim.txt",
            "motor/lib/libpng16.so.16", "motor/lib/libturbojpeg.so.0", "motor/licenses/SDL3.txt",
            "motor/licenses/libpng16-16t64.txt", "motor/licenses/libturbojpeg.txt",
            "motor/lib/libwebp.so.7", "motor/lib/libsharpyuv.so.0", "motor/lib/libvorbisfile.so.3",
            "motor/lib/libvorbis.so.0", "motor/lib/libogg.so.0",
            "motor/licenses/libwebp7.txt", "motor/licenses/libsharpyuv0.txt",
            "motor/licenses/libvorbisfile3.txt", "motor/licenses/libvorbis0a.txt", "motor/licenses/libogg0.txt",
            "motor/lib/libmpg123.so.0", "motor/lib/libFLAC.so.12",
            "motor/licenses/libmpg123-0t64.txt", "motor/licenses/libflac12t64.txt",
            "motor/licenses/mpg123-source/LGPL-2.1.txt",
            "motor/fonts/DejaVuSans.ttf", "motor/licenses/DejaVu.txt",
            "motor/licenses/ubuntu-codecs.tsv", "Linux/neomink-app-008-128.png"} <= set(archive.namelist())
    source = "motor/licenses/mpg123-source/"
    assert sum(name.startswith(source) and name.endswith(".dsc") for name in archive.namelist()) == 1
    assert any(name.startswith(source) and ".orig.tar." in name for name in archive.namelist())
    assert any(name.startswith(source) and ".debian.tar." in name for name in archive.namelist())
with ZipFile(root / "Legacy-Linux.zip") as archive:
    data = loads(archive.read("export.json"))
    assert data["package"] == "project/project.nfapp"
    assert data["project"]["title"] == "Legacy project"
PY
env PATH="$temporary/export-tools" "$bundle/NeoMink-Desktop" \
    verify-export --json "$temporary/Project-Linux.zip" > "$temporary/export-verified.json"
"$launcher" verify-export --json "$temporary/Legacy-Linux.zip" > "$temporary/export-legacy-verified.json"
python3 - "$temporary" <<'PY'
from json import loads
from pathlib import Path
from shutil import copyfile
from struct import unpack
from sys import argv
from zipfile import ZipFile

root = Path(argv[1])
for name, package in (("export-verified", "project.mink"), ("export-legacy-verified", "project.nfapp")):
    report = loads((root / (name + ".json")).read_text())
    assert report["ok"] and not report["executed"] and report["entries"] > 10
    assert report["export"]["package"] == f"project/{package}"

damaged = root / "Portable-corrupt.zip"
copyfile(root / "Project-Linux.zip", damaged)
with ZipFile(damaged) as archive:
    member = archive.getinfo("project/project.mink")
with damaged.open("r+b") as stream:
    stream.seek(member.header_offset + 26)
    namesize, extrasize = unpack("<HH", stream.read(4))
    offset = member.header_offset + 30 + namesize + extrasize
    stream.seek(offset)
    value = stream.read(1)
    stream.seek(offset)
    stream.write(bytes([value[0] ^ 1]))
PY
status=0
"$launcher" verify-export --json "$temporary/Portable-corrupt.zip" > "$temporary/export-corrupt.json" || status=$?
test "$status" -eq 3
python3 - "$temporary/export-corrupt.json" <<'PY'
from json import loads
from pathlib import Path
from sys import argv

report = loads(Path(argv[1]).read_text())
assert not report["ok"] and not report["executed"] and "CRC" in report["diagnostic"]
PY
env PATH="$temporary/export-tools" "$bundle/NeoMink-Desktop" \
    extract-export --json "$temporary/Project-Linux.zip" -o "$temporary/Portable Project" \
    > "$temporary/extract-report.json"
"$launcher" extract-export "$temporary/Legacy-Linux.zip" -o "$temporary/Portable Legacy"
python3 - "$temporary/extract-report.json" "$temporary/Portable Project" <<'PY'
from json import loads
from pathlib import Path
from stat import S_IMODE
from sys import argv

report = loads(Path(argv[1]).read_text())
root = Path(argv[2])
assert report["ok"] and report["destination"] == str(root) and not report["executed"]
for path in ("Run-NeoMink", "NeoMink-Desktop", "NeoMink", "motor/neomink"):
    assert S_IMODE((root / path).stat().st_mode) == 0o755
assert S_IMODE((root / "project/project.mink").stat().st_mode) == 0o644
PY
cmp "$temporary/old-project.nfapp" "$temporary/Portable Legacy/project/project.nfapp"
printf 'keep me\n' > "$temporary/Portable Project/sentinel.txt"
status=0
"$launcher" extract-export "$temporary/Project-Linux.zip" -o "$temporary/Portable Project" \
    > "$temporary/extract-existing.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F 'Portable extraction destination already exists.' "$temporary/extract-existing.log"
grep -Fx 'keep me' "$temporary/Portable Project/sentinel.txt"
status=0
"$launcher" extract-export "$temporary/Portable-corrupt.zip" -o "$temporary/Portable Damaged" \
    > "$temporary/extract-corrupt.log" 2>&1 || status=$?
test "$status" -eq 3
test ! -e "$temporary/Portable Damaged"
test -x "$temporary/Portable Project/Run-NeoMink"
"$temporary/Portable Project/NeoMink" check "$temporary/Portable Project/project/project.mink"
timeout 30s env PATH=/nonexistent "$temporary/Portable Project/NeoMink-Desktop" run --trusted \
    "$temporary/Portable Project/project/project.mink"

mkdir "$temporary/Built source"
cat > "$temporary/Built source/main.nim" <<'NIM'
import mink

proc configure*() =
  mink.setApplicationId("built-identity")
  mink.setPersistentState(true)

proc load*() =
  doAssert mink.isApplication()
  let previous = mink.loadState()
  if previous == "": mink.saveState("first launch")
  else:
    doAssert previous == "first launch"
    mink.log("restored built application state")
  mink.quit()
NIM
"$launcher" build "$temporary/Built source" --name "Built Café" --id built-identity \
    -o "$temporary/Built Café"
"$launcher" build "$temporary/Built source/main.nim" --name "Built Café" --id built-identity \
    -o "$temporary/Built Café.zip"
"$launcher" verify-export "$temporary/Built Café.zip"
"$launcher" extract-export "$temporary/Built Café.zip" -o "$temporary/Built from ZIP"
timeout 30s env PATH=/nonexistent "$temporary/Built Café/Run-NeoMink"
timeout 30s env PATH=/nonexistent "$temporary/Built from ZIP/Run-NeoMink" 2>&1 \
    | grep -Fx 'restored built application state'

# Build without tar, ar or dpkg-deb in PATH, then inspect with the system tools.
env PATH="$temporary/export-tools" "$launcher" build "$temporary/Built source" \
    --id built-identity --deb --version 1.2.0 -o "$temporary/built.deb"
test "$(dpkg-deb --field "$temporary/built.deb" Package)" = neomink-built-identity
test "$(dpkg-deb --field "$temporary/built.deb" Architecture)" = amd64
test "$(dpkg-deb --field "$temporary/built.deb" Version)" = 1.2.0
dpkg-deb --extract "$temporary/built.deb" "$temporary/Debian root"
test -x "$temporary/Debian root/usr/bin/neomink-built-identity"
test -f "$temporary/Debian root/usr/share/applications/neomink-built-identity.desktop"
timeout 30s env PATH=/nonexistent \
    "$temporary/Debian root/opt/neomink-built-identity/Run-NeoMink" 2>&1 \
    | grep -Fx 'restored built application state'

root="$XDG_DATA_HOME/neomink"
legacy="$root/0.0.37"
mkdir -p "$legacy/motor" "$root/0.0.99"
cat > "$legacy/NeoMink" <<'SH'
#!/bin/sh
printf '%s\n' 'NeoMink 0.0.37 Pre-Alpha'
SH
chmod +x "$legacy/NeoMink"
cp "$legacy/NeoMink" "$legacy/motor/neomink"

# Simulate the legacy launcher link and an existing Python dispatcher.
rm "$launcher"
ln -sfn "$legacy/NeoMink" "$HOME/.local/bin/neomink"
cat > "$root/dispatch" <<'PYTHON'
#!/usr/bin/env python3
# NeoMink managed launcher
raise SystemExit(99)
PYTHON
chmod +x "$root/dispatch"
"$bundle/Install-NeoMink"
test "$(readlink "$launcher")" = "$root/dispatch"
grep -Fx "Exec=\"$launcher\" --workspace %f" "$XDG_DATA_HOME/applications/neomink.desktop"

mkdir -p "$root/state/upgrade-check"
printf '%s\n' 'keep my project state' > "$root/state/upgrade-check/state.txt"
"$launcher" use 0.0.37
"$launcher" --version | grep -Fx "NeoMink 0.0.37 Pre-Alpha"
PATH=/nonexistent "$launcher" versions --json > "$temporary/versions.json"
python3 - "$temporary/versions.json" <<'PY'
from os import environ
from json import loads
from pathlib import Path
from sys import argv

report = loads(Path(argv[1]).read_text())
assert report["active"] == "0.0.37"
assert [entry["version"] for entry in report["versions"]] == [environ["NEOMINK_TEST_VERSION"], "0.0.37"]
assert [entry["active"] for entry in report["versions"]] == [False, True]
assert [(entry["version"], entry["active"]) for entry in report["unavailable"]] == [("0.0.99", False)]
PY
for version in "../$NEOMINK_TEST_VERSION" "0.0.99"; do
    status=0
    "$launcher" use "$version" > "$temporary/use-error.log" 2>&1 || status=$?
    test "$status" -eq 3
    test "$(readlink "$root/current")" = "$legacy/NeoMink"
done
icon="$bundle/Linux/neomink-app-008-48.png"
mv "$icon" "$icon.disabled"
status=0
"$bundle/Install-NeoMink" > "$temporary/install-incomplete.log" 2>&1 || status=$?
mv "$icon.disabled" "$icon"
test "$status" -eq 1
grep -F "Incomplete NeoMink bundle: $icon" "$temporary/install-incomplete.log"
test "$(readlink "$root/current")" = "$legacy/NeoMink"

mkdir "$temporary/cache-tools"
cat > "$temporary/cache-tools/gtk-update-icon-cache" <<'SH'
#!/bin/sh
exit 1
SH
chmod +x "$temporary/cache-tools/gtk-update-icon-cache"
PATH="$temporary/cache-tools:$PATH" \
    "$bundle/Install-NeoMink" > "$temporary/install-warning.log" 2>&1
grep -F 'desktop integration warning (gtk-update-icon-cache)' "$temporary/install-warning.log"
test "$(readlink "$root/current")" = "$root/$NEOMINK_TEST_VERSION/NeoMink"
installed_icon="$root/$NEOMINK_TEST_VERSION/Linux/neomink-app-008-48.png"
mv "$installed_icon" "$installed_icon.disabled"
"$launcher" versions --json > "$temporary/versions-damaged.json"
python3 - "$temporary/versions-damaged.json" <<'PY'
from os import environ
from json import loads
from pathlib import Path
from sys import argv

report = loads(Path(argv[1]).read_text())
assert report["active"] == environ["NEOMINK_TEST_VERSION"]
assert [entry["version"] for entry in report["versions"]] == ["0.0.37"]
damaged = next(entry for entry in report["unavailable"] if entry["version"] == environ["NEOMINK_TEST_VERSION"])
assert damaged["active"] and "neomink-app-008-48.png" in damaged["diagnostic"]
PY
status=0
"$launcher" --version > "$temporary/damaged-launch.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F 'neomink-app-008-48.png' "$temporary/damaged-launch.log"
PATH=/nonexistent "$launcher" rollback
test "$(readlink "$root/current")" = "$legacy/NeoMink"
status=0
"$launcher" rollback > "$temporary/rollback-error.log" 2>&1 || status=$?
test "$status" -eq 3
"$launcher" use --latest
test "$(readlink "$root/current")" = "$legacy/NeoMink"
mv "$installed_icon.disabled" "$installed_icon"
"$launcher" use --latest
test "$(readlink "$root/current")" = "$root/$NEOMINK_TEST_VERSION/NeoMink"
PATH=/nonexistent "$launcher" --version | grep -Fx "NeoMink $NEOMINK_TEST_VERSION"
grep -Fx 'keep my project state' "$root/state/upgrade-check/state.txt"
test -x "$legacy/NeoMink"

mkdir "$temporary/Long-running project"
cat > "$temporary/Long-running project/main.nim" <<'NIM'
proc update*(dt: float) = discard
NIM
"$launcher" pack "$temporary/Long-running project" -o "$temporary/long-run.mink"
status=0
mkdir "$temporary/native-worker"
env PATH=/nonexistent TMPDIR="$temporary/native-worker" "$bundle/NeoMink-Desktop" \
    run --trusted --timeout 2 "$temporary/long-run.mink" \
    > "$temporary/worker-timeout.log" 2>&1 || status=$?
test "$status" -eq 124
grep -F 'Project exceeded the 2s runtime limit.' "$temporary/worker-timeout.log"
test -z "$(find "$temporary/native-worker" -mindepth 1 -print -quit)"

status=0
"$launcher" run --trusted --memory-mib 1 "$temporary/project" \
    > "$temporary/worker-argument.log" 2>&1 || status=$?
test "$status" -eq 2
"$launcher" run --trusted --timeout 20 --memory-mib 1024 "$temporary/juego.mink"

PYTHONPATH="$bundle" python3 -B - "$temporary" <<'PY'
from pathlib import Path
from sys import argv, executable
import os
import resource
import signal
import subprocess
import time
from neomink_worker import WorkerLimits, supervise

code = (
    "import resource;"
    "a,b=resource.getrlimit(resource.RLIMIT_AS);"
    "assert a==b and 0<a<=192*1024*1024"
)
assert supervise([executable, "-c", code], WorkerLimits(memory_mib=192)) == (0, None)

pidfile = Path(argv[1]) / "worker-test.pid"
monitor_code = """
from neomink_worker import WorkerLimits, supervise
from sys import argv, executable
raise SystemExit(supervise([executable, "-c", argv[1], argv[2]], WorkerLimits())[0])
"""
worker_code = """
from pathlib import Path
from sys import argv
from os import getpid
from time import sleep
Path(argv[1]).write_text(str(getpid()))
sleep(30)
"""
monitor = subprocess.Popen([executable, "-B", "-c", monitor_code, worker_code, str(pidfile)])
try:
    deadline = time.monotonic() + 5
    while not pidfile.exists() or not pidfile.read_text().strip():
        assert monitor.poll() is None and time.monotonic() < deadline
        time.sleep(0.05)
    worker = int(pidfile.read_text())
    monitor.send_signal(signal.SIGTERM)
    assert monitor.wait(timeout=5) == 143
    try:
        os.kill(worker, 0)
    except ProcessLookupError:
        pass
    else:
        raise AssertionError("Worker was not stopped")
finally:
    if monitor.poll() is None:
        monitor.terminate()
        monitor.wait(timeout=5)
PY

cp -R examples/sprite-lab "$temporary/Sprite Lab"
python3 - "$temporary/Sprite Lab/main.nim" <<'PY'
from pathlib import Path
from sys import argv

path = Path(argv[1])
source = path.read_text().replace("proc update*(dt: float) =", "proc animate(dt: float) =")
path.write_text(source + """
var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  doAssert sheet.frameCount() == 8
  var loop = initSpriteAnimation(sheet, 0, 4, 4.0)
  loop.advance(0.125)
  doAssert loop.currentFrame() == 0
  loop.advance(0.625)
  doAssert loop.currentFrame() == 3
  loop.advance(0.25)
  doAssert loop.currentFrame() == 0 and not loop.finished()
  var once = initSpriteAnimation(sheet, 4, 4, 8.0, looping = false)
  once.advance(0.375)
  doAssert once.currentFrame() == 7 and not once.finished()
  once.advance(0.125)
  once.advance(1.0)
  doAssert once.currentFrame() == 7 and once.finished()
  once.restart()
  doAssert once.currentFrame() == 4 and not once.finished()
  animate(dt)
  checked = true
""")
PY
"$launcher" pack "$temporary/Sprite Lab" -o "$temporary/sprite-lab.mink"
timeout 30s "$launcher" run --trusted "$temporary/sprite-lab.mink"

cp -R examples/tile-garden "$temporary/Tile Garden"
python3 - "$temporary/Tile Garden/main.nim" <<'PY'
from pathlib import Path
from sys import argv

path = Path(argv[1])
source = path.read_text().replace("proc update*(dt: float) =", "proc movePlayer(dt: float) =")
path.write_text(source + """
var checked = false
proc update*(dt: float) =
  if checked:
    mink.quit()
    return
  doAssert garden.tileColumns() == 12 and garden.tileRows() == 7
  doAssert garden.tileAt(1, 1) == 0 and garden.tileAt(5, 2) == 2
  doAssert garden.tileAt(-1, 0) == emptyTile
  doAssert not garden.blocked(40.0, 40.0, 40.0, 40.0)
  doAssert garden.blocked(39.5, 40.0, 40.0, 40.0)
  doAssert garden.blocked(200.0, 80.0, 10.0, 10.0)
  doAssert garden.blocked(-0.25, 40.0, 20.0, 20.0)
  let sparse = parseTileMap("-1,1", sheet, 40, [1])
  doAssert sparse.tileAt(0, 0) == emptyTile
  doAssert not sparse.blocked(20.0, 0.0, 20.0, 40.0)
  doAssert sparse.blocked(20.0, 0.0, 20.25, 40.0)
  doAssert world.layerCount() == 2
  doAssert not world.blocked(160.0, 80.0, 10.0, 10.0)
  doAssert world.blocked(200.0, 80.0, 10.0, 10.0)
  let collisionLayers = initTileWorld([parseTileMap("0,0", sheet, 40), sparse])
  doAssert not collisionLayers.blocked(20.0, 0.0, 20.0, 40.0)
  doAssert collisionLayers.blocked(20.0, 0.0, 20.25, 40.0)
  let near = world.followTileCamera(0.0, 0.0, 360, 240)
  let center = world.followTileCamera(240.0, 140.0, 360, 240)
  let far = world.followTileCamera(480.0, 280.0, 360, 240)
  let wide = world.followTileCamera(240.0, 140.0, 640, 480)
  doAssert near.x == 0.0 and near.y == 0.0
  doAssert center.x == 60.0 and center.y == 20.0
  doAssert far.x == 120.0 and far.y == 40.0
  doAssert wide.x == 0.0 and wide.y == 0.0
  let track = initTileWorld([
    parseTileMap("0,0,0,0,0\\n0,0,0,0,0\\n0,0,0,0,0", sheet, 40),
    parseTileMap("-1,-1,1,-1,-1\\n-1,-1,1,-1,-1\\n-1,-1,-1,-1,-1", sheet, 40, [1])
  ])
  let right = track.moveTileRect(24.0, 44.0, 24.0, 24.0, 150.0, 12.0)
  doAssert right.x == 56.0 and right.y == 56.0 and right.hitX and not right.hitY
  let left = track.moveTileRect(148.0, 44.0, 24.0, 24.0, -140.0, 0.0)
  doAssert left.x == 120.0 and left.hitX and not left.hitY
  let bottom = track.moveTileRect(90.0, 98.0, 20.0, 20.0, 0.0, -80.0)
  doAssert bottom.y == 80.0 and not bottom.hitX and bottom.hitY
  let boundary = track.moveTileRect(148.0, 44.0, 24.0, 24.0, 40.0, 0.0)
  doAssert boundary.x == 176.0 and boundary.hitX
  let exact = track.moveTileRect(24.0, 44.0, 24.0, 24.0, 32.0, 0.0)
  doAssert exact.x == 56.0 and not exact.hitX
  let invalid = track.moveTileRect(90.0, 44.0, 24.0, 24.0, 12.0, 0.0)
  doAssert invalid.x == 90.0 and invalid.hitX and not invalid.hitY
  doAssert checkpoints.zoneCount() == 3
  var probe = initZoneTracker(checkpoints)
  doAssert probe.sampleZones(136.0, 44.0, 24.0, 24.0).len == 0
  let arrival = probe.sampleZones(137.0, 44.0, 24.0, 24.0)
  doAssert arrival.len == 1 and arrival[0].id == "gate" and arrival[0].kind == zoneEntered
  doAssert probe.sampleZones(160.0, 44.0, 24.0, 24.0).len == 0
  let crossing = probe.sampleZones(320.0, 164.0, 24.0, 24.0)
  doAssert crossing.len == 2 and crossing[0].kind == zoneExited and crossing[1].id == "pond"
  var other = initZoneTracker(checkpoints)
  doAssert other.sampleZones(320.0, 164.0, 24.0, 24.0).len == 1
  probe.resetZones()
  doAssert probe.sampleZones(320.0, 164.0, 24.0, 24.0).len == 1
  doAssert not mink.isApplication() and best == 0
  doAssert parseTimeRecord("other-format:1234") == 0
  doAssert parseTimeRecord("mink-time-v1:86400001") == 0
  doAssert parseTimeRecord("mink-time-v1:42x") == 0
  doAssert formatRunTime(61230) == "1:01.23"
  timer.startRun()
  recording.recordReplayPoint(0, startX, startY)
  attemptStarted = true
  x = 320.0
  y = 164.0
  movePlayer(0.125)
  doAssert visited == 0
  x = 160.0
  y = 44.0
  movePlayer(0.0)
  doAssert visited == 1
  x = 320.0
  y = 164.0
  movePlayer(0.0)
  doAssert visited == 2
  x = 400.0
  y = 200.0
  movePlayer(0.0)
  doAssert visited == checkpoints.zoneCount()
  doAssert timer.runMillis() == 125 and best == 125
  doAssert ghost.replayPointCount() == 2
  doAssert ghost.positionAt(0) == (startX, startY)
  doAssert ghost.positionAt(125) == (400.0, 200.0)
  let midpoint = ghost.positionAt(50)
  doAssert abs(midpoint.x - 188.8) < 0.001
  doAssert abs(midpoint.y - 108.8) < 0.001
  let legacyReplay = parseReplayRecord("mink-time-v1:1234")
  doAssert legacyReplay.time == 1234 and legacyReplay.track.replayPointCount() == 0
  doAssert parseReplayRecord("unknown").time == 0
  timer.advanceRun(0.25)
  doAssert timer.runMillis() == 125
  doAssert controls.actionCount() == 10 and controls.hasAction("pause")
  doAssert pauseMenu.menuSelection() == 0
  pauseMenu.moveMenu(backwards = true)
  doAssert pauseMenu.menuSelection() == 4
  pauseMenu.moveMenu()
  doAssert pauseMenu.menuSelection() == 0
  paused = true
  let beforePause = timer.runMillis()
  let beforePosition = (x, y)
  movePlayer(0.25)
  doAssert paused and timer.runMillis() == beforePause and (x, y) == beforePosition
  activatePauseItem(0)
  doAssert not paused
  doAssert world.worldColumns() == 12 and world.worldRows() == 7 and world.worldTileSize() == 40
  doAssert world.tileSolid(0, 0) and world.tileSolid(-1, 1) and not world.tileSolid(1, 1)
  let view = overview.fitMinimap(10.0, 20.0, 120.0, 120.0)
  doAssert view.x == 10.0 and view.y == 45.0 and view.w == 120.0 and view.h == 70.0
  let corner = view.projectMinimapRect(-20.0, 260.0, 60.0, 40.0)
  doAssert corner == (10.0, 110.0, 10.0, 5.0)
  let outside = view.projectMinimapRect(480.0, 0.0, 40.0, 40.0)
  doAssert outside.w == 0.0 and outside.h == 0.0
  doAssert not controls.hasAction("unknown")
  doAssert controls.actionValue("unknown") == 0.0
  doAssert not controls.actionPressed("unknown") and not controls.actionReleased("unknown")
  doAssert actionAxisValue(-0.5, 0.25) == 0.0
  doAssert actionAxisValue(0.25, 0.25) == 0.0
  doAssert actionAxisValue(0.625, 0.25) == 0.5
  doAssert actionAxisValue(1.0, 0.25) == 1.0
  resetRoute()
  doAssert visited == 0 and x == startX and y == startY
  doAssert timer.runMillis() == 0 and best == 125
  let migrated = readCourseRecords("mink-time-v1:500")
  doAssert migrated[gardenCourse].time == 500 and migrated[canalCourse].time == 0
  selectCourse(canalCourse)
  doAssert checkpoints.zoneCount() == 4 and best == 0 and visited == 0
  doAssert ghost.replayPointCount() == 0 and timer.runMillis() == 0
  timer.startRun()
  attemptStarted = true
  recording.recordReplayPoint(0, startX, startY)
  for point in [(40.0, 160.0), (200.0, 160.0), (320.0, 200.0), (400.0, 80.0)]:
    x = point[0]
    y = point[1]
    movePlayer(0.0625)
  doAssert visited == 4 and best == 250
  doAssert ghost.positionAt(250) == (400.0, 80.0)
  selectCourse(gardenCourse)
  doAssert best == 125 and visited == 0 and checkpoints.zoneCount() == 3
  timer.startRun()
  recording.recordReplayPoint(0, startX, startY)
  attemptStarted = true
  x = 160.0
  y = 44.0
  movePlayer(0.25)
  doAssert hasSplitDelta and splitDelta == 125 and visited == 1
  resetRoute()
  doAssert not hasSplitDelta and attemptSplits.len == 0 and best == 125
  paused = true
  activatePauseItem(2)
  doAssert not paused and course == canalCourse and best == 250
  paused = true
  activatePauseItem(1)
  doAssert not paused and visited == 0 and timer.runMillis() == 0 and best == 250
  selectCourse(gardenCourse)
  x = 420.0
  y = 192.0
  movePlayer(dt)
  paused = true
  activatePauseItem(3)
  doAssert inDisplayMenu and display.minimap and display.ghost
  displayMenu.moveMenu()
  activateDisplayItem(1)
  doAssert displayMenu.menuSelection() == 1
  activateDisplayItem(0)
  doAssert not display.minimap and not display.ghost
  doAssert paused and inDisplayMenu
  let previous = parseGardenSave(formatCourseRecords(migrated))
  doAssert previous.display.minimap and previous.display.ghost and previous.records[gardenCourse].time == 500
  doAssert previous.splits[gardenCourse].len == 0
  checked = true
""")
PY
"$launcher" pack "$temporary/Tile Garden" -o "$temporary/tile-garden.mink"
"$launcher" check --json "$temporary/tile-garden.mink" > "$temporary/tile-garden-check.json"
python3 - "$temporary/tile-garden-check.json" <<'PY'
from json import loads
from pathlib import Path
from sys import argv

info = loads(Path(argv[1]).read_text())["project"]
assert info["kind"] == "game" and info["id"] == "tile-garden" and info["persistentState"]
PY
timeout 30s "$launcher" run --trusted "$temporary/tile-garden.mink"
grep -Fx 'tile-garden-routes-v1' "$XDG_DATA_HOME/neomink/state/game.tile-garden/state.txt"
cat > "$temporary/Tile Garden/main.nim" <<'NIM'
import mink, mink_replay, routes

proc load*() =
  doAssert not mink.isApplication()
  let progress = parseGardenSave(mink.loadState())
  doAssert not progress.display.minimap and not progress.display.ghost
  let saved = progress.records
  doAssert progress.splits[gardenCourse] == @[125, 125, 125]
  doAssert progress.splits[canalCourse] == @[63, 125, 188, 250]
  doAssert saved[gardenCourse].time == 125
  doAssert saved[gardenCourse].track.replayPointCount() == 2
  doAssert saved[gardenCourse].track.positionAt(125) == (400.0, 200.0)
  doAssert saved[canalCourse].time == 250
  doAssert saved[canalCourse].track.positionAt(250) == (400.0, 80.0)
  mink.quit()
NIM
timeout 30s "$launcher" run --trusted "$temporary/Tile Garden"

PATH=/nonexistent "$launcher" doctor --project "$temporary/juego.mink" --json > "$temporary/doctor-project.json"
status=0
"$launcher" doctor --json --project "$temporary/danado.mink" \
    > "$temporary/doctor-damaged.json" || status=$?
test "$status" -eq 3
status=0
mv "$bundle/neomink_worker.py" "$bundle/neomink_worker.disabled"
"$bundle/NeoMink" doctor --json > "$temporary/doctor-incomplete.json" || status=$?
mv "$bundle/neomink_worker.disabled" "$bundle/neomink_worker.py"
test "$status" -eq 6
python3 - "$temporary" <<'PY'
from json import loads
from pathlib import Path
from sys import argv
root = Path(argv[1])
good = loads((root / "doctor-project.json").read_text())
bad = loads((root / "doctor-damaged.json").read_text())
incomplete = loads((root / "doctor-incomplete.json").read_text())
assert good["ok"] and good["project"]["ok"] and not good["project"]["executed"]
assert good["desktop"]["zenity"] is False and all(good["checks"].values())
assert all(good["mediaLibraries"].values())
assert good["checks"]["audioPlayback"]
assert set(good["audio"]["drivers"]) & {"pipewire", "pulseaudio", "alsa", "jack", "sndio", "oss"}
assert not bad["ok"] and all(bad["checks"].values())
assert not bad["project"]["checks"]["packageIntegrity"] and not bad["project"]["executed"]
assert not incomplete["ok"] and not incomplete["checks"]["worker"]
PY
