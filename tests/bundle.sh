#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
temporary="$(mktemp -d)"
trap 'rm -r -- "$temporary"' EXIT
bundle="$temporary/NeoFerret con espacios"
./scripts/bundle-linux.sh "$bundle"
mkdir -p "$temporary/"{home,data,config,project/assets}

export HOME="$temporary/home"
export XDG_DATA_HOME="$temporary/data"
export XDG_CONFIG_HOME="$temporary/config"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

"$bundle/Instalar-NeoFerret"
launcher="$HOME/.local/bin/neoferret"
"$launcher" --version | grep -Fx "NeoFerret 0.0.15 Pre-Alfa"
icons="$XDG_DATA_HOME/icons/hicolor/48x48"
cmp packaging/linux/neoferret-app-008-48.png "$icons/apps/neoferret-app-008.png"
cmp packaging/linux/neoferret-project-014-48.png "$icons/mimetypes/neoferret-project-014.png"
grep -Fx 'Icon=neoferret-app-008' "$XDG_DATA_HOME/applications/neoferret.desktop"
if command -v desktop-file-validate >/dev/null; then
    desktop-file-validate "$XDG_DATA_HOME/applications/neoferret.desktop"
fi
if command -v xdg-mime >/dev/null; then
    xdg-mime query default application/x-neoferret-app | grep -Fx "neoferret.desktop"
fi

cat > "$temporary/project/main.nim" <<'NIM'
import neoferret

proc load*() =
  doAssert neoferret.toInt(-3.75) == -3
  doAssert neoferret.readText("mapa.txt") == "mapa\n"
  neoferret.log("Motor incluido")
  neoferret.quit()
NIM
printf 'mapa\n' > "$temporary/project/assets/mapa.txt"

python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
from zipfile import ZipFile

root = Path(argv[1])
with ZipFile(root / "anterior.nfapp", "w") as package:
    package.write(root / "project/main.nim", "main.nim")
    package.write(root / "project/assets/mapa.txt", "assets/mapa.txt")
with ZipFile(root / "invalido.nfapp", "w") as package:
    package.writestr("../main.nim", "discard")
PY

"$launcher" pack "$temporary/project" -o "$temporary/juego.nfapp"
"$launcher" pack "$temporary/project" -o "$temporary/repetido.nfapp"
test "$(head -c 8 "$temporary/juego.nfapp")" = NFAPP015
if command -v gio >/dev/null; then
    gio info -a standard::content-type,standard::icon "$temporary/juego.nfapp" |
      grep -F 'standard::icon: neoferret-project-014'
fi
cmp "$temporary/juego.nfapp" "$temporary/repetido.nfapp"
python3 - "$temporary" <<'LEGACY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
package = (root / "juego.nfapp").read_bytes()
(root / "migracion.nfp").write_bytes(b"NEOPRJ14" + package[8:])
(root / "migracion.nfgame").write_bytes(b"NFGAME08" + package[8:])
LEGACY
"$launcher" verify "$temporary/migracion.nfgame" | grep -Fx "Paquete válido. Archivos: 2"

"$launcher" verify "$temporary/juego.nfapp" | grep -Fx "Paquete válido. Archivos: 2"
"$launcher" verify "$temporary/anterior.nfapp" | grep -Fx "Paquete válido. Archivos: 2"
python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
root = Path(argv[1])
data = (root / "juego.nfapp").read_bytes()
assert data.count(b"mapa\n") == 1
(root / "danado.nfapp").write_bytes(data.replace(b"mapa\n", b"MAPA\n"))
PY
status=0
"$launcher" verify "$temporary/danado.nfapp" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "Bad CRC-32" "$temporary/error.log"
status=0
"$launcher" pack "$temporary/project" -o "$temporary/juego.nfapp" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
cmp "$temporary/juego.nfapp" "$temporary/repetido.nfapp"

for project in "$temporary/migracion.nfp" "$temporary/project" "$temporary/juego.nfapp" "$temporary/anterior.nfapp"; do
    timeout 30s "$launcher" run --trusted "$project" > "$temporary/game.log" 2>&1
    grep -Fx "Motor incluido" "$temporary/game.log"
done
status=0
"$launcher" run --trusted "$temporary/invalido.nfapp" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "NF03 El paquete contiene una entrada no admitida." "$temporary/error.log"
echo "Instalación y ejecución del paquete verificadas."

"$launcher" new "$temporary/Mi juego"
"$launcher" info "$temporary/Mi juego" | grep -F '"title": "Mi juego"'
"$launcher" pack "$temporary/Mi juego" -o "$temporary/nuevo.nfapp"
"$launcher" info "$temporary/nuevo.nfapp" | grep -F '"title": "Mi juego"'
status=0
"$launcher" new "$temporary/Mi juego" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F 'import neoferret' "$temporary/Mi juego/main.nim"
