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
    managed_link, replace_link,
)

SOURCE = Path(__file__).resolve().parent
DATA = Path(os.environ.get("XDG_DATA_HOME", ""))
if not DATA.is_absolute():
    DATA = Path.home() / ".local/share"
BIN = Path.home() / ".local/bin"
MIME = "application/x-neomink-app"
APP_ID = "neomink.desktop"
NATIVE_RECEIPT = ".neomink-native-cli-v1"
DESKTOP_RECEIPT = ".neomink-native-desktop-v1"
DISPATCHER_TRAILER = b"NeoMink managed launcher ELF v1\n"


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


def write_receipt(bundle, name, version):
    with tempfile.TemporaryDirectory(dir=bundle) as temp:
        staged = Path(temp) / name
        staged.write_text(version + "\n", encoding="ascii")
        os.replace(staged, bundle / name)


def managed_dispatcher(path, *, accept_legacy=False):
    if path.is_symlink() or not path.is_file():
        return False
    with path.open("rb") as stream:
        prefix = stream.read(128)
        if not prefix.startswith(b"\x7fELF"):
            return accept_legacy and b"# NeoMink managed launcher" in prefix
        if len(prefix) < len(DISPATCHER_TRAILER):
            return False
        stream.seek(-len(DISPATCHER_TRAILER), os.SEEK_END)
        return stream.read() == DISPATCHER_TRAILER


def refresh(command, *args):
    executable = shutil.which(command)
    if executable:
        try:
            subprocess.run([executable, *args], check=True, timeout=10)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as error:
            print(f"NeoMink: desktop integration warning ({command}): {error}", file=sys.stderr)


def dispatcher_call(path, *arguments):
    completed = subprocess.run([path, *arguments], capture_output=True, text=True, timeout=5)
    if completed.returncode:
        message = completed.stderr.strip().removeprefix("NeoMink: ")
        raise ValueError(message or f"NeoMink dispatcher exited with status {completed.returncode}.")


def install():
    dispatcher_source = SOURCE / "NeoMink-Dispatch"
    if (not managed_dispatcher(dispatcher_source)
            or not os.access(dispatcher_source, os.X_OK)):
        raise ValueError(f"Missing NeoMink dispatcher executable: {dispatcher_source}")
    dispatcher_call(dispatcher_source, "--check-install-source", SOURCE)
    version_message = subprocess.check_output(
        [SOURCE / "NeoMink-Desktop", "--version"], text=True, timeout=5,
    ).split()
    if len(version_message) < 2 or version_message[0] != "NeoMink":
        raise ValueError("The bundle reported an invalid version.")
    version = version_message[1]
    dispatcher_call(dispatcher_source, "--check-version", version)
    root = (DATA / "neomink").resolve()
    root.mkdir(parents=True, exist_ok=True)
    link = BIN / "neomink"
    managed_link(link, root, accept_dispatcher=True)
    managed_link(root / CURRENT, root)
    dispatcher = root / DISPATCHER
    if (dispatcher.exists() or dispatcher.is_symlink()) and not managed_dispatcher(
            dispatcher, accept_legacy=True):
        raise ValueError(f"Not a managed NeoMink dispatcher: {dispatcher}")
    destination = root / version
    if destination.is_symlink():
        raise ValueError(f"Installation directory is a symbolic link: {destination}")
    if destination.exists():
        dispatcher_call(dispatcher_source, "--check-install-source", destination)
        write_receipt(destination, INSTALL_RECEIPT, version)
        write_receipt(destination, NATIVE_RECEIPT, version)
        write_receipt(destination, DESKTOP_RECEIPT, version)
    else:
        with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
            staged = Path(temp) / "bundle"
            staged.mkdir()
            for name in BUNDLE_SCRIPTS:
                shutil.copy2(SOURCE / name, staged / name)
            shutil.copy2(SOURCE / "NeoMink-Desktop", staged / "NeoMink-Desktop")
            for name in ("motor", "Linux"):
                shutil.copytree(SOURCE / name, staged / name)
            dispatcher_call(dispatcher_source, "--check-install-source", staged)
            write_receipt(staged, INSTALL_RECEIPT, version)
            write_receipt(staged, NATIVE_RECEIPT, version)
            write_receipt(staged, DESKTOP_RECEIPT, version)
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
    dispatcher_call(dispatcher, "use", version)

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
