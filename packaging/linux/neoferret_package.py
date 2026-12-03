from contextlib import nullcontext
from pathlib import Path
import json
import os
import re
import stat
import tempfile
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

MAGIC = b"NFAPP015"
LEGACY_MAGICS = (b"NEOPRJ14", b"NFGAME08")
MIB = 1024 * 1024
SEGMENT = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,62}")


def checked_entries(archive):
    entries = archive.infolist()
    if len(entries) > 4096 or sum(entry.file_size for entry in entries) > 256 * MIB:
        raise ValueError("El paquete excede los límites de tamaño o cantidad de archivos.")
    seen = set()
    layout = {}
    for entry in entries:
        name = entry.orig_filename.removesuffix("/")
        parts = name.split("/")
        directory = entry.is_dir()
        ftype = stat.S_IFMT(entry.external_attr >> 16)
        if (len(name) > 240 or len(parts) > 32
                or any(not SEGMENT.fullmatch(part) for part in parts)
                or ftype not in (0, stat.S_IFDIR if directory else stat.S_IFREG)
                or entry.compress_type not in (ZIP_STORED, ZIP_DEFLATED)
                or entry.flag_bits & 1 or entry.file_size > 64 * MIB
                or (directory and entry.file_size != 0)):
            raise ValueError("El paquete contiene una entrada no admitida.")
        canonical = name.lower()
        if canonical in seen:
            raise ValueError("El paquete contiene rutas repetidas.")
        seen.add(canonical)
        for count in range(1, len(parts) + 1):
            subpath = "/".join(parts[:count])
            shape = (subpath, count < len(parts) or directory)
            if layout.setdefault(subpath.lower(), shape) != shape:
                raise ValueError("El paquete contiene rutas incompatibles.")
    if layout.get("main.nim") != ("main.nim", False):
        raise ValueError("El paquete debe contener main.nim en su raíz.")
    return entries


def parse_manifest(data):
    if len(data) > 16_384:
        raise ValueError("neoferret.json supera 16 KiB.")
    manifest = json.loads(data.decode("utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("neoferret.json debe contener un objeto JSON.")
    return manifest


def read_package(source, root=None, *, inspect=False):
    # The same checks apply when verifying a package and preparing its files to run.
    descriptor = os.open(source, os.O_RDONLY | os.O_NONBLOCK)
    with os.fdopen(descriptor, "rb") as stream:
        metadata = os.fstat(stream.fileno())
        if not stat.S_ISREG(metadata.st_mode):
            raise ValueError("El paquete debe ser un archivo regular.")
        if metadata.st_size > 256 * MIB:
            raise ValueError("El paquete supera 256 MiB.")
        prefix = stream.read(len(MAGIC))
        if prefix != MAGIC and prefix not in LEGACY_MAGICS and not prefix.startswith(b"PK\x03\x04"):
            raise ValueError("La firma del paquete NeoFerret no es válida.")
        with ZipFile(stream) as archive:
            entries = checked_entries(archive)
            for entry in entries:
                target = root / entry.filename if root is not None else None
                if target is not None and entry.is_dir():
                    target.mkdir(parents=True, exist_ok=True)
                    target = None
                if target is not None:
                    target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(entry) as data:
                    with (target.open("xb") if target is not None else nullcontext()) as output:
                        while chunk := data.read(MIB):
                            if output is not None:
                                output.write(chunk)
            count = sum(not entry.is_dir() for entry in entries)
            if not inspect:
                return count
            manifest = None
            for entry in entries:
                if entry.filename == "neoferret.json":
                    with archive.open(entry) as data:
                        manifest = parse_manifest(data.read(16_385))
                    break
            return {"files": count, "manifest": manifest}


def entries_for(root):
    if not root.is_dir() or not (root / "main.nim").is_file():
        raise ValueError("La carpeta debe contener main.nim.")
    entries = []
    seen = set()
    total = 0
    pending = [root]
    while pending:
        folder = pending.pop()
        for source in folder.iterdir():
            info = source.stat(follow_symlinks=False)
            if stat.S_ISDIR(info.st_mode) and source.name in {".git", ".vscode"}:
                continue
            relative = source.relative_to(root)
            name = relative.as_posix()
            if (len(name) > 240 or len(relative.parts) > 32
                    or any(not SEGMENT.fullmatch(part) for part in relative.parts)):
                raise ValueError(f"Ruta de proyecto no admitida: {name}")
            canonical = name.lower()
            if canonical in seen or len(seen) >= 4096:
                raise ValueError("El proyecto contiene rutas repetidas o demasiadas entradas.")
            seen.add(canonical)
            if stat.S_ISDIR(info.st_mode):
                pending.append(source)
                continue
            if not stat.S_ISREG(info.st_mode):
                raise ValueError(f"Solo se admiten archivos regulares: {name}")
            total += info.st_size
            if info.st_size > 64 * MIB or total > 256 * MIB:
                raise ValueError("El proyecto supera los límites de tamaño.")
            entries.append((name, source, info.st_size))
    return sorted(entries)


def pack(root, output):
    root = root.resolve(strict=True)
    output = output.absolute()
    if output.suffix != ".nfapp":
        raise ValueError("El destino debe terminar en .nfapp.")
    if output.resolve().is_relative_to(root):
        raise ValueError("El destino debe estar fuera de la carpeta del juego.")
    if output.exists() or output.is_symlink():
        raise FileExistsError(f"El destino ya existe: {output}")

    entries = entries_for(root)
    with tempfile.TemporaryDirectory(prefix=".nfapp-", dir=output.parent) as temp:
        staged = Path(temp) / "package"
        with staged.open("wb") as stream:
            stream.write(MAGIC)
            with ZipFile(stream, "w", allowZip64=False) as archive:
                for name, source, size in entries:
                    descriptor = os.open(source, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
                    with os.fdopen(descriptor, "rb") as data:
                        if not stat.S_ISREG(os.fstat(data.fileno()).st_mode):
                            raise ValueError(f"El archivo cambió al empaquetar: {name}")
                        payload = data.read(size + 1)
                    if len(payload) != size:
                        raise ValueError(f"El tamaño cambió al empaquetar: {name}")
                    info = ZipInfo(name)
                    info.create_system = 3
                    info.external_attr = 0o100644 << 16
                    archive.writestr(info, payload)
        if staged.stat().st_size > 256 * MIB:
            raise ValueError("El paquete supera 256 MiB.")
        os.link(staged, output)
