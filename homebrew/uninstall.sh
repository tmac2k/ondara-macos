#!/bin/bash
# Removes the Homebrew that Ondara's installer put on this Mac, with Homebrew's
# own uninstaller, and the PATH block it added to ~/.zprofile. When Homebrew's
# installer added the Xcode Command Line Tools for it, they go too. A Homebrew
# that was here before Ondara is never touched, and neither is one you have
# installed your own packages with since: it stays, with its PATH block, and
# only Ondara's record of it goes. Run it after Ondara's other parts, which
# use Homebrew to remove what they installed. It asks for your password.
#
# Usage: ./uninstall.sh [--dry-run]
#   --dry-run   show what would change without touching anything
#
# Runs on the Bash 3.2 that ships with macOS.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/homebrew.sh"
DRY_RUN=0

case "${1:-}" in
    "") ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
esac

run() { if ((DRY_RUN)); then echo "    would run: $*"; else "$@"; fi; }

if [[ ! -s "$HOMEBREW_RECORD" ]]; then
    echo "  =  no homebrew installed"
    exit 0
fi

prefix="$(hb_recorded prefix || true)"
zprofile="$(hb_recorded zprofile || true)"
brew=""
# The record is only a file: a prefix Homebrew's installer does not use is not acted on.
if [[ -n "$prefix" ]] && ! hb_prefix_known "$prefix"; then
    echo "  !  The recorded Homebrew prefix ($prefix) is not one Homebrew installs to. Left Homebrew and its install record in place." >&2
    exit 1
fi
# Likewise a recorded shell file that is not a .zprofile in your home folder.
case "$zprofile" in
    "$HOME"/*/../*|"$HOME"/*/./*) zprofile="" ;;
    "$HOME"/.zprofile|"$HOME"/*/.zprofile) ;;
    *) zprofile="" ;;
esac
[[ -n "$prefix" && -x "$prefix/bin/brew" ]] && brew="$prefix/bin/brew"
if [[ -z "$prefix" || ( -z "$brew" && ( -e "$prefix" || -L "$prefix" ) ) ]]; then
    echo "  !  Could not locate the recorded Homebrew executable. Left Homebrew and its install record in place." >&2
    exit 1
fi

# Ondara's block out of ~/.zprofile, and the blank line before it; a file Ondara
# made and nothing else is in goes.
remove_block() {
    local file="$1" target tmp
    hb_has_block "$file" || return 0
    echo "  -  Ondara's Homebrew block in $(short_path "$file")"
    ((DRY_RUN)) && return 0
    # Written where a link points, next to it, with the file's own mode.
    target="$(hb_real_path "$file")"
    tmp="$(mktemp "$(dirname "$target")/.zprofile.ondara.XXXXXX")" || return 1
    cp -p "$target" "$tmp" || { rm -f -- "$tmp"; return 1; }
    awk -v b="$HOMEBREW_BEGIN" -v e="$HOMEBREW_END" '
        $0 == b { skip = 1; held = ""; next }
        skip { if ($0 == e) skip = 0; next }
        /^$/ { held = held $0 "\n"; next }
        { printf "%s", held; held = ""; print }
        END { printf "%s", held }' "$target" >"$tmp" && mv -f "$tmp" "$target" || { rm -f -- "$tmp"; return 1; }
    if [[ -n "$(hb_recorded zprofile-created || true)" && -z "$(tr -d '[:space:]' <"$file")" ]]; then
        echo "  -  $(short_path "$file") (Ondara made it, and nothing else is in it)"
        rm -f -- "$file"
    fi
}

# Your password, once, for Homebrew's uninstaller and the Command Line Tools.
need_sudo() {
    ((DRY_RUN)) && return 0
    "$SUDO" -n true 2>/dev/null && return 0
    if ! { : </dev/tty; } 2>/dev/null; then
        echo "  !  removing Homebrew asks for your password: run this in a terminal" >&2
        return 1
    fi
    echo "  Removing Homebrew needs your Mac password: its folder, and the Command Line"
    echo "  Tools when it added them, are in system folders only an administrator can change."
    "$SUDO" -v -p "  Password for $(id -un): " </dev/tty
}

if [[ -n "$brew" ]]; then
    if ! left="$(hb_packages "$brew")"; then
        echo "  !  Could not inventory Homebrew packages. Left Homebrew and its install record in place." >&2
        exit 1
    fi
    others="$(hb_other_packages "$left")"
    # In a dry run Ondara's own packages are still there; the parts before this one remove them.
    if ((DRY_RUN)); then left="$others"; fi
    if [[ -n "$left" ]]; then
        list="$(printf '%s\n' "$left" | paste -sd, - | sed 's/,/, /g')"
        if [[ -z "$others" ]]; then
            # Only Ondara's are left: a part that was not selected, or one that could not remove them.
            echo "  =  Homebrew left in place: Ondara's $list is still installed with it"
            printf '\n  Still needs you:\n'
            printf '  1. Homebrew was left in place too, since Ondara'\''s %s still uses it. Running %s again once %s can go (from Terminal, say) removes both.\n' "$list" "${ONDARA_UNINSTALL_CMD:-./uninstall.sh}" "$list"
            exit 0
        fi
        list="$(printf '%s\n' "$others" | paste -sd, - | sed 's/,/, /g')"
        echo "  =  Homebrew stays: you installed $list with it (its PATH block stays too)"
        run rm -f -- "$HOMEBREW_RECORD"
        run rmdir "$STATE_DIR" 2>/dev/null || true
        ((DRY_RUN)) && echo "Dry run: nothing was changed."
        exit 0
    fi
fi

clt="$(hb_recorded clt || true)"
keep_alive=""
asked_sudo=0
WORK=""
cleanup() {
    if [[ -n "$keep_alive" ]]; then { kill "$keep_alive"; wait "$keep_alive"; } 2>/dev/null || true; fi
    ((asked_sudo == 0)) || hb_forget_sudo
    [[ -z "$WORK" ]] || rm -rf -- "$WORK"
}
trap cleanup EXIT
if ((DRY_RUN == 0)) && [[ -n "$brew" ]]; then
    WORK="$(mktemp -d "${TMPDIR:-/tmp}/ondara-homebrew.XXXXXX")"
    hb_download_script "$HOMEBREW_UNINSTALL_URL" "$HOMEBREW_UNINSTALL_SHA256" "$WORK/uninstall.sh" || exit 1
fi
if [[ -n "$brew" || ( "$clt" == added && -d "$CLT_DIR" ) ]]; then
    need_sudo || exit 1
    if ((DRY_RUN == 0)); then
        asked_sudo=1
        ( while kill -0 "$$" 2>/dev/null; do "$SUDO" -n true 2>/dev/null; sleep 30; done ) &
        keep_alive=$!
    fi
fi

failed=0
if [[ -n "$brew" ]]; then
    echo "  -  Homebrew in $prefix (Homebrew's own uninstaller)"
    if ((DRY_RUN == 0)); then
        NONINTERACTIVE=1 /bin/bash "$WORK/uninstall.sh" --force --path="$prefix" || failed=1
    fi
    if ((DRY_RUN == 0)) && [[ -x "$prefix/bin/brew" ]]; then
        echo "  !  Homebrew is still in $prefix; see above" >&2
        failed=1
    fi
else
    echo "  =  Homebrew (already removed)"
fi

if ((failed == 0)); then
    if [[ "$clt" == added && -d "$CLT_DIR" ]]; then
        echo "  -  Xcode Command Line Tools (Homebrew's installer added them for Ondara)"
        run "$SUDO" /bin/rm -rf -- "$CLT_DIR"
        run "$SUDO" /usr/bin/xcode-select --reset 2>/dev/null || true
    fi
    for file in "$zprofile" "$HOMEBREW_ZPROFILE"; do [[ -z "$file" ]] || remove_block "$file"; done
    run rm -f -- "$HOMEBREW_RECORD"
    run rmdir "$STATE_DIR" 2>/dev/null || true
fi

((DRY_RUN)) && echo "Dry run: nothing was changed."
exit "$failed"
