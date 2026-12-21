# Shared by neovim/install.sh and uninstall.sh, and the top-level install.sh:
# Ondara's Neovim setup (LazyVim for Java, JavaScript and TypeScript, Node,
# and AWS), the tools it needs from Homebrew, and the record of what Ondara did.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/developer/dev.sh"

NVIM_SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/config"
# Neovim's config folder. ONDARA_NVIM_CONFIG replaces it, for tests.
NVIM_CONFIG="${ONDARA_NVIM_CONFIG:-$HOME/.config/nvim}"

# One item per line: <key>|<label>. The key is what --only takes.
NVIM_ITEMS=(
    "ide|Neovim IDE (LazyVim)"
)

# The files Ondara places, relative to NVIM_CONFIG and to config/ here.
NVIM_FILES=(init.lua lua/config/lazy.lua lua/plugins/ondara-aws.lua ondara-lock.json)
# What would get in the way of Ondara's config: another config's entry
# point, its modules, and its plugin records. The first install sets these
# aside next to themselves; uninstall.sh puts them back. Other files in the
# folder stay where they are (plugin/, colors/, after/, ftplugin/ load with
# Ondara's config too).
NVIM_ASIDE=(init.lua init.vim lua lazy-lock.json lazyvim.json)
# What Neovim writes into the folder while it runs Ondara's config.
NVIM_RUNTIME=(lazy-lock.json lazyvim.json)
# Older installs could turn on GitHub Copilot and Claude Code in Neovim; this
# file switched them on. Ondara no longer installs AI tools, so install.sh and
# uninstall.sh remove it (see nvim_drop_ai).
NVIM_AI_FILE="$NVIM_CONFIG/ondara-ai.lua"

# What LazyVim needs from Homebrew: <formula>|<command it provides>.
# ripgrep and fd for searching, tree-sitter's CLI to build syntax parsers
# (with the Command Line Tools' compiler, which Homebrew brings), and lazygit
# for LazyVim's Git screen (Space g g).
NVIM_DEPS=("ripgrep|rg" "fd|fd" "tree-sitter-cli|tree-sitter" "lazygit|lazygit")

# One line per thing Ondara did: file|<path>|<SHA-256 of the copy placed>,
# aside|<path>|<where it was set aside>, dir|<folder Ondara made>,
# and formula|<name> and cask|<name> (installed with Homebrew). Records from
# older installs can also hold enabled|copilot and enabled|claude (dropped by
# nvim_drop_ai) and cask|claude-code (kept, so uninstall.sh still removes it).
NVIM_MANIFEST="$STATE_DIR/neovim-installed.txt"

nvim_keys() {
    local entry keys=""
    for entry in "${NVIM_ITEMS[@]}"; do keys="$keys,${entry%%|*}"; done
    printf '%s' "${keys#,}"
}
nvim_known() { [[ ",$(nvim_keys)," == *",$1,"* ]]; }

nvim_recorded() { [[ -f "$NVIM_MANIFEST" ]] && grep -qxF "$1" "$NVIM_MANIFEST"; }
# Whether Ondara's config files were placed (and not removed since).
nvim_config_recorded() { [[ -f "$NVIM_MANIFEST" ]] && grep -q '^file|' "$NVIM_MANIFEST"; }

# The record is only a file, so a path in it is checked before it is acted on:
# a full path inside Neovim's config folder with no . or .. in it.
nvim_path_ok() { plain_path "$1" && [[ "$1" == "$NVIM_CONFIG"/* ]]; }
# A set-aside copy: next to what it was, as nvim_backup_path names one.
nvim_backup_ok() { [[ "$2" == "$1".bak.* && "${2#"$1".bak.}" != */* ]]; }

nvim_sha() { shasum -a 256 "$1" | cut -d' ' -f1; }

# The checksum recorded for a placed file, or nothing.
nvim_recorded_sha() {
    [[ -f "$NVIM_MANIFEST" ]] || return 0
    awk -F'|' -v p="$1" '$1 == "file" && $2 == p { print $3; exit }' "$NVIM_MANIFEST"
}

# A backup path next to $1 that does not exist yet.
nvim_backup_path() {
    local stamp path n=2
    stamp="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
    path="$1.bak.$stamp"
    while [[ -e "$path" || -L "$path" ]]; do path="$1.bak.$stamp-$n"; n=$((n+1)); done
    printf '%s' "$path"
}

# Whether Ondara's config files are in place, as this checkout has them.
nvim_config_current() {
    local f
    for f in "${NVIM_FILES[@]}"; do
        [[ -f "$NVIM_CONFIG/$f" && ! -L "$NVIM_CONFIG/$f" ]] && cmp -s "$NVIM_SOURCE/$f" "$NVIM_CONFIG/$f" || return 1
    done
}

# The Homebrew formulae LazyVim needs that are not on this Mac, one per line.
nvim_deps_missing() {
    local entry
    for entry in "${NVIM_DEPS[@]}"; do
        dev_command "${entry#*|}" >/dev/null || printf '%s\n' "${entry%%|*}"
    done
}

# Whether an item is set up with nothing left to do (quick enough for the checklist).
nvim_present() {
    case "$1" in
        ide) nvim_config_current && [[ -z "$(nvim_deps_missing)" ]] ;;
        *) return 1 ;;
    esac
}

# Whether installing an item needs Homebrew for something not here yet.
nvim_needs_brew() {
    case "$1" in
        ide) [[ -n "$(nvim_deps_missing)" ]] ;;
        *) return 1 ;;
    esac
}

# Turns off the AI tools an older install switched on: removes ondara-ai.lua
# and the enabled|copilot and enabled|claude records. A Claude Code that
# Ondara installed stays installed (its cask| record stays, so uninstall.sh
# still removes it). Respects DRY_RUN; prints what it does.
nvim_drop_ai() {
    local had=0
    [[ -e "$NVIM_AI_FILE" || -L "$NVIM_AI_FILE" ]] && had=1
    nvim_recorded "enabled|copilot" && had=1
    nvim_recorded "enabled|claude" && had=1
    ((had)) || return 0
    echo "  -  GitHub Copilot and Claude Code in Neovim (Ondara no longer sets up AI tools)"
    ((${DRY_RUN:-0} == 0)) || { echo "    would run: rm -f $NVIM_AI_FILE"; return 0; }
    rm -f -- "$NVIM_AI_FILE"
    if [[ -f "$NVIM_MANIFEST" ]]; then
        grep -vxE 'enabled\|(copilot|claude)' "$NVIM_MANIFEST" >"$NVIM_MANIFEST.tmp" || true
        mv -f "$NVIM_MANIFEST.tmp" "$NVIM_MANIFEST"
    fi
}

# Whether another Neovim config is there, which the first install sets aside.
nvim_other_config() {
    local entry
    nvim_config_recorded && return 1
    [[ ! -L "$NVIM_CONFIG" ]] || return 1
    for entry in "${NVIM_ASIDE[@]}"; do
        [[ -e "$NVIM_CONFIG/$entry" || -L "$NVIM_CONFIG/$entry" ]] && return 0
    done
    return 1
}
