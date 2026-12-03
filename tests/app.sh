#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fixture="$(mktemp -d)"
trap 'rm -r -- "$fixture"' EXIT
export XDG_DATA_HOME="$fixture/data"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

./scripts/bundle-linux.sh "$fixture/NeoMink"
runner="$fixture/NeoMink/NeoMink"
"$runner" new --app "$fixture/Aplicacion"
"$runner" info "$fixture/Aplicacion" | grep -F '"kind": "app"'

cat > "$fixture/Aplicacion/main.nim" <<'NIM'
import neomink

var frames = 0
proc load*() =
  doAssert neomink.isApplication()
  doAssert neomink.loadState() == ""
  neomink.saveState("primero")
proc update*(dt: float) =
  if frames == 1:
    doAssert neomink.loadState() == "primero"
    neomink.quit()
proc draw*() =
  neomink.drawText("Aplicación", 32.0, 18.0, 2, 255, 220, 180, 255)
  inc frames
proc shutdown*() =
  neomink.saveState("avance: 12 — revisión\n")
NIM
timeout 20s "$runner" run --trusted "$fixture/Aplicacion"
state="$XDG_DATA_HOME/neomink/state/aplicacion/state.txt"
grep -F 'avance: 12 — revisión' "$state"
test "$(stat -c %a "$state")" = 600

cat > "$fixture/Aplicacion/main.nim" <<'NIM'
import neomink
proc load*() =
  doAssert neomink.isApplication()
  doAssert neomink.loadState() == "avance: 12 — revisión\n"
  neomink.saveState("desde el paquete")
  neomink.quit()
NIM
"$runner" pack "$fixture/Aplicacion" -o "$fixture/Aplicacion.mink"
timeout 20s "$runner" run --trusted "$fixture/Aplicacion.mink"
grep -Fx 'desde el paquete' "$state"

mv "$state" "$fixture/guardado"
ln -s "$fixture/guardado" "$state"
status=0
timeout 20s "$runner" run --trusted "$fixture/Aplicacion" 2>"$fixture/diagnostico" || status=$?
test "$status" -eq 5
grep -Fx 'NF05 Could not read application state' "$fixture/diagnostico"
grep -Fx 'desde el paquete' "$fixture/guardado"

mkdir "$fixture/Juego"
cat > "$fixture/Juego/main.nim" <<'NIM'
import neomink
proc load*() =
  doAssert not neomink.isApplication()
  discard neomink.loadState()
NIM
status=0
timeout 20s "$runner" run --trusted "$fixture/Juego" 2>"$fixture/diagnostico" || status=$?
test "$status" -eq 5
grep -Fx 'NF05 Persistent state requires an app project' "$fixture/diagnostico"
printf '%s\n' 'Proyectos de aplicación, texto y persistencia verificados.'

cp -R examples/quick-card "$fixture/Formulario"
cat >> "$fixture/Formulario/main.nim" <<'NIM'

proc exerciseForm() =
  doAssert neomink.loadState() == ""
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
    neomink.quit()
    return
  exerciseForm()
  tick(dt)
  doAssert neomink.loadState() == "Café\\nRevisión final"
  tested = true
""")
PY
"$runner" pack "$fixture/Formulario" -o "$fixture/Formulario.mink"
timeout 30s "$runner" run --trusted "$fixture/Formulario.mink"
echo "Formulario Unicode, selección con teclado y ratón, reemplazo, borrado y persistencia verificados."

cp -R examples/progress-log "$fixture/Cuaderno"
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
    neomink.quit()
    return
  keyPressed("space")
  tick(dt)
  doAssert neomink.loadState() == "1,0,0"
  tested = true
""")
PY
"$runner" pack "$fixture/Cuaderno" -o "$fixture/Cuaderno.mink"
timeout 30s "$runner" run --trusted "$fixture/Cuaderno.mink"

cp -R examples/note-desk "$fixture/Note Desk"
python3 - "$fixture/Note Desk/main.nim" <<'PY'
from pathlib import Path
import sys

file = Path(sys.argv[1])
source = file.read_text().replace("proc update*(dt: float)", "proc tick(dt: float)")
file.write_text(source + """
var frame = 0
proc update*(dt: float) =
  case frame
  of 0:
    if title.text() == "New idea":
      doAssert note.text() == "Café\\nTwo\\nThree"
      neomink.log("Reopened multiline note")
      neomink.quit()
      return
    textEntered("New idea")
    keyPressed("tab")
    textEntered("Café")
    keyPressed("enter")
    textEntered("Two")
    keyPressed("home")
    keyPressed("backspace")
    doAssert note.text() == "CaféTwo"
    keyPressed("enter")
    keyPressed("end")
    doAssert note.insert("\\r\\nThree")
    doAssert note.text() == "Café\\nTwo\\nThree"
    var oversized = "\\n"
    for i in 0..<129: oversized.add('a')
    doAssert not note.insert(oversized)
    doAssert note.text() == "Café\\nTwo\\nThree"
    keyPressed("tab")
    keyPressed("enter")
    tick(dt)
    doAssert view == preview
    doAssert neomink.loadState() == "New idea\\nCafé\\nTwo\\nThree"
  of 1:
    keyPressed("escape")
    doAssert view == editor and selected == titleField
  else:
    neomink.quit()
  inc frame
""")
PY
"$runner" pack "$fixture/Note Desk" -o "$fixture/Note Desk.mink"
timeout 30s "$runner" run --trusted "$fixture/Note Desk.mink"
timeout 30s "$runner" run --trusted "$fixture/Note Desk.mink" 2>&1 | grep -Fx 'Reopened multiline note'
echo "Verified editing, preview navigation and state in Note Desk."

cp -R examples/field-log "$fixture/Field Log"
python3 - "$fixture/Field Log/main.nim" <<'PY'
from pathlib import Path
import sys

file = Path(sys.argv[1])
source = file.read_text().replace("proc update*(dt: float)", "proc tick(dt: float)")
file.write_text(source + """
var tested = false

proc update*(dt: float) =
  if tested:
    neomink.quit()
    return
  doAssert neomink.width() == 560 and neomink.height() == 420
  tick(dt)
  doAssert offset == 0.0
  keyPressed("up")
  doAssert offset == 0.0
  keyPressed("down")
  doAssert offset == 36.0
  keyRepeated("down")
  doAssert offset == 72.0
  keyPressed("end")
  keyRepeated("down")
  doAssert offset == maxOffset
  keyPressed("home")
  doAssert offset == 0.0
  keyPressed("end")
  tested = true
""")
PY
"$runner" pack "$fixture/Field Log" -o "$fixture/Field Log.mink"
timeout 30s "$runner" run --trusted "$fixture/Field Log.mink"
echo "Verified Field Log keyboard scrolling and rendering."

mkdir -p "$fixture/dialog-bin" "$fixture/Dialog test"
"$runner" new --app "$fixture/Picker"
cat > "$fixture/dialog-bin/zenity" <<'SH'
#!/usr/bin/env bash
set -eu
test "$1" = --file-selection
case "$NEOMINK_TEST_DIALOG" in
  cancel) exit 1 ;;
  failure) exit 2 ;;
  *) printf '%s\n' "$NEOMINK_TEST_DIALOG" ;;
esac
SH
chmod +x "$fixture/dialog-bin/zenity"
cat > "$fixture/Picker/main.nim" <<'NIM'
import neomink

proc update*(dt: float) =
  let picked = neomink.openTextDialog()
  case picked.status
  of textOpened:
    if picked.text == "Café\nSecond line\n":
      neomink.log("opened Unicode text")
    else:
      doAssert picked.text == ""
      neomink.log("opened empty text")
  of textCancelled: neomink.log("cancelled")
  of textUnavailable: neomink.log("unavailable")
  neomink.quit()
NIM
"$runner" pack "$fixture/Picker" -o "$fixture/Picker.mink"
printf '\357\273\277Café\nSecond line\n' > "$fixture/Dialog test/selected.txt"
touch "$fixture/empty.txt"
printf '\000' > "$fixture/binary.txt"
truncate -s 65537 "$fixture/oversized.txt"
mkfifo "$fixture/pipe"
check_picker() {
    PATH="$fixture/dialog-bin:$PATH" NEOMINK_TEST_DIALOG="$1" \
        timeout 30s "$runner" run --trusted "$fixture/Picker.mink" 2>&1 | grep -Fx "$2"
}
check_picker "$fixture/Dialog test/selected.txt" "opened Unicode text"
check_picker "$fixture/empty.txt" "opened empty text"
check_picker cancel cancelled
check_picker failure unavailable
check_picker "$fixture/binary.txt" unavailable
check_picker "$fixture/oversized.txt" unavailable
check_picker "$fixture/pipe" unavailable

cat > "$fixture/Picker/main.nim" <<'NIM'
import neomink

proc update*(dt: float) =
  doAssert neomink.saveTextDialog("bad\0text") == textSaveUnavailable
  case neomink.saveTextDialog("Café\nSecond line\n")
  of textSaved: neomink.log("exported")
  of textSaveCancelled: neomink.log("cancelled")
  of textSaveUnavailable: neomink.log("unavailable")
  of textDestinationExists: neomink.log("exists")
  neomink.quit()
NIM
"$runner" pack "$fixture/Picker" -o "$fixture/Export.mink"
check_export() {
    PATH="$fixture/dialog-bin:$PATH" NEOMINK_TEST_DIALOG="$1" \
        timeout 30s "$runner" run --trusted "$fixture/Export.mink" 2>&1 | grep -Fx "$2"
}
destination="$fixture/Dialog test/export.txt"
check_export "$destination" exported
printf 'Café\nSecond line\n' | cmp - "$destination"
check_picker "$destination" "opened Unicode text"
printf 'previous content\n' > "$destination"
check_export "$destination" exists
grep -Fx 'previous content' "$destination"
ln -s "$destination" "$fixture/link.txt"
check_export "$fixture/link.txt" exists
test -L "$fixture/link.txt"
grep -Fx 'previous content' "$destination"
check_export cancel cancelled
check_export failure unavailable
check_export "$fixture/missing/export.txt" unavailable
test -z "$(find "$fixture" -name '.neomink-*.tmp' -print -quit)"

cp -R examples/note-desk "$fixture/Keyboard Desk"
python3 - "$fixture/Keyboard Desk/main.nim" <<'PY'
from pathlib import Path
import sys

file = Path(sys.argv[1])
source = file.read_text().replace("proc update*(dt: float)", "proc tick(dt: float)")
file.write_text(source + """
var frame = 0
proc update*(dt: float) =
  case frame
  of 0:
    for i in 0..<3: keyPressed("tab")
    doAssert selected == importAction
    keyPressed("enter")
    tick(dt)
    doAssert selected == noteField
    doAssert splitTextLines(note.text()).len == 20
  of 1:
    for i in 0..<3: keyPressed("tab")
    doAssert selected == exportAction
    keyPressed("space")
    tick(dt)
    doAssert fileMessage == "Exported the note body"
  of 2:
    for i in 0..<3: keyPressed("tab")
    doAssert selected == previewAction
    keyPressed("enter")
    tick(dt)
    doAssert view == preview
    keyPressed("pagedown")
    doAssert firstPreview == 9
    keyRepeated("pagedown")
    doAssert firstPreview == 11
    keyPressed("pageup")
    doAssert firstPreview == 2
    keyPressed("home")
    doAssert firstPreview == 0
    keyPressed("end")
    doAssert firstPreview == 11
  of 3:
    keyPressed("escape")
    doAssert view == editor and selected == titleField
  else:
    neomink.quit()
  inc frame
""")
PY
cat > "$fixture/dialog-bin/zenity" <<'SH'
#!/usr/bin/env bash
set -eu
test "$1" = --file-selection
case "${2:-}" in
  --save) printf '%s\n' "$NEOMINK_KEYBOARD_EXPORT" ;;
  *) printf '%s\n' "$NEOMINK_KEYBOARD_IMPORT" ;;
esac
SH
seq 1 20 | head -c -1 > "$fixture/keyboard-input.txt"
"$runner" pack "$fixture/Keyboard Desk" -o "$fixture/Keyboard Desk.mink"
PATH="$fixture/dialog-bin:$PATH" NEOMINK_KEYBOARD_IMPORT="$fixture/keyboard-input.txt" \
    NEOMINK_KEYBOARD_EXPORT="$fixture/keyboard-output.txt" \
    timeout 30s "$runner" run --trusted "$fixture/Keyboard Desk.mink"
cmp "$fixture/keyboard-input.txt" "$fixture/keyboard-output.txt"
echo "Verified keyboard file actions and paged preview in Note Desk."
