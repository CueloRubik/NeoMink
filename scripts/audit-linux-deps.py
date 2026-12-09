#!/usr/bin/env python3
"""Inventory ELF dependencies of a freshly built NeoMink bundle on Linux."""

from argparse import ArgumentParser
from hashlib import file_digest
import json
import os
from pathlib import Path
import re
import subprocess


def inspect(command, path, env):
    result = subprocess.run(
        [*command, str(path)], env=env, text=True, capture_output=True, check=True
    )
    return result.stdout


def sha256(path):
    with path.open("rb") as stream:
        return file_digest(stream, "sha256").hexdigest()


def dependencies(path, root, env):
    resolved = {}
    for raw in inspect(["ldd"], path, env).splitlines():
        line = raw.strip()
        if line.endswith("=> not found"):
            raise ValueError(f"{path.relative_to(root)}: {line}")
        name, sep, location = line.partition(" => ")
        if not sep:
            location = name
        location = re.sub(r"\s+\(0x[0-9a-fA-F]+\)$", "", location)
        target = Path(location)
        if not target.is_absolute():
            if not sep and location == "linux-vdso.so.1":
                continue
            raise ValueError(f"Unexpected loader output for {path.relative_to(root)}: {line}")
        target = target.resolve(strict=True)
        bundled = target.is_relative_to(root)
        resolved[name if sep else target.name] = {
            "origin": "bundle" if bundled else "host",
            "path": str(target.relative_to(root)) if bundled else str(target),
            "sha256": sha256(target),
        }
    return resolved


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--revision", required=True)
    flags = parser.parse_args()
    root = flags.bundle.resolve(strict=True)
    motor = root / "motor"
    env = {key: value for key, value in os.environ.items() if not key.startswith("LD_")}
    env["LC_ALL"] = "C"
    engine = motor / "neomink"
    private_env = {**env, "LD_LIBRARY_PATH": str(motor / "lib")}
    files = {}
    executables = (root / "Install-NeoMink", root / "NeoMink-Dispatch", engine)
    for path in [*executables, *sorted((motor / "lib").glob("*.so*"))]:
        if not path.is_file() or not path.resolve().is_relative_to(root):
            raise ValueError(f"Invalid bundled ELF path: {path}")
        dynamic = inspect(["readelf", "-dW"], path, env)
        files[str(path.relative_to(root))] = {
            "sha256": sha256(path),
            "needed": re.findall(r"\(NEEDED\).*?\[(.*?)\]", dynamic),
            "loaderPaths": re.findall(r"\((?:RUNPATH|RPATH)\).*?\[(.*?)\]", dynamic),
            "resolved": dependencies(path, root, env if path in executables else private_env),
        }
    resolved = files["motor/neomink"]["resolved"]
    for soname in (
        "libSDL3.so.0", "libpng16.so.16", "libturbojpeg.so.0",
        "libwebp.so.7", "libsharpyuv.so.0",
        "libvorbisfile.so.3", "libvorbis.so.0", "libogg.so.0",
        "libmpg123.so.0", "libFLAC.so.12",
    ):
        expected = f"motor/lib/{soname}"
        if resolved.get(soname, {}).get("path") != expected:
            raise ValueError(f"The engine did not resolve {soname} from {expected}.")
    with flags.output.open("x", encoding="utf-8") as stream:
        json.dump({"format": 1, "revision": flags.revision, "elf": files}, stream,
                  indent=2, sort_keys=True)
        stream.write("\n")
    print(f"Audited {len(files)} bundled ELF files")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Dependency audit failed: {error}") from error
