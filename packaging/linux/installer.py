#!/usr/bin/env python3
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
from neomink_dispatch import (
    BUNDLE_SCRIPTS, CURRENT, DISPATCHER, ICON_SIZES, ICONS, INSTALL_RECEIPT,
    activate, managed_link, replace_link, valid_version, validate_bundle,
)

SOURCE = Path(__file__).resolve().parent
DATA = Path(os.environ.get("XDG_DATA_HOME", ""))
if not DATA.is_absolute():
    DATA = Path.home() / ".local/share"
BIN = Path.home() / ".local/bin"
MIME = "application/x-neomink-app"
APP_ID = "neomink.desktop"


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


def write_receipt(bundle, version):
    with tempfile.TemporaryDirectory(dir=bundle) as temp:
        staged = Path(temp) / INSTALL_RECEIPT
        staged.write_text(version + "\n", encoding="ascii")
        os.replace(staged, bundle / INSTALL_RECEIPT)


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
        write_receipt(destination, version)
    else:
        with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
            staged = Path(temp) / "bundle"
            staged.mkdir()
            for name in BUNDLE_SCRIPTS:
                shutil.copy2(SOURCE / name, staged / name)
            native_desktop = SOURCE / "NeoMink-Desktop"
            if native_desktop.is_file() and not native_desktop.is_symlink():
                shutil.copy2(native_desktop, staged / native_desktop.name)
            for name in ("motor", "Linux"):
                shutil.copytree(SOURCE / name, staged / name)
            validate_bundle(staged)
            write_receipt(staged, version)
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
