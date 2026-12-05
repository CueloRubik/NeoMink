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


def install():
    version_message = subprocess.check_output([SOURCE / "NeoMink", "--version"], text=True).split()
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
        for name in ("NeoMink", "neomink_package.py", "neomink_export.py", "neomink_worker.py", "motor", "Linux"):
            installed = destination / name
            if installed.is_symlink() or not installed.exists():
                raise RuntimeError(f"Existing installation is incomplete: {destination}")
    else:
        with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
            staged = Path(temp) / "bundle"
            staged.mkdir()
            shutil.copy2(SOURCE / "NeoMink", staged / "NeoMink")
            shutil.copy2(SOURCE / "neomink_package.py", staged / "neomink_package.py")
            shutil.copy2(SOURCE / "neomink_export.py", staged / "neomink_export.py")
            shutil.copy2(SOURCE / "neomink_worker.py", staged / "neomink_worker.py")
            for name in ("motor", "Linux"):
                shutil.copytree(SOURCE / name, staged / name)
            staged.rename(destination)
    put(SOURCE / "neomink_dispatch.py", dispatcher)
    activate(root, version)
    replace_link(link, dispatcher)

    put(SOURCE / "Linux/neomink.xml", DATA / "mime/packages/neomink.xml")
    for size in (32, 48, 64, 128, 256):
        for category, name in (("apps", "neomink-app-008"), ("mimetypes", "neomink-project-014")):
            put(SOURCE / "Linux" / f"{name}-{size}.png",
                DATA / "icons/hicolor" / f"{size}x{size}" / category / f"{name}.png")
    theme = DATA / "icons/hicolor"
    theme.touch()
    refresh_icons = shutil.which("gtk-update-icon-cache")
    if refresh_icons:
        subprocess.run([refresh_icons, "--force", "--ignore-theme-index", theme], check=True)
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
    refresh_desktop = shutil.which("update-desktop-database")
    if refresh_desktop:
        subprocess.run([refresh_desktop, DATA / "applications"], check=True)
    update = shutil.which("update-mime-database")
    if update:
        subprocess.run([update, DATA / "mime"], check=True)
    default = shutil.which("xdg-mime")
    if default:
        subprocess.run([default, "default", APP_ID, MIME], check=True)
    print(f"NeoMink {version} installed in {destination}")
    print(f"Command: {link}")


if __name__ == "__main__":
    try:
        install()
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"NeoMink: {error}")
