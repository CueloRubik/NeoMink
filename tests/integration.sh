#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
binary="$PWD/build/neoferret"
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
grep -Fx 'NeoFerret 0.0.14 Pre-Alfa' "$fixture/stdout"
run 0 --help
grep -F 'neoferret run --trusted <carpeta>' "$fixture/stdout"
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
import neoferret
import game/mathutil

var updates = 0
var draws = 0

proc load*() =
  doAssert neoferret.width() == 800 and neoferret.height() == 450
  doAssert not neoferret.keyDown("Left")
  if neoferret.mouseInside():
    doAssert neoferret.mouseX() >= 0.0 and neoferret.mouseX() < 800.0
    doAssert neoferret.mouseY() >= 0.0 and neoferret.mouseY() < 450.0
  else:
    doAssert neoferret.mouseX() == -1.0 and neoferret.mouseY() == -1.0
  doAssert not neoferret.mouseDown("Right")
  doAssert not neoferret.mousePressed("middle")
  doAssert not neoferret.mouseReleased("left")
  doAssert neoferret.len("ñ") == 2
  doAssert neoferret.toFloat(3) == 3.0
  doAssert neoferret.toInt(-3.8) == -3
  doAssert neoferret.toInt(-9223372036854775808.0) == low(int)
  doAssert neoferret.readText("maps/sector.txt") == "Prisma ñ\nsegunda línea\n"
  neoferret.log("load")

proc update*(dt: float) =
  updates = mathutil.next(updates)
  if updates == 1:
    doAssert dt == 0.0
  if updates == 3:
    neoferret.quit()

proc draw*() =
  draws += 1
  neoferret.clear(10, 20, 30, 255)
  neoferret.fillRect(5.0, 10.0, 25.0, 30.0, 255, 100, 80, 255)
  neoferret.fillRect(-1048576.0, 0.0, 0.0, 1.0, 0, 0, 0, 255)

proc shutdown*() =
  doAssert updates == 3 and draws == 2
  neoferret.log("shutdown")
NIM
run 0 run --trusted "$fixture"
diff -u <(printf 'load\nshutdown\n') "$fixture/stderr"

printf '%s\n' '{ "neoferret": "0.1.0", "title": "Ventana de integración", "width": 320, "height": 240 }' > "$fixture/neoferret.json"
cat > "$fixture/main.nim" <<'NIM'
import neoferret

proc load*() =
  doAssert neoferret.width() == 320 and neoferret.height() == 240
  neoferret.quit()

proc update*(dt: float) =
  neoferret.log("unexpected update")

proc shutdown*() =
  neoferret.log("shutdown")
NIM
run 0 run --trusted "$fixture"
grep -Fx 'shutdown' "$fixture/stderr"
test "$(wc -l < "$fixture/stderr")" -eq 1

printf '%s\n' '{ "neoferret": "0.1.0", "title": "Invalid", "width": 0, "height": 20 }' > "$fixture/neoferret.json"
run 3 run --trusted "$fixture"
grep -F 'NF03 Las dimensiones' "$fixture/stderr"
rm -- "$fixture/neoferret.json"

cat > "$fixture/main.nim" <<'NIM'
proc update*(dt: string) =
  discard
NIM
run 4 run --trusted "$fixture"
grep -F 'NF04 Firma inválida de update' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
proc draw*() =
  missing()
NIM
run 4 run --trusted "$fixture"
grep -F 'undeclared identifier' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc draw*() =
  neoferret.fillRect(0.0, 0.0, 12.0, 12.0, 256, 0, 0, 255)
proc shutdown*() =
  neoferret.log("unexpected shutdown")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Los canales RGBA deben estar entre 0 y 255' "$fixture/stderr"
test "$(wc -l < "$fixture/stderr")" -eq 1

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  discard neoferret.keyDown("")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Nombre de tecla inválido' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  discard neoferret.toInt(9223372036854775808.0)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 neoferret.toInt recibió un valor fuera del rango de int64' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
proc keyPressed*(key: int) =
  discard
NIM
run 4 run --trusted "$fixture"
grep -Fx 'NF04 Firma inválida de keyPressed' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  discard neoferret.readText("../main.nim")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Ruta de recurso inválida' "$fixture/stderr"

ln -s -- "$fixture/main.nim" "$fixture/assets/enlace.txt"
cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  discard neoferret.readText("enlace.txt")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 No se pudo abrir el recurso de texto' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc draw*() =
  neoferret.fillRect(1048577.0, 0.0, 0.0, 1.0, 0, 0, 0, 255)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Rectángulo inválido' "$fixture/stderr"

cp examples/estacion-lumen/assets/piloto.bmp "$fixture/assets/sprite.bmp"
cat > "$fixture/main.nim" <<'NIM'
import neoferret
var sprite = neoferret.noTexture
proc load*() =
  sprite = neoferret.loadTexture("sprite.bmp")
  doAssert sprite != neoferret.noTexture
  doAssert neoferret.textureWidth(sprite) == 24
  doAssert neoferret.textureHeight(sprite) == 24
proc draw*() =
  neoferret.drawTexture(sprite, 20.0, 15.0, 48.0, 48.0)
  neoferret.drawTextureRegion(sprite, 12, 10, 12, 14, 80.0, 15.0, 48.0, 56.0)
  neoferret.quit()
proc shutdown*() =
  neoferret.freeTexture(sprite)
NIM
run 0 run --trusted "$fixture"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  let sprite = neoferret.loadTexture("sprite.bmp")
  let copy = sprite
  neoferret.freeTexture(sprite)
  discard neoferret.textureWidth(copy)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Textura inválida o liberada' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
var sprite = neoferret.noTexture
proc load*() =
  sprite = neoferret.loadTexture("sprite.bmp")
proc draw*() =
  neoferret.drawTextureRegion(sprite, 12, 0, 13, 24, 0.0, 0.0, 24.0, 24.0)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Región de textura fuera de los límites' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  discard neoferret.loadTexture("sprite.bmp")
NIM
printf 'BM' > "$fixture/assets/sprite.bmp"
run 5 run --trusted "$fixture"
grep -F 'NF05 BMP inválido' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import neoferret
proc load*() =
  discard neoferret.mousePressed("extra")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'NF05 Botón de ratón inválido' "$fixture/stderr"

echo "Pruebas de integración correctas."
