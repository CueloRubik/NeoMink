#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
binary="$PWD/build/neomink"
fixture="$(mktemp -d)"
trap 'rm -r -- "$fixture"' EXIT

export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

run() {
    local expected="$1" status=0
    shift
    timeout 20s "$binary" "$@" >"$fixture/stdout" 2>"$fixture/stderr" || status=$?
    if [[ "$status" != "$expected" ]]; then
        cat -- "$fixture/stdout" "$fixture/stderr" >&2
        echo "Salida esperada $expected, recibida $status, para $*" >&2
        exit 1
    fi
}

run 0 --version
grep -Fx "NeoMink $(cat VERSION)" "$fixture/stdout"
run 0 --help
grep -F 'mink run --trusted [--timeout SECONDS] [--memory-mib MIB] <folder|main.nim|file.mink>' "$fixture/stdout"
run 2 run "$fixture"
run 3 run --trusted "$fixture"

mkdir -- "$fixture/game"
mkdir -p -- "$fixture/assets/maps"
printf 'Prisma ñ\nsegunda línea\n' > "$fixture/assets/maps/sector.txt"
cat > "$fixture/game/mathutil.nim" <<'NIM'
proc next*(value: int): int =
  return value + 1
NIM
cat > "$fixture/main.nim" <<'NIM'
import mink
import game/mathutil

var updates = 0
var draws = 0

proc load*() =
  doAssert mink.width() == 800 and mink.height() == 450
  doAssert not mink.keyDown("Left")
  if mink.mouseInside():
    doAssert mink.mouseX() >= 0.0 and mink.mouseX() < 800.0
    doAssert mink.mouseY() >= 0.0 and mink.mouseY() < 450.0
  else:
    doAssert mink.mouseX() == -1.0 and mink.mouseY() == -1.0
  doAssert not mink.mouseDown("Right")
  doAssert not mink.mousePressed("middle")
  doAssert not mink.mouseReleased("left")
  doAssert mink.len("ñ") == 2
  doAssert mink.toFloat(3) == 3.0
  doAssert mink.toInt(-3.8) == -3
  doAssert mink.toInt(-9223372036854775808.0) == low(int)
  doAssert mink.readText("maps/sector.txt") == "Prisma ñ\nsegunda línea\n"
  mink.log("load")

proc update*(dt: float) =
  updates = mathutil.next(updates)
  if updates == 1:
    doAssert dt == 0.0
  if updates == 3:
    mink.quit()

proc draw*() =
  draws += 1
  mink.clear(10, 20, 30, 255)
  mink.fillRect(5.0, 10.0, 25.0, 30.0, 255, 100, 80, 255)
  mink.strokeLine(-2.0, 4.0, 40.5, 24.0, 1.25, 255, 100, 80, 200)
  mink.fillCircle(44.5, 52.0, 16.5, 180, 108, 90, 200)
  mink.fillRect(-1048576.0, 0.0, 0.0, 1.0, 0, 0, 0, 255)

proc shutdown*() =
  doAssert updates == 3 and draws == 2
  mink.log("shutdown")
NIM
run 0 run --trusted "$fixture"
diff -u <(printf 'load\nshutdown\n') "$fixture/stderr"

printf '%s\n' '{ "neomink": "0.1.0", "title": "Ventana de integración", "width": 320, "height": 240 }' > "$fixture/neomink.json"
cat > "$fixture/main.nim" <<'NIM'
import mink

proc load*() =
  doAssert mink.width() == 320 and mink.height() == 240
  mink.quit()

proc update*(dt: float) =
  mink.log("unexpected update")

proc shutdown*() =
  mink.log("shutdown")
NIM
run 0 run --trusted "$fixture"
grep -Fx 'shutdown' "$fixture/stderr"
test "$(wc -l < "$fixture/stderr")" -eq 1

printf '%s\n' '{ "neomink": "0.1.0", "title": "Invalid", "width": 0, "height": 20 }' > "$fixture/neomink.json"
run 3 run --trusted "$fixture"
grep -F 'NF03 Dimensions' "$fixture/stderr"
rm -- "$fixture/neomink.json"

cat > "$fixture/main.nim" <<'NIM'
proc update*(dt: string) =
  discard
NIM
run 4 run --trusted "$fixture"
grep -F 'NF04 Invalid signature for update' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
proc draw*() =
  missing()
NIM
run 4 run --trusted "$fixture"
grep -F 'undeclared identifier' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc draw*() =
  mink.fillRect(0.0, 0.0, 12.0, 12.0, 256, 0, 0, 255)
proc shutdown*() =
  mink.log("unexpected shutdown")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 RGBA channels must be between 0 and 255' "$fixture/stderr"
test "$(wc -l < "$fixture/stderr")" -eq 1

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.keyDown("")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid key name' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.toInt(9223372036854775808.0)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 neomink.toInt received a value outside the int64 range' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
proc keyPressed*(key: int) =
  discard
NIM
run 4 run --trusted "$fixture"
grep -Fx 'NF04 Invalid signature for keyPressed' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.readText("../main.nim")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid asset path' "$fixture/stderr"

ln -s -- "$fixture/main.nim" "$fixture/assets/enlace.txt"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.readText("enlace.txt")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Could not open the text asset' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc draw*() =
  mink.fillRect(1048577.0, 0.0, 0.0, 1.0, 0, 0, 0, 255)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid rectangle' "$fixture/stderr"

cp examples/lumen-station/assets/pilot.bmp "$fixture/assets/sprite.bmp"
cat > "$fixture/main.nim" <<'NIM'
import mink
var sprite = mink.noTexture
proc load*() =
  sprite = mink.loadTexture("sprite.bmp")
  mink.setTextureFilter(sprite, true)
  mink.setTextureFilter(sprite, false)
  mink.setTextureFilter(sprite, true)
  doAssert sprite != mink.noTexture
  doAssert mink.textureWidth(sprite) == 24
  doAssert mink.textureHeight(sprite) == 24
proc draw*() =
  mink.drawTexture(sprite, 20.0, 15.0, 48.0, 48.0)
  mink.drawTextureRegion(sprite, 12, 10, 12, 14, 80.0, 15.0, 48.0, 56.0)
  mink.quit()
proc shutdown*() =
  mink.freeTexture(sprite)
NIM
run 0 run --trusted "$fixture"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  let sprite = mink.loadTexture("sprite.bmp")
  let copy = sprite
  mink.freeTexture(sprite)
  discard mink.textureWidth(copy)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid or freed texture' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
var sprite = mink.noTexture
proc load*() =
  sprite = mink.loadTexture("sprite.bmp")
proc draw*() =
  mink.drawTextureRegion(sprite, 12, 0, 13, 24, 0.0, 0.0, 24.0, 24.0)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Texture region is out of bounds' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadTexture("sprite.bmp")
NIM
printf 'BM' > "$fixture/assets/sprite.bmp"
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid BMP' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.mousePressed("extra")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid mouse button' "$fixture/stderr"

echo "Pruebas de integración correctas."

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.clipboardText()
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 neomink.clipboardText called outside its supported phase' "$fixture/stderr"

cat > "$fixture/neomink.json" <<'JSON'
{"neomink":"0.1.0","title":"Invalid resize flag","width":320,"height":240,"resizable":"true"}
JSON
run 3 run --trusted "$fixture"
grep -Fx 'NF03 resizable must be a boolean' "$fixture/stderr"

printf '\211PNG\r\n\032\n' > "$fixture/assets/broken.png"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadTexture("broken.png")
NIM
rm -- "$fixture/neomink.json"
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid PNG' "$fixture/stderr"

printf 'RIFF\004\000\000\000WAVE' > "$fixture/assets/broken.wav"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadSound("broken.wav")
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid WAV' "$fixture/stderr"

printf '\377\330\377\331' > "$fixture/assets/broken.jpg"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadTexture("broken.jpg")
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid or unsupported JPEG' "$fixture/stderr"

printf 'ID3\004\000\000\000\000\000\000' > "$fixture/assets/broken.mp3"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadSound("broken.mp3")
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid MP3' "$fixture/stderr"

printf '\000\377\200\001\002\003\004' > "$fixture/assets/mixed.bin"
touch "$fixture/assets/empty.bin"
cat > "$fixture/main.nim" <<'NIM'
import mink, mink_assets
proc load*() =
  doAssert mink.readBytes("empty.bin") == ""
  let bytes = mink.readBytes("mixed.bin")
  doAssert mink.len(bytes) == 7
  var reader = initAssetReader(bytes)
  var value = -1
  doAssert reader.readU8(value) and value == 0
  doAssert reader.readU16(value) and value == 0x80ff
  doAssert reader.readU32(value, bigEndian) and value == 0x01020304
  doAssert reader.position() == 7 and reader.remaining() == 0
  doAssert not reader.readU8(value) and value == 0x01020304
  doAssert not reader.seek(-1) and reader.position() == 7
  doAssert reader.seek(3)
  doAssert reader.readU32(value) and value == 0x04030201
  var chunk = "keep"
  doAssert not reader.readChunk(1, chunk) and chunk == "keep"
  doAssert reader.readChunk(0, chunk) and chunk == ""
  mink.quit()
NIM
run 0 run --trusted "$fixture"

truncate -s 1048577 "$fixture/assets/oversized.bin"
for file in oversized.bin ../main.nim; do
    cat > "$fixture/main.nim" <<NIM
import mink
proc load*() =
  discard mink.readBytes("$file")
NIM
    run 5 run --trusted "$fixture"
    if [[ "$file" == oversized.bin ]]; then
        grep -Fx 'NF05 Asset exceeds the byte limit' "$fixture/stderr"
    else
        grep -Fx 'NF05 Invalid asset path' "$fixture/stderr"
    fi
done

printf '%s' '{"rows":[{"a/b~c":"Café","amount":25,"enabled":true,"ratio":0.5},null],"":7}' > "$fixture/assets/settings.json"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  let document = mink.loadJson("settings.json")
  doAssert mink.jsonKind(document) == mink.jsonObject
  doAssert mink.jsonSize(document, "/rows") == 2
  doAssert mink.jsonString(document, "/rows/0/a~1b~0c") == "Café"
  doAssert mink.jsonKind(document, "/rows/1") == mink.jsonNull
  doAssert mink.jsonKind(document, "/rows/01") == mink.jsonMissing
  doAssert mink.jsonInt(document, "/") == 7
  doAssert mink.jsonInt(document, "/rows/0/amount") == 25
  doAssert mink.jsonInt(document, "/rows/0/ratio", 9) == 9
  doAssert mink.jsonFloat(document, "/rows/0/amount") == 25.0
  doAssert mink.jsonFloat(document, "/rows/0/ratio") == 0.5
  doAssert mink.jsonBool(document, "/rows/0/enabled")
  doAssert mink.jsonSize(document, "/rows/1") == -1
  mink.freeJson(document)
  mink.quit()
NIM
run 0 run --trusted "$fixture"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  let document = mink.loadJson("settings.json")
  mink.freeJson(document)
  discard mink.jsonKind(document)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid or freed JSON document' "$fixture/stderr"

printf '%s' '{"tasks":[' > "$fixture/assets/invalid.json"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadJson("invalid.json")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Invalid JSON asset' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink, mink_csv
proc load*() =
  let table = parseCsv("\xEF\xBB\xBFName,Note,Count\r\nCafé,\"line 1\r\nline 2, \"\"quoted\"\"\",7\r\nFin,,")
  doAssert table.ok() and table.rowCount() == 3 and table.columnCount() == 3
  doAssert table.cell(0, 0) == "Name" and table.cell(1, 0) == "Café"
  doAssert table.cell(1, 1) == "line 1\r\nline 2, \"quoted\""
  doAssert table.cell(2, 2, "fallback") == ""
  doAssert table.cell(-1, 2, "fallback") == "fallback"
  doAssert parseCsv("a;b\rc;d", ';').cell(1, 1) == "d"
  doAssert parseCsv("a\tb\n", '\t').rowCount() == 1
  doAssert parseCsv("").ok() and parseCsv("").rowCount() == 0
  let badRow = parseCsv("a,b\nc")
  doAssert not badRow.ok() and badRow.rowCount() == 0 and badRow.errorOffset == 4
  doAssert not parseCsv("\"unterminated").ok()
  doAssert not parseCsv("\"closed\"x").ok()
  doAssert not parseCsv("abc\"def").ok()
  doAssert not parseCsv("\xff").ok()
  doAssert not parseCsv("a\0b").ok()
  doAssert not parseCsv("a|b", '|').ok()
  mink.quit()
NIM
run 0 run --trusted "$fixture"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc update*(dt: float) =
  for slot in 1..4:
    discard mink.gamepadConnected(slot)
    let x = mink.gamepadAxis("leftx", slot)
    let trigger = mink.gamepadAxis("righttrigger", slot)
    doAssert x >= -1.0 and x <= 1.0 and trigger >= 0.0 and trigger <= 1.0
    discard mink.gamepadDown("south", slot)
    discard mink.gamepadPressed("south", slot)
    discard mink.gamepadReleased("south", slot)
  mink.quit()
NIM
run 0 run --trusted "$fixture"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc update*(dt: float) =
  discard mink.gamepadConnected(0)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Gamepad slot must be between 1 and 4' "$fixture/stderr"

printf 'RIFF\004\000\000\000WEBP' > "$fixture/assets/broken.webp"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadTexture("broken.webp")
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid or unsupported WebP' "$fixture/stderr"

printf 'OggS' > "$fixture/assets/broken.ogg"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadSound("broken.ogg")
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid Ogg Vorbis' "$fixture/stderr"

printf 'fLaC' > "$fixture/assets/broken.flac"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadSound("broken.flac")
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid FLAC' "$fixture/stderr"

printf '%s' '<svg><broken' > "$fixture/assets/broken.svg"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadSvgTexture("broken.svg", 40, 40)
NIM
run 5 run --trusted "$fixture"
grep -F 'NF05 Invalid or unsupported SVG' "$fixture/stderr"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.loadSvgTexture("broken.svg", 4097, 40)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 SVG dimensions must be between 1 and 4096' "$fixture/stderr"

# The configure callback must run once, before load and before SDL creates a window.
mkdir "$fixture/configured"
cat > "$fixture/configured/main.nim" <<'NIM'
import mink

var configured = 0
proc configure*() =
  inc configured
  mink.setTitle("Configuración")
  mink.setWindowSize(901, 501)
  mink.setResizable(true)
  mink.setApplicationId("configure-test")
  mink.setPersistentState(true)
proc load*() =
  doAssert configured == 1
  doAssert mink.width() == 901 and mink.height() == 501
  doAssert mink.isApplication()
  mink.saveState("configured")
  mink.quit()
NIM
export XDG_DATA_HOME="$fixture/config-data"
run 0 run --trusted "$fixture/configured"
grep -Fx configured "$XDG_DATA_HOME/neomink/state/configure-test/state.txt"

cat > "$fixture/configured/main.nim" <<'NIM'
import mink
proc configure*() =
  mink.setWindowSize(0, 450)
NIM
run 5 run --trusted "$fixture/configured"
grep -Fx 'NF05 Dimensions must be between 1 and 4096' "$fixture/stderr"

cat > "$fixture/configured/main.nim" <<'NIM'
import mink
proc configure*() =
  mink.setPersistentState(true)
NIM
run 5 run --trusted "$fixture/configured"
grep -Fx 'NF05 Persistent state needs an explicit project ID' "$fixture/stderr"

cat > "$fixture/configured/main.nim" <<'NIM'
import mink
proc configure*() =
  mink.clear(0, 0, 0, 255)
NIM
run 5 run --trusted "$fixture/configured"
grep -F 'called outside its supported phase' "$fixture/stderr"
