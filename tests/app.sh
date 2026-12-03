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
  keyPressed("tab")
  textEntered("Revisión")
  keyPressed("enter")
NIM
python3 - "$fixture/Formulario/main.nim" <<'PY'
from pathlib import Path
import sys

file = Path(sys.argv[1])
source = file.read_text().replace("proc update*(dt: float)", "proc tick(dt: float)")
file.write_text(source + """
proc update*(dt: float) =
  exerciseForm()
  tick(dt)
  doAssert neoferret.loadState() == "Café\\nRevisión"
  neoferret.quit()
""")
PY
"$runner" pack "$fixture/Formulario" -o "$fixture/Formulario.nfapp"
timeout 30s "$runner" run --trusted "$fixture/Formulario.nfapp"
echo "Formulario Unicode, retroceso multibyte y persistencia verificados."
