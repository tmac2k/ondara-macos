#!/usr/bin/env bash
# Records a release's SHA-256 in install.sh, which the curl installer checks
# the release's source archive against before unpacking it; a release without
# a line there is not installed. Push the tag to GitHub first, then commit the
# change to main.
#
# Usage: scripts/pin-release.sh X.Y.Z
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:-}"; version="${version#v}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "usage: scripts/pin-release.sh X.Y.Z" >&2; exit 1; }
grep -qx "    local releases='" install.sh || { echo "install.sh has no releases table" >&2; exit 1; }

url="https://github.com/tmac2k/ondara-macos/archive/refs/tags/v$version.tar.gz"
tmp="$(mktemp)"
trap 'rm -f "$tmp" "$tmp.sh"' EXIT
/usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o "$tmp" "$url"
[[ "$(/usr/bin/tar -xOzf "$tmp" "ondara-macos-$version/VERSION")" == "$version" ]] ||
    { echo "VERSION in the v$version archive isn't $version" >&2; exit 1; }
sum="$(/usr/bin/shasum -a 256 "$tmp" | cut -d' ' -f1)"

# The table's lines, with this version's replaced or added, in version order.
awk -v v="$version" -v s="$sum" '
    $0 == "    local releases='\''" { print; on = 1; next }
    on && $0 == "'\''" {
        lines[v] = v " " s
        cmd = "sort -t. -k1,1n -k2,2n -k3,3n"
        for (k in lines) print lines[k] | cmd
        close(cmd); on = 0
    }
    on { if ($1 != "") lines[$1] = $0; next }
    { print }' install.sh >"$tmp.sh"
cat "$tmp.sh" >install.sh
git add install.sh
echo "Pinned Ondara $version ($sum)"
