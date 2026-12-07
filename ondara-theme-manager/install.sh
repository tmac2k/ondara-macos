#!/bin/bash
# Installs the theme manager: the theme-* commands in ~/.local/bin, the
# built-in themes from ondara-themes (Neon, Lavender Dusk, Lavender Dawn,
# Ember, Petal, Sora, and the rest), and the wiring that makes each app follow the current theme:
#   Ghostty             a line in its config that reads the theme's colors
#   Ondara Menu         its theme set to "ondara", plus a Desktop Themes list
#   OmniWM              its focus border colors in settings.luau (ondara-omniwm)
#   Neovim and Vim      an "ondara" colorscheme, selected in
#                       init.lua (or LazyVim's plugins) and ~/.vimrc
#   VS Code             a "Ondara" color theme drawn from the theme, in
#                       workbench.colorTheme (nothing from the Marketplace)
#   Starship (zsh)      theme-starship; nothing changes until you run
#                       theme-starship enable (developer/ does)
#   btop                color_theme "current", linked to the theme  (btop)
#   wallpaper, light/dark mode                                      (desktop)
# Then it applies Neon, or reapplies the theme you already have. What was
# there before is recorded, and uninstall.sh puts it back.
#
# Usage: ./install.sh [--dry-run] [--only LIST]
#   --dry-run     show what would change without touching anything
#   --only LIST   comma-separated: themes (always installed), btop, desktop
#
# Runs on the Bash 3.2 that ships with macOS.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/lib/common.sh"
source "$LIB/apply.sh"
source "$HERE/setup.sh"
DRY_RUN=0
ONLY=""
KEYS="themes,btop,desktop"

while (($#)); do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --only)
            shift; [[ $# -gt 0 ]] || { echo "--only needs a list (try --help)" >&2; exit 2; }
            ONLY="$1"
            for key in ${ONLY//,/ }; do
                [[ ",$KEYS," == *",$key,"* ]] || { echo "Unknown item for --only: $key (known: $KEYS)" >&2; exit 2; }
            done
            ;;
        -h|--help) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
    esac
    shift
done

selected() { [[ -z "$ONLY" || ",$ONLY," == *",$1,"* ]]; }
run() { if ((DRY_RUN)); then echo "    would run: $*"; else "$@"; fi; }

# --- the commands and built-in themes ----------------------------------------

[[ -d "$HERE/../themes/themes" && -d "$HERE/../themes/templates" ]] || {
    echo "The themes (ondara-themes) aren't in $(short_path "$HERE/../themes"); run the top-level install.sh, or git submodule update --init" >&2
    exit 1
}
echo "  +  $(short_path "$SHARE") (commands, templates, and themes)"
make_dirs "$(dirname "$SHARE")"
if ! ((DRY_RUN)); then
    rm -rf -- "$SHARE.new"
    mkdir -p "$SHARE.new"
    cp -R "$HERE/bin" "$HERE/lib" "$HERE/themed" "$SHARE.new/"
    # The built-in themes and shared templates, from ondara-themes (../themes).
    cp -R "$HERE/../themes/themes" "$SHARE.new/themes"
    cp -R "$HERE/../themes/templates" "$SHARE.new/shared-templates"
    rm -rf -- "$SHARE"
    mv "$SHARE.new" "$SHARE"
fi
record "dir|$SHARE"
make_dirs "$BIN_DIR"
for cmd in "${COMMANDS[@]}"; do
    link="$BIN_DIR/$cmd"
    if [[ -e "$link" && ! -L "$link" ]] || { [[ -L "$link" ]] && [[ "$(readlink "$link")" != "$SHARE/bin/$cmd" ]]; }; then
        echo "  !  $(short_path "$link") is not Ondara's; left alone" >&2
        continue
    fi
    [[ -L "$link" ]] || echo "  +  $(short_path "$link")"
    run ln -sfh "$SHARE/bin/$cmd" "$link"
    record "link|$link"
done
for cmd in "${RETIRED_COMMANDS[@]}"; do
    link="$BIN_DIR/$cmd"
    if [[ -L "$link" && "$(readlink "$link")" == "$SHARE/bin/$cmd" ]]; then
        echo "  -  $(short_path "$link") (no longer part of Ondara)"
        run rm -f -- "$link"
    fi
done

# Yours to fill, and the folders theme-set writes to.
for dir in "$USER_THEMES" "$USER_TEMPLATES" "$USER_BACKGROUNDS" "$HOOKS_DIR" \
    "$(dirname "$MENU_COMMANDS")" "$STATE" "$CACHE"; do
    make_dirs "$dir"
done
if [[ ! -e "$HOOKS_DIR/notify.sample" ]]; then
    echo "  +  $(short_path "$HOOKS_DIR/notify.sample")"
    run cp "$HERE/hooks/notify.sample" "$HOOKS_DIR/notify.sample"
fi

# Which apps follow the theme. theme.conf is yours to edit afterwards.
# With --only, an app an earlier install turned on stays on, so installing one
# part again never turns off another (the wallpaper, say).
previous=""
if [[ -n "$ONLY" && -f "$SETTINGS" ]]; then
    previous=" $(sed -n 's/^[[:space:]]*apps[[:space:]]*=[[:space:]]*//p' "$SETTINGS" | tail -n 1) "
fi
kept() { [[ "$previous" == *" $1 "* ]]; }
apps="ghostty borders omniwm ondara-menu neovim vim vscode starship"
if selected btop || kept btop; then apps="$apps btop"; fi
if selected desktop || kept appearance; then apps="$apps appearance"; fi
if selected desktop || kept wallpaper; then apps="$apps wallpaper"; fi
echo "  +  $(short_path "$SETTINGS") (apps = $apps)"
if ! ((DRY_RUN)); then
    cat >"$SETTINGS" <<EOF
# Apps that follow the Ondara theme. Take a name out to leave that app alone,
# then run theme-refresh. All of them: $ALL_APPS
# install.sh writes this file again.
apps = $apps
EOF
fi

# --- wiring ------------------------------------------------------------------

wire "$(ghostty_config)" "$GHOSTTY_LINE"
wire_editors
selected btop && btop_install

# How things are now, before the first theme changes them. An earlier
# install's record is kept: it knows what was there before Ondara.
if ! ((DRY_RUN)); then
    mkdir -p "$RECORD_DIR"
    if menu_installed && [[ ! -s "$MENU_BEFORE" ]]; then menu_theme >"$MENU_BEFORE"; fi
    if selected desktop; then
        [[ -s "$APPEARANCE_BEFORE" ]] || { macos_dark && echo dark || echo light; } >"$APPEARANCE_BEFORE"
        # The whole wallpaper store too (every Space and display, and macOS's
        # dynamic and aerial pictures, which a path cannot name), taken only
        # with the first record so it is never one of Ondara's own.
        if [[ ! -s "$WALLPAPER_BEFORE" ]]; then
            osascript -l JavaScript "$LIB/wallpaper.js" save "$WALLPAPER_STORE_BEFORE" >/dev/null 2>&1 || rm -f -- "$WALLPAPER_STORE_BEFORE"
            osascript -l JavaScript "$LIB/wallpaper.js" get >"$WALLPAPER_BEFORE" 2>/dev/null || true
        fi
    fi
fi

# --- the first theme -----------------------------------------------------------

# Renamed themes (old:new). Glacier is now Sora, and ondara-themes 0.7.0 gave
# the themes named after a palette names of their own (Nord is Fjord). Your
# choice of one, the prompt theme you picked, your changes to it, and
# wallpapers you added or Refresh Wallpapers downloaded move over, and a
# wallpaper named for its theme (nord-01-geometric.jpg) takes the new name.
RENAMED_THEMES="glacier:sora catppuccin:lavender-dusk catppuccin-latte:lavender-dawn
everforest:mossbank everforest-light:mossbank-light flexoki-light:parchment
gruvbox:ember gruvbox-light:ember-light hackerman:mainframe kanagawa:ukiyo
kanagawa-lotus:ukiyo-day nord:fjord rose-pine:petal tokyo-night:shibuya
tokyo-night-day:shibuya-day white:chalk"

# Moves <dir>/<old> to <dir>/<new> (unless <new> is there already), then
# renames the wallpapers in it named for the old theme: <old>-NN-… and
# 0-0_<old>-NN-…, so catppuccin-latte-01-… is not taken for catppuccin's.
move_theme_folder() { # <dir> <old> <new>
    local dir="$1" old="$2" new="$3" file base
    if [[ -d "$dir/$old" && ! -e "$dir/$new" ]]; then mv "$dir/$old" "$dir/$new"; fi
    [[ -d "$dir/$new" ]] || return 0
    for file in "$dir/$new/$old"-[0-9][0-9]-* "$dir/$new/0-0_$old"-[0-9][0-9]-*; do
        [[ -f "$file" ]] || continue
        base="${file##*/}"
        if [[ "$base" == 0-0_* ]]; then base="0-0_$new-${base#0-0_"$old"-}"; else base="$new-${base#"$old"-}"; fi
        [[ -e "$dir/$new/$base" ]] || mv "$file" "$dir/$new/$base"
    done
}

if ! ((DRY_RUN)); then
    for pair in $RENAMED_THEMES; do
        old="${pair%%:*}" new="${pair#*:}"
        for file in "$NAME_FILE" "$NATIVE_FILE"; do
            if [[ -f "$file" && "$(head -n 1 "$file")" == "$old" ]]; then echo "$new" >"$file"; fi
        done
        if [[ -f "$STARSHIP_SETTINGS" ]] && grep -Eq "^[[:space:]]*theme[[:space:]]*=[[:space:]]*$old[[:space:]]*\$" "$STARSHIP_SETTINGS"; then
            sed -i '' -E "s/^([[:space:]]*theme[[:space:]]*=[[:space:]]*)$old[[:space:]]*\$/\1$new/" "$STARSHIP_SETTINGS"
        fi
        if [[ -d "$USER_THEMES/$old" && ! -e "$USER_THEMES/$new" ]]; then
            mv "$USER_THEMES/$old" "$USER_THEMES/$new"
            trusted="$ONDARA_CONFIG/trusted-themes"
            if [[ -f "$trusted" ]] && grep -Fxq -- "$USER_THEMES/$old" "$trusted"; then
                awk -v o="$USER_THEMES/$old" -v n="$USER_THEMES/$new" '$0 == o { $0 = n } { print }' "$trusted" >"$trusted.tmp.$$" \
                    && mv -f "$trusted.tmp.$$" "$trusted"
            fi
        fi
        move_theme_folder "$USER_BACKGROUNDS" "$old" "$new"
        move_theme_folder "$DOWNLOADED_BACKGROUNDS" "$old" "$new"
    done
    # Each theme's starting wallpaper is now named 0-0_<name> (ondara-themes
    # 0.5.0). A copy Refresh Wallpapers downloaded under the old name takes the
    # new one, rather than showing up twice.
    for new in "$BUILTIN_THEMES"/*/backgrounds/0-0_*; do
        [[ -f "$new" ]] || continue
        theme="${new%/backgrounds/*}"; theme="${theme##*/}"
        old="$DOWNLOADED_BACKGROUNDS/$theme/${new##*/0-0_}"
        if [[ -f "$old" && ! -e "$DOWNLOADED_BACKGROUNDS/$theme/${new##*/}" ]]; then
            mv "$old" "$DOWNLOADED_BACKGROUNDS/$theme/${new##*/}"
        fi
    done
fi

first="$DEFAULT_THEME"

# The theme you have is kept: one of Ondara's, or an external one (Ondara
# Menu's Omarchy themes) whose folder is still there.
keep_current() { local name; name="$(current_name)" && { theme_exists "$name" || external_theme_dir "$name" >/dev/null; }; }
if ((DRY_RUN)); then
    if keep_current; then echo "  ▶  would apply $(theme_label "$(current_name)") again"; else echo "  ▶  would apply $first"; fi
elif keep_current; then
    name="$(current_name)"
    echo "  ▶  applying $(theme_label "$name") again"
    "$BIN_DIR/theme-refresh" >/dev/null || "$SHARE/bin/theme-refresh" >/dev/null
else
    echo "  ▶  applying $first"
    "$SHARE/bin/theme-set" "$first" >/dev/null
fi

if app_enabled ondara-menu && menu_installed; then
    if [[ "$(menu_theme)" != ondara ]]; then
        echo "  ~  Ondara Menu theme → ondara (follows the desktop theme)"
        menu_set_theme ondara
    fi
fi

case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) echo "  !  $(short_path "$BIN_DIR") is not on your PATH; add it to run theme-set and friends by name" ;;
esac
((DRY_RUN)) && echo "Dry run: nothing was changed."
exit 0
