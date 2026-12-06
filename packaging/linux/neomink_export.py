from contextlib import contextmanager, nullcontext
from pathlib import Path
from hashlib import sha256
import json
import os
import stat
from tempfile import TemporaryDirectory
from zipfile import ZIP_STORED, ZipFile, ZipInfo

MIB = 1024 * 1024
ARCHIVE_LIMIT = 512 * MIB
PROJECT_LIMIT = 256 * MIB
RUNTIME_ENTRY_LIMIT = 8192
METADATA_LIMIT = 64 * 1024
BUNDLE_FILES = ("NeoMink", "neomink_package.py", "neomink_export.py", "neomink_worker.py")
PACKAGE_NAMES = {"project.mink", "project.nfapp", "project.nfp", "project.nfgame"}
PACKAGE_PATHS = {"project/" + name for name in PACKAGE_NAMES}
BUNDLE_DIRS = ("motor", "Linux")
REQUIRED_ENTRIES = {
    "README.txt", "Run-NeoMink", "export.json", "NeoMink", "neomink_package.py", "neomink_export.py",
    "motor/neomink", "motor/lib/libSDL3.so.0", "motor/runtime/nim/system.nim",
    "motor/runtime/guest/mink.nim", "Linux/neomink-app-008-128.png",
}
EXECUTABLES = {"Run-NeoMink", "NeoMink", "motor/neomink"}


PORTABLE_README = """NeoMink portable project

Extract the complete archive, then open Run-NeoMink or run ./Run-NeoMink.
If your extractor drops executable permissions, run:
    chmod +x Run-NeoMink NeoMink motor/neomink

The launcher asks before executing the project. Use projects you trust.
This export targets Linux with the same CPU architecture as the bundled runtime.
It still requires the host libraries listed in the NeoMink build documentation.
The original project's saved data is not copied. Apps use their usual NeoMink
application state directory on this machine.

To inspect the package:
    ./NeoMink check project/<package-file>
"""


@contextmanager
def regular_file(path):
    fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
    with os.fdopen(fd, "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode):
            raise ValueError(f"Expected a regular file: {path.name}")
        yield stream, info


def copy_package(source, target):
    with regular_file(source) as (stream, info):
        if info.st_size > PROJECT_LIMIT:
            raise ValueError("Package exceeds 256 MiB.")
        with target.open("xb") as output:
            transfer(stream, output, info.st_size)


def transfer(source, output, size):
    remaining = size
    while remaining:
        block = source.read(min(MIB, remaining))
        if not block:
            raise ValueError("A file changed size during export.")
        output.write(block)
        remaining -= len(block)
    if source.read(1):
        raise ValueError("A file changed size during export.")


def bundle_entries(bundle):
    paths = [bundle / name for name in BUNDLE_FILES]
    visited = len(paths)
    for directory in BUNDLE_DIRS:
        root = bundle / directory
        if root.is_symlink() or not root.is_dir():
            raise ValueError(f"Incomplete runtime bundle: {directory}")
        pending = [root]
        while pending:
            folder = pending.pop()
            for entry in folder.iterdir():
                visited += 1
                if visited > RUNTIME_ENTRY_LIMIT:
                    raise ValueError("The runtime bundle has too many entries.")
                if entry.is_symlink():
                    raise ValueError("The runtime bundle contains a symbolic link.")
                if entry.is_dir():
                    pending.append(entry)
                else:
                    paths.append(entry)
    for path in sorted(paths):
        name = path.relative_to(bundle).as_posix()
        yield name, path, 0o755 if name in ("NeoMink", "motor/neomink") else 0o644


def archive_entry(name, mode, size):
    info = ZipInfo(name)
    info.create_system = 3
    info.external_attr = (stat.S_IFREG | mode) << 16
    info.file_size = size
    info.compress_type = ZIP_STORED
    return info


def launcher_script(package_name):
    return (
        '#!/bin/sh\n'
        'set -eu\n'
        'base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)\n'
        f'exec "$base/NeoMink" "$base/{package_name}"\n'
    ).encode("utf-8")


def export_members(archive):
    entries = archive.infolist()
    if len(entries) > RUNTIME_ENTRY_LIMIT + 4:
        raise ValueError("Portable export has too many entries.")
    members = {}
    total = 0
    for info in entries:
        name = info.orig_filename
        parts = name.split("/")
        if (len(name) > 1024 or len(parts) > 32 or any(part in ("", ".", "..") for part in parts)
                or "\\" in name or any(ord(ch) < 32 or ord(ch) == 127 for ch in name)):
            raise ValueError("Portable export contains an invalid file path.")
        if name in members:
            raise ValueError(f"Duplicate portable export entry: {name}")
        if (name not in REQUIRED_ENTRIES and name not in BUNDLE_FILES and name not in PACKAGE_PATHS
                and (len(parts) == 1 or parts[0] not in BUNDLE_DIRS)):
            raise ValueError(f"Unexpected portable export entry: {name}")
        mode = info.external_attr >> 16
        if not stat.S_ISREG(mode) or info.compress_type != ZIP_STORED or info.flag_bits & 1:
            raise ValueError(f"Unsupported portable export entry: {name}")
        if info.compress_size != info.file_size:
            raise ValueError(f"Inconsistent portable export entry size: {name}")
        if name in EXECUTABLES and not mode & stat.S_IXUSR:
            raise ValueError(f"Missing executable permission: {name}")
        total += info.file_size
        if total > ARCHIVE_LIMIT:
            raise ValueError("Portable export exceeds 512 MiB.")
        members[name] = info
    missing = REQUIRED_ENTRIES - members.keys()
    if missing:
        raise ValueError(f"Missing portable export entry: {min(missing)}")
    for name in members:
        parent = name.rpartition("/")[0]
        while parent:
            if parent in members:
                raise ValueError(f"Portable export file collides with a directory: {parent}")
            parent = parent.rpartition("/")[0]
    return members


def export_metadata(archive, members):
    if members["export.json"].file_size > METADATA_LIMIT:
        raise ValueError("Portable export metadata exceeds 64 KiB.")
    raw_metadata = archive.read(members["export.json"])
    metadata = json.loads(raw_metadata)
    if (not isinstance(metadata, dict) or type(metadata.get("format")) is not int
            or metadata["format"] != 1):
        raise ValueError("Unsupported portable export format.")
    version = metadata.get("runtimeVersion")
    digest = metadata.get("packageSha256")
    package = metadata.get("package")
    if not isinstance(version, str) or not version or not isinstance(metadata.get("project"), dict):
        raise ValueError("Invalid portable export metadata.")
    if not isinstance(digest, str) or len(digest) != 64 or any(ch not in "0123456789abcdef" for ch in digest):
        raise ValueError("Invalid portable export package digest.")
    if not isinstance(package, str) or PACKAGE_PATHS.intersection(members) != {package}:
        raise ValueError("Portable export package does not match its metadata.")
    if members[package].file_size > PROJECT_LIMIT:
        raise ValueError("Package exceeds 256 MiB.")
    return ({"format": 1, "runtimeVersion": version, "package": package,
             "packageSha256": digest, "project": metadata["project"]}, raw_metadata)


def scan_export_member(archive, entry, target=None, digest=None):
    if target is not None:
        target.parent.mkdir(parents=True, exist_ok=True)
    output = target.open("xb") if target is not None else nullcontext()
    with output as staged, archive.open(entry) as source:
        while block := source.read(MIB):
            if staged is not None:
                staged.write(block)
            if digest is not None:
                digest.update(block)
    if target is not None:
        target.chmod(0o755 if entry.filename in EXECUTABLES else 0o644)


def stage_verified_export(source, directory, *, extract=False):
    with regular_file(source) as (stream, info):
        if info.st_size > ARCHIVE_LIMIT:
            raise ValueError("Portable export exceeds 512 MiB.")
        with ZipFile(stream) as archive:
            members = export_members(archive)
            metadata, raw_metadata = export_metadata(archive, members)
            package_name = metadata["package"]
            expected = launcher_script(package_name)
            if (members["Run-NeoMink"].file_size != len(expected)
                    or archive.read(members["Run-NeoMink"]) != expected):
                raise ValueError("Portable launcher does not match its package.")

            snapshot = directory / (package_name if extract else Path(package_name).name)
            digest = sha256()
            scan_export_member(archive, members[package_name], snapshot, digest)
            if digest.hexdigest() != metadata["packageSha256"]:
                raise ValueError("Portable export package SHA-256 does not match.")

            if extract:
                (directory / "export.json").write_bytes(raw_metadata)
                (directory / "export.json").chmod(0o644)
                launcher = directory / "Run-NeoMink"
                launcher.write_bytes(expected)
                launcher.chmod(0o755)
            for name, entry in members.items():
                if name in ("export.json", "Run-NeoMink", package_name):
                    continue
                scan_export_member(archive, entry, directory / name if extract else None)
    return metadata, snapshot, len(members)


def publish_export_folder(staged, destination):
    try:
        destination.mkdir(mode=0o700)
    except FileExistsError as error:
        raise ValueError("Portable extraction destination already exists.") from error
    try:
        staged.rename(destination)
    except OSError:
        destination.rmdir()
        raise


def write_portable(bundle, project, output, runtime_version, project_info):
    if project.name not in PACKAGE_NAMES:
        raise ValueError("Invalid staged package name.")
    package_name = "project/" + project.name
    digest = sha256()
    with project.open("rb") as stream:
        while block := stream.read(MIB):
            digest.update(block)
    metadata = (json.dumps({"format": 1, "runtimeVersion": runtime_version,
                            "project": project_info, "package": package_name,
                            "packageSha256": digest.hexdigest()},
                           sort_keys=True, ensure_ascii=True, indent=2) + "\n").encode("utf-8")
    command = launcher_script(package_name)
    readme = PORTABLE_README.replace("project/<package-file>", package_name).encode("utf-8")
    entries = [*bundle_entries(bundle), (package_name, project, 0o644)]
    total = len(command) + len(readme) + len(metadata)
    with TemporaryDirectory(prefix=".neomink-export-", dir=output.parent) as staging:
        staged = Path(staging) / "export.zip"
        with ZipFile(staged, "x", allowZip64=False) as archive:
            archive.writestr(archive_entry("README.txt", 0o644, len(readme)), readme)
            archive.writestr(archive_entry("Run-NeoMink", 0o755, len(command)), command)
            archive.writestr(archive_entry("export.json", 0o644, len(metadata)), metadata)
            for name, path, mode in entries:
                with regular_file(path) as (stream, info):
                    total += info.st_size
                    if total > ARCHIVE_LIMIT:
                        raise ValueError("Portable export exceeds 512 MiB.")
                    with archive.open(archive_entry(name, mode, info.st_size), "w") as target:
                        transfer(stream, target, info.st_size)
        if staged.stat().st_size > ARCHIVE_LIMIT:
            raise ValueError("Portable export exceeds 512 MiB.")
        os.link(staged, output)
