#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]] || [[ ! "$3" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc)\.[0-9]+)?$ ]]; then
    echo "Usage: $0 <NeoMink bundle> <new output directory> <version>" >&2
    exit 2
fi

bundle="$(realpath -- "$1")"
output="$(realpath -m -- "$2")"
version="$3"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(basename -- "$bundle")" != NeoMink || "$output/" == "$bundle/"* ]]; then
    echo "Pass a NeoMink bundle and an output directory outside it." >&2
    exit 2
fi
if [[ "$("$bundle/NeoMink-Desktop" --version)" != "NeoMink $version" ]]; then
    echo "The runtime version does not match $version." >&2
    exit 3
fi

revision="$(git -C "$root" rev-parse HEAD)"
timestamp="$(git -C "$root" show -s --format=%ct "$revision")"
archive="NeoMink-$version-linux-amd64.tar.gz"
mkdir -- "$output"
python3 "$root/scripts/audit-linux-deps.py" "$bundle" "$output/dependencies.json" --revision "$revision"
tar --sort=name --mtime="@$timestamp" --owner=0 --group=0 --numeric-owner \
    -C "$(dirname -- "$bundle")" -cf - NeoMink | gzip -n > "$output/$archive"
(cd -- "$output" && sha256sum "$archive" dependencies.json > SHA256SUMS)
