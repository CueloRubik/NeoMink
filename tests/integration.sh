#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
binary="$PWD/build/mink"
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
grep -Fx 'Mink 0.0.7 Pre-Alfa' "$fixture/stdout"
run 0 --help
grep -F 'mink run --trusted <carpeta>' "$fixture/stdout"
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
  mink.fillRect(-1048576.0, 0.0, 0.0, 1.0, 0, 0, 0, 255)

proc shutdown*() =
  doAssert updates == 3 and draws == 2
  mink.log("shutdown")
NIM
run 0 run --trusted "$fixture"
diff -u <(printf 'load\nshutdown\n') "$fixture/stderr"

printf '%s\n' '{ "mink": "0.1.0", "title": "Ventana de integración", "width": 320, "height": 240 }' > "$fixture/mink.json"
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

printf '%s\n' '{ "mink": "0.1.0", "title": "Invalid", "width": 0, "height": 20 }' > "$fixture/mink.json"
run 3 run --trusted "$fixture"
grep -F 'MK03 Las dimensiones' "$fixture/stderr"
rm -- "$fixture/mink.json"

cat > "$fixture/main.nim" <<'NIM'
proc update*(dt: string) =
  discard
NIM
run 4 run --trusted "$fixture"
grep -F 'MK04 Firma inválida de update' "$fixture/stderr"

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
grep -Fx 'MK05 Los canales RGBA deben estar entre 0 y 255' "$fixture/stderr"
test "$(wc -l < "$fixture/stderr")" -eq 1

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.keyDown("")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'MK05 Nombre de tecla inválido' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.toInt(9223372036854775808.0)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'MK05 mink.toInt recibió un valor fuera del rango de int64' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
proc keyPressed*(key: int) =
  discard
NIM
run 4 run --trusted "$fixture"
grep -Fx 'MK04 Firma inválida de keyPressed' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.readText("../main.nim")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'MK05 Ruta de recurso inválida' "$fixture/stderr"

ln -s -- "$fixture/main.nim" "$fixture/assets/enlace.txt"
cat > "$fixture/main.nim" <<'NIM'
import mink
proc load*() =
  discard mink.readText("enlace.txt")
NIM
run 5 run --trusted "$fixture"
grep -Fx 'MK05 No se pudo abrir el recurso de texto' "$fixture/stderr"

cat > "$fixture/main.nim" <<'NIM'
import mink
proc draw*() =
  mink.fillRect(1048577.0, 0.0, 0.0, 1.0, 0, 0, 0, 255)
NIM
run 5 run --trusted "$fixture"
grep -Fx 'MK05 Rectángulo inválido' "$fixture/stderr"

echo "Pruebas de integración correctas."
