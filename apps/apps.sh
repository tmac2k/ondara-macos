# Shared by install.sh and uninstall.sh, and the top-level install.sh: which
# apps Ondara installs, how to tell one is already there, and the record of
# what Ondara installed.

# One app per line: <key>|<cask or formula>|<Homebrew name>|<what tells it is
# installed: an app bundle for a cask, a command for a formula>.
# The key is what --only takes.
APPS=(
    "ghostty|cask|ghostty|Ghostty.app"
    "moonlight|cask|moonlight|Moonlight.app"
    "neovim|formula|neovim|nvim"
    "btop|formula|btop|btop"
    "htop|formula|htop|htop"
    "firefox|cask|firefox|Firefox.app"
)

# Where macOS apps live. ONDARA_APP_DIRS (colon-separated) overrides it for testing.
if [[ -n "${ONDARA_APP_DIRS:-}" ]]; then
    IFS=: read -r -a APP_DIRS <<<"$ONDARA_APP_DIRS"
else
    APP_DIRS=(/Applications "$HOME/Applications")
fi

# One line per app Ondara installed: <cask or formula>|<Homebrew name>.
STATE_DIR="${ONDARA_STATE_DIR:-$HOME/Library/Application Support/ondara}"
APPS_MANIFEST="$STATE_DIR/apps-installed.txt"

# Makes the record folder, for you only.
state_dir() { mkdir -p "$STATE_DIR" && chmod 700 "$STATE_DIR"; }

# The records are only files, so what they name is checked before it is acted
# on: a Homebrew name that cannot pass for an option, and a full path with no
# . or .. in it.
brew_name_ok() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9@+._/-]*$ ]]; }
plain_path() {
    case "$1" in /*) ;; *) return 1 ;; esac
    case "$1/" in */./*|*/../*) return 1 ;; esac
}

app_field() { # <entry> <1-4>
    printf '%s' "$1" | cut -d'|' -f"$2"
}

app_keys() {
    local entry keys=""
    for entry in "${APPS[@]}"; do keys="$keys,${entry%%|*}"; done
    printf '%s' "${keys#,}"
}

app_entry() { # <key>, or <kind> <name>
    local entry
    for entry in "${APPS[@]}"; do
        if [[ $# -eq 1 && "${entry%%|*}" == "$1" ]] ||
           [[ $# -eq 2 && "$(app_field "$entry" 2)|$(app_field "$entry" 3)" == "$1|$2" ]]; then
            printf '%s' "$entry"; return 0
        fi
    done
    return 1
}

# Where an app bundle is installed, or nothing.
app_path() {
    local dir
    for dir in ${APP_DIRS[@]+"${APP_DIRS[@]}"}; do
        [[ -d "$dir/$1" ]] && { printf '%s' "$dir/$1"; return 0; }
    done
    return 1
}

# Whether an app is on this Mac however it got there, without asking Homebrew
# (quick enough for the checklist).
app_present() {
    local entry="$1" check
    check="$(app_field "$entry" 4)"
    if [[ "$(app_field "$entry" 2)" == cask ]]; then app_path "$check" >/dev/null
    else command -v "$check" >/dev/null 2>&1; fi
}

# Homebrew, even when this shell's PATH lacks it: PATH, HOMEBREW_PREFIX, then
# the Apple silicon and Intel locations. ONDARA_BREW replaces the search
# (empty: no Homebrew), for tests.
find_brew() {
    local path
    if [[ -n "${ONDARA_BREW+set}" ]]; then
        [[ -n "$ONDARA_BREW" && -x "$ONDARA_BREW" ]] && { printf '%s' "$ONDARA_BREW"; return 0; }
        return 1
    fi
    for path in "$(command -v brew 2>/dev/null)" "${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/bin/brew}" /opt/homebrew/bin/brew /usr/local/bin/brew; do
        [[ -n "$path" && -x "$path" ]] && { printf '%s' "$path"; return 0; }
    done
    return 1
}

# --- stopping apps before they are removed -----------------------------------

# The bundle id of the app this script runs inside (the terminal it was started
# from), or nothing: macOS hands it down as __CFBundleIdentifier, and the
# process tree says it too.
host_bundle_id() {
    local pid=$$ comm next
    if [[ -n "${__CFBundleIdentifier:-}" ]]; then printf '%s' "$__CFBundleIdentifier"; return 0; fi
    while [[ "$pid" =~ ^[0-9]+$ ]] && ((pid > 1)); do
        comm="$(ps -o comm= -p "$pid" 2>/dev/null)" || return 1
        if [[ "$comm" == *.app/Contents/MacOS/* ]]; then
            defaults read "${comm%%.app/Contents/MacOS/*}.app/Contents/Info.plist" CFBundleIdentifier 2>/dev/null
            return
        fi
        next="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')"
        [[ "$next" != "$pid" ]] || return 1
        pid="$next"
    done
    return 1
}

app_bundle_id() { defaults read "$1/Contents/Info.plist" CFBundleIdentifier 2>/dev/null; }

valid_bundle_id() { [[ "$1" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]]; }

# Whether this script runs inside the app at <path>: quitting it would end the script.
runs_inside() { # <app path>
    local id host
    id="$(app_bundle_id "$1")" && host="$(host_bundle_id)" && [[ -n "$id" && "$id" == "$host" ]]
}

# Your processes that run from an app's bundle, by the executable's own path
# (not by a pattern, which would also match a command that only names the app).
app_pids() { # <app path>
    ps -xo pid=,comm= 2>/dev/null | awk -v p="$1/Contents/MacOS/" \
        '{ pid = $1; sub(/^ *[0-9]+ /, ""); if (index($0, p) == 1) print pid }'
}
app_running() { [[ -n "$(app_pids "$1")" ]]; }
app_signal() { # <signal> <app path>
    local pids
    pids="$(app_pids "$2")"
    # shellcheck disable=SC2086
    [[ -z "$pids" ]] || kill "-$1" $pids 2>/dev/null || true
}

# Quits a running app the way you would (it can save its state), waits for it,
# and stops it when it does not quit in time. The app this script runs in is
# left running. Returns 1 when the app is still running. DRY_RUN=1 only says so.
stop_app() { # <app path> [seconds to wait]
    local app="$1" wait="${2:-10}" name id i
    name="$(basename "$app" .app)"
    app_running "$app" || return 0
    if runs_inside "$app"; then
        echo "  =  $name stays open: this uninstaller runs in it"
        return 1
    fi
    echo "  ■  quitting $name"
    ((${DRY_RUN:-0} == 0)) || return 0
    if id="$(app_bundle_id "$app")" && valid_bundle_id "$id"; then
        /usr/bin/osascript -e 'on run argv' -e 'set bundleID to item 1 of argv' \
            -e 'tell application id bundleID to quit' -e 'end run' "$id" >/dev/null 2>&1 || true
    fi
    for ((i=0; i<wait*4; i++)); do app_running "$app" || return 0; sleep 0.25; done
    echo "  ■  $name did not quit in ${wait}s; stopping it"
    app_signal TERM "$app"
    for ((i=0; i<20; i++)); do app_running "$app" || return 0; sleep 0.25; done
    app_signal KILL "$app"
    sleep 0.5
    app_running "$app" || return 0
    echo "  !  could not stop $name" >&2
    return 1
}

# Stops a command-line program by name (btop, htop).
stop_command() { # <command>
    pgrep -xq "$1" 2>/dev/null || return 0
    echo "  ■  stopping $1"
    ((${DRY_RUN:-0} == 0)) || return 0
    pkill -x "$1" 2>/dev/null || true
}
