#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fixture="$(mktemp -d)"
trap 'rm -r -- "$fixture"' EXIT
export XDG_DATA_HOME="$fixture/data"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

./scripts/bundle-linux.sh "$fixture/NeoFerret"
runner="$fixture/NeoFerret/NeoFerret"
"$runner" new --app "$fixture/Aplicacion"
"$runner" info "$fixture/Aplicacion" | grep -F '"kind": "app"'

cat > "$fixture/Aplicacion/main.nim" <<'NIM'
import neoferret

var frames = 0
proc load*() =
  doAssert neoferret.isApplication()
  doAssert neoferret.loadState() == ""
  neoferret.saveState("primero")
proc update*(dt: float) =
  if frames == 1:
    doAssert neoferret.loadState() == "primero"
    neoferret.quit()
proc draw*() =
  neoferret.drawText("Aplicación", 32.0, 18.0, 2, 255, 220, 180, 255)
  inc frames
proc shutdown*() =
  neoferret.saveState("avance: 12 — revisión\n")
NIM
timeout 20s "$runner" run --trusted "$fixture/Aplicacion"
state="$XDG_DATA_HOME/neoferret/state/aplicacion/state.txt"
grep -F 'avance: 12 — revisión' "$state"
test "$(stat -c %a "$state")" = 600

cat > "$fixture/Aplicacion/main.nim" <<'NIM'
import neoferret
proc load*() =
  doAssert neoferret.isApplication()
  doAssert neoferret.loadState() == "avance: 12 — revisión\n"
  neoferret.saveState("desde el paquete")
  neoferret.quit()
NIM
"$runner" pack "$fixture/Aplicacion" -o "$fixture/Aplicacion.nfapp"
timeout 20s "$runner" run --trusted "$fixture/Aplicacion.nfapp"
grep -Fx 'desde el paquete' "$state"

mv "$state" "$fixture/guardado"
ln -s "$fixture/guardado" "$state"
status=0
timeout 20s "$runner" run --trusted "$fixture/Aplicacion" 2>"$fixture/diagnostico" || status=$?
test "$status" -eq 5
grep -Fx 'NF05 No se pudo leer el estado de la aplicación' "$fixture/diagnostico"
grep -Fx 'desde el paquete' "$fixture/guardado"

mkdir "$fixture/Juego"
cat > "$fixture/Juego/main.nim" <<'NIM'
import neoferret
proc load*() =
  doAssert not neoferret.isApplication()
  discard neoferret.loadState()
NIM
status=0
timeout 20s "$runner" run --trusted "$fixture/Juego" 2>"$fixture/diagnostico" || status=$?
test "$status" -eq 5
grep -Fx 'NF05 El estado persistente requiere un proyecto app' "$fixture/diagnostico"
printf '%s\n' 'Proyectos de aplicación, texto y persistencia verificados.'

cp -R examples/ficha-rapida "$fixture/Formulario"
cat >> "$fixture/Formulario/main.nim" <<'NIM'

proc exerciseForm() =
  doAssert neoferret.loadState() == ""
  textEditing("に")
  textEntered("Café")
  textEntered("😀")
  keyPressed("backspace")
  discard fields[0].editKey("end")
  discard fields[0].editKey("left", shift = true)
  textEntered("etera")
  doAssert fields[0].text() == "Cafetera"
  fields[0].startPointer(64.0)
  doAssert fields[0].movePointer(560.0)
  fields[0].stopPointer()
  textEntered("Café")
  keyPressed("tab")
  textEntered("Revisión")
  discard fields[1].editKey("a", control = true)
  textEntered("Revisión final")
  discard fields[1].editKey("home")
  discard fields[1].editKey("delete")
  textEntered("R")
  doAssert nextFocus(0, 3, true) == 2
  keyPressed("enter")
NIM
python3 - "$fixture/Formulario/main.nim" <<'PY'
from pathlib import Path
import sys

file = Path(sys.argv[1])
source = file.read_text().replace("proc update*(dt: float)", "proc tick(dt: float)")
file.write_text(source + """
var tested = false

proc update*(dt: float) =
  if tested:
    neoferret.quit()
    return
  exerciseForm()
  tick(dt)
  doAssert neoferret.loadState() == "Café\\nRevisión final"
  tested = true
""")
PY
"$runner" pack "$fixture/Formulario" -o "$fixture/Formulario.nfapp"
timeout 30s "$runner" run --trusted "$fixture/Formulario.nfapp"
echo "Formulario Unicode, selección con teclado y ratón, reemplazo, borrado y persistencia verificados."

cp -R examples/cuaderno-avance "$fixture/Cuaderno"
cat >> "$fixture/Cuaderno/main.nim" <<'NIM'

proc shutdown*() =
  doAssert totals[selection] == 1
NIM
python3 - "$fixture/Cuaderno/main.nim" <<'PY'
from pathlib import Path
import sys

file = Path(sys.argv[1])
source = file.read_text().replace("proc update*(dt: float)", "proc tick(dt: float)")
file.write_text(source + """
var tested = false

proc update*(dt: float) =
  if tested:
    neoferret.quit()
    return
  keyPressed("space")
  tick(dt)
  doAssert neoferret.loadState() == "1,0,0"
  tested = true
""")
PY
"$runner" pack "$fixture/Cuaderno" -o "$fixture/Cuaderno.nfapp"
timeout 30s "$runner" run --trusted "$fixture/Cuaderno.nfapp"
