#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
temporary="$(mktemp -d)"
trap 'rm -r -- "$temporary"' EXIT
bundle="$temporary/Mink con espacios"
./scripts/bundle-linux.sh "$bundle"
mkdir -p "$temporary/"{home,data,config,project/assets}

export HOME="$temporary/home"
export XDG_DATA_HOME="$temporary/data"
export XDG_CONFIG_HOME="$temporary/config"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

"$bundle/Instalar-Mink"
launcher="$HOME/.local/bin/mink"
"$launcher" --version | grep -Fx "Mink 0.0.7 Pre-Alfa"
icons="$XDG_DATA_HOME/icons/hicolor/48x48"
cmp packaging/linux/mink-app-007-48.png "$icons/apps/mink-app-007.png"
cmp packaging/linux/mink-package-007-48.png "$icons/mimetypes/mink-package-007.png"
grep -Fx 'Icon=mink-app-007' "$XDG_DATA_HOME/applications/mink.desktop"
if command -v desktop-file-validate >/dev/null; then
    desktop-file-validate "$XDG_DATA_HOME/applications/mink.desktop"
fi
if command -v xdg-mime >/dev/null; then
    xdg-mime query default application/x-mink | grep -Fx "mink.desktop"
fi

cat > "$temporary/project/main.nim" <<'NIM'
import mink

proc load*() =
  doAssert mink.toInt(-3.75) == -3
  doAssert mink.readText("mapa.txt") == "mapa\n"
  mink.log("Motor incluido")
  mink.quit()
NIM
printf 'mapa\n' > "$temporary/project/assets/mapa.txt"

python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
from zipfile import ZipFile

root = Path(argv[1])
with ZipFile(root / "anterior.mink", "w") as package:
    package.write(root / "project/main.nim", "main.nim")
    package.write(root / "project/assets/mapa.txt", "assets/mapa.txt")
with ZipFile(root / "invalido.mink", "w") as package:
    package.writestr("../main.nim", "discard")
PY

"$launcher" pack "$temporary/project" -o "$temporary/juego.mink"
"$launcher" pack "$temporary/project" -o "$temporary/repetido.mink"
test "$(head -c 8 "$temporary/juego.mink")" = MINK0006
cmp "$temporary/juego.mink" "$temporary/repetido.mink"
"$launcher" verify "$temporary/juego.mink" | grep -Fx "Paquete válido. Archivos: 2"
"$launcher" verify "$temporary/anterior.mink" | grep -Fx "Paquete válido. Archivos: 2"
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
grep -F "Bad CRC-32" "$temporary/error.log"
status=0
"$launcher" pack "$temporary/project" -o "$temporary/juego.mink" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
cmp "$temporary/juego.mink" "$temporary/repetido.mink"

for project in "$temporary/project" "$temporary/juego.mink" "$temporary/anterior.mink"; do
    timeout 30s "$launcher" run --trusted "$project" > "$temporary/game.log" 2>&1
    grep -Fx "Motor incluido" "$temporary/game.log"
done
status=0
"$launcher" run --trusted "$temporary/invalido.mink" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "MK03 El paquete contiene una entrada no admitida." "$temporary/error.log"
echo "Instalación y ejecución del paquete verificadas."
