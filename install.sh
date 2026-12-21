#!/bin/bash
# Installs Ondara. Pick what to set up by category, or go through every item
# under Advanced; nothing is installed until you confirm the review.
#   Ondara Core   Homebrew (when it is not here yet), Ondara Menu and its
#                 font, OmniWM (with a choice of menu bar logo and a speaker
#                 icon for volume), Ghostty, btop, htop, the Starship prompt,
#                 and the theme manager with its themes
#                                                             (on by default)
#   Developer     Neovim, Ondara's Vim and Neovim settings, and Neovim set
#                 up as an IDE for Java, JavaScript/TypeScript, Node, and AWS
#                 (LazyVim); Node.js, Java 25, Rancher Desktop, and VS Code in
#                 the theme's colors
#   Gaming        Moonlight, and a Windows-style mouse in it (LinearMouse)
#   Other         Firefox
# Each component's own installer does the work: homebrew/, ondara-menu/, omniwm/,
# dotfiles/, apps/, neovim/, moonlight-mouse/, ondara-theme-manager/, developer/. The
# themes come from ondara-themes (themes/). Remove everything again with ./uninstall.sh.
#
# Usage: ./install.sh [--yes | --only LIST] [--logo WHICH] [--no-admin] | --version
#   --yes         ask nothing, and install Ondara Core
#   --only LIST   ask nothing, and install these categories, comma-separated:
#                 core, developer, gaming, other
#   --logo WHICH  OmniWM's menu bar logo: apple (macOS's own; the default)
#                 or ondara (Ondara's logo)
#   --no-admin    never ask for an administrator's password: apps go in
#                 ~/Applications, Starship comes from its own release when
#                 Homebrew can't be used, and what needs an administrator is
#                 skipped. On by itself for an account that isn't one.
#   --version     print the Ondara version (from VERSION) and exit
#
# Without a checkout (ONDARA_REF picks a release such as 0.1.1; the default
# is the latest, and there is no installing from a branch):
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tmac2k/ondara-macos/main/install.sh)"
# It downloads that release's source archive from GitHub, checks it against
# the SHA-256 this script holds for that release (a release it has none for is
# not installed), unpacks it to ~/.local/share/ondara/source, and runs this
# from there; that copy's uninstall.sh removes everything again. The themes
# come from the release pinned in themes.lock, checked against its SHA-256
# (lib/themes.sh).
#
# Runs on the Bash 3.2 that ships with macOS.
set -euo pipefail

# Run from curl rather than a checkout: there is nothing next to this script,
# so download a release and run the install.sh in it.
# Everything happens in this function, called right after it, so a download
# of this script cut off partway runs nothing.
ondara_fetch_and_run() {
    local repo="tmac2k/ondara-macos" ref="${ONDARA_REF:-}" latest url work dir short sha actual tty=/dev/stdin
    # Each release's source archive: "<version> <SHA-256>" (scripts/pin-release.sh adds a line).
    local releases='
0.1.0 a09efca52c88b985212865e1a655f7743bb6e9cbed164e06480e27963c67dff3
0.1.1 c397e431abe4f94c1a22dc66cfb9499d52226e1ce8b0cab551c03512f75bade2
'
    dir="${ONDARA_SOURCE_DIR:-$HOME/.local/share/ondara/source}"; dir="${dir%/}"
    fail() { [[ -z "${work:-}" ]] || rm -rf -- "$work"; printf '\n  ✗ %s\n\n' "$*" >&2; exit 1; }
    # Whether a folder is a copy this installer made (as in uninstall.sh).
    managed() {
        [[ -d "$1" && ! -L "$1" && -O "$1" && ! -e "$1/.git" && ! -L "$1/.git" &&
           -f "$1/.ondara-source" && ! -L "$1/.ondara-source" && -O "$1/.ondara-source" ]] &&
            /usr/bin/grep -qxF 'tmac2k/ondara-macos source v1' "$1/.ondara-source"
    }
    [[ "$(uname -s)" == Darwin ]] || fail "Ondara is for macOS."
    ((EUID != 0)) || fail "run this as your own user, not with sudo."
    case "$dir" in /*) ;; *) fail "ONDARA_SOURCE_DIR must be an absolute path." ;; esac
    case "$dir/" in "$HOME/"|//|*/./*|*/../*) fail "ONDARA_SOURCE_DIR cannot be $dir." ;; esac
    [[ ! -e "$dir/.git" ]] || fail "$dir is a git checkout; run its ./install.sh instead."
    if [[ -e "$dir" || -L "$dir" ]] && ! managed "$dir"; then
        fail "$dir is there but isn't a copy this installer made; move it away first."
    fi
    if [[ -z "$ref" ]]; then
        # The latest release redirects to its tag; without one, to the releases page.
        latest="$(/usr/bin/curl -q -fsSLI --proto '=https' --proto-redir '=https' -o /dev/null -w '%{url_effective}' \
            "https://github.com/$repo/releases/latest" 2>/dev/null || true)"
        case "$latest" in
            */releases/tag/*) ref="${latest##*/releases/tag/}" ;;
            *) fail "could not find an Ondara release to install (offline, or none published yet)." ;;
        esac
    fi
    # Releases only: a version tag, never a branch.
    [[ "$ref" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "ONDARA_REF must be a released version, such as 0.1.1 (got $ref)."
    ref="v${ref#v}"
    # Fails closed: a release this installer has no checksum for is not installed.
    sha="$(printf '%s\n' "$releases" | /usr/bin/awk -v v="${ref#v}" '$1 == v { print $2; exit }')"
    [[ "$sha" =~ ^[0-9a-f]{64}$ ]] ||
        fail "this installer has no checksum for Ondara ${ref#v}, so it was not downloaded. Fetch the installer again, or pick a release with ONDARA_REF."
    url="https://github.com/$repo/archive/refs/tags/$ref.tar.gz"
    printf '\n  Downloading Ondara %s...\n' "${ref#v}"
    mkdir -p "$(dirname "$dir")"
    work="$(mktemp -d "$(dirname "$dir")/.ondara-download.XXXXXX")" || fail "could not make a folder next to $dir."
    mkdir "$work/unpacked"
    /usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o "$work/release.tar.gz" "$url" ||
        fail "could not download Ondara $ref from $url"
    # Checked before anything in it is unpacked or run.
    actual="$(/usr/bin/shasum -a 256 "$work/release.tar.gz")" || fail "could not check the download of Ondara $ref."
    [[ "${actual%% *}" == "$sha" ]] ||
        fail "the download of Ondara $ref does not match its checksum (got ${actual%% *}); nothing was installed."
    /usr/bin/tar -xzf "$work/release.tar.gz" -C "$work/unpacked" --strip-components 1 ||
        fail "could not unpack Ondara $ref."
    [[ -f "$work/unpacked/install.sh" && -f "$work/unpacked/lib/tui.sh" &&
       "$(cat "$work/unpacked/VERSION" 2>/dev/null)" == "${ref#v}" ]] ||
        fail "the download of Ondara $ref is not complete."
    printf 'tmac2k/ondara-macos source v1\n' >"$work/unpacked/.ondara-source"
    # Replaces the copy an earlier install left, so its uninstall.sh matches what
    # is installed. The old copy waits in the work folder and comes back on failure.
    [[ ! -e "$dir" ]] || mv "$dir" "$work/old" || fail "could not replace $dir."
    if ! mv "$work/unpacked" "$dir"; then
        [[ ! -e "$work/old" ]] || mv "$work/old" "$dir" || true
        [[ -e "$work/old" ]] || fail "could not put Ondara in $dir."
        printf '\n  ✗ could not put Ondara in %s; the copy from before is in %s\n\n' "$dir" "$work/old" >&2; exit 1
    fi
    rm -rf -- "$work"; work=""
    short="$dir"; [[ "$dir" != "$HOME"/* ]] || short="~${dir#"$HOME"}"
    printf '  Ondara %s is in %s\n' "$(cat "$dir/VERSION")" "$short"
    export ONDARA_INSTALL_CMD="/bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/$repo/main/install.sh)\""
    export ONDARA_UNINSTALL_CMD="$short/uninstall.sh"
    # Piped to bash, stdin is this script: the menus read the terminal instead.
    if [[ ! -t 0 ]] && { : </dev/tty; } 2>/dev/null; then tty=/dev/tty; fi
    exec /bin/bash "$dir/install.sh" ${1+"$@"} <"$tty"
}
if [[ -z "${BASH_SOURCE[0]:-}" || ! -f "$(dirname "${BASH_SOURCE[0]}")/lib/tui.sh" ]]; then ondara_fetch_and_run ${1+"$@"}; fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ONDARA_INSTALL_CMD="${ONDARA_INSTALL_CMD:-./install.sh}" ONDARA_UNINSTALL_CMD="${ONDARA_UNINSTALL_CMD:-./uninstall.sh}"
ONDARA_VERSION="$(cat "$ROOT/VERSION")"
ASSUME_YES=0
ONLY_CATS=""
# 1 to install without an administrator's password (--no-admin).
NO_ADMIN=0
# The logo in OmniWM's menu bar, empty until chosen.
LOGO_CHOICE=""

source "$ROOT/lib/tui.sh"
source "$ROOT/lib/themes.sh"
source "$ROOT/apps/apps.sh"
source "$ROOT/developer/dev.sh"
source "$ROOT/neovim/neovim.sh"
source "$ROOT/homebrew/homebrew.sh"
OMNIWM_SOURCE_BIN="$ROOT/omniwm/bin"
source "$ROOT/omniwm/omniwm.sh"

CATS=("Ondara Core" Developer Gaming Other)
CAT_KEYS=(core developer gaming other)
CAT_BLURB=(
    "Homebrew, Ondara Menu, OmniWM, Ghostty, themes, Starship"
    "Neovim IDE, Node.js, Java 25, Rancher Desktop, VS Code"
    "Moonlight, with a Windows-style mouse in it"
    "Firefox"
)

while (($#)); do
    case "$1" in
        --yes|-y) ASSUME_YES=1 ;;
        --only)
            [[ -n "${2:-}" ]] || die "--only needs a list: core, developer, gaming, other"
            ONLY_CATS="$2"; ASSUME_YES=1; shift
            for key in ${ONLY_CATS//,/ }; do
                [[ "$key" != ai ]] || die "the ai category was removed: Ondara no longer installs AI tools"
                [[ " ${CAT_KEYS[*]} " == *" $key "* ]] || die "unknown category for --only: $key (known: ${CAT_KEYS[*]})"
            done
            ;;
        --logo)
            omniwm_logo_option_index "${2:-}" >/dev/null || die "--logo choices: ${OMNIWM_LOGO_OPTIONS[*]}"
            LOGO_CHOICE="$2"
            shift
            ;;
        --no-admin) NO_ADMIN=1 ;;
        --version|-v) echo "$ONDARA_VERSION"; exit 0 ;;
        -h|--help) sed -n '2,41p' "$ROOT/install.sh" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "unknown option: $1 (try --help)" ;;
    esac
    shift
done

[[ "$(uname -s)" == Darwin ]] || die "Ondara is for macOS."
((EUID != 0)) || die "run this as your own user, not with sudo."
# The themes (ondara-themes): the submodule in a clone, moved to the pinned
# commit if it's on another, else the pinned release.
ensure_themes || die "Ondara's themes (ondara-themes) aren't here. In a clone, run: git submodule update --init"

# --- without an administrator ----------------------------------------------------

is_admin || NO_ADMIN=1
# Why Homebrew can't be used in no-admin mode, or empty when it can.
NO_BREW_WHY=""
if ((NO_ADMIN)); then
    if ! brew="$(find_brew)"; then
        NO_BREW_WHY="needs an administrator to install Homebrew first (https://brew.sh)"
    elif ! hb_writable "$brew"; then
        NO_BREW_WHY="needs Homebrew, and this account can't write to the one in $(hb_prefix_of "$brew")"
        # Every step then goes without it, rather than failing partway.
        export ONDARA_BREW=""
    fi
    # Homebrew puts apps in /Applications, which only an administrator can
    # change. A folder you chose yourself stays.
    if [[ " ${HOMEBREW_CASK_OPTS:-}" != *" --appdir"* ]]; then
        # Homebrew splits this the way a shell does, so the path is quoted.
        HOMEBREW_CASK_OPTS="${HOMEBREW_CASK_OPTS:+$HOMEBREW_CASK_OPTS }--appdir=$(printf '%q' "$HOME/Applications")"
        export HOMEBREW_CASK_OPTS
    fi
fi

# --- the items -----------------------------------------------------------------

# One row per item: category | component | the component's --only key | label | detail.
# The components install in their own order (see install_selected), whatever the order here.
ITEMS=(
    "Ondara Core|homebrew|homebrew|Homebrew|the package manager the apps come from; asks for your password"
    "Ondara Core|ondara-menu|app|Ondara Menu|the launcher, in ~/Applications, and the ondara-menu command"
    "Ondara Core|ondara-menu|font|JetBrainsMono Nerd Font|for the launcher and VS Code's terminal; 7 MB from GitHub"
    "Ondara Core|ondara-menu|start|Start Ondara Menu|opens it now; it starts at login by default"
    "Ondara Core|omniwm|omniwm|OmniWM|window manager: scrolling and tiling, its border in the theme's colors, its own menu bar"
    "Ondara Core|omniwm|logo|Menu bar logo|Ondara's logo, or macOS's own, on OmniWM's Apple menu button"
    "Ondara Core|omniwm|volume|Volume icon only|OmniWM's menu bar shows the speaker icon without the percentage"
    "Ondara Core|apps|ghostty|Ghostty|terminal app, from Homebrew"
    "Ondara Core|dotfiles|ghostty|Ghostty config|~/.config/ghostty; a different file there is backed up"
    "Ondara Core|apps|btop|btop|system monitor, from Homebrew"
    "Ondara Core|apps|htop|htop|process viewer, from Homebrew"
    "Ondara Core|developer|starship|Starship prompt|zsh prompt in the theme's colors; a marked block in .zshrc"
    "Ondara Core|ondara-theme-manager|themes|Theme manager and themes|theme-set and 5 themes; Ghostty, OmniWM, and editors follow it"
    "Ondara Core|ondara-theme-manager|btop|btop follows the theme|btop's color theme follows Ondara's"
    "Ondara Core|ondara-theme-manager|desktop|Wallpaper and light/dark|each theme sets the desktop picture and light or dark mode"
    "Developer|apps|neovim|Neovim|the nvim editor, from Homebrew"
    "Developer|dotfiles|editors|Vim and Neovim settings|line numbers on; your vimrc and init.lua are left alone"
    "Developer|neovim|ide|Neovim IDE (LazyVim)|Java, JS/TS, Node, AWS; ripgrep, fd, tree-sitter, lazygit; a config there is set aside"
    "Developer|developer|node|Node.js|JavaScript runtime with npm, from Homebrew"
    "Developer|developer|java|Java 25 (Temurin JDK)|from Homebrew, into /Library/Java; asks for your password"
    "Developer|developer|rancher|Rancher Desktop|containers and Kubernetes: docker, nerdctl, kubectl"
    "Developer|developer|vscode|Visual Studio Code|editor from Homebrew; its colors follow the theme, Omarchy's too"
    "Gaming|apps|moonlight|Moonlight|game streaming client, from Homebrew"
    "Gaming|moonlight-mouse|linearmouse|Moonlight Mouse Optimization|in Moonlight only: no acceleration, Windows-style scrolling (LinearMouse)"
    "Other|apps|firefox|Firefox|web browser, from Homebrew"
)
ITEM_CAT=(); ITEM_COMPONENT=(); ITEM_KEY=(); ITEM_LABEL=(); ITEM_DETAIL=(); ITEM_ON=(); ITEM_PRESENT=(); ITEM_BLOCKED=()
for row in "${ITEMS[@]}"; do
    IFS='|' read -r cat component key label detail <<<"$row"
    for ((c=0; c<${#CATS[@]}; c++)); do [[ "${CATS[c]}" != "$cat" ]] || break; done
    ITEM_CAT+=("$c"); ITEM_COMPONENT+=("$component"); ITEM_KEY+=("$key")
    ITEM_LABEL+=("$label"); ITEM_DETAIL+=("$detail"); ITEM_ON+=(0); ITEM_PRESENT+=(0); ITEM_BLOCKED+=(0)
done
N=${#ITEM_KEY[@]}

# Both variants: the launcher's Nerd Font and the fixed-pitch Nerd Font Mono
# VS Code's integrated terminal uses.
font_installed() {
    local name
    for name in JetBrainsMonoNerdFont-Regular.ttf JetBrainsMonoNerdFontMono-Regular.ttf; do
        [[ -e "$HOME/Library/Fonts/$name" || -e "/Library/Fonts/$name" ]] || return 1
    done
}

# Items already on this Mac with nothing left to do. Picking their category
# leaves them off; Advanced can still turn them on.
for ((i=0; i<N; i++)); do
    present=0
    case "${ITEM_COMPONENT[i]}:${ITEM_KEY[i]}" in
        homebrew:homebrew)
            if find_brew >/dev/null; then present=1; fi
            ;;
        ondara-menu:font) font_installed && present=1 ;;
        omniwm:omniwm)
            if ! omniwm_supported; then present=1; ITEM_DETAIL[i]="not on this Mac: OmniWM $(omniwm_requirement)"
            elif omniwm_up_to_date; then present=1
            elif omniwm_app >/dev/null; then
                if omniwm_version_ok; then ITEM_DETAIL[i]="OmniWM is already installed; makes it Ondara's window manager"
                else ITEM_DETAIL[i]="OmniWM is older than $OMNIWM_MIN_VERSION; upgrades it if Ondara installed it"; fi
            fi
            ;;
        omniwm:logo)
            if ! omniwm_supported; then present=1; ITEM_DETAIL[i]="not on this Mac: OmniWM $(omniwm_requirement)"
            elif omniwm_logo_up_to_date "$(omniwm_logo_current)"; then present=1
            elif omniwm_widget_yours apple-menu; then
                ITEM_DETAIL[i]="your own apple-menu widget is in OmniWM's shell folder; it stays, so this does nothing"
            fi
            ;;
        omniwm:volume)
            if ! omniwm_supported; then present=1; ITEM_DETAIL[i]="not on this Mac: OmniWM $(omniwm_requirement)"
            elif omniwm_widget_up_to_date volume; then present=1
            elif omniwm_widget_yours volume; then
                ITEM_DETAIL[i]="your own volume widget is in OmniWM's shell folder; it stays, so this does nothing"
            fi
            ;;
        apps:*) app_present "$(app_entry "${ITEM_KEY[i]}")" && present=1 ;;
        developer:starship) dev_present starship && ITEM_DETAIL[i]="already installed; turns it on for zsh, in the theme's colors" ;;
        developer:*) dev_present "${ITEM_KEY[i]}" && present=1 ;;
        neovim:*) nvim_present "${ITEM_KEY[i]}" && present=1 ;;
    esac
    if ((present)); then
        ITEM_PRESENT[i]=1
        [[ "${ITEM_COMPONENT[i]}:${ITEM_DETAIL[i]}" == "omniwm:not on this Mac"* ]] || ITEM_DETAIL[i]="already installed"
    fi
done

# Whether an item installs something with Homebrew that is not here yet.
needs_brew() {
    ((ITEM_PRESENT[$1] == 0)) || return 1
    case "${ITEM_COMPONENT[$1]}:${ITEM_KEY[$1]}" in
        apps:*|developer:node|developer:java|developer:rancher|developer:vscode) return 0 ;;
        # Without an administrator it can come from its own release instead.
        developer:starship) [[ -z "$NO_BREW_WHY" ]] && ! dev_present starship ;;
        omniwm:omniwm) ! omniwm_app >/dev/null ;;
        moonlight-mouse:*) ! app_path LinearMouse.app >/dev/null ;;
        neovim:*) nvim_needs_brew "${ITEM_KEY[$1]}" ;;
        *) return 1 ;;
    esac
}
BREW_PATH="$(find_brew || true)"

# In no-admin mode, the items that can't be installed without an
# administrator. They stay off, and their detail says why.
block_item() { ITEM_BLOCKED[$1]=1; ITEM_PRESENT[$1]=0; ITEM_DETAIL[$1]="$2"; }
if ((NO_ADMIN)); then
    for ((i=0; i<N; i++)); do
        # Its logo and volume icon do nothing without OmniWM itself, even when
        # they are as they should be already.
        if [[ "${ITEM_COMPONENT[i]}" == omniwm && -n "$NO_BREW_WHY" ]] && omniwm_supported && ! omniwm_app >/dev/null; then
            block_item "$i" "$NO_BREW_WHY"; continue
        fi
        ((ITEM_PRESENT[i] == 0)) || continue
        case "${ITEM_COMPONENT[i]}:${ITEM_KEY[i]}" in
            homebrew:*) block_item "$i" "${NO_BREW_WHY/ to install Homebrew first/ to install it}" ;;
            developer:java) block_item "$i" "needs an administrator: it installs in /Library/Java" ;;
            developer:rancher) block_item "$i" "needs an administrator to set it up and to remove it" ;;
            *) if [[ -n "$NO_BREW_WHY" ]] && needs_brew "$i"; then block_item "$i" "$NO_BREW_WHY"; fi ;;
        esac
    done
fi

# --- choosing --------------------------------------------------------------------

# Turns a category on (its items that are not installed yet; all of them when
# every one is) or off.
set_category() {
    local c="$1" on="$2" i n=0
    for ((i=0; i<N; i++)); do
        ((ITEM_CAT[i] == c)) || continue
        if ((on && ITEM_PRESENT[i] == 0 && ITEM_BLOCKED[i] == 0)); then ITEM_ON[i]=1; n=$((n+1)); else ITEM_ON[i]=0; fi
    done
    ((on && n == 0)) || return 0
    for ((i=0; i<N; i++)); do ((ITEM_CAT[i] != c || ITEM_BLOCKED[i])) || ITEM_ON[i]=1; done
}

# x when a category's items are on, - when only some are, a space when none are.
category_mark() {
    local c="$1" i on=0 total=0 need=0 need_on=0
    for ((i=0; i<N; i++)); do
        ((ITEM_CAT[i] == c && ITEM_BLOCKED[i] == 0)) || continue
        total=$((total+1)); ((ITEM_ON[i] == 0)) || on=$((on+1))
        if ((ITEM_PRESENT[i] == 0)); then need=$((need+1)); ((ITEM_ON[i] == 0)) || need_on=$((need_on+1)); fi
    done
    if ((on == 0)); then printf ' '
    elif ((need > 0 && need_on == need)) || ((need == 0 && on == total)); then printf x
    else printf -- -; fi
}

category_detail() {
    local c="$1" i on=0 total=0 need=0
    for ((i=0; i<N; i++)); do
        ((ITEM_CAT[i] == c && ITEM_BLOCKED[i] == 0)) || continue
        total=$((total+1)); ((ITEM_ON[i] == 0)) || on=$((on+1)); ((ITEM_PRESENT[i])) || need=$((need+1))
    done
    if [[ "$(category_mark "$c")" == - ]]; then printf 'your choice: %s of %s items' "$on" "$total"
    elif ((total == 0)); then printf 'needs an administrator'
    elif ((need == 0)); then printf 'already installed'
    else printf '%s' "${CAT_BLURB[c]}"; fi
}

# The labels of a category's items that need an administrator, one per line.
blocked_in() { local i; for ((i=0; i<N; i++)); do ((ITEM_CAT[i] != $1 || ITEM_BLOCKED[i] == 0)) || printf '%s\n' "${ITEM_LABEL[i]}"; done; }
# The same for every category that was picked: with something on, or named by --only.
blocked_picked() {
    local c
    for ((c=0; c<${#CATS[@]}; c++)); do
        [[ "$(category_mark "$c")" == ' ' && ",$ONLY_CATS," != *",${CAT_KEYS[c]},"* ]] || blocked_in "$c"
    done
}

selected_count() { local i n=0; for ((i=0; i<N; i++)); do n=$((n+ITEM_ON[i])); done; printf '%s' "$n"; }

# The title and status lines over each screen; "compact" leaves out the logo.
banner() {
    if [[ "${1:-}" == compact ]]; then printf '\n'; else logo; fi
    printf '  %sInstall Ondara %s%s\n\n' "$BOLD" "$ONDARA_VERSION" "$RESET"
    if [[ -n "$BREW_PATH" ]]; then printf '  %sHomebrew%s  %s\n' "$DIM" "$RESET" "$(dirname "$(dirname "$BREW_PATH")")"
    elif item_on homebrew homebrew; then printf '  %sHomebrew%s  not installed yet: Ondara Core installs it first\n' "$DIM" "$RESET"
    elif [[ -n "$NO_BREW_WHY" ]]; then printf '  %sHomebrew%s  not usable: the apps that need it are skipped\n' "$DIM" "$RESET"
    else printf '  %sHomebrew%s  %snot installed: apps need it (Ondara Core › Homebrew)%s\n' "$DIM" "$RESET" "$RED" "$RESET"; fi
    ((NO_ADMIN == 0)) || printf '  %sNo admin%s  nothing asks for a password; apps go in ~/Applications\n' "$DIM" "$RESET"
    printf '  %sSelected%s  %s of %s items\n\n' "$DIM" "$RESET" "$(selected_count)" "$N"
}

draw_main() {
    local cursor="$1" c mark
    clear_screen; banner
    printf '  What should Ondara set up?\n\n'
    for ((c=0; c<${#CATS[@]}; c++)); do
        mark="$(category_mark "$c")"
        if ((c == cursor)); then printf '%s > [%s] %-12s %s%s\n' "$CYAN" "$mark" "${CATS[c]}" "$(category_detail "$c")" "$RESET"
        else printf '   [%s] %-12s %s%s%s\n' "$mark" "${CATS[c]}" "$DIM" "$(category_detail "$c")" "$RESET"; fi
    done
    printf '\n'
    if ((cursor == ${#CATS[@]})); then printf '%s >     %-12s %s%s\n' "$CYAN" "Advanced" "go through every item and turn each on or off" "$RESET"
    else printf '       %-12s %s%s%s\n' "Advanced" "$DIM" "go through every item and turn each on or off" "$RESET"; fi
    printf '\n  %s↑/↓ move · Space toggle · Enter review (on Advanced: open it) · q quit%s\n' "$DIM" "$RESET"
}

# The first screen. Returns 0 to review, 1 to quit.
main_menu() {
    local cursor=0 n=$((${#CATS[@]} + 1))
    while :; do
        draw_main "$cursor"
        read_key
        case "$KEY" in
            up) cursor=$(((cursor+n-1)%n)) ;;
            down) cursor=$(((cursor+1)%n)) ;;
            space)
                if ((cursor == n-1)); then advanced && return 0
                elif [[ "$(category_mark "$cursor")" == x ]]; then set_category "$cursor" 0
                else set_category "$cursor" 1; fi
                ;;
            enter|right) if ((cursor == n-1)); then advanced && return 0; elif [[ "$KEY" == enter ]]; then return 0; fi ;;
            a|A) advanced && return 0 ;;
            q|Q|escape) return 1 ;;
        esac
    done
}

# Advanced: every item under its category. LINE_ROWS holds each line's item,
# -1 for a heading (its text in LINE_TEXT), or -2 for a blank line.
LINE_ROWS=(); LINE_TEXT=(); LABEL_WIDTH=0
prev=-1
for ((i=0; i<N; i++)); do
    if ((ITEM_CAT[i] != prev)); then
        ((prev < 0)) || { LINE_ROWS+=(-2); LINE_TEXT+=(""); }
        prev=${ITEM_CAT[i]}
        LINE_ROWS+=(-1); LINE_TEXT+=("${CATS[ITEM_CAT[i]]}")
    fi
    LINE_ROWS+=("$i"); LINE_TEXT+=("")
    ((${#ITEM_LABEL[i]} <= LABEL_WIDTH)) || LABEL_WIDTH=${#ITEM_LABEL[i]}
done

draw_advanced() {
    local cursor="$1" total=${#LINE_ROWS[@]} rows cols height start=0 end n r line=0 check detail
    rows="$(term_rows)"; cols="$(term_cols)"
    clear_screen
    # Logo 8 lines, title and status 5 (6 without an administrator), scroll marks 2, key hints 2.
    height=$((rows - 18 - NO_ADMIN))
    if ((height < total && height < 14)); then banner compact; height=$((rows - 10 - NO_ADMIN)); else banner; fi
    ((height >= 4)) || height=4
    for ((n=0; n<total; n++)); do [[ "${LINE_ROWS[n]}" != "$cursor" ]] || line=$n; done
    if ((total > height)); then
        start=$((line - height / 2)); ((start >= 0)) || start=0
        ((start <= total - height)) || start=$((total - height))
    fi
    end=$((start + height)); ((end <= total)) || end=$total
    if ((start > 0)); then printf '  %s↑ more%s\n' "$DIM" "$RESET"; else printf '\n'; fi
    for ((n=start; n<end; n++)); do
        r="${LINE_ROWS[n]}"
        if ((r == -2)); then printf '\n'; continue; fi
        if ((r == -1)); then printf '  %s%s%s\n' "$BOLD" "${LINE_TEXT[n]}" "$RESET"; continue; fi
        check=' '; ((ITEM_ON[r] == 0)) || check=x; ((ITEM_BLOCKED[r] == 0)) || check=-
        # One line each, so the list scrolls right.
        detail="${ITEM_DETAIL[r]}"
        ((cols - LABEL_WIDTH - 9 > 10)) && detail="${detail:0:$((cols - LABEL_WIDTH - 9))}"
        if ((r == cursor)); then printf '%s > [%s] %-*s  %s%s\n' "$CYAN" "$check" "$LABEL_WIDTH" "${ITEM_LABEL[r]}" "$detail" "$RESET"
        else printf '   [%s] %-*s  %s%s%s\n' "$check" "$LABEL_WIDTH" "${ITEM_LABEL[r]}" "$DIM" "$detail" "$RESET"; fi
    done
    if ((end < total)); then printf '  %s↓ more%s\n' "$DIM" "$RESET"; else printf '\n'; fi
    printf '\n  %s↑/↓ move · Space toggle · g category on/off · a all/none · Enter review · Esc back%s\n' "$DIM" "$RESET"
}

# Turns every item on, or off when all are on already. With a category, only its items.
toggle_items() {
    local i all=1 c="${1:--1}"
    for ((i=0; i<N; i++)); do ((ITEM_BLOCKED[i] || (c >= 0 && ITEM_CAT[i] != c))) || ((ITEM_ON[i])) || all=0; done
    for ((i=0; i<N; i++)); do ((ITEM_BLOCKED[i] || (c >= 0 && ITEM_CAT[i] != c))) || ITEM_ON[i]=$((1-all)); done
}

# Returns 0 to review, 1 to go back to the categories.
advanced() {
    local cursor=0
    while :; do
        draw_advanced "$cursor"
        read_key
        case "$KEY" in
            up) cursor=$(((cursor+N-1)%N)) ;;
            down) cursor=$(((cursor+1)%N)) ;;
            space) ((ITEM_BLOCKED[cursor])) || ITEM_ON[cursor]=$((1-ITEM_ON[cursor])) ;;
            g|G) toggle_items "${ITEM_CAT[cursor]}" ;;
            a|A) toggle_items ;;
            enter) return 0 ;;
            escape|left|q|Q) return 1 ;;
        esac
    done
}

# --- the menu bar logo -------------------------------------------------------------

# The menu bar logo's row in ITEMS.
LOGO_ITEM=-1
for ((i=0; i<N; i++)); do [[ "${ITEM_COMPONENT[i]}:${ITEM_KEY[i]}" != omniwm:logo ]] || LOGO_ITEM=$i; done

# Whether Ondara can change the logo on this Mac: OmniWM runs here and can be
# installed, and no apple-menu widget of yours is in its shell folder.
logo_choosable() { omniwm_supported && ((ITEM_BLOCKED[LOGO_ITEM] == 0)) && ! omniwm_widget_yours apple-menu; }
# Whether to ask which logo: Ondara Core is picked and the logo can change.
logo_asked() { [[ "$(category_mark 0)" != ' ' ]] && logo_choosable; }

# Pick the component's logo action. An up-to-date widget can still be selected
# under Advanced. Restoring the built-in logo is an action when Ondara owns the widget.
apply_logo_choice() {
    local option
    option="$(omniwm_logo_option_index "$LOGO_CHOICE")" || return 1
    ITEM_KEY[LOGO_ITEM]="${OMNIWM_LOGO_KEYS[option]}"
    if [[ "$LOGO_CHOICE" == apple ]]; then
        ITEM_ON[LOGO_ITEM]=0
        if omniwm_logo_ours; then ITEM_ON[LOGO_ITEM]=1; fi
    elif ! omniwm_logo_up_to_date "$LOGO_CHOICE"; then
        ITEM_ON[LOGO_ITEM]=1
    fi
}

draw_logo_choice() {
    local cursor="$1" n mark
    local details=("macOS's own, as OmniWM draws it (the default)" "a dot inside a ring, in the bar's text color")
    clear_screen; banner
    printf "  Which logo should OmniWM's menu bar show?\n\n"
    for ((n=0; n<${#OMNIWM_LOGO_OPTIONS[@]}; n++)); do
        mark=' '; ((n != cursor)) || mark='•'
        if ((n == cursor)); then printf '%s > (%s) %-19s %s%s\n' "$CYAN" "$mark" "${OMNIWM_LOGO_LABELS[n]}" "${details[n]}" "$RESET"
        else printf '   (%s) %-19s %s%s%s\n' "$mark" "${OMNIWM_LOGO_LABELS[n]}" "$DIM" "${details[n]}" "$RESET"; fi
    done
    printf '\n  %s↑/↓ move · Enter choose · Esc back%s\n' "$DIM" "$RESET"
}

# Asks which logo, starting on the current one. Returns 0 once chosen, 1 to go back.
choose_logo() {
    local cursor preferred="$LOGO_CHOICE" count=${#OMNIWM_LOGO_OPTIONS[@]}
    if [[ -z "$preferred" ]]; then
        preferred="$(omniwm_logo_current)"
        # An older Ondara logo is no longer shipped.
        [[ "$preferred" != retired ]] || preferred=apple
    fi
    cursor="$(omniwm_logo_option_index "$preferred")" || return 1
    while :; do
        draw_logo_choice "$cursor"
        read_key
        case "$KEY" in
            up|left) cursor=$(((cursor+count-1)%count)) ;;
            down|right|$'\t') cursor=$(((cursor+1)%count)) ;;
            enter|space)
                LOGO_CHOICE="${OMNIWM_LOGO_OPTIONS[cursor]}"
                apply_logo_choice; return 0
                ;;
            escape|q|Q) return 1 ;;
        esac
    done
}

# --- the review --------------------------------------------------------------------

item_on() { # <component> <key>
    local i
    for ((i=0; i<N; i++)); do
        [[ "${ITEM_COMPONENT[i]}" == "$1" && "${ITEM_KEY[i]}" == "$2" ]] && { ((ITEM_ON[i])); return; }
    done
    return 1
}
component_on() { local i; for ((i=0; i<N; i++)); do [[ "${ITEM_COMPONENT[i]}" != "$1" ]] || ((ITEM_ON[i] == 0)) || return 0; done; return 1; }

# The --only list for one component, from the items that are on.
keys_for() {
    local i keys=""
    for ((i=0; i<N; i++)); do
        [[ "${ITEM_COMPONENT[i]}" == "$1" ]] && ((ITEM_ON[i])) && keys="$keys,${ITEM_KEY[i]}"
    done
    printf '%s' "${keys#,}"
}

# The labels of the items that are on in one component, joined.
labels_for() {
    local i out=""
    for ((i=0; i<N; i++)); do
        [[ "${ITEM_COMPONENT[i]}" == "$1" ]] && ((ITEM_ON[i])) && out="${out:+$out, }${ITEM_LABEL[i]}"
    done
    printf '%s' "$out"
}

details() {
    local i shown=-1
    clear_screen; logo
    printf '  %sWhat each selected item does%s\n' "$BOLD" "$RESET"
    for ((i=0; i<N; i++)); do
        ((ITEM_ON[i])) || continue
        ((ITEM_CAT[i] == shown)) || printf '\n  %s%s%s\n' "$DIM" "${CATS[ITEM_CAT[i]]}" "$RESET"
        shown=${ITEM_CAT[i]}
        printf '  %s·%s %s  %s%s%s\n' "$CYAN" "$RESET" "${ITEM_LABEL[i]}" "$DIM" "${ITEM_DETAIL[i]}" "$RESET"
    done
    pause review
}

# A summary of what will happen, then Yes or "No, change it". Returns 0 to install.
review() {
    local c i width names line fields=() present=() blocked=() brew_needed=() asks=() off=0 answer logo_option
    width=$(($(term_cols) - 22)); ((width <= 64)) || width=64; ((width >= 30)) || width=30
    for ((c=0; c<${#CATS[@]}; c++)); do
        names=()
        for ((i=0; i<N; i++)); do
            ((ITEM_CAT[i] == c)) || continue
            if ((ITEM_ON[i])); then names+=("${ITEM_LABEL[i]}"); needs_brew "$i" && brew_needed+=("${ITEM_LABEL[i]}")
            elif ((ITEM_BLOCKED[i] == 0)); then off=$((off+1)); fi
        done
        ((${#names[@]} == 0)) || fields+=("${CATS[c]}${TAB}$(wrap_list "$width" "${names[@]}")")
        # What is here already in a category you picked, and so left off.
        if ((${#names[@]})); then
            for ((i=0; i<N; i++)); do
                ((ITEM_CAT[i] != c || i == LOGO_ITEM || ITEM_ON[i] || ITEM_PRESENT[i] == 0)) || present+=("${ITEM_LABEL[i]}")
            done
        fi
    done
    if logo_asked && logo_option="$(omniwm_logo_option_index "$LOGO_CHOICE")"; then
        fields+=("Menu bar${TAB}${OMNIWM_LOGO_LABELS[logo_option]}")
    fi
    ((${#present[@]} == 0)) || fields+=("Already here${TAB}$(wrap_list "$width" "${present[@]}")"$'\n'"(left as they are)")
    while IFS= read -r line; do [[ -z "$line" ]] || blocked+=("$line"); done < <(blocked_picked)
    ((${#blocked[@]} == 0)) || fields+=("Skipped${TAB}$(wrap_list "$width" "${blocked[@]}")"$'\n'"(need an administrator; Advanced says why)")
    ((NO_ADMIN == 0)) || fields+=("No admin${TAB}nothing asks for a password; apps go in ~/Applications")
    if [[ -z "$BREW_PATH" && ${#brew_needed[@]} -gt 0 ]] && ! item_on homebrew homebrew; then
        fields+=("No Homebrew${TAB}$(wrap_list "$width" "${brew_needed[@]}")"$'\n'"need Homebrew and are skipped: turn on Ondara Core › Homebrew")
    fi
    asks=()
    ! item_on homebrew homebrew || asks+=("Homebrew")
    ! item_on developer java || asks+=("Java 25 (it installs in /Library/Java)")
    ((${#asks[@]} == 0)) || fields+=("Asks you${TAB}your Mac password, for $(wrap_list "$width" "${asks[@]}" | sed 's/, \([^,]*\)$/ and \1/')")
    ! item_on homebrew homebrew || fields+=("Homebrew${TAB}installs first; it adds the Xcode Command Line Tools"$'\n'"if they are missing, which can take a few minutes")
    ! component_on dotfiles || fields+=("Backups${TAB}a config that differs is backed up next to itself;"$'\n'"$ONDARA_UNINSTALL_CMD puts it back")
    if item_on neovim ide && nvim_other_config; then
        fields+=("Neovim${TAB}your config in ~/.config/nvim is set aside, not deleted;"$'\n'"$ONDARA_UNINSTALL_CMD puts it back")
    fi
    ((off == 0)) || fields+=("Not selected${TAB}$off $( ((off == 1)) && echo item || echo items)")
    while :; do
        clear_screen; logo
        printf "  Let's set up Ondara...\n\n"
        summary_table "${fields[@]}"
        printf '\n  %sDoes this look right?%s\n\n' "$CYAN" "$RESET"
        buttons "Yes, install" "No, change it" && answer=0 || answer=$?
        case "$answer" in
            0) return 0 ;;
            3) details ;;
            *) return 1 ;;
        esac
    done
}

# --- installing ------------------------------------------------------------------

failed=()
todos=()
# What was picked but needs an administrator, so was left out.
print_skipped() {
    local line labels=()
    while IFS= read -r line; do [[ -z "$line" ]] || labels+=("$line"); done < <(blocked_picked)
    ((${#labels[@]})) || return 0
    printf '\n  %sSkipped, as they need an administrator%s\n' "$BOLD" "$RESET"
    wrap_list 70 "${labels[@]}" | sed 's/^/      /'
    printf '\n'
    [[ -z "$NO_BREW_WHY" ]] || printf '  %sWith a Homebrew this account can write to, run %s again to add the apps.%s\n' "$DIM" "$ONDARA_INSTALL_CMD" "$RESET"
}
run_component() { # <label> <step or step_open> <component> [args...]
    local label="$1" how="$2" component="$3" line
    shift 3
    "$how" "$label" "$ROOT/$component/install.sh" ${1+"$@"} || failed+=("$label")
    while IFS= read -r line; do [[ -z "$line" ]] || todos+=("$line"); done < <(step_todos)
}

install_selected() {
    local keys later dev_args=()
    # First: everything after it installs with Homebrew. It asks for your password, so it runs in the open.
    if component_on homebrew; then
        if [[ -t 0 ]]; then run_component "Homebrew" step_open homebrew; else run_component "Homebrew" step homebrew; fi
        BREW_PATH="$(find_brew || true)"
    fi
    keys="$(keys_for ondara-menu)"
    [[ -z "$keys" ]] || run_component "Ondara Menu" step ondara-menu --only "$keys"
    keys="$(keys_for dotfiles)"
    [[ -z "$keys" ]] || run_component "Configs" step dotfiles --only "$keys"
    keys="$(keys_for apps)"
    [[ -z "$keys" ]] || run_component "Apps: $(labels_for apps)" step apps --only "$keys"
    # After Neovim itself, which downloads the plugins. Node.js and Java come
    # later (developer/), so it does not remind you about them when they are picked.
    keys="$(keys_for neovim)"
    if [[ -n "$keys" ]]; then
        later=""
        ! item_on developer node || later="node"
        ! item_on developer java || later="${later:+$later,}java"
        run_component "$(labels_for neovim)" step neovim --only "$keys" ${later:+--later "$later"}
    fi
    ! component_on moonlight-mouse || run_component "Moonlight Mouse Optimization" step moonlight-mouse
    keys="$(keys_for omniwm)"
    [[ -z "$keys" ]] || run_component "$(labels_for omniwm)" step omniwm --only "$keys"
    # After the configs and apps it wires.
    keys="$(keys_for ondara-theme-manager)"
    [[ -z "$keys" ]] || run_component "Theme manager and themes" step ondara-theme-manager --only "$keys"
    # Last: Starship takes its colors from the theme manager. Java asks for your
    # password, and a prompt setup of yours gets a question, so with a terminal
    # this runs in the open.
    keys="$(keys_for developer)"
    if [[ -n "$keys" ]]; then
        dev_args=(--only "$keys")
        # Used only where there is no Homebrew to install Starship with.
        ((NO_ADMIN == 0)) || dev_args+=(--starship-binary)
        if ((ASSUME_YES == 0)) && item_on developer java; then
            run_component "$(labels_for developer)" step_open developer "${dev_args[@]}"
        else
            run_component "$(labels_for developer)" step developer "${dev_args[@]}" --yes
        fi
    fi
}

finish() {
    local i
    printf '\n'
    if ((${#failed[@]})); then
        printf '  %s✗ %s of the steps failed:%s %s\n' "$RED" "${#failed[@]}" "$RESET" "$(IFS=';'; echo "${failed[*]}" | sed 's/;/; /g')"
        printf '  %sRun %s again to retry; what is done already is skipped.%s\n' "$DIM" "$ONDARA_INSTALL_CMD" "$RESET"
    else
        printf '  %s✓ Ondara is set up%s\n' "$CYAN" "$RESET"
    fi
    if { item_on ondara-menu app || item_on ondara-menu start; } && [[ " ${failed[*]-} " != *" Ondara Menu "* ]]; then
        printf '\n  %sLaunch%s    press ⌥Space (Option-Space) for Ondara Menu\n' "$DIM" "$RESET"
    fi
    print_skipped
    printf '  %sLog%s       %s\n' "$DIM" "$RESET" "$(short_path "$STEP_LOG")"
    printf '  %sRemove%s    %s\n' "$DIM" "$RESET" "$ONDARA_UNINSTALL_CMD"
    if ((${#todos[@]})); then
        printf '\n  %sStill needs you%s\n' "$BOLD" "$RESET"
        for ((i=0; i<${#todos[@]}; i++)); do
            wrap_text 74 "${todos[i]}" | sed "1s/^/  $((i+1)). /; 1!s/^/     /"
        done
    fi
    if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
        printf '\n  %sAdd ~/.local/bin to PATH to run ondara-menu and theme-set from a shell:%s\n' "$DIM" "$RESET"
        printf '      echo '\''export PATH="$HOME/.local/bin:$PATH"'\'' >> ~/.zshrc\n'
    fi
    printf '\n'
    ((${#failed[@]} == 0))
}

if ((ASSUME_YES)); then
    [[ -n "$ONLY_CATS" ]] || ONLY_CATS=core
    for key in ${ONLY_CATS//,/ }; do
        for ((c=0; c<${#CATS[@]}; c++)); do [[ "${CAT_KEYS[c]}" != "$key" ]] || set_category "$c" 1; done
    done
    if logo_asked; then
        if [[ -z "$LOGO_CHOICE" ]]; then
            LOGO_CHOICE="$(omniwm_logo_current)"
            [[ "$LOGO_CHOICE" != retired ]] || LOGO_CHOICE=apple
        fi
        apply_logo_choice
    fi
    printf '\n  %sInstalling Ondara %s:%s %s\n\n' "$BOLD" "$ONDARA_VERSION" "$RESET" "${ONLY_CATS//,/, }"
else
    [[ -t 0 && -t 1 ]] || die "run this in a terminal, or pass --yes or --only."
    set_category 0 1
    while :; do
        main_menu || { clear_screen; printf '\n  Nothing changed.\n\n'; exit 0; }
        if logo_asked; then choose_logo || continue; fi
        if (($(selected_count) == 0)); then continue; fi
        review && break
    done
    clear_screen; logo
    printf '  Setting up Ondara...\n\n'
fi
(($(selected_count))) || { print_skipped; printf '\n  Nothing selected. Nothing changed.\n\n'; exit 0; }

STEP_LOG="$(mktemp "${TMPDIR:-/tmp}/ondara-install.XXXXXX")"
trap stop_tail EXIT

# brew's PATH block in ~/.zprofile and the Starship block in .zshrc only take
# effect in a shell that starts after them. Sourcing them from here would not
# help: this script is a child process and cannot change the shell that
# started it. Starting a new zsh from here would not either: it would run on
# top of the old one, so each run would stack another shell and exit would no
# longer close the window. So, run from zsh in a terminal, it ends by telling
# you to replace your shell with exec zsh -l yourself.
new_shell=0
parent_shell="$(ps -o comm= -p "$PPID" 2>/dev/null | tr -d ' ' || true)"
if [[ -t 0 && -t 1 && "${parent_shell##*/}" == *zsh ]] \
    && { component_on homebrew || item_on developer starship; }; then
    new_shell=1
    # Decided before anything installs, so the Homebrew step points you at the
    # same exec zsh -l instead of asking you to open a new window.
    export ONDARA_NEW_SHELL=1
fi
install_selected

status=0
finish || status=$?
if ((new_shell)); then
    printf '  %sRun %sexec zsh -l%s%s so brew and the new prompt work in this window.%s\n' "$DIM" "$BOLD" "$RESET" "$DIM" "$RESET"
    printf '  %sWindows that were already open get them once you do the same there, or open a new one.%s\n\n' "$DIM" "$RESET"
fi
exit "$status"
