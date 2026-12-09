#!/usr/bin/env python3
# Installation metadata shared by the Linux installer.
from pathlib import Path
import os
import re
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


def validate_bundle(bundle, *, native_cli=False):
    for directory in ("motor", "Linux"):
        path = bundle / directory
        if path.is_symlink() or not path.is_dir():
            raise ValueError(f"Incomplete NeoMink bundle: {path}")

    legacy_export = bundle / "neomink_export.py"
    has_legacy_export = legacy_export.exists() or legacy_export.is_symlink()
    portable_launcher = "neomink_export.py" if has_legacy_export and not native_cli else "NeoMink-Desktop"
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
    if portable_launcher == "NeoMink-Desktop":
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
