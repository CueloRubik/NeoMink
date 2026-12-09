#!/usr/bin/env python3
# NeoMink managed launcher
from pathlib import Path
import json
import os
import re
import sys
from tempfile import TemporaryDirectory

DISPATCHER = "dispatch"
CURRENT = "current"
INSTALL_RECEIPT = ".neomink-install-v1"
BUNDLE_SCRIPTS = ("NeoMink", "neomink_package.py", "neomink_worker.py")
ICON_SIZES = (32, 48, 64, 128, 256)
ICONS = (("apps", "neomink-app-008"), ("mimetypes", "neomink-project-014"))
VERSION = re.compile(r"[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}(?:-[A-Za-z0-9]+(?:[.-][A-Za-z0-9]+)*)?")


def valid_version(value):
    return len(value) <= 80 and VERSION.fullmatch(value) is not None


def version_key(value):
    core, separator, suffix = value.partition("-")
    qualifier = tuple((0, int(token)) if token.isdigit() else (1, token)
                      for token in re.split(r"[.-]", suffix))
    return tuple(map(int, core.split("."))), not separator, qualifier


def validate_bundle(bundle):
    for directory in ("motor", "Linux"):
        path = bundle / directory
        if path.is_symlink() or not path.is_dir():
            raise ValueError(f"Incomplete NeoMink bundle: {path}")

    legacy_export = bundle / "neomink_export.py"
    has_legacy_export = legacy_export.exists() or legacy_export.is_symlink()
    portable_launcher = "neomink_export.py" if has_legacy_export else "NeoMink-Desktop"
    files = (
        *BUNDLE_SCRIPTS, portable_launcher, "motor/neomink", "motor/runtime/nim/system.nim",
        "motor/runtime/guest/mink.nim", "motor/lib/libSDL3.so.0", "Linux/neomink.xml",
        *(f"Linux/{name}-{size}.png" for _, name in ICONS for size in ICON_SIZES),
    )
    for name in files:
        path = bundle / name
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"Incomplete NeoMink bundle: {path}")
    executables = ("NeoMink", "motor/neomink")
    if not has_legacy_export:
        executables += (portable_launcher,)
    for name in executables:
        if not os.access(bundle / name, os.X_OK):
            raise ValueError(f"NeoMink executable lacks execute permission: {bundle / name}")


def lookup_launcher(root, version):
    if not valid_version(version):
        raise ValueError("Invalid NeoMink version.")
    folder = root / version
    launcher = folder / "NeoMink"
    motor = folder / "motor"
    engine = motor / "neomink"
    if (folder.is_symlink() or not folder.is_dir() or launcher.is_symlink()
            or not launcher.is_file() or not os.access(launcher, os.X_OK)
            or motor.is_symlink() or engine.is_symlink() or not engine.is_file()
            or not os.access(engine, os.X_OK)):
        raise ValueError(f"NeoMink {version} is missing or incomplete.")
    receipt = folder / INSTALL_RECEIPT
    if receipt.is_symlink():
        raise ValueError(f"Invalid NeoMink installation receipt: {receipt}")
    if receipt.exists():
        if not receipt.is_file():
            raise ValueError(f"Invalid NeoMink installation receipt: {receipt}")
        with receipt.open("rb") as stream:
            if stream.read(128) != (version + "\n").encode("ascii"):
                raise ValueError(f"Invalid NeoMink installation receipt: {receipt}")
        validate_bundle(folder)
    return launcher


def managed_link(link, root, *, accept_dispatcher=False):
    if not link.is_symlink():
        if link.exists():
            raise ValueError(f"A different executable already exists at {link}")
        return None
    target = Path(os.path.abspath(link.parent / link.readlink()))
    if accept_dispatcher and target.name == DISPATCHER and target.parent.resolve() == root:
        return root / DISPATCHER
    if (target.name != "NeoMink" or not valid_version(target.parent.name)
            or target.parent.parent.resolve() != root):
        raise ValueError(f"Not a managed NeoMink link: {link}")
    return root / target.parent.name / "NeoMink"


def replace_link(link, target):
    link.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix=".neomink-link-", dir=link.parent) as temp:
        staged = Path(temp) / link.name
        staged.symlink_to(target)
        os.replace(staged, link)


def activate(root, version):
    launcher = lookup_launcher(root, version)
    active = root / CURRENT
    managed_link(active, root)
    replace_link(active, launcher)
    return launcher


def installations(root):
    target = managed_link(root / CURRENT, root)
    active = target.parent.name if target is not None else None
    versions = []
    unavailable = []
    candidates = {folder.name for folder in root.iterdir() if valid_version(folder.name)}
    if active is not None:
        candidates.add(active)
    for version in sorted(candidates, key=lambda value: (version_key(value), value), reverse=True):
        entry = {"version": version, "active": version == active}
        try:
            launcher = lookup_launcher(root, version)
        except (ValueError, OSError) as error:
            unavailable.append({**entry, "diagnostic": str(error)})
        else:
            versions.append({**entry, "launcher": str(launcher)})
    return {"active": active, "versions": versions, "unavailable": unavailable}


def recovery_version(root, *, older):
    report = installations(root)
    active = report["active"]
    versions = (entry["version"] for entry in report["versions"])
    if older:
        if active is None:
            raise ValueError("No active runtime. Run neomink use --latest.")
        active_key = version_key(active)
        versions = (version for version in versions if version_key(version) < active_key)
    version = next(versions, None)
    if version is None:
        raise ValueError("No older NeoMink installation is available." if older
                         else "No complete NeoMink installation is available.")
    return version


def main(args):
    root = Path(__file__).resolve().parent
    if args and args[0] == "versions":
        if args[1:] not in ([], ["--json"]):
            print("Usage: neomink versions [--json]", file=sys.stderr)
            return 2
        result = installations(root)
        if args[1:]:
            print(json.dumps(result, ensure_ascii=True, indent=2))
        else:
            for item in result["versions"]:
                mark = " (active)" if item["active"] else ""
                print(f"{item['version']}{mark}")
            for item in result["unavailable"]:
                mark = " (active, unavailable)" if item["active"] else " (unavailable)"
                print(f"{item['version']}{mark}: {item['diagnostic']}")
        return 0
    if args and args[0] in ("use", "rollback"):
        older = args[0] == "rollback"
        if len(args) != (1 if older else 2):
            usage = "neomink rollback" if older else "neomink use <installed-version|--latest>"
            print(f"Usage: {usage}", file=sys.stderr)
            return 2
        if older or args[1] == "--latest":
            version = recovery_version(root, older=older)
        else:
            version = args[1]
        activate(root, version)
        print(f"NeoMink {version} is active.")
        return 0
    current = managed_link(root / CURRENT, root)
    if current is None:
        raise ValueError("No active runtime. Run neomink versions, then neomink use <version>.")
    launcher = lookup_launcher(root, current.parent.name)
    os.execv(launcher, [str(launcher), *args])


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except ValueError as error:
        print(f"NeoMink: {error}", file=sys.stderr)
        raise SystemExit(3) from None
    except (OSError, RuntimeError) as error:
        print(f"NeoMink: {error}", file=sys.stderr)
        raise SystemExit(6) from None
