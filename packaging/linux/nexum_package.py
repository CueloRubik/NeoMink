from pathlib import Path
import os
import re
import stat
import tempfile
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

MAGIC = b"NEXUM003"
MIB = 1024 * 1024
SEGMENT = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,62}")


def unpack(source, root):
    if source.stat().st_size > 256 * MIB:
        raise ValueError("El paquete supera 256 MiB.")
    with source.open("rb") as stream:
        prefix = stream.read(len(MAGIC))
        if prefix != MAGIC and not prefix.startswith(b"PK\x03\x04"):
            raise ValueError("La firma del paquete Nexum no es válida.")
        unpack_zip(stream, root)


def unpack_zip(stream, root):
    with ZipFile(stream) as archive:
        entries = archive.infolist()
        if len(entries) > 4096 or sum(e.file_size for e in entries) > 256 * MIB:
            raise ValueError("El paquete excede los límites de tamaño o cantidad de archivos.")
        seen = set()
        layout = {}
        for entry in entries:
            name = entry.orig_filename
            parts = name.removesuffix("/").split("/")
            ftype = stat.S_IFMT(entry.external_attr >> 16)
            expected_type = stat.S_IFDIR if entry.is_dir() else stat.S_IFREG
            if (len(name.removesuffix("/")) > 240 or len(parts) > 32
                    or any(not SEGMENT.fullmatch(part) for part in parts)
                    or ftype not in (0, expected_type)
                    or entry.compress_type not in (ZIP_STORED, ZIP_DEFLATED)
                    or entry.flag_bits & 1 or entry.file_size > 64 * MIB):
                raise ValueError("El paquete contiene una entrada no admitida.")
            canonical = name.removesuffix("/").lower()
            if canonical in seen:
                raise ValueError("El paquete contiene rutas repetidas.")
            seen.add(canonical)
            for count in range(1, len(parts) + 1):
                subpath = "/".join(parts[:count])
                key = subpath.lower()
                shape = (subpath, count < len(parts) or entry.is_dir())
                if layout.setdefault(key, shape) != shape:
                    raise ValueError("El paquete contiene rutas incompatibles.")
            target = root.joinpath(*parts)
            if entry.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(entry) as data, target.open("xb") as output:
                while chunk := data.read(MIB):
                    output.write(chunk)
        if not (root / "main.nim").is_file():
            raise ValueError("El paquete debe contener main.nim en su raíz.")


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
    if output.suffix != ".nexum":
        raise ValueError("El destino debe terminar en .nexum.")
    if output.resolve().is_relative_to(root):
        raise ValueError("El destino debe estar fuera de la carpeta del juego.")
    if output.exists() or output.is_symlink():
        raise FileExistsError(f"El destino ya existe: {output}")

    entries = entries_for(root)
    with tempfile.TemporaryDirectory(prefix=".nexum-", dir=output.parent) as temp:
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
