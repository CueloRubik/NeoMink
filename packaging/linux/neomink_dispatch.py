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
VERSION = re.compile(r"[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}(?:-[A-Za-z0-9]+(?:[.-][A-Za-z0-9]+)*)?")


def valid_version(value):
    return len(value) <= 80 and VERSION.fullmatch(value) is not None


def version_key(value):
    core, separator, suffix = value.partition("-")
    qualifier = tuple((0, int(token)) if token.isdigit() else (1, token)
                      for token in re.split(r"[.-]", suffix))
    return tuple(map(int, core.split("."))), not separator, qualifier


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
    return launcher


def managed_link(link, root, *, accept_dispatcher=False):
    if not link.is_symlink():
        if link.exists():
            raise ValueError(f"A different executable already exists at {link}")
        return None
    target = link.resolve()
    if accept_dispatcher and target == root / DISPATCHER:
        return target
    if (target.name != "NeoMink" or target.parent.parent != root
            or not valid_version(target.parent.name)):
        raise ValueError(f"Not a managed NeoMink link: {link}")
    return target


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
    for folder in root.iterdir():
        if not valid_version(folder.name):
            continue
        try:
            launcher = lookup_launcher(root, folder.name)
        except ValueError:
            continue
        versions.append({"version": folder.name, "active": folder.name == active,
                         "launcher": str(launcher)})
    versions.sort(key=lambda item: version_key(item["version"]), reverse=True)
    return {"active": active, "versions": versions}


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
        return 0
    if args and args[0] == "use":
        if len(args) != 2:
            print("Usage: neomink use <installed-version>", file=sys.stderr)
            return 2
        activate(root, args[1])
        print(f"NeoMink {args[1]} is active.")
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
