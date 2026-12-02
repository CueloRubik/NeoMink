#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
temporary="$(mktemp -d)"
trap 'rm -r -- "$temporary"' EXIT
bundle="$temporary/Nexum con espacios"
./scripts/bundle-linux.sh "$bundle"
mkdir -p "$temporary/"{home,data,config,project/assets}

export HOME="$temporary/home"
export XDG_DATA_HOME="$temporary/data"
export XDG_CONFIG_HOME="$temporary/config"
export SDL_VIDEODRIVER=dummy
export SDL_RENDER_DRIVER=software

"$bundle/Instalar-Nexum"
launcher="$HOME/.local/bin/nexum"
"$launcher" --version | grep -Fx "Nexum 0.0.5 Pre-Alfa"
icons="$XDG_DATA_HOME/icons/hicolor/scalable"
cmp packaging/linux/nexum.svg "$icons/apps/nexum.svg"
cmp packaging/linux/application-x-nexum.svg "$icons/mimetypes/application-x-nexum.svg"
if command -v desktop-file-validate >/dev/null; then
    desktop-file-validate "$XDG_DATA_HOME/applications/nexum.desktop"
fi
if command -v xdg-mime >/dev/null; then
    xdg-mime query default application/x-nexum | grep -Fx "nexum.desktop"
fi

cat > "$temporary/project/main.nim" <<'NIM'
import nx

proc load*() =
  doAssert nx.toInt(-3.75) == -3
  doAssert nx.readText("mapa.txt") == "mapa\n"
  nx.log("Motor incluido")
  nx.quit()
NIM
printf 'mapa\n' > "$temporary/project/assets/mapa.txt"

python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
from zipfile import ZipFile

root = Path(argv[1])
with ZipFile(root / "anterior.nexum", "w") as package:
    package.write(root / "project/main.nim", "main.nim")
    package.write(root / "project/assets/mapa.txt", "assets/mapa.txt")
with ZipFile(root / "invalido.nexum", "w") as package:
    package.writestr("../main.nim", "discard")
PY

"$launcher" pack "$temporary/project" -o "$temporary/juego.nexum"
"$launcher" pack "$temporary/project" -o "$temporary/repetido.nexum"
test "$(head -c 8 "$temporary/juego.nexum")" = NEXUM003
cmp "$temporary/juego.nexum" "$temporary/repetido.nexum"
"$launcher" verify "$temporary/juego.nexum" | grep -Fx "Paquete válido. Archivos: 2"
"$launcher" verify "$temporary/anterior.nexum" | grep -Fx "Paquete válido. Archivos: 2"
python3 - "$temporary" <<'PY'
from pathlib import Path
from sys import argv
root = Path(argv[1])
data = (root / "juego.nexum").read_bytes()
assert data.count(b"mapa\n") == 1
(root / "danado.nexum").write_bytes(data.replace(b"mapa\n", b"MAPA\n"))
PY
status=0
"$launcher" verify "$temporary/danado.nexum" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "Bad CRC-32" "$temporary/error.log"
status=0
"$launcher" pack "$temporary/project" -o "$temporary/juego.nexum" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
cmp "$temporary/juego.nexum" "$temporary/repetido.nexum"

for project in "$temporary/project" "$temporary/juego.nexum" "$temporary/anterior.nexum"; do
    timeout 30s "$launcher" run --trusted "$project" > "$temporary/game.log" 2>&1
    grep -Fx "Motor incluido" "$temporary/game.log"
done
status=0
"$launcher" run --trusted "$temporary/invalido.nexum" > "$temporary/error.log" 2>&1 || status=$?
test "$status" -eq 3
grep -F "NX03 El paquete contiene una entrada no admitida." "$temporary/error.log"
echo "Instalación y ejecución del paquete verificadas."
