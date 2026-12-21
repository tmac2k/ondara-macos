#!/bin/bash
# Checks ondara-omniwm's workspace keys, theme colors, and widgets in a
# throwaway HOME. OmniWM is not
# started, and no real setting is read or changed.
#
# Usage: omniwm/tests/test.sh
set -uo pipefail

OW="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ondara-omniwm-test.XXXXXX")"
trap '[[ -n "${KEEP:-}" ]] || rm -rf "$WORK"' EXIT
PASS=0
FAIL=0

check() {
    local what="$1"; shift
    if "$@"; then PASS=$((PASS + 1)); printf '  ✓ %s\n' "$what"
    else FAIL=$((FAIL + 1)); printf '  ✗ %s\n' "$what"; fi
}
same() { cmp -s "$1" "$2"; }
not() { ! "$@"; }
bound() { # <id> <binding>
    awk -v id="            id = \"$1\"," '$0 == id { print prev; exit } { prev = $0 }' "$S" | grep -qxF "            binding = \"$2\","
}

# A fresh world, with settings.luau as OmniWM 0.9 writes it on its first
# start. $2 is the binding of switchWorkspace.next, $3 of an unrelated hotkey.
setup() {
    W="$WORK/$1"; H="$W/home"; S="$H/.config/omniwm/settings.luau"
    rm -rf -- "$W"; mkdir -p "$H/.config/omniwm"
    cat >"$S" <<LUAU
--!strict
local settings: OmniWMSettings = {
    general = {
        hotkeysEnabled = true,
    },
    hotkeys = {
        {
            binding = "${2:-Unassigned}",
            id = "switchWorkspace.next",
        },
        {
            binding = "Unassigned",
            id = "switchWorkspace.previous",
        },
        {
            binding = "${3:-Option+Left Arrow}",
            id = "focus.left",
        },
    },
}
return settings
LUAU
    cp "$S" "$W/before.luau"
}
kw() { HOME="$H" XDG_CONFIG_HOME="$H/.config" ONDARA_STATE_DIR="$H/state" "$OW/bin/ondara-omniwm" "$@"; }

echo "Setting the keys"
setup fresh
kw workspace-keys
check "next is on Ctrl+Option+Right" bound switchWorkspace.next "Control+Option+Right Arrow"
check "previous is on Ctrl+Option+Left" bound switchWorkspace.previous "Control+Option+Left Arrow"
check "other hotkeys stay" bound focus.left "Option+Left Arrow"
kw restore-workspace-keys
check "uninstalling leaves the file as it was" same "$S" "$W/before.luau"

echo "Your own choices"
setup assigned "Option+N"
kw workspace-keys
check "a hotkey you assigned stays" bound switchWorkspace.next "Option+N"
check "  and the other one is still set" bound switchWorkspace.previous "Control+Option+Left Arrow"
kw restore-workspace-keys
check "  uninstalling leaves yours alone" bound switchWorkspace.next "Option+N"

setup taken "" "Control+Option+Left Arrow"
kw workspace-keys
check "a key another hotkey uses is not taken" bound switchWorkspace.previous "Unassigned"

setup once
kw workspace-keys
sed -i '' 's/binding = "Control+Option+Right Arrow"/binding = "Unassigned"/' "$S"
kw workspace-keys
check "a key you took off stays off" bound switchWorkspace.next "Unassigned"

setup changed
kw workspace-keys
sed -i '' 's/binding = "Control+Option+Left Arrow"/binding = "Option+P"/' "$S"
kw restore-workspace-keys
check "uninstalling leaves a key you changed" bound switchWorkspace.previous "Option+P"
check "  and takes off the one you did not" bound switchWorkspace.next "Unassigned"

echo "No settings yet"
setup none
rm -f "$S"
check "nothing happens before OmniWM has written them" kw workspace-keys
check "  and it can still run later" test ! -e "$H/state/omniwm-workspace-keys.txt"

setup missing
printf -- '--!strict\nlocal settings: OmniWMSettings = {\n}\nreturn settings\n' >"$S"; cp "$S" "$W/before.luau"
kw workspace-keys 2>"$W/err"
check "a hotkey that is not there is reported" grep -q 'no switchWorkspace.next hotkey' "$W/err"
check "  and the file stays as it was" same "$S" "$W/before.luau"

echo "The theme's colors"
# settings.luau and shell/shell.luau as OmniWM 0.9 writes them. $2 goes in
# the default profile's workspaceBar: a text color set before Ondara, or nothing.
colors_setup() {
    W="$WORK/$1"; H="$W/home"; S="$H/.config/omniwm/settings.luau"; SH="$H/.config/omniwm/shell/shell.luau"
    KT="$H/.config/omniwm/shell/themes/ondara.luau"
    rm -rf -- "$W"; mkdir -p "$H/.config/omniwm/shell" "$H/ondara/current/theme"
    cat >"$S" <<'LUAU'
--!strict
-- My settings.
local settings: OmniWMSettings = {
    borders = {
        color = {
            alpha = 1,
            blue = 0.1,
            green = 0.1,
            red = 0.1,
        },
        enabled = true,
        width = 2,
    },
    gaps = {
        size = 8 * 2,
    },
}
return settings
LUAU
    {
        printf 'return {\n    profiles = {\n        default = {\n            leading = {\n                "workspaces",\n            },\n'
        printf '            workspaceBar = {\n                fullWidth = true,\n'
        [[ -z "$2" ]] || printf '%s\n' "$2"
        printf '            },\n        },\n    },\n}\n'
    } >"$SH"
    cp "$S" "$W/settings-before.luau"; cp "$SH" "$W/shell-before.luau"
    cat >"$H/ondara/current/theme/omniwm.toml" <<TOML
# A theme.
[borders.color]
alpha = 1.0000
blue = 0.9000
green = 0.9000
red = 0.9000

[workspaceBar.textColor]
alpha = 1.0000
blue = 0.6784
green = 0.8078
red = 1.0000

[shell.theme]
mode = "light"
background = "#ffffff"
foreground = "#222222"
TOML
}
kc() { ONDARA_CONFIG_DIR="$H/ondara" kw "$@"; }
# Whether the value at a path of a Luau file is the given one, written as
# OmniWM writes it (a table's lines joined with spaces).
luau_is() { # <file> <path> <value>
    local LUAU_AWK
    eval "$(sed -n "/^LUAU_AWK='$/,/^'$/p" "$OW/bin/ondara-omniwm")"
    [[ "$(awk -v mode=get -v path="$2" "$LUAU_AWK" "$1" | tr -s ' \n' ' ' | sed 's/ $//')" == "$3" ]]
}
TEXT=profiles.default.workspaceBar.textColor

colors_setup fresh ""
kc theme
check "the border gets the theme's color" luau_is "$S" borders.color "{ alpha = 1.0000, blue = 0.9000, green = 0.9000, red = 0.9000, }"
check "  and its width and the rest of the file stay" bash -c "grep -q 'width = 2,' '$S' && grep -q 'size = 8 \* 2,' '$S' && grep -q -- '-- My settings.' '$S'"
check "  with no gradient for a single color" luau_is "$S" borders.gradient ""
check "the bar text gets the theme's color" luau_is "$SH" "$TEXT" "{ alpha = 1.0000, blue = 0.6784, green = 0.8078, red = 1.0000, }"
check "  in the shell profile only" not grep -q textColor "$S"
check "  and the profile's other settings stay" luau_is "$SH" profiles.default.workspaceBar.fullWidth true
cp "$S" "$W/settings-themed.luau"; cp "$SH" "$W/shell-themed.luau"
kc theme
check "a second switch changes nothing" bash -c "cmp -s '$S' '$W/settings-themed.luau' && cmp -s '$SH' '$W/shell-themed.luau'"
kc restore-borders
check "uninstalling turns Custom Text Color off again" same "$SH" "$W/shell-before.luau"
check "  and puts the border back" same "$S" "$W/settings-before.luau"
check "  and forgets the values it kept" test ! -e "$H/state/omniwm-before"

colors_setup yours $'                textColor = {\n                    alpha = 1,\n                    blue = 1,\n                    green = 0.2,\n                    red = 0.1,\n                },'
kc theme
check "a text color you set gives way to the theme's" luau_is "$SH" "$TEXT" "{ alpha = 1.0000, blue = 0.6784, green = 0.8078, red = 1.0000, }"
check "  as the only one" test "$(grep -c 'textColor = {' "$SH")" = 1
kc restore-borders
check "  and comes back on uninstall" same "$SH" "$W/shell-before.luau"

colors_setup gradient ""
cat >>"$H/ondara/current/theme/omniwm.toml" <<'TOML'

[borders.gradient]
direction = "topRightToBottomLeft"
enabled = true

[borders.gradient.end]
alpha = 1.0000
blue = 0.5000
green = 0.5000
red = 0.5000

[borders.gradient.start]
alpha = 1.0000
blue = 0.9000
green = 0.9000
red = 0.9000
TOML
sed -i '' 's/^        width = 2,$/&\'$'\n''        darkColor = {\'$'\n''            alpha = 1,\'$'\n''            blue = 0,\'$'\n''            green = 0,\'$'\n''            red = 0,\'$'\n''        },/' "$S"
cp "$S" "$W/settings-before.luau"
kc theme
check "a gradient theme gets a gradient border" luau_is "$S" borders.gradient.direction '"topRightToBottomLeft"'
check "  with end written so Luau takes it" luau_is "$S" 'borders.gradient.end' "{ alpha = 1.0000, blue = 0.5000, green = 0.5000, red = 0.5000, }"
check "  and grep agrees" grep -q '\["end"\] = {' "$S"
check "  and a dark color of yours gives way" luau_is "$S" borders.darkColor ""
kc restore-borders
check "  which comes back on uninstall, gradient gone" same "$S" "$W/settings-before.luau"

colors_setup bar ""
kc theme
check "the bar gets a shell theme of its own" grep -q '^        background = "#ffffff",$' "$KT"
check "  in Luau, as OmniWM 0.9 reads them" bash -c "head -n 2 '$KT' | grep -qx 'return {'"
check "  the same on OmniWM's dark side" test "$(grep -c 'background = "#ffffff",' "$KT")" = 2
check "  which the profile uses" luau_is "$SH" profiles.default.theme '"ondara"'
check "  and fills the bar with" luau_is "$SH" profiles.default.workspaceBar.barFill '"background"'
check "  and settings.luau gets border colors only" not grep -q -e ondara -e barFill "$S"
kc theme
check "a second switch keeps one theme line" test "$(grep -c 'theme = ' "$SH")" = 1
check "  and one bar fill" test "$(grep -c 'barFill = ' "$SH")" = 1
sed -i '' -e 's/^mode = "light"$/mode = "dark"/' -e 's/#ffffff/#000000/' "$H/ondara/current/theme/omniwm.toml"
kc theme
check "a dark theme turns the bar black" grep -q 'background = "#000000",' "$KT"
kc restore-borders
check "uninstalling takes the shell theme away" test ! -e "$KT"
check "  and the theme and bar fill out of shell.luau" same "$SH" "$W/shell-before.luau"
check "  and leaves settings.luau as it was" same "$S" "$W/settings-before.luau"

colors_setup bar-yours ""
sed -i '' 's/^        default = {$/&\'$'\n''            theme = "dracula",/' "$SH"; cp "$SH" "$W/shell-before.luau"
kc theme
check "a shell theme you chose gives way to Ondara's" luau_is "$SH" profiles.default.theme '"ondara"'
kc restore-borders
check "  and comes back on uninstall" same "$SH" "$W/shell-before.luau"

colors_setup bar-profile ""
sed -i '' 's/^return {$/&\'$'\n''    profile = "work",/; s/^    profiles = {$/&\'$'\n''        work = {\'$'\n''            leading = {},\'$'\n''        },/' "$SH"; cp "$SH" "$W/shell-before.luau"
kc theme
check "the profile in use gets the colors" luau_is "$SH" profiles.work.theme '"ondara"'
check "  with the tables it lacked made" luau_is "$SH" profiles.work.workspaceBar.barFill '"background"'
check "  and the default profile is left alone" luau_is "$SH" profiles.default.theme ""
kc restore-borders
check "  and uninstalling takes them away again" same "$SH" "$W/shell-before.luau"

colors_setup bar-old ""
sed -i '' '/^\[shell\.theme\]$/,$d' "$H/ondara/current/theme/omniwm.toml"
kc theme
check "a theme without a shell theme leaves the bar alone" not grep -q -e 'theme = ' -e barFill "$SH"
check "  and makes no shell theme" test ! -e "$KT"

colors_setup bar-bad ""
printf 'background = "$(touch /tmp/x)"\n' >>"$H/ondara/current/theme/omniwm.toml"
refused() { ! kc theme 2>/dev/null; }
check "a shell theme that is not colors is refused" refused
check "  and nothing is changed" bash -c "cmp -s '$SH' '$W/shell-before.luau' && cmp -s '$S' '$W/settings-before.luau'"

colors_setup borders-bad ""
printf '\n[borders.color.x]\nos = "execute"\n' >>"$H/ondara/current/theme/omniwm.toml"
check "border tables that are not colors are refused" refused
check "  and settings.luau stays as it was" same "$S" "$W/settings-before.luau"

colors_setup noshell ""
rm -f "$SH"
check "no shell.luau yet: the border still changes" kc theme
check "  and none is made" test ! -e "$SH"

colors_setup noborders ""
printf -- '--!strict\nlocal settings: OmniWMSettings = {\n}\nreturn settings\n' >"$S"; cp "$S" "$W/settings-before.luau"
kc theme
check "settings without borders get a borders table" luau_is "$S" borders.color.red 0.9000
kc theme
check "  kept as one table Ondara made" test "$(ls "$H/state/omniwm-before" | grep -c '^settings@')" = 1
kc restore-borders
check "  and uninstalling leaves the file as it was" same "$S" "$W/settings-before.luau"

colors_setup linked ""
mkdir -p "$W/dotfiles"; mv "$S" "$W/dotfiles/settings.luau"; ln -s "$W/dotfiles/settings.luau" "$S"
kc theme
check "settings.luau linked to your dotfiles stays a link" test -L "$S"
check "  and the file it points to gets the colors" luau_is "$W/dotfiles/settings.luau" borders.color.red 0.9000

colors_setup old-omniwm ""
mv "$S" "$H/.config/omniwm/settings.toml"
kc theme 2>"$W/err"
check "an OmniWM older than 0.9 is reported" grep -q 'older than 0.9' "$W/err"
check "  and nothing is written" bash -c "test ! -e '$S' && test ! -e '$KT'"

echo "A kept value that is not plain data"
colors_setup tampered ""
kc theme
printf 'os.execute("touch %s")\n' "$W/ran" >"$H/state/omniwm-before/settings@borders.color.luau"
kc restore-borders 2>"$W/err"
check "is not written into settings.luau" not grep -q 'os.execute' "$S"
check "  and it says so" grep -q 'not a value Ondara kept' "$W/err"
check "  while the bar's values still go back" same "$SH" "$W/shell-before.luau"
check "the record folder is yours only" test "$(stat -f %Lp "$H/state")" = 700

echo "Colors kept by Ondara for OmniWM 0.8"
# OmniWM 0.9 converted settings that hold Ondara's colors; the colors from
# before Ondara are in the TOML state files Ondara kept then.
colors_setup legacy ""
mkdir -p "$H/state" "$H/.config/omniwm/shell/themes"
printf '# Written by ondara-omniwm from the Ondara theme; changes here are replaced.\n[light]\n' >"$H/.config/omniwm/shell/themes/ondara.toml"
printf '# Border colors before.\n[borders.color]\nalpha = 1.0\nblue = 0.3\ngreen = 0.2\nred = 0.1\n' >"$H/state/omniwm-borders-before.toml"
: >"$H/state/omniwm-text-before.toml"
printf 'theme\ttheme = "nord"\nbarFill\t\nmode\tmode = "dark"\n' >"$H/state/omniwm-shell-before.tsv"
kc theme
check "they become the values to restore" test -s "$H/state/omniwm-before/settings@borders.color.luau"
check "  and the TOML state files go" bash -c "! ls '$H'/state/omniwm-*-before.* 2>/dev/null | grep -q ."
check "  and so does the TOML shell theme OmniWM no longer reads" test ! -e "$H/.config/omniwm/shell/themes/ondara.toml"
kc restore-borders
check "uninstalling puts back the border from before Ondara" luau_is "$S" borders.color "{ alpha = 1.0, blue = 0.3, green = 0.2, red = 0.1, }"
check "  and the shell theme from before" luau_is "$SH" profiles.default.theme '"nord"'
check "  with no text color or bar fill" not grep -q -e textColor -e barFill "$SH"

echo "The Ondara logo"
# omniwm.sh's helpers in a throwaway HOME; OmniWM is not asked to reload.
logo() { HOME="$H" XDG_CONFIG_HOME="$H/.config" bash -c 'source "$1/omniwm.sh"; shift; "$@"' _ "$OW" "$@"; }
logo_setup() { W="$WORK/$1"; H="$W/home"; L="$H/.config/omniwm/shell/widgets/apple-menu/init.luau"; rm -rf -- "$W"; mkdir -p "$H/.config/omniwm/shell/widgets"; }

logo_setup fresh
check "with no widget, the built-in Apple logo is current" test "$(logo omniwm_logo_current)" = apple
check "  and up to date, so nothing is installed by default" logo omniwm_logo_up_to_date apple
check "it goes in the shell's widgets folder" logo omniwm_logo_install
check "  as Ondara's apple-menu widget" same "$L" "$OW/shell/apple-menu/init.luau"
check "  and counts as up to date" logo omniwm_logo_up_to_date ondara
check "  and is identified as the Ondara logo" test "$(logo omniwm_logo_current)" = ondara
check "it draws Ondara's mark as a path, with no images" bash -c "grep -q 'ui.path' '$L' && ! grep -q -e applelogo -e 'ui.image' -e omniwm.asset '$L'"
check "  and still opens the Apple menu" grep -q '"menu apple"' "$L"
check "installing again is fine" logo omniwm_logo_install
logo omniwm_logo_remove
check "uninstalling takes it away" test ! -e "$L"
check "  and its folder, so OmniWM's own is used" test ! -e "$(dirname "$L")"
check "  but the widgets folder stays" test -d "$H/.config/omniwm/shell/widgets"
check "an unknown logo is refused" not logo omniwm_logo_install omarchy

echo "Logos an older Ondara installed"
retired_setup() {
    logo_setup "$1"; D="$(dirname "$L")"; mkdir -p "$D"
    printf -- '-- Ondara: Rainbow Blinds\n' >"$L"
    : >"$D/ondara-image-button.luau"; : >"$D/ondara-rainbow-blinds.png"
}
retired_setup retired-apple
check "an older Ondara logo is identified as retired" test "$(logo omniwm_logo_current)" = retired
check "  and is up to date as neither choice" bash -c "! (HOME='$H' XDG_CONFIG_HOME='$H/.config'; source '$OW/omniwm.sh'; omniwm_logo_up_to_date apple || omniwm_logo_up_to_date ondara)"
check "restoring the built-in logo removes it" logo omniwm_logo_remove
check "  with its images and button" bash -c "! ls '$D'/ondara-* 2>/dev/null | grep -q ."
check "  and the empty widget folder" test ! -e "$D"
retired_setup retired-ondara
check "choosing the Ondara logo replaces it" logo omniwm_logo_install ondara
check "  with Ondara's widget" same "$L" "$OW/shell/apple-menu/init.luau"
check "  and removes its images and button" bash -c "test ! -e '$D/ondara-image-button.luau' && test ! -e '$D/ondara-rainbow-blinds.png'"
logo_setup omarchy-glyph
mkdir -p "$(dirname "$L")"; printf -- '-- Ondara: the Omarchy logo in place of the Apple logo\n' >"$L"
check "the older Omarchy glyph widget is retired too" test "$(logo omniwm_logo_current)" = retired

logo_setup yours
mkdir -p "$(dirname "$L")"; printf -- '-- my own apple menu\n' >"$L"; cp "$L" "$W/yours.luau"
check "an apple-menu widget of yours is not replaced" not logo omniwm_logo_install
check "  and stays as it was" same "$L" "$W/yours.luau"
logo omniwm_logo_remove
check "  and uninstalling leaves it" same "$L" "$W/yours.luau"

echo "The volume icon"
logo_setup volume; V="$H/.config/omniwm/shell/widgets/volume/init.luau"
check "it goes in the shell's widgets folder" logo omniwm_widget_install volume
check "  as Ondara's volume widget" same "$V" "$OW/shell/volume/init.luau"
check "  and counts as up to date" logo omniwm_widget_up_to_date volume
check "the bar shows the speaker icon, not the percentage" bash -c "sed -n '/^function render/,/^end/p' '$V' | grep -q 'm.symbol' && ! sed -n '/^function render/,/^end/p' '$V' | grep -q percent"
check "  and needs no require, which OmniWM keeps to its own widgets" not grep -q 'require(' "$V"
check "the logo is left alone" test ! -e "$L"
logo omniwm_widget_remove volume
check "uninstalling takes it away" test ! -e "$(dirname "$V")"

logo_setup volume-yours; V="$H/.config/omniwm/shell/widgets/volume/init.luau"
mkdir -p "$(dirname "$V")"; printf -- '-- my own volume\n' >"$V"; cp "$V" "$W/yours.luau"
check "a volume widget of yours is not replaced" not logo omniwm_widget_install volume
logo omniwm_widget_remove volume
check "  and uninstalling leaves it" same "$V" "$W/yours.luau"

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
((FAIL == 0))
