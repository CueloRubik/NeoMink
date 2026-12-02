#!/usr/bin/env python3
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parent
DATA = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share").absolute()
BIN = Path.home() / ".local/bin"
MIME = "application/x-nexum"
APP_ID = "nexum.desktop"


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
    version = subprocess.check_output([SOURCE / "Nexum", "--version"], text=True).split()[1]
    destination = DATA / "nexum" / version
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.exists():
        for name in ("Nexum", "nexum_package.py", "motor", "Linux"):
            installed = destination / name
            if installed.is_symlink() or not installed.exists():
                raise RuntimeError(f"Instalación existente incompleta: {destination}")
    else:
        with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
            staged = Path(temp) / "bundle"
            staged.mkdir()
            shutil.copy2(SOURCE / "Nexum", staged / "Nexum")
            shutil.copy2(SOURCE / "nexum_package.py", staged / "nexum_package.py")
            for name in ("motor", "Linux"):
                shutil.copytree(SOURCE / name, staged / name)
            staged.rename(destination)
    launcher = destination / "Nexum"
    link = BIN / "nexum"
    BIN.mkdir(parents=True, exist_ok=True)
    if link.exists() or link.is_symlink():
        if not link.is_symlink() or DATA / "nexum" not in link.resolve().parents:
            raise RuntimeError(f"Ya existe otro comando en {link}")
    with tempfile.TemporaryDirectory(dir=BIN) as temp:
        staged_link = Path(temp) / "nexum"
        staged_link.symlink_to(launcher)
        os.replace(staged_link, link)

    put(SOURCE / "Linux/nexum.xml", DATA / "mime/packages/nexum.xml")
    for category, name in (("apps", "nexum.svg"), ("mimetypes", "application-x-nexum.svg")):
        put(SOURCE / "Linux" / name, DATA / "icons/hicolor/scalable" / category / name)
    desktop = DATA / "applications" / APP_ID
    with tempfile.TemporaryDirectory() as temp:
        entry = Path(temp) / APP_ID
        entry.write_text(
            "[Desktop Entry]\nType=Application\nName=Nexum\n"
            f"Exec={desktop_exec(launcher)} %f\nIcon=nexum\nTerminal=false\n"
            "StartupWMClass=nexum\n"
            f"Categories=Game;\nMimeType={MIME};\n",
            encoding="utf-8",
        )
        put(entry, desktop)
    update = shutil.which("update-mime-database")
    if update:
        subprocess.run([update, DATA / "mime"], check=True)
    default = shutil.which("xdg-mime")
    if default:
        subprocess.run([default, "default", APP_ID, MIME], check=True)
    print(f"Nexum {version} instalado en {destination}")
    print(f"Comando: {link}")


if __name__ == "__main__":
    try:
        install()
    except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Nexum: {error}")
