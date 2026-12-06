#!/usr/bin/env python3
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
from neomink_dispatch import CURRENT, DISPATCHER, activate, managed_link, replace_link, valid_version

SOURCE = Path(__file__).resolve().parent
DATA = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share").absolute()
BIN = Path.home() / ".local/bin"
MIME = "application/x-neomink-app"
APP_ID = "neomink.desktop"
BUNDLE_SCRIPTS = ("NeoMink", "neomink_package.py", "neomink_export.py", "neomink_worker.py")
ICON_SIZES = (32, 48, 64, 128, 256)
ICONS = (("apps", "neomink-app-008"), ("mimetypes", "neomink-project-014"))


def desktop_exec(path):
    # Exec values undergo desktop-entry string unescaping before argument parsing.
    quoted = str(path).replace("%", "%%")
    quoted = "".join("\\" + ch if ch in '\\"$`' else ch for ch in quoted)
    return '"' + quoted.replace("\\", "\\\\") + '"'


def put(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        staged = Path(temp) / destination.name
        shutil.copy2(source, staged)
        os.replace(staged, destination)


def validate_bundle(bundle):
    for directory in ("motor", "Linux"):
        path = bundle / directory
        if path.is_symlink() or not path.is_dir():
            raise ValueError(f"Incomplete NeoMink bundle: {path}")

    files = (
        *BUNDLE_SCRIPTS, "motor/neomink", "motor/runtime/nim/system.nim",
        "motor/runtime/guest/mink.nim", "motor/lib/libSDL3.so.0", "Linux/neomink.xml",
        *(f"Linux/{name}-{size}.png" for _, name in ICONS for size in ICON_SIZES),
    )
    for name in files:
        path = bundle / name
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"Incomplete NeoMink bundle: {path}")
    for name in ("NeoMink", "motor/neomink"):
        if not os.access(bundle / name, os.X_OK):
            raise ValueError(f"NeoMink executable lacks execute permission: {bundle / name}")


def refresh(command, *args):
    executable = shutil.which(command)
    if executable:
        try:
            subprocess.run([executable, *args], check=True, timeout=10)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as error:
            print(f"NeoMink: desktop integration warning ({command}): {error}", file=sys.stderr)


def install():
    validate_bundle(SOURCE)
    dispatcher_source = SOURCE / "neomink_dispatch.py"
    if (dispatcher_source.is_symlink() or not dispatcher_source.is_file()
            or not os.access(dispatcher_source, os.X_OK)):
        raise ValueError(f"Missing NeoMink dispatcher executable: {dispatcher_source}")
    version_message = subprocess.check_output(
        [SOURCE / "NeoMink", "--version"], text=True, timeout=5,
    ).split()
    if len(version_message) < 2 or not valid_version(version_message[1]):
        raise ValueError("The bundle reported an invalid version.")
    version = version_message[1]
    root = (DATA / "neomink").resolve()
    root.mkdir(parents=True, exist_ok=True)
    link = BIN / "neomink"
    managed_link(link, root, accept_dispatcher=True)
    managed_link(root / CURRENT, root)
    dispatcher = root / DISPATCHER
    if dispatcher.is_symlink():
        raise ValueError(f"Not a managed NeoMink dispatcher: {dispatcher}")
    if dispatcher.exists():
        if not dispatcher.is_file():
            raise ValueError(f"Not a managed NeoMink dispatcher: {dispatcher}")
        with dispatcher.open("rb") as stream:
            if b"# NeoMink managed launcher" not in stream.read(128):
                raise ValueError(f"Not a managed NeoMink dispatcher: {dispatcher}")
    destination = root / version
    if destination.is_symlink():
        raise ValueError(f"Installation directory is a symbolic link: {destination}")
    if destination.exists():
        validate_bundle(destination)
    else:
        with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
            staged = Path(temp) / "bundle"
            staged.mkdir()
            for name in BUNDLE_SCRIPTS:
                shutil.copy2(SOURCE / name, staged / name)
            for name in ("motor", "Linux"):
                shutil.copytree(SOURCE / name, staged / name)
            validate_bundle(staged)
            staged.rename(destination)

    put(destination / "Linux/neomink.xml", DATA / "mime/packages/neomink.xml")
    theme = DATA / "icons/hicolor"
    for size in ICON_SIZES:
        for category, name in ICONS:
            put(destination / "Linux" / f"{name}-{size}.png",
                theme / f"{size}x{size}" / category / f"{name}.png")
    theme.touch()
    desktop = DATA / "applications" / APP_ID
    with tempfile.TemporaryDirectory() as temp:
        entry = Path(temp) / APP_ID
        entry.write_text(
            "[Desktop Entry]\nType=Application\nName=NeoMink\n"
            f"Exec={desktop_exec(link)} %f\nIcon=neomink-app-008\nTerminal=false\n"
            "StartupWMClass=neomink\n"
            f"Categories=Development;\nMimeType={MIME};\n",
            encoding="utf-8",
        )
        put(entry, desktop)
    put(dispatcher_source, dispatcher)
    replace_link(link, dispatcher)
    activate(root, version)

    refresh("gtk-update-icon-cache", "--force", "--ignore-theme-index", theme)
    refresh("update-desktop-database", DATA / "applications")
    refresh("update-mime-database", DATA / "mime")
    refresh("xdg-mime", "default", APP_ID, MIME)
    print(f"NeoMink {version} installed in {destination}")
    print(f"Command: {link}")


if __name__ == "__main__":
    try:
        install()
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
        raise SystemExit(f"NeoMink: {error}")
