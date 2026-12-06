#!/usr/bin/env bash
set -euo pipefail
bundle="$(cd -- "$1" && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/project" "$fixture/data"
export XDG_DATA_HOME="$fixture/data"
cat > "$fixture/project/neomink.json" <<'JSON'
{"neomink":"0.1.0","kind":"app","id":"windowed-isolation","title":"Windowed isolation","width":320,"height":240}
JSON
cat > "$fixture/project/main.nim" <<'NIM'
import mink

var drew = false

proc load*() =
  doAssert mink.loadState() == ""
  mink.saveState("temporary windowed state")

proc update*(dt: float) =
  if drew:
    mink.log("Isolated window rendered")
    mink.quit()

proc draw*() =
  mink.clear(29, 24, 37, 255)
  mink.drawText("Windowed isolation", 10.0, 10.0, 1, 255, 255, 255, 255)
  drew = true
NIM
"$bundle/NeoMink" pack "$fixture/project" -o "$fixture/project.mink"
for project in "$fixture/project" "$fixture/project.mink"; do
    "$bundle/NeoMink" smoke --trusted --windowed --timeout 20 "$project" >> "$fixture/smoke.log" 2>&1 ||
        { cat "$fixture/smoke.log" >&2; exit 1; }
done
"$bundle/NeoMink" run --trusted --isolated --timeout 20 --memory-mib 1024 "$fixture/project.mink" \
    >> "$fixture/smoke.log" 2>&1 || { cat "$fixture/smoke.log" >&2; exit 1; }
cat "$fixture/smoke.log"
test "$(grep -cFx 'Isolated window rendered' "$fixture/smoke.log")" -eq 3
test ! -e "$XDG_DATA_HOME/neomink/state/windowed-isolation/state.txt"
status=0
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET -u XDG_RUNTIME_DIR     "$bundle/NeoMink" run --trusted --isolated "$fixture/project" > "$fixture/error.log" 2>&1 || status=$?
test "$status" -eq 6
grep -F 'require a Wayland session' "$fixture/error.log"

PYTHONPATH="$bundle" python3 -B - "$bundle" "$fixture/project" <<'PYTHON'
import runpy
import sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

bundle, project = map(Path, sys.argv[1:])
launcher = runpy.run_path(str(bundle / "NeoMink"))
main = launcher["main"]
scope = main.__globals__
with patch.dict(scope, {"launch": lambda path, **kw: 0 if path == project and
                        kw == {"graphical": True, "isolated": True} else 1}):
    assert main(["--isolated", str(project)]) == 0

launch = launcher["launch"]
with patch.dict(scope, {"launch_isolated": lambda *args, **kwargs: 6}), \
     patch("subprocess.run", return_value=SimpleNamespace(returncode=0)) as dialog:
    assert launch(project, graphical=True, isolated=True) == 6
    assert [call.args[0][1] for call in dialog.call_args_list] == ["--confirm-run", "--notice-error"]
with patch.dict(scope, {"launch_isolated": lambda *args, **kwargs: 99}), \
     patch("subprocess.run", return_value=SimpleNamespace(returncode=1)):
    assert launch(project, graphical=True, isolated=True) == 1
PYTHON
