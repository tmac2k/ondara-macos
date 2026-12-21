#!/bin/bash
# Checks install.sh's no-admin mode in a throwaway HOME, with a stand-in brew,
# id, and component installers that only log how they were called. Nothing is
# installed on this Mac and nothing is downloaded.
#
# Usage: scripts/tests/no-admin.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ondara-no-admin-test.XXXXXX")"
trap '[[ -n "${KEEP:-}" ]] || { chmod -R u+w "$WORK"; rm -rf "$WORK"; }' EXIT
PASS=0
FAIL=0

check() {
    local what="$1"; shift
    if "$@"; then PASS=$((PASS + 1)); printf '  ✓ %s\n' "$what"
    else FAIL=$((FAIL + 1)); printf '  ✗ %s\n' "$what"; fi
}
has() { grep -qF -- "$2" "$1" 2>/dev/null; }
lacks() { ! has "$1" "$2"; }

# The real install.sh and the lists it reads, with logging component installers.
REPO="$WORK/repo"
mkdir -p "$REPO/lib" "$REPO/themes/themes" "$REPO/themes/templates" "$WORK/bin"
cp "$ROOT/install.sh" "$ROOT/VERSION" "$REPO/"
cp "$ROOT/lib/"*.sh "$REPO/lib/"
echo 'version=1.0.0' >"$REPO/themes.lock"
echo '1.0.0' >"$REPO/themes/VERSION"
for c in homebrew ondara-menu dotfiles apps neovim moonlight-mouse omniwm ondara-theme-manager developer; do
    mkdir -p "$REPO/$c"
    cat >"$REPO/$c/install.sh" <<EOS
#!/bin/bash
echo "$c \$* | brew=\${ONDARA_BREW-unset} | opts=\${HOMEBREW_CASK_OPTS:-}" >>"\$ONDARA_TEST_LOG"
EOS
    chmod +x "$REPO/$c/install.sh"
done
cp "$ROOT/apps/apps.sh" "$REPO/apps/"
cp "$ROOT/developer/dev.sh" "$REPO/developer/"
cp "$ROOT/neovim/neovim.sh" "$REPO/neovim/"; cp -R "$ROOT/neovim/config" "$REPO/neovim/"
cp "$ROOT/homebrew/homebrew.sh" "$REPO/homebrew/"
cp -R "$ROOT/omniwm/bin" "$ROOT/omniwm/shell" "$REPO/omniwm/"
# Whatever this Mac is and has: OmniWM runs here and isn't installed.
{ cat "$ROOT/omniwm/omniwm.sh"; printf '\nomniwm_supported() { true; }\nomniwm_app() { return 1; }\n'; } >"$REPO/omniwm/omniwm.sh"

cat >"$WORK/bin/id" <<'EOS'
#!/bin/bash
[[ "$*" == -Gn ]] || exec /usr/bin/id "$@"
echo "${TEST_GROUPS:-staff everyone}"
EOS
chmod +x "$WORK/bin/id"

# A fresh HOME, and with "brew" a stand-in Homebrew.
setup() {
    W="$WORK/$1"
    mkdir -p "$W/home dir" "$W/prefix/bin" "$W/prefix/Cellar" "$W/prefix/Caskroom"
    printf '#!/bin/bash\nexit 0\n' >"$W/prefix/bin/brew"; chmod +x "$W/prefix/bin/brew"
    export HOME="$W/home dir" ONDARA_STATE_DIR="$W/state" ONDARA_APP_DIRS="$W/apps" ONDARA_EXTRA_PATH=""
    export ONDARA_JAVA_HOME="$W/none" ONDARA_STARSHIP_SEARCH="" ONDARA_TEST_LOG="$W/log" PATH="$WORK/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    unset HOMEBREW_CASK_OPTS TEST_GROUPS
    export ONDARA_BREW=""
    [[ "${2:-}" != brew ]] || export ONDARA_BREW="$W/prefix/bin/brew"
    : >"$W/log"
}
run() { "$REPO/install.sh" "$@" >"$W/out" 2>&1 </dev/null; status=$?; }

echo "Not an administrator, no Homebrew"
setup none
run --only core,developer,gaming,other
check "it succeeds" test "$status" -eq 0
check "it does not run the Homebrew step" lacks "$W/log" "homebrew "
check "it installs Ondara Menu" has "$W/log" "ondara-menu --only app"
check "it installs the themes" has "$W/log" "ondara-theme-manager --only themes"
check "it installs the configs" has "$W/log" "dotfiles --only ghostty,editors"
check "Starship comes from its own release" has "$W/log" "developer --only starship --starship-binary --yes"
check "no Homebrew apps are tried" lacks "$W/log" "apps "
check "no OmniWM, logo, or volume icon" lacks "$W/log" "omniwm "
check "no Neovim IDE" lacks "$W/log" "neovim "
check "no LinearMouse" lacks "$W/log" "moonlight-mouse"
check "it lists what it skipped" has "$W/out" "Skipped, as they need an administrator"
check "  Homebrew" has "$W/out" "Homebrew, OmniWM"
check "  and Firefox" has "$W/out" "Firefox"

echo "A logo for an OmniWM that can't be installed"
setup logo
run --only core --logo ondara
check "it is not installed" lacks "$W/log" "omniwm "
check "it is listed as skipped" has "$W/out" "Menu bar logo"
check "it succeeds" test "$status" -eq 0

echo "Only things that need an administrator"
setup other
run --only other
check "it changes nothing" test ! -s "$W/log"
check "it says what it skipped" has "$W/out" "Firefox"
check "it succeeds" test "$status" -eq 0

echo "Not an administrator, a Homebrew of its own"
setup own brew
run --only core,developer,gaming
check "it succeeds" test "$status" -eq 0
check "it installs the apps" has "$W/log" "apps --only ghostty,btop,htop,neovim,moonlight"
check "it installs OmniWM" has "$W/log" "omniwm --only omniwm"
check "apps go in ~/Applications, quoted for Homebrew" has "$W/log" "opts=--appdir=$W/home\\ dir/Applications"
check "it skips Java and Rancher Desktop" has "$W/log" "developer --only starship,node,vscode "
check "  and says so" has "$W/out" "Java 25 (Temurin JDK), Rancher Desktop"

echo "Another account's Homebrew"
setup theirs brew
chmod 555 "$W/prefix/bin" "$W/prefix/Cellar" "$W/prefix/Caskroom"
run --only core
check "it succeeds" test "$status" -eq 0
check "it is not used" lacks "$W/log" "apps "
check "the steps don't see it" has "$W/log" "developer --only starship --starship-binary --yes | brew= |"

echo "A folder for apps of your own"
setup opts brew
HOMEBREW_CASK_OPTS="--no-quarantine --appdir=/elsewhere" run --only core
check "it stays" has "$W/log" "opts=--no-quarantine --appdir=/elsewhere"
HOMEBREW_CASK_OPTS="--no-quarantine" run --only core
check "other options stay too" has "$W/log" "opts=--no-quarantine --appdir=$W/home\\ dir/Applications"

echo "An administrator"
setup admin
export TEST_GROUPS="staff admin"
run --only core,developer
check "Homebrew installs as before" has "$W/log" "homebrew "
check "apps go where Homebrew puts them" lacks "$W/log" "--appdir"
check "Java and Rancher Desktop are not skipped" has "$W/log" "developer --only starship,node,java,rancher,vscode --yes |"
check "nothing is skipped" lacks "$W/out" "Skipped"
: >"$W/log"
run --no-admin --only core
check "--no-admin skips Homebrew" lacks "$W/log" "homebrew "
check "  and still installs the rest" has "$W/log" "ondara-menu --only app"

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
((FAIL == 0))
