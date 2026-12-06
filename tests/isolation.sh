#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 /path/to/NeoMink-bundle" >&2
    exit 2
fi
bundle="$(cd "$1" && pwd)"
command -v bwrap >/dev/null || { echo "Bubblewrap is required." >&2; exit 6; }
temporary="$(mktemp -d)"
trap 'rm -r -- "$temporary"' EXIT
mkdir -p "$temporary/project" "$temporary/data" "$temporary/outside"
export XDG_DATA_HOME="$temporary/data"
if ! "$bundle/NeoMink" doctor --json --sandbox > "$temporary/doctor.json"; then
    cat "$temporary/doctor.json" >&2
    exit 6
fi
python3 -B - "$temporary/doctor.json" <<'PY'
import json
from pathlib import Path
from sys import argv

report = json.loads(Path(argv[1]).read_text())
assert report["ok"] and report["version"], report
assert report["sandbox"] == {
    "ok": True, "version": report["version"], "diagnostic": None,
}, report
PY
printf 'test fixture\n' > "$temporary/outside/sentinel.txt"

cat > "$temporary/project/neomink.json" <<'JSON'
{"neomink":"0.1.0","kind":"app","id":"isolation-fixture","title":"Isolation fixture","width":240,"height":160}
JSON
cat > "$temporary/project/main.nim" <<'NIM'
import mink

proc load*() =
  doAssert mink.loadState() == ""
  mink.saveState("temporary")
  mink.log("Isolated guest started")
  mink.quit()
NIM

for _ in 1 2; do
    "$bundle/NeoMink" smoke --trusted "$temporary/project" 2>&1 |
        grep -Fx 'Isolated guest started'
done
test ! -e "$temporary/data/neomink/state/isolation-fixture/state.txt"

PYTHONPATH="$bundle" python3 -B - "$bundle" "$temporary" <<'PY'
from pathlib import Path
from shutil import which
from subprocess import run
from sys import argv
from neomink_worker import headless_command
import os

bundle, root = map(Path, argv[1:])
env = os.environ | {"NEOMINK_HOST_TEST": "host-only"}
test = """
from pathlib import Path
from sys import argv
import errno
import os

assert "NEOMINK_HOST_TEST" not in os.environ
assert "DISPLAY" not in os.environ and "WAYLAND_DISPLAY" not in os.environ
assert os.readlink("/proc/self/ns/net") != argv[1]
assert not Path(argv[2]).exists()
assert Path("/project/main.nim").is_file()
try:
    Path("/project/readonly-check").write_text("test")
except OSError as error:
    assert error.errno == errno.EROFS
else:
    raise AssertionError("Project mount was writable")
Path("/tmp/data/writable-check").write_text("test")
"""
command = headless_command(which("bwrap"), bundle / "motor", root / "project")
run(command[:command.index("--") + 1] + ["/usr/bin/python3", "-B", "-c", test,
    os.readlink("/proc/self/ns/net"), str(root / "outside/sentinel.txt")],
    env=env, check=True, timeout=10)
PY
echo "Verified the headless worker, read-only project mount and temporary state."
