from contextlib import nullcontext
from pathlib import Path
import json
import os
import re
import stat
import tempfile
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

MANIFEST_NAMES = ("neomink.json", "neoferret.json")
MAGIC = b"NEOMINK1"
LEGACY_MAGICS = (b"NFAPP015", b"NEOPRJ14", b"NFGAME08")
MIB = 1024 * 1024
SEGMENT = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,62}")


def checked_entries(archive):
    entries = archive.infolist()
    if len(entries) > 4096 or sum(entry.file_size for entry in entries) > 256 * MIB:
        raise ValueError("Package exceeds its size or file count limit.")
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
            raise ValueError("Package contains an unsupported entry.")
        canonical = name.lower()
        if canonical in seen:
            raise ValueError("Package contains duplicate paths.")
        seen.add(canonical)
        for count in range(1, len(parts) + 1):
            subpath = "/".join(parts[:count])
            shape = (subpath, count < len(parts) or directory)
            if layout.setdefault(subpath.lower(), shape) != shape:
                raise ValueError("Package contains conflicting paths.")
    if layout.get("main.nim") != ("main.nim", False):
        raise ValueError("Package must contain main.nim at its root.")
    return entries


def parse_manifest(data):
    if len(data) > 16_384:
        raise ValueError("Project manifest exceeds 16 KiB.")
    manifest = json.loads(data.decode("utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("Project manifest must contain a JSON object.")
    return manifest


def read_package(source, root=None, *, inspect=False, raw_manifest=False):
    # The same checks apply when verifying a package and preparing its files to run.
    descriptor = os.open(source, os.O_RDONLY | os.O_NONBLOCK)
    with os.fdopen(descriptor, "rb") as stream:
        metadata = os.fstat(stream.fileno())
        if not stat.S_ISREG(metadata.st_mode):
            raise ValueError("Package must be a regular file.")
        if metadata.st_size > 256 * MIB:
            raise ValueError("Package exceeds 256 MiB.")
        prefix = stream.read(len(MAGIC))
        if prefix != MAGIC and prefix not in LEGACY_MAGICS and not prefix.startswith(b"PK\x03\x04"):
            raise ValueError("Invalid NeoMink package signature.")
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
            if not (inspect or raw_manifest):
                return count
            name = None
            payload = b""
            manifests = {entry.filename: entry for entry in entries if entry.filename in MANIFEST_NAMES}
            for candidate in MANIFEST_NAMES:
                if candidate in manifests:
                    with archive.open(manifests[candidate]) as data:
                        payload = data.read(16_385)
                    name = candidate
                    break
            if raw_manifest:
                return count, name, payload
            return {"files": count, "manifest": parse_manifest(payload) if name else None}


def entries_for(root):
    if not root.is_dir() or not (root / "main.nim").is_file():
        raise ValueError("Folder must contain main.nim.")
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
                raise ValueError(f"Unsupported project path: {name}")
            canonical = name.lower()
            if canonical in seen or len(seen) >= 4096:
                raise ValueError("Project contains duplicate paths or too many entries.")
            seen.add(canonical)
            if stat.S_ISDIR(info.st_mode):
                pending.append(source)
                continue
            if not stat.S_ISREG(info.st_mode):
                raise ValueError(f"Only regular files are supported: {name}")
            total += info.st_size
            if info.st_size > 64 * MIB or total > 256 * MIB:
                raise ValueError("Project exceeds the size limits.")
            entries.append((name, source, info.st_size))
    return sorted(entries)


def pack(root, output):
    root = root.resolve(strict=True)
    output = output.absolute()
    if output.suffix != ".mink":
        raise ValueError("Output must end in .mink.")
    if output.resolve().is_relative_to(root):
        raise ValueError("Output must be outside the project folder.")
    if output.exists() or output.is_symlink():
        raise FileExistsError(f"El destino ya existe: {output}")

    entries = entries_for(root)
    with tempfile.TemporaryDirectory(prefix=".mink-", dir=output.parent) as temp:
        staged = Path(temp) / "package"
        with staged.open("wb") as stream:
            stream.write(MAGIC)
            with ZipFile(stream, "w", allowZip64=False) as archive:
                for name, source, size in entries:
                    descriptor = os.open(source, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
                    with os.fdopen(descriptor, "rb") as data:
                        if not stat.S_ISREG(os.fstat(data.fileno()).st_mode):
                            raise ValueError(f"File changed during packaging: {name}")
                        payload = data.read(size + 1)
                    if len(payload) != size:
                        raise ValueError(f"File size changed during packaging: {name}")
                    info = ZipInfo(name)
                    info.create_system = 3
                    info.external_attr = 0o100644 << 16
                    archive.writestr(info, payload)
        if staged.stat().st_size > 256 * MIB:
            raise ValueError("Package exceeds 256 MiB.")
        os.link(staged, output)
