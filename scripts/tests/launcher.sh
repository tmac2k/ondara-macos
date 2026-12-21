#!/bin/bash
# Checks the curl launcher at the top of install.sh in a throwaway HOME, with
# a stand-in curl that serves a made-up release archive. Nothing is downloaded
# and nothing is installed on this Mac.
#
# Usage: scripts/tests/launcher.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ondara-launcher-test.XXXXXX")"
trap '[[ -n "${KEEP:-}" ]] || rm -rf "$WORK"' EXIT
PASS=0
FAIL=0

check() {
    local what="$1"; shift
    if "$@"; then PASS=$((PASS + 1)); printf '  ✓ %s\n' "$what"
    else FAIL=$((FAIL + 1)); printf '  ✗ %s\n' "$what"; fi
}
has() { grep -qF -- "$2" "$1" 2>/dev/null; }

# A release archive as GitHub serves one, and a curl that hands it out.
VERSION=9.9.9
mkdir -p "$WORK/release/ondara-macos-$VERSION/lib"
printf '#!/bin/bash\necho "release install ran: $*"\n' >"$WORK/release/ondara-macos-$VERSION/install.sh"
: >"$WORK/release/ondara-macos-$VERSION/lib/tui.sh"
echo "$VERSION" >"$WORK/release/ondara-macos-$VERSION/VERSION"
/usr/bin/tar -czf "$WORK/release.tar.gz" -C "$WORK/release" "ondara-macos-$VERSION"
SHA="$(/usr/bin/shasum -a 256 "$WORK/release.tar.gz" | cut -d' ' -f1)"
cat >"$WORK/curl" <<EOS
#!/bin/bash
echo "curl \$*" >>'$WORK/log'
out=""
while ((\$#)); do [[ "\$1" != -o ]] || { out="\$2"; shift; }; shift; done
[[ "\$out" == /dev/null ]] || cp '$WORK/release.tar.gz' "\$out"
EOS
chmod +x "$WORK/curl"

# The launcher alone in a folder, as when it comes from curl, holding $1 as
# the checksum for the release.
setup() { # <name> <sha256>
    W="$WORK/$1"; H="$W/home"; D="$H/.local/share/ondara/source"
    rm -rf -- "$W"; mkdir -p "$W/launcher" "$H"; : >"$WORK/log"
    sed -e "s|/usr/bin/curl|$WORK/curl|g" \
        -e "s|^    local releases='\$|&\\
$VERSION $2|" "$ROOT/install.sh" >"$W/launcher/install.sh"
}
launch() { HOME="$H" ONDARA_REF="${REF:-$VERSION}" /bin/bash "$W/launcher/install.sh" "$@" </dev/null >"$W/out" 2>&1; }

echo "A release that matches its checksum"
setup good "$SHA"
launch --only core; status=$?
check "installs" test "$status" -eq 0
check "runs the release's install.sh with the options" has "$W/out" "release install ran: --only core"
check "leaves the copy marked as the installer's" has "$D/.ondara-source" "tmac2k/ondara-macos source v1"
check "leaves no work folder" test -z "$(find "$H/.local/share/ondara" -maxdepth 1 -name '.ondara-download.*')"

echo "Installing over that copy"
touch "$D/old-file"; mkdir -p "$D.old"; touch "$D.old/yours"
launch; status=$?
check "replaces it" bash -c "test $status -eq 0 && test ! -e '$D/old-file' && test -f '$D/install.sh'"
check "leaves a folder next to it alone" test -f "$D.old/yours"

echo "A release that does not match its checksum"
setup changed "$(printf '%064d' 0)"
launch; status=$?
check "fails" test "$status" -ne 0
check "says why" has "$W/out" "does not match its checksum"
check "unpacks and runs nothing" bash -c "test ! -e '$D' && ! grep -q 'release install ran' '$W/out'"
check "leaves no work folder" test -z "$(find "$H/.local/share/ondara" -maxdepth 1 -name '.ondara-download.*' 2>/dev/null)"

echo "A release the launcher has no checksum for"
setup unknown "$SHA"
REF=9.9.8 launch; status=$?
check "fails" test "$status" -ne 0
check "says why" has "$W/out" "no checksum for Ondara 9.9.8"
check "downloads nothing" test ! -s "$WORK/log"

echo "The launcher as shipped"
setup shipped "$SHA"
cp "$ROOT/install.sh" "$W/launcher/install.sh"
REF=0.0.0 launch; status=$?
check "does not install a version outside its table" bash -c "test $status -ne 0 && grep -q 'no checksum' '$W/out'"

echo "A folder that is not the installer's"
setup stranger "$SHA"
mkdir -p "$D"; touch "$D/yours" "$D/.ondara-source"
launch; status=$?
check "is refused, even with an empty marker" bash -c "test $status -ne 0 && grep -q \"isn't a copy this installer made\" '$W/out'"
check "and left alone" test -f "$D/yours"
rm -rf "$D"; mkdir -p "$W/elsewhere"; touch "$W/elsewhere/yours"
printf 'tmac2k/ondara-macos source v1\n' >"$W/elsewhere/.ondara-source"; ln -s "$W/elsewhere" "$D"
launch; status=$?
check "a link to a marked folder is refused too" bash -c "test $status -ne 0 && test -L '$D' && test -f '$W/elsewhere/yours'"

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
((FAIL == 0))
