#!/bin/bash
# Usage: bash scripts/package-release.sh vX.Y.Z /path/to/private.pem /output/dir
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ $# == 3 && "$1" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo 'Usage: bash scripts/package-release.sh vX.Y.Z /path/to/private.pem /output/dir' >&2
    exit 2
}
tag="$1" key="$2" output="$3"
ref="refs/tags/$tag"
[[ "$(git -C "$root" show "$ref:VERSION")" == "${tag#v}" ]] || { echo 'Tag and VERSION disagree.' >&2; exit 1; }
mkdir -p "$output"
work="$(mktemp -d "$output/.ondara-release.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
name="ondara-macos-$tag"
archive="$work/$name.tar.gz"
git -C "$root" archive --format=tar.gz --prefix="$name/" "$ref" >"$archive"
/usr/bin/tar -xzf "$archive" -C "$work"
"$work/$name/ondara-menu/install.sh" --check-release
/usr/bin/openssl dgst -sha256 -sign "$key" -out "$archive.sig" "$archive"
mv "$archive" "$archive.sig" "$output/"
