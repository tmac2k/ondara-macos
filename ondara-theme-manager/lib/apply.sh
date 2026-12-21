# The steps of theme-set: stage a theme, render its configs, swap it in, pick
# a wallpaper, then nudge the apps and run your hooks. Sourced after common.sh.

source "$LIB/reloaders.sh"

# Files someone else's theme (git, or another provider) may bring: color data
# and images, nothing that runs or makes anything install. A vscode.json
# (Omarchy themes ship one, naming a Marketplace extension) is ignored.
untrusted_allowed() {
    case "$1" in
        colors.toml|alacritty.toml|btop.theme|ondara-menu.toml|ondara-menu.*.toml) return 0 ;;
        preview.*) is_image "$1" ;;
        *) return 1 ;;
    esac
}

# Copies one theme folder over $NEXT_DIR. Backgrounds stay where they are (see
# set_background), and .git is never copied.
overlay_theme() {
    local src="$1" label="$2" untrusted="${3:-}" entry base ignored=()
    if [[ "$untrusted" == untrusted ]] || theme_untrusted "$src"; then
        for entry in "$src"/* "$src"/.[!.]*; do
            [[ -e "$entry" || -L "$entry" ]] || continue
            base="${entry##*/}"
            case "$base" in .git) continue ;; esac
            if [[ "$base" == backgrounds && -d "$entry" && ! -L "$entry" ]]; then
                # Images are used in place; anything else in there is ignored.
                for entry in "$entry"/* "$entry"/.[!.]*; do
                    [[ -e "$entry" || -L "$entry" ]] || continue
                    [[ -f "$entry" && ! -L "$entry" ]] && is_image "$entry" && continue
                    ignored+=("backgrounds/${entry##*/}")
                done
                continue
            fi
            if [[ "$base" == btop.theme && -f "$entry" && ! -L "$entry" ]]; then
                # With no colors left, the template draws it instead.
                awk -f "$LIB/btop.awk" "$entry" >"$NEXT_DIR/$base"
                [[ -s "$NEXT_DIR/$base" ]] || rm -f -- "$NEXT_DIR/$base"
            elif [[ -f "$entry" && ! -L "$entry" ]] && untrusted_allowed "$base"; then
                cp -P "$entry" "$NEXT_DIR/$base"
            elif [[ " ${QUIET_IGNORE:-} " == *" $base "* ]]; then
                :   # the provider keeps it for its own use
            else
                ignored+=("$base")
            fi
        done
        if ((${#ignored[@]})); then
            warn "theme: $label is not a trusted theme, so only its colors and images are used. Ignored:"
            printf '  %s\n' "${ignored[@]}" | printable >&2
        fi
    else
        for entry in "$src"/* "$src"/.[!.]*; do
            [[ -e "$entry" || -L "$entry" ]] || continue
            base="${entry##*/}"
            case "$base" in backgrounds|.git) continue ;; esac
            rm -rf -- "$NEXT_DIR/$base"
            cp -RP "$entry" "$NEXT_DIR/$base"
        done
    fi
}

# Fills $NEXT_DIR with theme $1: the built-in copy, then yours on top.
stage_theme() {
    local name="$1" dir
    rm -rf -- "$NEXT_DIR"
    mkdir -p "$NEXT_DIR"
    if dir="$(builtin_theme_dir "$name")"; then overlay_theme "$dir" "$name"; fi
    if dir="$(user_theme_dir "$name")"; then overlay_theme "$dir" "$USER_THEMES/$name"; fi
    if [[ ! -f "$NEXT_DIR/colors.toml" && -f "$NEXT_DIR/alacritty.toml" ]]; then import_alacritty "$NEXT_DIR"; fi
    # An untrusted alacritty.toml could set the shell Alacritty starts.
    if dir="$(user_theme_dir "$name")" && theme_untrusted "$dir"; then rm -f -- "$NEXT_DIR/alacritty.toml"; fi
}

# Fills $NEXT_DIR from an external theme folder (theme-set --external): always
# treated as someone else's, so only its colors and images are used.
stage_external() {
    local folder="$1" label="$2"
    rm -rf -- "$NEXT_DIR"
    mkdir -p "$NEXT_DIR"
    QUIET_IGNORE="shell.toml light.mode vscode.json .ondara-record.json" overlay_theme "$folder" "$label" untrusted
    if [[ ! -f "$NEXT_DIR/colors.toml" && -f "$NEXT_DIR/alacritty.toml" ]]; then import_alacritty "$NEXT_DIR"; fi
    rm -f -- "$NEXT_DIR/alacritty.toml"
    # Omarchy marks a light theme with a light.mode file; colors.toml may not say.
    if [[ -f "$folder/light.mode" && ! -L "$folder/light.mode" && -f "$NEXT_DIR/colors.toml" ]] \
        && ! grep -qE '^[[:space:]]*mode[[:space:]]*=' "$NEXT_DIR/colors.toml"; then
        { printf 'mode = "light"\n'; cat "$NEXT_DIR/colors.toml"; } >"$NEXT_DIR/colors.toml.tmp"
        mv -f "$NEXT_DIR/colors.toml.tmp" "$NEXT_DIR/colors.toml"
    fi
}

# The template for an output file: yours in ~/.config/ondara/themed, else the
# macOS one, else the one every platform shares (ondara-themes).
template_for() {
    if [[ -f "$USER_TEMPLATES/$1.tpl" ]]; then printf '%s' "$USER_TEMPLATES/$1.tpl"
    elif [[ -f "$BUILTIN_TEMPLATES/$1.tpl" ]]; then printf '%s' "$BUILTIN_TEMPLATES/$1.tpl"
    elif [[ -f "$SHARED_TEMPLATES/$1.tpl" ]]; then printf '%s' "$SHARED_TEMPLATES/$1.tpl"
    fi
}

# Every output a template exists for, built-in or yours.
template_outputs() {
    local tpl
    for tpl in "$SHARED_TEMPLATES"/*.tpl "$BUILTIN_TEMPLATES"/*.tpl "$USER_TEMPLATES"/*.tpl; do
        [[ -f "$tpl" ]] || continue
        tpl="${tpl##*/}"
        printf '%s\n' "${tpl%.tpl}"
    done | LC_ALL=C sort -u
}

# Renders every template into theme folder $1 (named $2), except outputs the
# theme ships itself, then applies <file>.<section>.toml overrides.
render_templates() {
    local dir="$1" name="$2" out tpl generated=() section
    if [[ ! -f "$dir/colors.toml" ]]; then
        warn "theme: $name has no colors.toml; only the files it ships are used"
        return 0
    fi
    # The theme's name goes into comments and strings of the generated configs
    # (name = "Ondara (<name>)" in ondara-menu.toml). An external theme's label
    # comes from a catalog, so no control characters, quotes, or backslashes:
    # nothing that could end a comment line or a string early.
    local label
    label="$(printf '%s' "${THEME_LABEL:-$(display_name "$name")}" | LC_ALL=C tr -d '\000-\037\177"\\`' | cut -c1-80)"
    {
        resolve_palette "$dir/colors.toml"
        printf 'theme\t%s\ntheme_name\t%s\n' "$name" "$label"
        # ondara-themes' render variables: on macOS the editors and btop leave
        # the background to the terminal, so Ghostty's opacity shows through.
        printf 'transparent\t1\nbtop_main_bg\t\n'
    } >"$dir/palette.tsv"
    while IFS= read -r out; do
        [[ -n "$out" && ! -e "$dir/$out" ]] || continue
        tpl="$(template_for "$out")"
        awk -f "$LIB/render.awk" "$dir/palette.tsv" "$tpl" >"$dir/$out"
        generated+=("$out")
    done < <(template_outputs)
    for out in ${generated[@]+"${generated[@]}"}; do
        [[ "$out" == *.toml ]] || continue
        for section in "$dir/${out%.toml}".*.toml; do
            [[ -f "$section" ]] || continue
            section="${section##*/}"; section="${section#"${out%.toml}".}"; section="${section%.toml}"
            # awk -v reads a backslash as an escape.
            [[ "$section" != *\\* ]] || continue
            awk -v section="$section" -f "$LIB/section.awk" "$dir/${out%.toml}.$section.toml" "$dir/$out" >"$dir/$out.tmp"
            mv -f "$dir/$out.tmp" "$dir/$out"
        done
    done
}

# Moves the staged theme into place: two renames, so the current theme is
# never a half-written folder.
swap_theme() {
    local name="$1"
    rm -rf -- "$OLD_DIR"
    [[ ! -d "$THEME_DIR" ]] || mv "$THEME_DIR" "$OLD_DIR"
    mv "$NEXT_DIR" "$THEME_DIR"
    rm -rf -- "$OLD_DIR"
    printf '%s\n' "$name" >"$NAME_FILE.tmp"
    mv -f "$NAME_FILE.tmp" "$NAME_FILE"
    # Which kind of theme this is: someone else's folder, or one of Ondara's.
    if [[ -n "${EXTERNAL_FOLDER:-}" ]]; then
        printf '%s\t%s\t%s\n' "$name" "${THEME_LABEL:-$name}" "$EXTERNAL_FOLDER" >"$EXTERNAL_FILE.tmp"
        mv -f "$EXTERNAL_FILE.tmp" "$EXTERNAL_FILE"
    else
        rm -f -- "$EXTERNAL_FILE"
        printf '%s\n' "$name" >"$NATIVE_FILE.tmp"
        mv -f "$NATIVE_FILE.tmp" "$NATIVE_FILE"
    fi
}

# Points current/background at an image and puts it on the desktop.
show_background() {
    ln -s "$1" "$BG_LINK.tmp.$$"
    mv -f "$BG_LINK.tmp.$$" "$BG_LINK"
    if app_enabled wallpaper; then
        osascript -l JavaScript "$LIB/wallpaper.js" set "$1" >/dev/null \
            || warn "theme: could not set the wallpaper to $1"
    fi
}

# Shows the theme's default wallpaper. With "next", advances through its
# wallpapers in file name order when one of them is already showing.
set_background() {
    local name="$1" list current="" next="" first="" found=0 take=0 file start
    list="$(theme_backgrounds "$name")"
    if [[ -z "$list" ]]; then
        # No wallpapers of its own: one drawn from its colors, so a new theme
        # never leaves the last theme's picture on the desktop.
        if file="$(generated_background "$name")"; then show_background "$file"; else rm -f -- "$BG_LINK"; fi
        return 0
    fi
    if [[ "${2:-}" == next ]]; then
        current="$(readlink "$BG_LINK" 2>/dev/null || true)"
    fi
    while IFS= read -r file; do
        [[ -n "$first" ]] || first="$file"
        if ((take)); then next="$file"; break; fi
        [[ "$file" == "$current" ]] && { found=1; take=1; }
    done <<<"$list"
    if ((!found)); then
        start="$(theme_wallpaper "$name")"
        if [[ -n "$start" ]]; then
            while IFS= read -r file; do [[ "${file##*/}" == "$start" ]] && { first="$file"; break; }; done <<<"$list"
        fi
    fi
    show_background "${next:-$first}"
}

# A wallpaper drawn from the current theme's background and accent (theme $1
# has none of its own). Kept in $STATE/wallpapers, named by theme and colors,
# so macOS always has a path that stays put; the 20 newest are kept.
generated_background() {
    local name="$1" palette="$THEME_DIR/palette.tsv" bg accent dir file
    [[ -f "$palette" ]] || return 1
    bg="$(awk -F'\t' '$1 == "background" { print $2; exit }' "$palette")"
    accent="$(awk -F'\t' '$1 == "accent" { print $2; exit }' "$palette")"
    [[ "$bg" =~ ^#[0-9a-fA-F]{6}$ && "$accent" =~ ^#[0-9a-fA-F]{6}$ ]] || return 1
    dir="$STATE/wallpapers"
    file="$dir/$name-$(printf '%s %s' "$bg" "$accent" | shasum | cut -c1-10).png"
    if [[ ! -s "$file" ]]; then
        mkdir -p "$dir"
        osascript -l JavaScript "$LIB/wallpaper.js" render "$file.tmp.png" "$bg" "$accent" >/dev/null 2>&1 \
            && mv -f "$file.tmp.png" "$file" || { rm -f -- "$file.tmp.png"; warn "theme: could not draw a wallpaper for $(theme_label "$name")"; return 1; }
        ls -t "$dir"/*.png 2>/dev/null | tail -n +21 | while IFS= read -r old; do rm -f -- "$old"; done
    fi
    printf '%s' "$file"
}

# Runs every enabled app's reloader at once and waits for them. A reloader
# that hangs is stopped after 20 s; one app never holds up the others.
run_reloaders() {
    local app fn
    for app in $(enabled_apps); do
        fn="reload_${app//-/_}"
        [[ "$app" == wallpaper ]] && continue
        if ! declare -F "$fn" >/dev/null; then warn "theme: no reloader for $app (in $SETTINGS)"; continue; fi
        with_timeout 20 "$fn" &
    done
    wait
}

# Runs each executable in hooks/theme-set.d with the theme name, in name order.
run_hooks() {
    local hook
    for hook in "$HOOKS_DIR"/*; do
        [[ -f "$hook" && -x "$hook" && "$hook" != *.sample ]] || continue
        with_timeout 30 "$hook" "$1" || warn "theme: hook ${hook##*/} failed"
    done
}

# TOML string contents: backslashes and quotes escaped.
toml_escape() { local s="${1//\\/\\\\}"; printf '%s' "${s//\"/\\\"}"; }

# "0-winding-road.jpg" -> "Winding Road". A theme's starting wallpaper carries
# a 0-0_ prefix (ondara-themes sorts it first that way), which is dropped:
# "0-0_5-dusk-wave.jpg" -> "Dusk Wave".
background_title() {
    local base="${1##*/}"
    base="${base%.*}"
    base="$(printf '%s' "$base" | sed -e 's/^0-0_//' -e 's/^[0-9][0-9]*[-_ ]//' -e 's/[-_]/ /g')"
    display_name "${base// /-}"
}

# Lists the themes under Ondara Menu's Appearance › Themes, where picking one
# switches every app (the launcher then offers no themes of its own), and the
# current theme's wallpapers under Appearance › Backgrounds. The launcher
# reloads the file when it changes.
write_menu_commands() {
    local name current bin="$ONDARA_THEME_ROOT/bin" file bg tmp position
    current="$(current_name || true)"
    bg="$(readlink "$BG_LINK" 2>/dev/null || true)"
    mkdir -p "$(dirname "$MENU_COMMANDS")"
    tmp="$MENU_COMMANDS.tmp.$$"
    {
        printf '# Written by theme-set; changes here are replaced.\n\n'
        printf '[[category]]\nid = "appearance/backgrounds"\ntitle = "Backgrounds"\nsubtitle = "Wallpapers of the current theme"\nicon = "photo.on.rectangle"\norder = 1\nkeywords = ["wallpaper", "background", "desktop"]\n\n'
        while IFS= read -r name; do
            [[ -n "$name" && "$name" != *[[:cntrl:]]* ]] || continue
            printf '[[command]]\nid = "ondara-theme-%s"\ntitle = "%s"\nsubtitle = "Every app and the wallpaper"\ncategory = "appearance/themes"\nicon = "paintpalette"\nkeywords = ["theme", "colors", "wallpaper"]\n' \
                "$(toml_escape "$name")" "$(toml_escape "$(display_name "$name")")"
            [[ "$name" != "$current" ]] || printf 'hint = "current"\norder = -1\n'
            printf 'exec = "%s"\nargs = ["%s"]\n\n' "$(toml_escape "$bin/theme-set")" "$(toml_escape "$name")"
        done < <(theme_names)
        printf '[[command]]\nid = "ondara-theme-bg-next"\ntitle = "Next Background"\ncategory = "appearance/backgrounds"\nicon = "arrow.right.circle"\norder = -2\nkeep_open = true\nexec = "%s"\n\n' "$(toml_escape "$bin/theme-bg-next")"
        printf '[[command]]\nid = "ondara-theme-bg-refresh"\ntitle = "Refresh All Wallpapers"\nsubtitle = "Download missing wallpapers for all built-in themes"\ncategory = "appearance"\nicon = "arrow.clockwise"\nkeywords = ["update", "download", "themes"]\norder = 2\nkeep_open = true\nexec = "%s"\nargs = ["--notify"]\n\n' "$(toml_escape "$bin/theme-bg-refresh")"
        if [[ -s "$CUSTOM_THEMES_REPO" ]]; then
            printf '[[command]]\nid = "ondara-theme-sync-custom"\ntitle = "Sync Custom Themes"\nsubtitle = "Fetch your custom theme collection again"\ncategory = "appearance"\nicon = "arrow.triangle.2.circlepath"\nkeywords = ["custom", "collection", "git", "themes", "wallpapers"]\norder = 3\nkeep_open = true\nexec = "%s"\nargs = ["--notify"]\n\n' "$(toml_escape "$bin/theme-sync-custom")"
        fi
        printf '[[command]]\nid = "ondara-theme-refresh"\ntitle = "Refresh Theme"\nsubtitle = "Apply template edits"\ncategory = "appearance/themes"\nicon = "arrow.clockwise"\norder = 100\nexec = "%s"\n\n' "$(toml_escape "$bin/theme-refresh")"
        if [[ -n "$current" ]]; then
            # In the order theme-bg-next goes through them, not by title.
            position=0
            while IFS= read -r file; do
                [[ -n "$file" && "$file" != *[[:cntrl:]]* ]] || continue
                printf '[[command]]\ntitle = "%s"\nid = "ondara-bg-%s"\ncategory = "appearance/backgrounds"\nicon = "photo"\norder = %d\n' \
                    "$(toml_escape "$(background_title "$file")")" "$(toml_escape "$(printf '%s' "$file" | shasum | cut -c1-12)")" "$position"
                position=$((position + 1))
                [[ "$file" != "$bg" ]] || printf 'hint = "current"\n'
                printf 'exec = "%s"\nargs = ["%s"]\n\n' "$(toml_escape "$bin/theme-bg-set")" "$(toml_escape "$file")"
            done < <(theme_backgrounds "$current")
        fi
    } >"$tmp"
    mv -f "$tmp" "$MENU_COMMANDS"
}

# Ondara Menu's colors for every theme, rendered as theme-set would render
# ondara-menu.toml, into ~/.config/ondara/menu/theme-previews/<name>.toml. The
# launcher loads them so a Themes row shows its look while selected. Only
# redone when a theme, template, or this code changes; replaced in one step.
write_menu_previews() {
    local stamp name dir work tmp tpl section label
    stamp="$({ stat -f '%m' "$BUILTIN_THEMES" "$BUILTIN_THEMES"/*/ "$BUILTIN_THEMES"/*/colors.toml \
        "$USER_THEMES" "$USER_THEMES"/*/ "$USER_THEMES"/*/colors.toml "$USER_THEMES"/*/ondara-menu*.toml \
        "$USER_TEMPLATES" "$BUILTIN_TEMPLATES/ondara-menu.toml.tpl" "$LIB/palette.awk" "$LIB/render.awk" 2>/dev/null || true; } | tr '\n' ' ')"
    [[ "$stamp" != "$(cat "$MENU_PREVIEWS/.stamp" 2>/dev/null)" ]] || return 0
    tpl="$(template_for ondara-menu.toml)"
    [[ -n "$tpl" ]] || return 0
    work="$(mktemp -d "${TMPDIR:-/tmp}/ondara-menu-previews.XXXXXX")" || return 0
    tmp="$MENU_PREVIEWS.tmp.${BASHPID:-$$}"
    rm -rf -- "$tmp"
    mkdir -p "$tmp"
    while IFS= read -r name; do
        [[ -n "$name" && "$name" != *[[:cntrl:]]* && "$name" != */* ]] || continue
        dir="$work/$name"
        # The same folder theme-set would stage: the built-in copy, then yours on top.
        NEXT_DIR="$dir" stage_theme "$name" 2>/dev/null || continue
        if [[ ! -f "$dir/ondara-menu.toml" ]]; then
            [[ -f "$dir/colors.toml" ]] || continue
            label="$(printf '%s' "$(display_name "$name")" | LC_ALL=C tr -d '\000-\037\177"\\`' | cut -c1-80)"
            { resolve_palette "$dir/colors.toml"; printf 'theme\t%s\ntheme_name\t%s\ntransparent\t1\nbtop_main_bg\t\n' "$name" "$label"; } \
                >"$dir/palette.tsv" 2>/dev/null || continue
            awk -f "$LIB/render.awk" "$dir/palette.tsv" "$tpl" >"$dir/ondara-menu.toml" 2>/dev/null || continue
            for section in "$dir"/ondara-menu.*.toml; do
                [[ -f "$section" ]] || continue
                section="${section##*/}"; section="${section#ondara-menu.}"; section="${section%.toml}"
                [[ "$section" != *\\* ]] || continue
                awk -v section="$section" -f "$LIB/section.awk" "$dir/ondara-menu.$section.toml" "$dir/ondara-menu.toml" >"$dir/ondara-menu.toml.tmp" \
                    && mv -f "$dir/ondara-menu.toml.tmp" "$dir/ondara-menu.toml"
            done
        fi
        cp -- "$dir/ondara-menu.toml" "$tmp/$name.toml"
    done < <(theme_names)
    rm -rf -- "$work"
    printf '%s' "$stamp" >"$tmp/.stamp"
    rm -rf -- "$MENU_PREVIEWS"
    mv -- "$tmp" "$MENU_PREVIEWS"
}

# Thumbnails for the pickers: ~/.cache/ondara/theme-selector/previews/<name>.<ext>,
# symlinks to each theme's preview image, else its default wallpaper.
warm_previews() {
    local stamp name image dir ext start
    stamp="$({ stat -f '%m' "$WALLPAPER_DEFAULTS" "$BUILTIN_THEMES" "$BUILTIN_THEMES"/*/ \
        "$USER_THEMES" "$USER_THEMES"/*/ "$USER_BACKGROUNDS" 2>/dev/null || true; } | tr '\n' ' ')"
    [[ "$stamp" != "$(cat "$PREVIEWS/.stamp" 2>/dev/null)" ]] || return 0
    rm -rf -- "$PREVIEWS"
    mkdir -p "$PREVIEWS"
    while IFS= read -r name; do
        image=""
        for dir in "$USER_THEMES/$name" "$BUILTIN_THEMES/$name"; do
            for image in "$dir"/preview.*; do
                [[ -f "$image" && ! -L "$image" ]] && is_image "$image" && break 2
                image=""
            done
        done
        if [[ -z "$image" ]]; then
            start="$(theme_wallpaper "$name")"
            [[ -z "$start" ]] || image="$(theme_backgrounds "$name" | START="$start" awk '{ n = $0; sub(/.*\//, "", n) } n == ENVIRON["START"] { print; exit }')"
            [[ -n "$image" ]] || image="$(theme_backgrounds "$name" | head -n 1)"
        fi
        [[ -n "$image" ]] || continue
        ext="$(printf '%s' "${image##*.}" | tr '[:upper:]' '[:lower:]')"
        ln -sf "$image" "$PREVIEWS/$name.$ext"
    done < <(theme_names)
    printf '%s' "$stamp" >"$PREVIEWS/.stamp"
}
