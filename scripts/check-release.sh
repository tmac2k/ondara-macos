#!/bin/bash
# Checks a release tag before you publish it: VERSION matches the tag, and
# the source archive GitHub will serve for it (the same as git archive) passes
# the launcher's release check. The curl installer downloads that archive.
# Usage: bash scripts/check-release.sh vX.Y.Z
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ $# == 1 && "$1" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Usage: bash scripts/check-release.sh vX.Y.Z' >&2; exit 2; }
tag="$1" ref="refs/tags/$1"
[[ "$(git -C "$root" show "$ref:VERSION")" == "${tag#v}" ]] || { echo 'Tag and VERSION disagree.' >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
git -C "$root" archive --format=tar "$ref" | /usr/bin/tar -xf - -C "$work"
"$work/ondara-menu/install.sh" --check-release
echo "$tag is ready: push the tag, run scripts/pin-release.sh ${tag#v} and commit it to main"
echo "(the curl installer installs only releases it has a checksum for), then publish a GitHub release."
