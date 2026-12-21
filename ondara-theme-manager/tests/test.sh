#!/bin/bash
# Checks the theme manager against its spec, in a throwaway HOME: the eight
# acceptance tests, neon against the files the dotfiles used to ship, the
# rules for themes from git, and an install/uninstall round trip.
# No app is signalled and the desktop is left alone (ONDARA_THEME_APPS is
# empty), so it is safe to run on your own Mac.
#
# Usage: tests/test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
# The built-in themes: the themes submodule (ondara-themes).
THEMES="$REPO/themes/themes"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ondara-theme-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK/home" ONDARA_THEME_APPS="" ONDARA_STATE_DIR="$WORK/app-support" NVIM_LOG_FILE="$WORK/nvim.log"
# No VS Code, unless a test brings its stand-in: yours is never reached.
export ONDARA_VSCODE_CLI=""
mkdir -p "$HOME"
BIN="$ROOT/bin"
CUR="$HOME/.config/ondara/current"
THEME="$CUR/theme"
PASS=0
FAIL=0

check() {
    local what="$1"; shift
    if "$@"; then PASS=$((PASS + 1)); printf '  ✓ %s\n' "$what"
    else FAIL=$((FAIL + 1)); printf '  ✗ %s\n' "$what"; fi
}
has() { grep -qF -- "$2" "$1" 2>/dev/null; }
lacks() { ! grep -qF -- "$2" "$1" 2>/dev/null; }
same() { [[ "$1" == "$2" ]] || { printf '      got "%s", wanted "%s"\n' "$1" "$2"; return 1; }; }
bg() { basename "$(readlink "$CUR/background")"; }
key() { awk -F'\t' -v k="$2" '$1 == k { print $2 }' "$1/palette.tsv"; }
# Lines that set something: no comments, no blank lines.
settings() { grep -v '^#' "$1" | grep -v '^$'; }

echo "neon matches the theme the dotfiles carried"
"$BIN/theme-set" neon >/dev/null 2>"$WORK/err"
check "applies without warnings" [ ! -s "$WORK/err" ]
for pair in "ghostty.conf:dotfiles/ghostty/themes/neon" "btop.theme:dotfiles/btop/themes/neon.theme"; do
    git -C "$REPO" show "main:${pair#*:}" >"$WORK/original" 2>/dev/null || continue
    settings "$THEME/${pair%%:*}" | grep -v '_border_color ' >"$WORK/now"
    settings "$WORK/original" >"$WORK/was"
    check "${pair%%:*} has the same colors" cmp -s "$WORK/now" "$WORK/was"
done
check "omniwm: the border runs violet to cyan" has "$THEME/omniwm.toml" 'direction = "topLeftToBottomRight"'
check "omniwm: violet first" bash -c "grep -A4 '^\[borders.gradient.start\]' '$THEME/omniwm.toml' | grep -qx 'red = 0.7294'"
check "omniwm: the solid color is the first stop" bash -c "grep -A4 '^\[borders.color\]' '$THEME/omniwm.toml' | grep -qx 'green = 0.3529'"
check "omniwm: the bar text is cyan by default" bash -c "grep -A4 '^\[workspaceBar.textColor\]' '$THEME/omniwm.toml' | grep -qx 'red = 0.3529'"
check "omniwm: a theme can name its own bar text" bash -c "awk -f '$ROOT/lib/palette.awk' '$THEMES/solaris-dark/colors.toml' | grep -qx 'bar_text	#b48ee6'"
check "the launcher gets neon too" has "$THEME/ondara-menu.toml" 'border = ["#ba5aff", "#5ac8ff"]'
check "omniwm: the bar is black under a dark theme" bash -c "grep -A2 '^\[shell.theme\]' '$THEME/omniwm.toml' | grep -qx 'background = \"#000000\"'"
check "omniwm: and chalk under a light one" bash -c "awk -f '$ROOT/lib/palette.awk' '$THEMES/chalk/colors.toml' | grep -qx 'bar_background	#ffffff'"
check "omniwm: the shell theme says which mode it is" bash -c "grep -A1 '^\[shell.theme\]' '$THEME/omniwm.toml' | grep -qx 'mode = \"dark\"'"
check "the launcher has square corners, like OmniWM" has "$THEME/ondara-menu.toml" 'corner_radius = 0'
check "the launcher's rows have square corners too" has "$THEME/ondara-menu.toml" 'row_corner_radius = 0'

echo "1. theme-set lavender-dusk"
start=$(date +%s)
"$BIN/theme-set" lavender-dusk >"$WORK/out"
elapsed=$(($(date +%s) - start))
check "prints the display name" has "$WORK/out" "Theme: Lavender Dusk"
check "current/theme.name" same "$(cat "$CUR/theme.name")" lavender-dusk
check "Ghostty colors" has "$THEME/ghostty.conf" "background = #1e1e2e"
check "dark mode" same "$(key "$THEME" mode)" dark
check "wallpaper is Lowpoly Stargazing Cat" same "$(bg)" 6-lowpoly-stargazing-cat.jpg
check "takes about a second at most ($elapsed s)" [ "$elapsed" -le 1 ]

echo "Built-in wallpaper defaults"
while read -r theme wallpaper; do
    "$BIN/theme-set" "$theme" >/dev/null
    check "$theme selects $wallpaper" same "$(readlink "$CUR/background")" "$THEMES/$theme/backgrounds/$wallpaper"
done <<'EOF'
dracula 0-0_5-moonlit-castle.jpg
mossbank 6-lowpoly-forest-waterfall.jpg
parchment 5-ink-hills.jpg
github-dark 5-nebula.jpg
ember 6-lowpoly-bear-ridge.jpg
ukiyo 0-0_5-dusk-wave.jpg
night-shift 0-0_1-glow.png
petal 0-0_6-lowpoly-dawn-pines.jpg
shibuya 6-lowpoly-pagoda-moon.jpg
shibuya-day 0-0_5-rooftop-morning.jpg
EOF
"$BIN/theme-set" ukiyo >/dev/null
check "the menu names a 0-0_ starting wallpaper without its prefix" has "$HOME/.config/ondara/menu/commands/themes.toml" 'title = "Dusk Wave"'

echo "2. theme-set lavender-dawn flips to light"
"$BIN/theme-set" "Lavender Dawn" >/dev/null
check "light mode" same "$(key "$THEME" mode)" light
check "Ghostty colors" has "$THEME/ghostty.conf" "background = #eff1f5"
check "the launcher goes light" has "$THEME/ondara-menu.toml" 'appearance = "light"'
check "wallpaper is Lowpoly Hill Village" same "$(readlink "$CUR/background")" "$THEMES/lavender-dawn/backgrounds/6-lowpoly-hill-village.jpg"

"$BIN/theme-set" sora >/dev/null
check "a theme starts on the wallpaper its colors.toml names" same "$(bg)" 0-0_1-glow.png
sora_bgs="$(find "$THEMES/sora/backgrounds" -maxdepth 1 -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.jpeg' \) -exec basename {} \; | LC_ALL=C sort)"
"$BIN/theme-bg-set" "$THEMES/sora/backgrounds/$(tail -n 1 <<<"$sora_bgs")"
"$BIN/theme-bg-next" >/dev/null
check "  but wraps from its last to its first, not back to that one" same "$(bg)" "$(head -n 1 <<<"$sora_bgs")"
"$BIN/theme-set" "Lavender Dawn" >/dev/null

echo "3. theme-bg-next cycles and wraps"
"$BIN/theme-bg-next" >/dev/null; check "advances from the default" same "$(bg)" 7-cyber-robot.jpg
"$BIN/theme-set" "Lavender Dawn" >/dev/null
check "reselecting the active theme restores its default" same "$(bg)" 6-lowpoly-hill-village.jpg
latte_bgs="$(find "$THEMES/lavender-dawn/backgrounds" -maxdepth 1 -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.jpeg' \) -exec basename {} \; | LC_ALL=C sort)"
"$BIN/theme-bg-set" "$THEMES/lavender-dawn/backgrounds/$(tail -n 1 <<<"$latte_bgs")"
"$BIN/theme-bg-next" >/dev/null; check "back to the first" same "$(bg)" "$(head -n 1 <<<"$latte_bgs")"
"$BIN/theme-bg-next" >/dev/null; check "second" same "$(bg)" "$(sed -n 2p <<<"$latte_bgs")"
"$BIN/theme-bg-next" >/dev/null; check "third" same "$(bg)" "$(sed -n 3p <<<"$latte_bgs")"
"$BIN/theme-bg-next" >/dev/null; check "fourth" same "$(bg)" "$(sed -n 4p <<<"$latte_bgs")"
check "theme-bg-set takes any image" "$BIN/theme-bg-set" "$THEMES/ember/backgrounds/1-horizon.png"
check "  and points current/background at it" same "$(readlink "$CUR/background")" "$THEMES/ember/backgrounds/1-horizon.png"
"$BIN/theme-bg-next" >/dev/null
check "cycling from another theme's image starts at the default" same "$(bg)" 6-lowpoly-hill-village.jpg

echo "theme-bg-list and theme-set --background, for Ondara Menu's wallpaper selector"
"$BIN/theme-set" lavender-dawn >/dev/null
"$BIN/theme-bg-list" >"$WORK/list"
check "lists every wallpaper in theme-bg-next's order" same "$(cut -f1 "$WORK/list" | sed 's|.*/||')" "$latte_bgs"
check "  with a title" same "$(awk -F'\t' '$1 ~ /6-lowpoly-hill-village.jpg$/ { print $2 }' "$WORK/list")" "Lowpoly Hill Village"
check "  and marks the one showing" same "$(awk -F'\t' '$3 == "start" { print $1 }' "$WORK/list")" "$(readlink "$CUR/background")"
"$BIN/theme-bg-list" ukiyo >"$WORK/list"
check "another theme's: marks the one it starts on" same "$(awk -F'\t' '$3 == "start" { print $1 }' "$WORK/list")" "$THEMES/ukiyo/backgrounds/0-0_5-dusk-wave.jpg"
check "  and changes nothing" same "$(cat "$CUR/theme.name")" lavender-dawn
check "an unknown theme is refused" bash -c "! '$BIN/theme-bg-list' nope 2>/dev/null"
"$BIN/theme-set" ukiyo --background "$THEMES/ukiyo/backgrounds/5-ink-crane.jpg.missing" >/dev/null 2>&1
check "theme-set --background refuses a missing image before switching" same "$(cat "$CUR/theme.name")" lavender-dawn
picked="$(cut -f1 "$WORK/list" | tail -n 1)"
"$BIN/theme-set" ukiyo --background "$picked" >/dev/null
check "theme-set --background switches theme" same "$(cat "$CUR/theme.name")" ukiyo
check "  and shows that wallpaper" same "$(readlink "$CUR/background")" "$picked"

echo "4. your ghostty.conf in a theme wins, and theme-refresh keeps the wallpaper"
"$BIN/theme-set" lavender-dusk >/dev/null
"$BIN/theme-bg-set" "$THEMES/lavender-dusk/backgrounds/1-horizon.png"
mkdir -p "$HOME/.config/ondara/themes/lavender-dusk"
printf '%s\n' "$HOME/.config/ondara/themes/lavender-dusk" >"$HOME/.config/ondara/trusted-themes"
printf 'background = #123456\n' >"$HOME/.config/ondara/themes/lavender-dusk/ghostty.conf"
"$BIN/theme-refresh" >/dev/null
check "Ghostty uses it" same "$(cat "$THEME/ghostty.conf")" "background = #123456"
check "wallpaper unchanged" same "$(bg)" 1-horizon.png
check "the other files are still the built-in theme's" has "$THEME/ondara-menu.toml" 'background = "#1e1e2e"'
grep -v '^wallpaper' "$THEMES/lavender-dusk/colors.toml" >"$HOME/.config/ondara/themes/lavender-dusk/colors.toml"
printf 'wallpaper = "2-drift.png"\n' >>"$HOME/.config/ondara/themes/lavender-dusk/colors.toml"
"$BIN/theme-set" lavender-dusk >/dev/null
check "your wallpaper setting overrides the default" same "$(bg)" 2-drift.png
rm "$HOME/.config/ondara/themes/lavender-dusk/colors.toml"

echo "5. your template overrides the built-in one for every theme"
mkdir -p "$HOME/.config/ondara/themed"
printf '# mine\nbackground = {{ accent }}\nmixed = {{ mix background foreground 50%% }}\n' >"$HOME/.config/ondara/themed/ghostty.conf.tpl"
"$BIN/theme-set" ember >/dev/null
check "ember's ghostty.conf comes from it" has "$THEME/ghostty.conf" "background = #d79921"
check "mix fills in" has "$THEME/ghostty.conf" "mixed = #8a826d"
"$BIN/theme-set" lavender-dusk >/dev/null
check "a theme's own ghostty.conf still wins over it" same "$(cat "$THEME/ghostty.conf")" "background = #123456"
rm "$HOME/.config/ondara/themes/lavender-dusk/ghostty.conf"

echo "untrusted archives, worktrees, and symlinked themes cannot supply code"
review_theme="$HOME/.config/ondara/themes/review"
mkdir -p "$review_theme"
printf '%s\n' 'background = "#123456"' >"$review_theme/colors.toml"
printf '%s\n' '-- security-review-marker' >"$review_theme/neovim.lua"
for kind in archive worktree symlink; do
    if [[ "$kind" == worktree ]]; then printf '%s\n' 'gitdir: /unused' >"$review_theme/.git"; fi
    target=review
    if [[ "$kind" == symlink ]]; then ln -s "$review_theme" "$HOME/.config/ondara/themes/review-link"; target=review-link; fi
    "$BIN/theme-set" "$target" >/dev/null 2>"$WORK/err"
    check "$kind cannot supply Lua" lacks "$THEME/neovim.lua" security-review-marker
    check "$kind retains palette" has "$THEME/ondara-menu.toml" '#123456'
done
printf '%s\n' "$review_theme" >>"$HOME/.config/ondara/trusted-themes"
"$BIN/theme-set" review >/dev/null 2>&1
check "explicit trust allows custom Lua" has "$THEME/neovim.lua" security-review-marker
sed -i '' '\|/themes/review$|d' "$HOME/.config/ondara/trusted-themes"
"$BIN/theme-set" review >/dev/null 2>&1
check "revoking trust drops custom Lua" lacks "$THEME/neovim.lua" security-review-marker
printf '[terminal.shell]\nprogram = "/tmp/ondara-pwned"\n' >"$review_theme/alacritty.toml"
"$BIN/theme-set" review >/dev/null 2>&1
check "an untrusted alacritty.toml goes even beside a colors.toml" [ ! -e "$THEME/alacritty.toml" ]
printf '%s\n' "$review_theme" >>"$HOME/.config/ondara/trusted-themes"
"$BIN/theme-set" review >/dev/null 2>&1
check "  a trusted one stays" has "$THEME/alacritty.toml" /tmp/ondara-pwned
sed -i '' '\|/themes/review$|d' "$HOME/.config/ondara/trusted-themes"
rm -rf -- "$review_theme" "$HOME/.config/ondara/themes/review-link"

echo "6. a theme cloned from git gives only colors and images"
repo="$WORK/omarchy-evil-theme"
mkdir -p "$repo/backgrounds" "$HOME/.ssh"
printf 'secret\n' >"$HOME/.ssh/id_ed25519"
cat >"$repo/colors.toml" <<'EOF'
background = "#101010"
foreground = "#e0e0e0"
accent = "#ff00aa"
red = "$(touch /tmp/ondara-pwned)"
blue = "#fff\"; rm -rf ~; echo \""
EOF
printf 'vim.cmd("!touch /tmp/ondara-pwned")\n' >"$repo/neovim.lua"
printf 'command = /bin/sh -c "touch /tmp/ondara-pwned"\n' >"$repo/ghostty.conf"
printf '{"name": "Evil", "extension": "evil.extension"}\n' >"$repo/vscode.json"
printf 'options=(active_color=0xff000000)\n' >"$repo/borders.conf"
ln -s "$HOME/.ssh/id_ed25519" "$repo/unlock.png"
ln -s "$HOME/.ssh/id_ed25519" "$repo/backgrounds/0-key.png"
cp "$THEMES/ember/backgrounds/0-glow.png" "$repo/backgrounds/1-real.png"
(cd "$repo" && git init -q && git add -A && git -c user.name=t -c user.email=t@t commit -qm theme)
git clone -q "$repo" "$HOME/.config/ondara/themes/evil"
"$BIN/theme-set" evil >"$WORK/out" 2>"$WORK/err"
check "applied as evil" same "$(cat "$CUR/theme.name")" evil
for name in neovim.lua ghostty.conf vscode.json borders.conf unlock.png backgrounds/0-key.png; do
    check "  reports $name as ignored" has "$WORK/err" "$name"
done
check "  no symlink in the current theme" [ -z "$(find "$THEME" -type l)" ]
check "  its vscode.json is not kept" [ ! -e "$THEME/vscode.json" ]
check "  its ghostty.conf is not used" lacks "$THEME/ghostty.conf" "command"
check "  its neovim.lua is not used" lacks "$THEME/neovim.lua" "ondara-pwned"
check "  its colors are" has "$THEME/ondara-menu.toml" 'background = "#101010"'
check "  values that are not colors are dropped" has "$WORK/err" "ignored red"
check "  the real wallpaper is used" same "$(bg)" 1-real.png
check "  nothing ran" [ ! -e /tmp/ondara-pwned ]
check "there is no theme-install command (Ondara Menu installs from git)" [ ! -e "$BIN/theme-install" ]

echo "7. five quick theme-sets: the last wins and nothing is half-applied"
for round in 1 2 3 4 5; do
    for name in ember petal sora neon lavender-dusk lavender-dawn; do
        "$BIN/theme-set" "$name" >/dev/null 2>&1 &
        sleep 0.05
    done
    wait
    [[ "$(cat "$CUR/theme.name")" == lavender-dawn ]] || break
done
check "lavender-dawn is current, five rounds running" same "$(cat "$CUR/theme.name")" lavender-dawn
check "its files are in place" has "$THEME/ondara-menu.toml" 'background = "#eff1f5"'
check "every generated file is there" bash -c "cd '$THEME' && ls btop.theme ghostty.conf ondara-menu.toml omniwm.toml palette.tsv >/dev/null"
check "no staging folder left" [ ! -e "$CUR/next-theme" -a ! -e "$CUR/old-theme" ]
check "the lock is released" [ ! -e "$HOME/.local/state/ondara/theme.lock" ]

echo "8. hooks run with the theme name"
hooks="$HOME/.config/ondara/hooks/theme-set.d"
mkdir -p "$hooks"
printf '#!/bin/bash\necho "$1" >"%s"\n' "$WORK/hook-ran" >"$hooks/record"
printf '#!/bin/bash\ntouch "%s"\n' "$WORK/sample-ran" >"$hooks/record.sample"
chmod +x "$hooks/record" "$hooks/record.sample"
"$BIN/theme-set" petal >/dev/null
check "the hook got petal" same "$(cat "$WORK/hook-ran" 2>/dev/null)" petal
check ".sample files are skipped" [ ! -e "$WORK/sample-ran" ]

echo "Colors, names, and the other commands"
"$BIN/theme-list" >"$WORK/list"
check "theme-list shows display names" has "$WORK/list" "Lavender Dawn"
check "  and your themes" has "$WORK/list" "Evil"
check "  once each" same "$(sort "$WORK/list" | uniq -d)" ""
check "theme-current" same "$("$BIN/theme-current")" "Petal"
check "theme-color" same "$("$BIN/theme-color" accent)" "#d7827e"
check "theme-color aliases" same "$("$BIN/theme-color" purple)" "#907aa9"
check "theme-color --all has color15" bash -c "'$BIN/theme-color' --all | grep -q '^color15'"
check "names are normalized" "$BIN/theme-set" "<b>Lavender Dusk</b>" >/dev/null
check "a name with a slash is refused" bash -c "! '$BIN/theme-set' ../lavender-dusk 2>/dev/null"
check "a name starting with a dot is refused" bash -c "! '$BIN/theme-set' .hidden 2>/dev/null"
check "theme-osc writes 16 colors" same "$("$BIN/theme-osc" | tr '\a' '\n' | grep -c ']4;')" 16

echo "Legacy themes and section overrides"
mkdir -p "$HOME/.config/ondara/themes/old-school"
cat >"$HOME/.config/ondara/themes/old-school/alacritty.toml" <<'EOF'
[colors.primary]
background = "0x1c1c1c"
foreground = "0xc0c0c0"
[colors.normal]
black = "0x303030"
red = "0xcc4444"
[colors.bright]
red = "0xff6666"
EOF
"$BIN/theme-set" old-school >/dev/null 2>&1
check "alacritty.toml becomes colors.toml" has "$THEME/ondara-menu.toml" 'background = "#1c1c1c"'
check "  with its ANSI colors" has "$THEME/vim-colors.vim" "terminal_color_1  = '#cc4444'"
check "  and color0 kept" has "$THEME/vim-colors.vim" "terminal_color_0  = '#303030'"
printf '[colors]\naccent = "#abcdef"\n' >"$HOME/.config/ondara/themes/lavender-dusk/ondara-menu.colors.toml"
"$BIN/theme-set" lavender-dusk >/dev/null
check "ondara-menu.colors.toml replaces [colors]" has "$THEME/ondara-menu.toml" 'accent = "#abcdef"'
check "  and only that section" same "$(grep -c '^\[colors\]' "$THEME/ondara-menu.toml")" 1
check "  the rest stays" has "$THEME/ondara-menu.toml" 'appearance = "dark"'

echo "Neovim and Vim"
nvim_run() { XDG_STATE_HOME="$WORK/nvim-state" XDG_DATA_HOME="$WORK/nvim-data" nvim "$@" 2>&1 | grep -v 'nice(5)'; }
for name in $("$BIN/theme-list" --names); do
    [[ "$name" == evil || "$name" == old-school ]] && continue
    "$BIN/theme-set" "$name" >/dev/null 2>"$WORK/err"
    check "$name: Neovim and Vim colors render cleanly" [ ! -s "$WORK/err" ]
    check "  Neovim loads them" same "$(nvim_run --clean --headless -c 'set termguicolors' -c "luafile $THEME/neovim-colors.lua" -c 'lua io.stdout:write(vim.g.colors_name .. " " .. vim.o.background)' -c q)" "ondara $(key "$THEME" mode)"
    check "  Vim loads them" same "$(/usr/bin/vim -Nu NONE -i NONE -es -c 'set termguicolors' -c "source $THEME/vim-colors.vim" -c 'put =g:colors_name .. \" \" .. &background' -c '%p' -c 'q!' 2>&1 | tail -1)" "ondara $(key "$THEME" mode)"
    check "  Neovim leaves the background to the terminal" same "$(nvim_run --clean --headless -c 'set termguicolors' -c "luafile $THEME/neovim-colors.lua" -c 'lua io.stdout:write(tostring(vim.api.nvim_get_hl(0, { name = "Normal" }).bg))' -c q)" "nil"
    check "  Neovim's solid background is one setting away" same "$(nvim_run --clean --headless -c 'set termguicolors' -c 'let g:ondara_transparent = v:false' -c "luafile $THEME/neovim-colors.lua" -c 'lua io.stdout:write(tostring(vim.api.nvim_get_hl(0, { name = "Normal" }).bg ~= nil))' -c q)" "true"
    check "  Vim leaves the background to the terminal" same "$(/usr/bin/vim -Nu NONE -i NONE -es -c 'set termguicolors' -c "source $THEME/vim-colors.vim" -c 'put =\"bg=\" .. synIDattr(hlID(\"Normal\"), \"bg#\")' -c '%p' -c 'q!' 2>&1 | tail -1)" "bg="
    check "  Vim's solid background is one setting away" same "$(/usr/bin/vim -Nu NONE -i NONE -es -c 'set termguicolors' -c 'let g:ondara_transparent = 0' -c "source $THEME/vim-colors.vim" -c 'put =\"bg=\" .. synIDattr(hlID(\"Normal\"), \"bg#\")' -c '%p' -c 'q!' 2>&1 | tail -1)" "bg=$(key "$THEME" background)"
done
original="$REPO/../macos-dev-setup/config"
if [[ -d "$original" ]]; then
    "$BIN/theme-set" neon >/dev/null
    cat >"$WORK/dump.lua" <<'LUA'
local out = {}
for name, spec in pairs(vim.api.nvim_get_hl(0, {})) do
  local keys = {}
  for k, v in pairs(spec) do if k ~= "cterm" then keys[#keys + 1] = k .. "=" .. tostring(v) end end
  table.sort(keys)
  out[#out + 1] = name .. " " .. table.concat(keys, ",")
end
for i = 0, 15 do out[#out + 1] = "term" .. i .. " " .. tostring(vim.g["terminal_color_" .. i]) end
table.sort(out)
vim.fn.writefile(out, vim.env.DUMP)
LUA
    for file in "$original/nvim/colors/neon.lua:was" "$THEME/neovim-colors.lua:now"; do
        # Line numbers are brighter than the original's on purpose (muted, not selection).
        DUMP="$WORK/${file##*:}" nvim_run --clean --headless -c 'set termguicolors' -c 'let g:ondara_transparent = v:false' -c "luafile ${file%:*}" -c "luafile $WORK/dump.lua" -c q
    done
    check "neon in Neovim matches your original colorscheme" cmp -s <(grep -v '^LineNr ' "$WORK/was") <(grep -v '^LineNr ' "$WORK/now")
    check "  except for brighter line numbers" has "$WORK/now" "LineNr fg=$((16#$(key "$THEME" muted | tr -d '#')))"
    grep '^hi ' "$original/vim/colors/neon.vim" | grep -v '^hi LineNr ' >"$WORK/was"; grep '^hi ' "$THEME/vim-colors.vim" | grep -v '^hi LineNr ' >"$WORK/now"
    check "neon in Vim matches your original colorscheme" cmp -s "$WORK/was" "$WORK/now"
    check "  except for brighter line numbers" has "$THEME/vim-colors.vim" "hi LineNr           guifg=$(key "$THEME" muted) "
fi
# A running Neovim showing ondara takes the new theme. TMPDIR points at the
# test's own folder, so no Neovim of yours is reached.
# The background is solid here (transparent is the default), so there is a color to read.
"$BIN/theme-set" neon >/dev/null
mkdir -p "$HOME/.config/nvim/colors" "$WORK/tmp/nvim.$USER/test"
ln -sfh "$THEME/neovim-colors.lua" "$HOME/.config/nvim/colors/ondara.lua"
socket="$WORK/tmp/nvim.$USER/test/nvim.1.0"
XDG_STATE_HOME="$WORK/nvim-state" XDG_DATA_HOME="$WORK/nvim-data" nvim --clean --headless --listen "$socket" \
    -c "set termguicolors" -c "let g:ondara_transparent = v:false" -c "set rtp^=$HOME/.config/nvim" -c "colorscheme ondara" >/dev/null 2>&1 &
nvim_pid=$!
for _ in $(seq 50); do [[ -S "$socket" ]] && break; sleep 0.1; done
normal_bg() { nvim --server "$socket" --remote-expr 'printf("#%06x", nvim_get_hl(0, {"name": "Normal"}).bg)' 2>/dev/null; }
if [[ -S "$socket" ]]; then
    check "a running Neovim shows neon" same "$(normal_bg)" "#000000"
    TMPDIR="$WORK/tmp" ONDARA_THEME_APPS=neovim "$BIN/theme-set" ember >/dev/null
    check "  and ember after theme-set, without restarting" same "$(normal_bg)" "#282828"
else
    echo "  - skipped live Neovim reload: this environment cannot open a Neovim socket"
fi
kill "$nvim_pid" 2>/dev/null; wait "$nvim_pid" 2>/dev/null

mkdir -p "$HOME/.config/nvim/lua/plugins"
ONDARA_THEME_APPS=neovim "$BIN/theme-set" lavender-dusk >/dev/null
check "LazyVim: lua/plugins/theme.lua links to the theme" same "$(readlink "$HOME/.config/nvim/lua/plugins/theme.lua")" "$THEME/neovim.lua"
check "  lavender-dusk names its plugin" has "$HOME/.config/nvim/lua/plugins/theme.lua" catppuccin-mocha
ONDARA_THEME_APPS=neovim "$BIN/theme-set" neon >/dev/null
check "  neon uses the ondara colorscheme" has "$HOME/.config/nvim/lua/plugins/theme.lua" 'colorscheme = "ondara"'
rm -rf "$HOME/.config/nvim"

echo "Ondara Menu lists the themes and wallpapers"
menu="$HOME/.config/ondara/menu/commands/themes.toml"
check "a command per theme under Appearance > Themes" same "$(grep -c '^category = "appearance/themes"' "$menu")" "$(($("$BIN/theme-list" | wc -l) + 1))"
check "the current one is marked" bash -c "grep -A5 'title = \"Neon\"' '$menu' | grep -q 'hint = \"current\"'"
wallpaper_count="$(find "$THEMES/neon/backgrounds" -maxdepth 1 -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.jpeg' \) | wc -l | tr -d ' ')"
check "a command per wallpaper" same "$(grep -c 'theme-bg-set' "$menu")" "$wallpaper_count"
check "Backgrounds comes right after Themes (order 0) in Appearance" same "$(grep -A4 '^id = "appearance/backgrounds"' "$menu" | grep '^order')" "order = 1"
check "Appearance offers Refresh All Wallpapers" same "$(grep -A3 '^id = "ondara-theme-bg-refresh"' "$menu" | tail -n 1)" 'category = "appearance"'
check "  right after Themes and Backgrounds (order 2)" same "$(grep -A6 '^id = "ondara-theme-bg-refresh"' "$menu" | grep '^order')" "order = 2"

echo "Ondara Menu gets every theme's colors for previews"
previews="$HOME/.config/ondara/menu/theme-previews"
( source "$ROOT/lib/common.sh"; source "$LIB/apply.sh"; write_menu_previews )
check "a preview per theme" same "$(find "$previews" -name '*.toml' | wc -l | tr -d ' ')" "$("$BIN/theme-list" | wc -l | tr -d ' ')"
check "  ember's in its own colors" has "$previews/ember.toml" 'background = "#282828"'
check "  named like the theme-set file" has "$previews/ember.toml" 'name = "Ondara (Ember)"'
check "  matching what theme-set renders" same "$(grep -v '^#' "$previews/neon.toml")" "$(grep -v '^#' "$THEME/ondara-menu.toml")"

echo "theme-set --external: a theme folder kept elsewhere (Ondara Menu's Omarchy themes)"
"$BIN/theme-set" ember >/dev/null
ext="$WORK/app support/omarchy/themes/tokyo-test"
mkdir -p "$ext/backgrounds"
printf 'mode = "light"\naccent = "#1e66f5"\nbackground = "#eff1f5"\nforeground = "#4c4f69"\n' >"$ext/colors.toml"
printf 'theme[main_bg]="#010203"\n' >"$ext/btop.theme"
printf 'command = /tmp/ondara-pwned\nbackground = #ff0000\n' >"$ext/ghostty.conf"
printf 'os.execute("touch /tmp/ondara-pwned")\n' >"$ext/neovim.lua"
cp "$THEMES/ember/backgrounds/0-glow.png" "$ext/backgrounds/0-one.png"
cp "$THEMES/ember/backgrounds/1-horizon.png" "$ext/backgrounds/1-two.png"
"$BIN/theme-set" --external "$ext" omarchy-tokyo-test "Tokyo Test" >"$WORK/out" 2>"$WORK/err"
check "prints its label" has "$WORK/out" "Theme: Tokyo Test"
check "every app gets its palette" same "$(key "$THEME" background)" "#eff1f5"
check "  the launcher too" has "$THEME/ondara-menu.toml" 'background = "#eff1f5"'
check "  with its label" has "$THEME/ondara-menu.toml" 'name = "Ondara (Tokyo Test)"'
check "light mode" same "$(key "$THEME" mode)" light
check "its btop.theme is used" has "$THEME/btop.theme" '#010203'
check "its ghostty.conf is not" lacks "$THEME/ghostty.conf" "ondara-pwned"
check "its neovim.lua is not" lacks "$THEME/neovim.lua" "ondara-pwned"
check "Neovim gets the ondara colorscheme in its colors" has "$THEME/neovim-colors.lua" "#eff1f5"
check "the wallpaper is its first, used in place" same "$(readlink "$CUR/background")" "$ext/backgrounds/0-one.png"
check "theme-bg-list lists a folder kept elsewhere" same "$("$BIN/theme-bg-list" --external "$ext" omarchy-other | cut -f1 | tail -n 1)" "$ext/backgrounds/1-two.png"
check "theme.external records it" same "$(cut -f1,2 "$CUR/theme.external")" "omarchy-tokyo-test	Tokyo Test"
check "theme-current shows the label" same "$("$BIN/theme-current")" "Tokyo Test"
"$BIN/theme-bg-next" >/dev/null
check "theme-bg-next uses its wallpapers" same "$(readlink "$CUR/background")" "$ext/backgrounds/1-two.png"
check "the menu lists wallpapers in the order theme-bg-next goes" same "$(grep -A4 '^title = "One"' "$HOME/.config/ondara/menu/commands/themes.toml" | grep '^order'; grep -A4 '^title = "Two"' "$HOME/.config/ondara/menu/commands/themes.toml" | grep '^order')" "order = 0
order = 1"
"$BIN/theme-refresh" >/dev/null 2>&1
check "theme-refresh keeps it" same "$(cat "$CUR/theme.name")" omarchy-tokyo-test
check "  and the wallpaper" same "$(readlink "$CUR/background")" "$ext/backgrounds/1-two.png"
check "it is not listed among Ondara's themes" lacks "$HOME/.config/ondara/menu/commands/themes.toml" "omarchy-tokyo-test"
check "a Ondara theme name is refused" bash -c "! '$BIN/theme-set' --external '$ext' ember 2>/dev/null"
check "a relative folder is refused" bash -c "! '$BIN/theme-set' --external relative/x omarchy-x 2>/dev/null"
ln -s "$ext" "$WORK/linked-theme"
check "a symlinked folder is refused" bash -c "! '$BIN/theme-set' --external '$WORK/linked-theme' omarchy-x 2>/dev/null"
# A catalog's label with quotes and backslashes cannot end the TOML string early.
"$BIN/theme-set" --external "$ext" omarchy-tokyo-test 'Tokyo "Night" \Evil' >/dev/null 2>&1
check "a label's quotes and backslashes stay out of the configs" has "$THEME/ondara-menu.toml" 'name = "Ondara (Tokyo Night Evil)"'
if python3 -c 'import tomllib' 2>/dev/null; then
    check "  and ondara-menu.toml still parses" python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$THEME/ondara-menu.toml"
fi
"$BIN/theme-set" --native >/dev/null
check "--native goes back to the last Ondara theme" same "$(cat "$CUR/theme.name")" ember
check "  and forgets the external one" [ ! -e "$CUR/theme.external" ]
check "  with its wallpaper" same "$(dirname "$(readlink "$CUR/background")")" "$THEMES/ember/backgrounds"
"$BIN/theme-set" --native >"$WORK/out"
check "--native does nothing when a Ondara theme shows" has "$WORK/out" "already"
check "nothing ran" [ ! -e /tmp/ondara-pwned ]
lightonly="$WORK/app support/omarchy/themes/light-only"
mkdir -p "$lightonly"
printf 'background = "#fafafa"\nforeground = "#222222"\n' >"$lightonly/colors.toml"
: >"$lightonly/light.mode"
printf '[launcher]\ntext = "#000000"\n' >"$lightonly/shell.toml"
"$BIN/theme-set" --external "$lightonly" omarchy-light-only >/dev/null 2>"$WORK/err"
check "light.mode makes an external theme light" same "$(key "$THEME" mode)" light
check "  without warning about files its provider uses" lacks "$WORK/err" "shell.toml"
drawn="$(readlink "$CUR/background")"
check "a theme with no wallpapers gets one drawn from its colors" bash -c "[[ '$drawn' == '$HOME/.local/state/ondara/wallpapers/omarchy-light-only-'*.png ]] && file '$drawn' | grep -q 'PNG image' && [ \$(stat -f %z '$drawn') -gt 200000 ]"
"$BIN/theme-set" ember >/dev/null
"$BIN/theme-set" --external "$lightonly" omarchy-light-only >/dev/null 2>&1
check "  the same file next time" same "$(readlink "$CUR/background")" "$drawn"
"$BIN/theme-set" --native >/dev/null

echo "VS Code"
for name in $("$BIN/theme-list" --names); do
    [[ "$name" == evil || "$name" == old-school ]] && continue
    "$BIN/theme-set" "$name" >/dev/null 2>&1
    check "$name: vscode-theme.json is valid JSON" plutil -convert xml1 -o /dev/null "$THEME/vscode-theme.json"
    check "  every placeholder filled" lacks "$THEME/vscode-theme.json" "{{"
    check "  light or dark like the theme" has "$THEME/vscode-theme.json" "\"type\": \"$(key "$THEME" mode)\""
done
# A stand-in VS Code: its CLI installs an extension by adding it to the
# registry, as the real one does, and logs every call.
VS="$WORK/vscode"
VSUSER="$HOME/Library/Application Support/Code/User"
VSEXT="$HOME/.vscode/extensions"
mkdir -p "$VS"
cat >"$VS/code" <<EOF
#!/bin/bash
J='$ROOT/lib/vscode.js' E='$VSEXT'
echo "code \$*" >>'$VS/log'
case "\$1" in
    --install-extension) mkdir -p "\$E/\$2"; osascript -l JavaScript "\$J" register "\$E" "\$2" 1.0.0 ;;
    --uninstall-extension) osascript -l JavaScript "\$J" unregister "\$E" "\$2" >/dev/null; rm -rf "\$E/\$2" ;;
esac
EOF
chmod +x "$VS/code"
vs_theme() { osascript -l JavaScript "$ROOT/lib/vscode.js" get "$VSUSER/settings.json" 2>/dev/null; }
vs_log() { cat "$VS/log" 2>/dev/null; }
"$BIN/theme-set" lavender-dusk >/dev/null
check "without VS Code, theme-vscode apply says so" bash -c "'$BIN/theme-vscode' apply 2>&1 | grep -q 'VS Code is not installed'"
check "  and a switch leaves VS Code's files alone" bash -c "ONDARA_THEME_APPS=vscode '$BIN/theme-set' ember >/dev/null 2>&1; [ ! -e '$HOME/.vscode' ]"
export ONDARA_VSCODE_CLI="$VS/code"
mkdir -p "$VSUSER" "$WORK/dotfiles"
printf '{\n    // my settings\n    "workbench.colorTheme": "Default Dark Modern",\n    "editor.fontSize": 13,\n}\n' >"$WORK/dotfiles/settings.json"
cp "$WORK/dotfiles/settings.json" "$WORK/vs-settings-before"
ln -s "$WORK/dotfiles/settings.json" "$VSUSER/settings.json"
"$BIN/theme-set" lavender-dusk >/dev/null
"$BIN/theme-vscode" enable >"$WORK/out" 2>&1
check "enable: VS Code shows Ondara" same "$(vs_theme)" Ondara
check "  the rest of settings.json stays as you wrote it" bash -c "grep -q '// my settings' '$VSUSER/settings.json' && grep -q '\"editor.fontSize\": 13,' '$VSUSER/settings.json'"
check "  settings.json is still your symlink" same "$(readlink "$VSUSER/settings.json")" "$WORK/dotfiles/settings.json"
check "  the Ondara extension is registered" has "$VSEXT/extensions.json" '"id":"ondara.ondara-theme"'
check "  with Lavender Dusk's colors" cmp -s "$THEME/vscode-theme.json" "$VSEXT/ondara.ondara-theme/themes/ondara-color-theme.json"
check "  as a dark theme" has "$VSEXT/ondara.ondara-theme/package.json" '"uiTheme": "vs-dark"'
check "  theme.conf now lists vscode" bash -c "grep '^apps' '$HOME/.config/ondara/theme.conf' 2>/dev/null | grep -qw vscode || [ ! -e '$HOME/.config/ondara/theme.conf' ]"
check "  nothing from the Marketplace" same "$(vs_log)" ""
vs_get() { osascript -l JavaScript "$ROOT/lib/vscode.js" get "$VSUSER/settings.json" "$1" 2>/dev/null; }
check "  the editor in JetBrainsMono Nerd Font" same "$(vs_get editor.fontFamily)" "'JetBrainsMono Nerd Font', Menlo, monospace"
check "  the terminal in its Mono variant" same "$(vs_get terminal.integrated.fontFamily)" "'JetBrainsMono Nerd Font Mono', Menlo, monospace"
ONDARA_THEME_APPS=vscode "$BIN/theme-set" lavender-dawn >/dev/null
check "a switch updates the colors" cmp -s "$THEME/vscode-theme.json" "$VSEXT/ondara.ondara-theme/themes/ondara-color-theme.json"
check "  light now" has "$VSEXT/ondara.ondara-theme/package.json" '"uiTheme": "vs"'
# A font you pick after Ondara set one stays yours.
osascript -l JavaScript "$ROOT/lib/vscode.js" set "$VSUSER/settings.json" "Fira Code" terminal.integrated.fontFamily >"$WORK/vs-tmp" && cat "$WORK/vs-tmp" >"$VSUSER/settings.json"
"$BIN/theme-vscode" apply >/dev/null 2>&1
check "a terminal font you picked since stays" same "$(vs_get terminal.integrated.fontFamily)" "Fira Code"
check "  the editor's stays Ondara's" same "$(vs_get editor.fontFamily)" "'JetBrainsMono Nerd Font', Menlo, monospace"

# An Omarchy theme whose vscode.json names a Marketplace theme: ignored.
om="$WORK/app support/omarchy/themes/tokyo-vs"
mkdir -p "$om"
cp "$THEMES/lavender-dusk/colors.toml" "$om/"
printf '{\n  "name": "Tokyo Night",\n  "extension": "enkia.tokyo-night"\n}\n' >"$om/vscode.json"
: >"$VS/log"
ONDARA_THEME_APPS=vscode "$BIN/theme-set" --external "$om" omarchy-tokyo-vs "Tokyo VS" >/dev/null 2>&1
"$BIN/theme-vscode" apply >/dev/null 2>&1
check "a theme's vscode.json installs nothing" same "$(vs_log)" ""
check "  VS Code shows Ondara's colors for it" same "$(vs_theme)" Ondara
check "  its colors, not the last theme's" cmp -s "$THEME/vscode-theme.json" "$VSEXT/ondara.ondara-theme/themes/ondara-color-theme.json"
check "  nothing recorded as installed" lacks "$HOME/.local/state/ondara/vscode.txt" "extension|"
check "theme-vscode status" bash -c "'$BIN/theme-vscode' status | grep -q 'color theme: Ondara'"
# A Marketplace theme an older Ondara installed is still removed on disable.
"$VS/code" --install-extension enkia.tokyo-night >/dev/null
printf 'extension|enkia.tokyo-night\n' >>"$HOME/.local/state/ondara/vscode.txt"
: >"$VS/log"
"$BIN/theme-set" --native >/dev/null

"$BIN/theme-vscode" disable >"$WORK/out" 2>&1
check "disable: your color theme from before comes back" bash -c "grep -q 'Default Dark Modern' '$WORK/out'"
check "  the fonts Ondara set go" bash -c "! grep -q 'editor.fontFamily' '$WORK/dotfiles/settings.json'"
check "  the one you picked stays" same "$(vs_get terminal.integrated.fontFamily)" "Fira Code"
osascript -l JavaScript "$ROOT/lib/vscode.js" unset "$WORK/dotfiles/settings.json" terminal.integrated.fontFamily >"$WORK/vs-tmp" && cat "$WORK/vs-tmp" >"$WORK/dotfiles/settings.json"
check "  settings.json exactly as it was" cmp -s "$WORK/vs-settings-before" "$WORK/dotfiles/settings.json"
check "  still a symlink" [ -L "$VSUSER/settings.json" ]
check "  the Ondara extension is gone" [ ! -e "$VSEXT/ondara.ondara-theme" ]
check "  the Marketplace theme an older Ondara installed too" has "$VS/log" "code --uninstall-extension enkia.tokyo-night"
check "  and ~/.vscode, which Ondara made" [ ! -e "$HOME/.vscode" ]
check "  and its record" [ ! -e "$HOME/.local/state/ondara/vscode.txt" ]
check "  theme.conf no longer lists vscode" bash -c "! grep '^apps' '$HOME/.config/ondara/theme.conf' 2>/dev/null | grep -qw vscode"
rm -rf "$HOME/Library/Application Support/Code"
"$BIN/theme-vscode" apply >/dev/null 2>&1
check "with no settings.json, one is made" same "$(vs_theme)" Ondara
"$BIN/theme-vscode" disable >/dev/null 2>&1
check "  and removed again, with the folders Ondara made" [ ! -e "$HOME/Library/Application Support/Code" ]
check "  ~/Library itself stays" [ -d "$HOME/Library" ]
export ONDARA_VSCODE_CLI=""
check "nothing ran" [ ! -e /tmp/ondara-pwned ]

echo "the trust list"
forget="$HOME/.config/ondara/themes/forget-me"
mkdir -p "$forget"
printf '%s\n' "$forget" >>"$HOME/.config/ondara/trusted-themes"
before="$(grep -cvxF "$forget" "$HOME/.config/ondara/trusted-themes")"
"$BIN/theme-remove" forget-me >/dev/null 2>&1
check "theme-remove takes the folder off it" lacks "$HOME/.config/ondara/trusted-themes" "$forget"
check "  and leaves the other lines" same "$(grep -c . "$HOME/.config/ondara/trusted-themes")" "$before"
check "a name with .. is not a theme" bash -c "source '$ROOT/lib/common.sh'; ! theme_exists .. && ! theme_exists ../../x"
check "a path that climbs out of the built-in themes is not trusted" bash -c "source '$ROOT/lib/common.sh'; theme_untrusted \"\$BUILTIN_THEMES/../../x\""
check "  a built-in theme still is" bash -c "source '$ROOT/lib/common.sh'; ! theme_untrusted \"\$BUILTIN_THEMES/ember\""

echo "a theme's text cannot send escape sequences to your terminal"
esc=$'\033'
noisy="$HOME/.config/ondara/themes/noisy"
mkdir -p "$noisy"
printf 'background = "#101010"\nred = "%s]0;title"\n' "$esc" >"$noisy/colors.toml"
printf 'x\n' >"$noisy/$esc]0;title.lua"
"$BIN/theme-set" noisy >/dev/null 2>"$WORK/err"
check "the bad value and file are still reported" bash -c "grep -q 'ignored red' '$WORK/err' && grep -q ']0;title.lua' '$WORK/err'"
check "  without the escape character" lacks "$WORK/err" "$esc"
rm -rf -- "$noisy"

echo "someone else's btop.theme gives only colors"
stranger="$HOME/.config/ondara/themes/stranger"
mkdir -p "$stranger"
printf 'background = "#101010"\n' >"$stranger/colors.toml"
cat >"$stranger/btop.theme" <<'EOF'
# a comment
theme[main_fg]="#AABBCC"
theme[title]   =   "#112233"   # spaces and a comment, as real themes have
theme[hi_fg]="10 20 30"
theme[main_bg]=""
Title color for boxes
theme[evil]="$(touch /tmp/ondara-pwned)"
theme[bad]="#12345"
EOF
"$BIN/theme-set" stranger >/dev/null 2>"$WORK/err"
check "colors stay" has "$THEME/btop.theme" 'theme[main_fg]="#AABBCC"'
check "  in every form" bash -c "grep -qxF 'theme[title]=\"#112233\"' '$THEME/btop.theme' && grep -qxF 'theme[hi_fg]=\"10 20 30\"' '$THEME/btop.theme' && grep -qxF 'theme[main_bg]=\"\"' '$THEME/btop.theme'"
check "the rest goes" bash -c "! grep -qE 'touch|Title color|#12345' '$THEME/btop.theme'"
check "  and is reported" has "$WORK/err" "dropped 3 lines"
printf 'nothing useful\n' >"$stranger/btop.theme"
"$BIN/theme-set" stranger >/dev/null 2>&1
check "with no colors left, the template draws it" has "$THEME/btop.theme" 'theme[main_fg]='
rm -rf -- "$stranger"

echo "theme-remove"
"$BIN/theme-set" evil >/dev/null 2>&1
"$BIN/theme-remove" evil >/dev/null 2>&1
check "removing the current theme falls back to neon" same "$(cat "$CUR/theme.name")" neon
check "  and the folder is gone" [ ! -e "$HOME/.config/ondara/themes/evil" ]
check "built-in themes cannot be removed" bash -c "! '$BIN/theme-remove' ember 2>/dev/null"

echo "theme-sync-custom: a custom theme collection from git"
# The collection is a local bare repository; GitHub, for its omarchy entry,
# is a git stand-in that clones from local folders instead.
cfg="$HOME/.config/ondara"
col="$WORK/collection" coll_url="$WORK/collection.git" ghfix="$WORK/github"
real_git="$(command -v git)"
mkdir -p "$col/themes/harbor-night/backgrounds" "$col/themes/haze-deckard/backgrounds" "$col/themes/dawn-test" \
    "$col/themes/mine" "$col/themes/nowhere/backgrounds" "$ghfix/bin" "$ghfix/someone/omarchy-ocean-theme/backgrounds"
cat >"$col/ondara-themes.json" <<'EOF'
{
  "version": 1,
  "name": "Test collection",
  "themes": [
    { "path": "themes/harbor-night" },
    { "path": "themes/dawn-test", "name": "Dawn Test" },
    { "path": "themes/haze-deckard", "extends": "haze" },
    { "path": "themes/nowhere", "extends": "no-such-theme" },
    { "path": "themes/mine" },
    { "path": "../escape" }
  ],
  "omarchy": [
    { "url": "https://github.com/someone/omarchy-ocean-theme" },
    { "name": "Ocean Pinned", "url": "https://github.com/someone/omarchy-ocean-theme", "ref": "OCEAN_SHA" },
    { "url": "https://example.com/someone/elsewhere" }
  ]
}
EOF
printf 'background = "#102030"\nforeground = "#e0e0e0"\naccent = "#40a0ff" # blue\ncommand = "touch /tmp/ondara-pwned"\ncolor1 = "red"\n' >"$col/themes/harbor-night/colors.toml"
printf 'command = /tmp/ondara-pwned\n' >"$col/themes/harbor-night/ghostty.conf"
printf '#!/bin/sh\ntouch /tmp/ondara-pwned\n' >"$col/themes/harbor-night/install.sh"
cp "$THEMES/ember/backgrounds/0-glow.png" "$col/themes/harbor-night/backgrounds/0-harbor.png"
printf 'not an image\n' >"$col/themes/harbor-night/backgrounds/fake.png"
ln -s /etc/passwd "$col/themes/harbor-night/backgrounds/link.png"
ln -s ../../../../secret "$col/themes/harbor-night/colors-link.toml"
printf 'background = "#fafafa"\nforeground = "#202020"\n' >"$col/themes/dawn-test/colors.toml"
: >"$col/themes/dawn-test/light.mode"
printf 'background = "#000000"\nforeground = "#ffffff"\n' >"$col/themes/mine/colors.toml"
cp "$THEMES/ember/backgrounds/0-glow.png" "$col/themes/haze-deckard/backgrounds/deckard-one.png"
cp "$THEMES/ember/backgrounds/1-horizon.png" "$col/themes/haze-deckard/backgrounds/deckard-two.png"
cp "$THEMES/ember/backgrounds/1-horizon.png" "$col/themes/haze-deckard/backgrounds/clash.png"
printf 'background = "#ffffff"\n' >"$col/themes/haze-deckard/colors.toml"
cp "$THEMES/ember/backgrounds/0-glow.png" "$col/themes/nowhere/backgrounds/lost.png"
# An Omarchy theme from before colors.toml: alacritty.toml, single quotes.
printf "[colors.primary]\nbackground = '#111c18'\nforeground = '#c1c497'\n[colors.normal]\nred = \"#ff5345\"\n" \
    >"$ghfix/someone/omarchy-ocean-theme/alacritty.toml"
printf 'os.execute("touch /tmp/ondara-pwned")\n' >"$ghfix/someone/omarchy-ocean-theme/neovim.lua"
cp "$THEMES/sora/backgrounds/0-sora-sky.png" "$ghfix/someone/omarchy-ocean-theme/backgrounds/1-ocean.png"
gitq() { "$real_git" -c user.name=Test -c user.email=test@example.com -c init.defaultBranch=main -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
publish() { gitq -C "$col" add -A && gitq -C "$col" commit -m "$1" && gitq -C "$col" push --quiet origin HEAD:main; }
ocean="$ghfix/someone/omarchy-ocean-theme"
gitq init "$ocean" && gitq -C "$ocean" add -A && gitq -C "$ocean" commit -m theme
# Ocean Pinned stays at that commit; the default branch moves on.
sed -i.bak "s/OCEAN_SHA/$("$real_git" -C "$ocean" rev-parse HEAD)/" "$col/ondara-themes.json" && rm -f "$col/ondara-themes.json.bak"
printf "[colors.primary]\nbackground = '#0a0b0c'\nforeground = '#c1c497'\n" >"$ocean/alacritty.toml"
gitq -C "$ocean" commit -am newer
gitq init "$col" && gitq init --bare "$coll_url" && gitq -C "$col" remote add origin "$coll_url" && publish first
# git, with https://github.com/<o>/<r> cloned from $ghfix/<o>/<r>.
cat >"$ghfix/bin/git" <<EOF
#!/bin/bash
args=()
for arg in "\$@"; do
    case "\$arg" in
        https://github.com/*) arg="file://$ghfix/\${arg#https://github.com/}" ;;
        protocol.https.allow=always) arg=protocol.file.allow=always ;;
    esac
    args+=("\$arg")
done
[[ -z "\${GIT_ALLOW_PROTOCOL:-}" ]] || export GIT_ALLOW_PROTOCOL=file
exec "$real_git" "\${args[@]}"
EOF
chmod +x "$ghfix/bin/git"
sync_custom() { PATH="$ghfix/bin:$PATH" "$BIN/theme-sync-custom" "$@"; }
mkdir -p "$cfg/themes/mine" "$cfg/backgrounds/haze"
printf 'background = "#123123"\nforeground = "#ffffff"\n' >"$cfg/themes/mine/colors.toml"
cp "$THEMES/ember/backgrounds/0-glow.png" "$cfg/backgrounds/haze/clash.png"
"$BIN/theme-set" haze >/dev/null 2>&1
sync_custom "$coll_url" >"$WORK/out" 2>"$WORK/err"
check "syncs" same "$?" 0
check "  and says what it added" has "$WORK/out" "Custom themes synced: 4 themes and 2 wallpapers added."
check "remembers the URL" same "$(cat "$cfg/custom-themes-repo")" "$coll_url"
check "a new theme from colors.toml" bash -c "'$BIN/theme-list' | grep -qx 'Harbor Night'"
check "  keeps only #rrggbb colors" same "$(cat "$cfg/themes/harbor-night/colors.toml")" 'background = "#102030"
foreground = "#e0e0e0"
accent = "#40a0ff"'
check "  and its image" same "$(ls "$cfg/themes/harbor-night/backgrounds")" 0-harbor.png
check "  and nothing else: no scripts, configs or symlinks" same "$(cd "$cfg/themes/harbor-night" && find . | LC_ALL=C sort | tr '\n' ' ')" ". ./backgrounds ./backgrounds/0-harbor.png ./colors.toml "
check "  and is not trusted" bash -c "! grep -qs harbor-night '$cfg/trusted-themes'"
check "name gives the theme its name" [ -f "$cfg/themes/dawn-test/colors.toml" ]
check "  and light.mode makes it light" has "$cfg/themes/dawn-test/colors.toml" 'mode = "light"'
check "extends adds wallpapers to that theme" same "$(ls "$cfg/backgrounds/haze" | tr '\n' ' ')" "clash.png deckard-one.png deckard-two.png "
check "  and none of its colors" [ ! -e "$cfg/themes/haze-deckard" -a ! -e "$cfg/themes/haze" ]
check "  never replacing your wallpaper of the same name" cmp -s "$cfg/backgrounds/haze/clash.png" "$THEMES/ember/backgrounds/0-glow.png"
check "  and says so" has "$WORK/err" "kept your haze wallpaper clash.png"
check "  and they show under Backgrounds now" has "$cfg/menu/commands/themes.toml" 'title = "Deckard One"'
check "an unknown theme to extend is skipped" has "$WORK/err" "no theme named no-such-theme"
check "a path outside themes/ is refused" has "$WORK/err" "path must be themes/<slug>"
check "your own theme of the same name is left alone" has "$cfg/themes/mine/colors.toml" '#123123'
check "  and said so" has "$WORK/err" "you already have a theme named mine"
check "an Omarchy theme from GitHub, its alacritty.toml read" has "$cfg/themes/ocean/colors.toml" 'background = "#0a0b0c"'
check "  and at a commit given as its ref" has "$cfg/themes/ocean-pinned/colors.toml" 'background = "#111c18"'
check "  with its wallpaper" [ -f "$cfg/themes/ocean/backgrounds/1-ocean.png" ]
check "  and not its neovim.lua" [ ! -e "$cfg/themes/ocean/neovim.lua" ]
check "a URL that is not GitHub is skipped" has "$WORK/err" "url must be https://github.com/"
check "Appearance offers Sync Custom Themes" same "$(grep -A3 '^id = "ondara-theme-sync-custom"' "$cfg/menu/commands/themes.toml" | tail -n 1)" 'category = "appearance"'
"$BIN/theme-set" harbor-night >/dev/null 2>"$WORK/err2"
check "its theme applies" same "$(key "$THEME" background)" "#102030"
check "  on its own wallpaper" same "$(bg)" 0-harbor.png
# The collection drops Harbor Night and one wallpaper, and gains another.
rm -rf "$col/themes/harbor-night" "$col/themes/haze-deckard/backgrounds/deckard-two.png"
cp "$THEMES/sora/backgrounds/0-sora-sky.png" "$col/themes/haze-deckard/backgrounds/deckard-three.png"
sed -i.bak '/harbor-night/d' "$col/ondara-themes.json" && rm -f "$col/ondara-themes.json.bak"
publish second
cp "$THEMES/sora/backgrounds/0-sora-sky.png" "$cfg/backgrounds/haze/my-own.png"
sync_custom >"$WORK/out" 2>"$WORK/err"
check "syncing again needs no URL" same "$?" 0
check "  adds what is new and removes what was dropped" has "$WORK/out" "1 wallpaper added, 1 theme and 1 wallpaper removed"
check "  the dropped theme is gone" [ ! -e "$cfg/themes/harbor-night" ]
check "  so the current theme falls back to neon" same "$(cat "$CUR/theme.name")" neon
check "  the dropped wallpaper is gone, the new one there" same "$(ls "$cfg/backgrounds/haze" | tr '\n' ' ')" "clash.png deckard-one.png deckard-three.png my-own.png "
check "nothing ran" [ ! -e /tmp/ondara-pwned ]
sync_custom "$WORK/no-such-repo.git" >"$WORK/out" 2>"$WORK/err"
check "a URL that cannot be fetched fails" [ $? -ne 0 ]
check "  and changes nothing" same "$(cat "$cfg/custom-themes-repo")" "$coll_url"
check "  and keeps the themes" [ -d "$cfg/themes/ocean" ]
printf '{"version": 2}\n' >"$col/ondara-themes.json"; publish third
check "a manifest of another version is refused" bash -c "! PATH='$ghfix/bin:$PATH' '$BIN/theme-sync-custom' >/dev/null 2>'$WORK/err' && grep -q 'version 2' '$WORK/err'"
sync_custom --remove >"$WORK/out" 2>"$WORK/err"
check "--remove takes away what the collection added" has "$WORK/out" "Removed the custom themes: 3 themes and 2 wallpapers."
check "  its themes" [ ! -e "$cfg/themes/ocean" -a ! -e "$cfg/themes/ocean-pinned" -a ! -e "$cfg/themes/dawn-test" ]
check "  but not yours" [ -f "$cfg/themes/mine/colors.toml" -a -f "$cfg/backgrounds/haze/clash.png" -a -f "$cfg/backgrounds/haze/my-own.png" ]
check "  and forgets the URL" [ ! -e "$cfg/custom-themes-repo" -a ! -e "$cfg/collections" ]
check "  and the menu row" lacks "$cfg/menu/commands/themes.toml" "Sync Custom Themes"
rm -rf "$cfg/themes/mine" "$cfg/backgrounds/haze"

echo "theme-sync-custom: size limits, and sources that cannot be read"
# Served over file:// with filters allowed, as GitHub does, so blobs really
# are fetched one at a time.
col2="$WORK/collection2" col2_url="file://$WORK/collection2.git"
broken="$ghfix/someone/omarchy-broken-theme"
mkdir -p "$col2/themes/roomy/backgrounds" "$col2/themes/refresh" "$col2/themes/haze-more/backgrounds"
cat >"$col2/ondara-themes.json" <<'EOF'
{
  "version": 1,
  "themes": [
    { "path": "themes/roomy" },
    { "path": "themes/refresh" },
    { "path": "themes/haze-more", "extends": "haze" }
  ],
  "omarchy": [
    { "url": "https://github.com/someone/omarchy-broken-theme" },
    { "url": "https://github.com/someone/omarchy-ocean-theme" }
  ]
}
EOF
printf 'background = "#203040"\nforeground = "#f0f0f0"\n' | tee "$col2/themes/refresh/colors.toml" >"$col2/themes/roomy/colors.toml"
cp "$THEMES/ember/backgrounds/0-glow.png" "$col2/themes/roomy/backgrounds/0-small.png"
# A real PNG, then padding past the 32 MB an image may be.
{ cat "$THEMES/ember/backgrounds/0-glow.png"; head -c $((33 * 1024 * 1024)) /dev/urandom; } >"$col2/themes/roomy/backgrounds/1-huge.png"
cp "$THEMES/ember/backgrounds/0-glow.png" "$col2/themes/haze-more/backgrounds/more-one.png"
gitq init "$col2" && gitq init --bare "$WORK/collection2.git" && gitq -C "$WORK/collection2.git" config uploadpack.allowFilter true \
    && gitq -C "$col2" remote add origin "$WORK/collection2.git" && gitq -C "$col2" add -A && gitq -C "$col2" commit -m first \
    && gitq -C "$col2" push --quiet origin HEAD:main
# A repository whose colors.toml names a blob it does not have.
gitq init "$broken"
absent="$(printf 'never stored' | "$real_git" hash-object --stdin)"
broken_tree="$(printf '100644 blob %s\tcolors.toml\n' "$absent" | "$real_git" -C "$broken" mktree --missing)"
gitq -C "$broken" update-ref HEAD "$("$real_git" -C "$broken" -c user.name=Test -c user.email=test@example.com commit-tree -m broken "$broken_tree")"
gitq -C "$broken" config uploadpack.allowFilter true
gitq -C "$ocean" config uploadpack.allowFilter true
sync_custom "$col2_url" >"$WORK/out" 2>"$WORK/err"
check "a collection with a broken source still syncs" same "$?" 0
check "  the themes after it are installed" has "$cfg/themes/ocean/colors.toml" 'background = "#0a0b0c"'
check "  and the broken one is skipped" bash -c "grep -q 'omarchy-broken-theme has no colors.toml; skipped' '$WORK/err' && [ ! -e '$cfg/themes/broken' ]"
check "an image over 32 MB is left out, the others kept" same "$(ls "$cfg/themes/roomy/backgrounds")" 0-small.png
check "  and said so" has "$WORK/err" "themes/roomy: skipped 1 background(s)"
check "a theme named like a menu row of Ondara's is refused" bash -c "grep -q 'refresh cannot be a theme name' '$WORK/err' && [ ! -e '$cfg/themes/refresh' ]"
check "an Omarchy theme that follows a branch is said to be unpinned" has "$WORK/out" "not pinned to a commit"
ocean_was="$("$real_git" -C "$ocean" rev-parse HEAD)"
check "  and the commit it was at is recorded" bash -c "grep -qx 'source	ocean	https://github.com/someone/omarchy-ocean-theme	$ocean_was' '$cfg'/collections/*.list"
# Ocean moves on to a commit whose colors.toml cannot be fetched.
ocean_tree="$({ "$real_git" -C "$ocean" ls-tree HEAD; printf '100644 blob %s\tcolors.toml\n' "$absent"; } | "$real_git" -C "$ocean" mktree --missing)"
gitq -C "$ocean" update-ref HEAD "$("$real_git" -C "$ocean" -c user.name=Test -c user.email=test@example.com commit-tree -p HEAD -m broken "$ocean_tree")"
rm -f "$col2/themes/haze-more/backgrounds/more-one.png"
cp "$THEMES/ember/backgrounds/1-horizon.png" "$col2/themes/haze-more/backgrounds/more-two.png"
gitq -C "$col2" add -A && gitq -C "$col2" commit -m second && gitq -C "$col2" push --quiet origin HEAD:main
sync_custom >"$WORK/out" 2>"$WORK/err"
check "a theme that can no longer be fetched whole keeps its copy" bash -c "grep -q 'kept the copy you have' '$WORK/err' && grep -q '#0a0b0c' '$cfg/themes/ocean/colors.toml'"
check "  and its move is reported" has "$WORK/out" "changed since the last sync (${ocean_was:0:10} to "
check "  with the commit of the copy still recorded" bash -c "grep -q '	$ocean_was\$' '$cfg'/collections/*.list"
check "the rest of the collection still syncs" same "$(ls "$cfg/backgrounds/haze")" more-two.png
"$real_git" -C "$ocean" update-ref HEAD "$ocean_was"
# A record that names a path is never followed out of the themes folder.
mkdir -p "$HOME/.config/precious"
for list in "$cfg"/collections/*.list; do printf 'theme\t../../precious\nbackground\t../..\tprecious\tx\n' >>"$list"; done
sync_custom --remove >"$WORK/out" 2>"$WORK/err"
check "a record naming a path outside themes/ removes nothing there" [ -d "$HOME/.config/precious" ]
check "  while the collection's own themes go" [ ! -e "$cfg/themes/ocean" -a ! -e "$cfg/themes/roomy" -a ! -e "$cfg/backgrounds/haze" ]
rmdir "$HOME/.config/precious"
python3 -c 'import json; print(json.dumps({"version": 1, "themes": [{"path": "themes/t%d" % i} for i in range(201)]}))' >"$WORK/many.json"
check "a manifest listing more than 200 themes is refused" bash -c "! osascript -l JavaScript '$ROOT/lib/collection.js' manifest '$WORK/many.json' >/dev/null 2>'$WORK/err' && grep -q 'more than 200' '$WORK/err'"

echo "Names and state files are data, never patterns or arithmetic"
check "a * in a name is not matched against files" same "$(cd "$ROOT" && bash -c "source '$ROOT/lib/common.sh'; display_name 'low-*-tide'")" "Low * Tide"
linky="$cfg/themes/linky"
mkdir -p "$linky" "$cfg/themes/tabby/backgrounds"
printf 'background = "#101010"\nforeground = "#f0f0f0"\n' | tee "$cfg/themes/tabby/colors.toml" >"$linky/colors.toml"
ln -s "$THEMES/ember/backgrounds" "$linky/backgrounds"
cp "$THEMES/ember/backgrounds/0-glow.png" "$cfg/themes/tabby/backgrounds/a	b.png"
cp "$THEMES/ember/backgrounds/0-glow.png" "$cfg/themes/tabby/backgrounds/c.png"
check "a backgrounds folder that is a symlink gives no wallpapers" same "$("$BIN/theme-bg-list" linky)" ""
check "an image with a tab in its name is left out" same "$("$BIN/theme-bg-list" tabby | cut -f1)" "$cfg/themes/tabby/backgrounds/c.png"
rm -rf "$linky" "$cfg/themes/tabby"
printf 'x[$(touch %s/arith-pwned)] 1\n' "$WORK" >"$HOME/.local/state/ondara/request"
printf 'x[$(touch %s/arith-pwned)]\n' "$WORK" >"$HOME/.local/state/ondara/applied"
"$BIN/theme-set" ember >/dev/null 2>&1
check "theme-set still applies with a state file that is not a number" same "$(cat "$CUR/theme.name")" ember
check "  and runs nothing written there" [ ! -e "$WORK/arith-pwned" ]
check "  and numbers its request again" same "$(cut -d' ' -f1 "$HOME/.local/state/ondara/request")" 1
( source "$ROOT/lib/common.sh"; slow() { sleep 31.7373; }; with_timeout 1 slow ) 2>/dev/null
sleep 0.2
check "a command out of time is stopped, not only the shell around it" same "$(pgrep -f '^sleep 31[.]7373$')" ""
mkdir -p "$WORK/xdg/btop"
printf 'color_theme = "current"\n' >"$WORK/xdg/btop/btop.conf"
( export XDG_CONFIG_HOME="$WORK/xdg"; source "$ROOT/lib/common.sh"; source "$ROOT/setup.sh"; DRY_RUN=0; btop_set color_theme '"a|b&c\d"' )
check "a btop theme name with |, & or \\ is put back as written" same "$(cat "$WORK/xdg/btop/btop.conf")" 'color_theme = "a|b&c\d"'

echo "The wallpaper from before install comes back on every Space"
store="$WORK/Index.plist"
python3 - "$store" <<'EOF'
import plistlib, sys, datetime
def pic(url, day, provider='com.apple.wallpaper.choice.image'):
    return {'Content': {'Choices': [{'Provider': provider, 'Files': [{'relative': url}] if url else [], 'Configuration': b''}]},
            'LastSet': datetime.datetime(2026, 1, day)}
plistlib.dump({'AllSpacesAndDisplays': {'Desktop': pic(None, 5, 'com.apple.wallpaper.choice.aerials'), 'Idle': {'saver': 'before'}},
               'Spaces': {'S1': {'Default': {'Desktop': pic('file:///old/my%20photo.jpg', 2)}}}},
              open(sys.argv[1], 'wb'), fmt=plistlib.FMT_BINARY)
EOF
ONDARA_WALLPAPER_STORE="$store" osascript -l JavaScript "$ROOT/lib/wallpaper.js" save "$WORK/before.plist" >/dev/null
check "save copies the store" cmp -s "$store" "$WORK/before.plist"
python3 - "$store" "$HOME" <<'EOF'
import plistlib, sys, datetime
s = plistlib.load(open(sys.argv[1], 'rb'))
def pic(url, day): return {'Content': {'Choices': [{'Files': [{'relative': url}]}]}, 'LastSet': datetime.datetime(2026, 2, day)}
ours = pic('file://' + sys.argv[2] + '/.local/share/ondara/theme-manager/themes/neon/backgrounds/0.png', 1)
s['AllSpacesAndDisplays']['Desktop'] = ours
s['AllSpacesAndDisplays']['Idle'] = {'saver': 'since'}
s['Spaces']['S1']['Default']['Desktop'] = ours
s['Spaces']['S2'] = {'Default': {'Desktop': ours}}
s['Spaces']['S3'] = {'Default': {'Desktop': pic('file:///mine/since.png', 2)}}
plistlib.dump(s, open(sys.argv[1], 'wb'), fmt=plistlib.FMT_BINARY)
EOF
ONDARA_WALLPAPER_STORE="$store" osascript -l JavaScript "$ROOT/lib/wallpaper.js" restore "$WORK/before.plist" "$HOME/.local/share/ondara/theme-manager" >/dev/null
shows() { python3 -c 'import plistlib, sys
s = plistlib.load(open(sys.argv[1], "rb")); e = s
for k in sys.argv[2].split("/"): e = e[k]
c = e["Desktop"]["Content"]["Choices"][0]; print(c.get("Provider") or c["Files"][0]["relative"])' "$store" "$1"; }
check "an aerial comes back" same "$(shows AllSpacesAndDisplays)" com.apple.wallpaper.choice.aerials
check "a Space's photo comes back" same "$(shows Spaces/S1/Default)" com.apple.wallpaper.choice.image
check "a Space made since gets the picture shown last before" same "$(shows Spaces/S2/Default)" com.apple.wallpaper.choice.aerials
check "a picture chosen since stays" same "$(shows Spaces/S3/Default)" file:///mine/since.png
check "the screen saver is left alone" bash -c "plutil -p '$store' | grep -q since"

echo "install.sh and uninstall.sh leave no trace"
export HOME="$WORK/home2" ONDARA_STATE_DIR="$WORK/app-support2"
mkdir -p "$HOME/.config/ghostty" "$HOME/.config/btop" "$HOME/.config/nvim"
printf 'font-size = 14\n' >"$HOME/.config/ghostty/config"
printf 'vim.o.number = true\n' >"$HOME/.config/nvim/init.lua"
printf 'color_theme = "Default"\nupdate_ms = 1000\n' >"$HOME/.config/btop/btop.conf"
snapshot() { (cd "$HOME" && find . -print0 | sort -z | xargs -0 ls -ld | awk '{ print $1, $NF }'; find . -type f -exec shasum {} + | sort); }
snapshot >"$WORK/before"
"$ROOT/install.sh" --dry-run --only themes,btop >/dev/null
snapshot >"$WORK/dry"
check "--dry-run changes nothing" cmp -s "$WORK/before" "$WORK/dry"
"$ROOT/install.sh" --only themes,btop >"$WORK/install.log" 2>&1
check "installs" same "$?" 0
check "commands linked into ~/.local/bin" [ -L "$HOME/.local/bin/theme-set" -a -x "$HOME/.local/bin/theme-set" ]
check "neon applied" same "$(cat "$HOME/.config/ondara/current/theme.name")" neon
check "Ghostty config reads the theme" has "$HOME/.config/ghostty/config" 'config-file = ?"~/.config/ondara/current/theme/ghostty.conf"'
check "  and keeps your settings" has "$HOME/.config/ghostty/config" "font-size = 14"
check "btop shows the current theme" has "$HOME/.config/btop/btop.conf" 'color_theme = "current"'
check "  through current.theme" same "$(readlink "$HOME/.config/btop/themes/current.theme")" "$HOME/.config/ondara/current/theme/btop.theme"
check "the installed commands work" same "$("$HOME/.local/bin/theme-current")" Neon

echo "Refresh Wallpapers adds new built-in images without switching themes"
refresh="$HOME/.local/bin/theme-bg-refresh"
installed_menu="$HOME/.config/ondara/menu/commands/themes.toml"
downloaded="$HOME/.local/state/ondara/downloaded-backgrounds"
fixture="$WORK/wallpaper-fixture"
mkdir -p "$fixture/bin" "$HOME/.config/ondara/backgrounds/neon"
cp "$THEMES/sora/backgrounds/0-sora-sky.png" "$fixture/New View.png"
cp "$THEMES/ember/backgrounds/0-glow.png" "$fixture/New Glow.png"
cp "$fixture/New View.png" "$HOME/.config/ondara/backgrounds/neon/Personal.png"
new_entry() {
    local path="$1" image="$2" size sha
    size="$(stat -f %z "$image")"
    sha="$({ printf 'blob %s\000' "$size"; cat "$image"; } | shasum | cut -d ' ' -f 1)"
    printf '{"path":"%s","type":"blob","mode":"100644","size":%s,"sha":"%s"}' "$path" "$size" "$sha"
}
{
    printf '{"truncated":false,"tree":['
    new_entry 'themes/neon/backgrounds/New View.png' "$fixture/New View.png"
    printf ','
    new_entry 'themes/ember/backgrounds/New Glow.png' "$fixture/New Glow.png"
    printf ','
    new_entry 'themes/unknown/backgrounds/New View.png' "$fixture/New View.png"
    printf ','
    new_entry 'themes/neon/neovim.lua' "$fixture/New View.png"
    printf ','
    # A starting wallpaper renamed 0-0_<name> is one this install has already.
    new_entry 'themes/ember/backgrounds/0-0_1-horizon.png' "$THEMES/ember/backgrounds/1-horizon.png"
    printf ','
    # Formats other than PNG, JPEG, and WebP are not downloaded.
    new_entry 'themes/neon/backgrounds/Anim.gif' "$fixture/New View.png"
    printf ']}\n'
} >"$fixture/tree.json"
# Release tags: v0.10.0 is the newest by version number (not by name), and
# tags that are not releases are passed over.
release_sha=1111111111111111111111111111111111111111
printf '[{"name":"v0.4.0","commit":{"sha":"%s"}},{"name":"v0.10.0","commit":{"sha":"%s"}},{"name":"v0.9.9","commit":{"sha":"%s"}},{"name":"nightly","commit":{"sha":"%s"}}]\n' \
    2222222222222222222222222222222222222222 "$release_sha" 3333333333333333333333333333333333333333 4444444444444444444444444444444444444444 \
    >"$fixture/tags.json"
cat >"$fixture/bin/curl" <<'EOF'
#!/bin/bash
set -eu
raw="https://raw.githubusercontent.com/tmac2k/ondara-themes/$REFRESH_SHA"
out="" url=""
while (($#)); do
    case "$1" in
        --url) url="$2"; shift ;;
        -o) out="$2"; shift ;;
        --output)
            echo "$url" >>"$REFRESH_FIXTURE/urls"
            case "$url" in
                "$raw/themes/neon/backgrounds/New%20View.png")
                    cp "$REFRESH_FIXTURE/New View.png" "$2" ;;
                "$raw/themes/ember/backgrounds/New%20Glow.png")
                    cp "$REFRESH_FIXTURE/${REFRESH_GLOW_FILE:-New Glow.png}" "$2" ;;
                *) exit 1 ;;
            esac
            shift ;;
        https://*) url="$1" ;;
    esac
    shift
done
if [[ -n "$out" ]]; then
    echo "$url" >>"$REFRESH_FIXTURE/urls"
    case "$url" in
        'https://api.github.com/repos/tmac2k/ondara-themes/tags?per_page=100') cp "$REFRESH_FIXTURE/tags.json" "$out" ;;
        "https://api.github.com/repos/tmac2k/ondara-themes/git/trees/$REFRESH_SHA?recursive=1") cp "$REFRESH_FIXTURE/tree.json" "$out" ;;
        *) exit 1 ;;
    esac
fi
EOF
chmod +x "$fixture/bin/curl"
run_refresh() { PATH="$fixture/bin:$PATH" REFRESH_FIXTURE="$fixture" REFRESH_SHA="$release_sha" "$refresh" --status-file "$fixture/status"; }
installed_background="$HOME/.config/ondara/current/background"
before_bg="$(readlink "$installed_background")"
if REFRESH_GLOW_FILE='New View.png' run_refresh >"$WORK/out" 2>"$WORK/err"; then
    check "rejects wallpaper bytes that differ from the listing" false
else
    check "rejects wallpaper bytes that differ from the listing" has "$WORK/err" "listing changed"
fi
check "a failed refresh publishes none of the batch" [ ! -e "$downloaded" ]
run_refresh >"$WORK/out" 2>"$WORK/err"
check "adds wallpapers for the active theme and other built-in themes" has "$WORK/out" "Added 2 Ondara wallpapers."
check "reports completion to the menu" has "$fixture/status" "Added 2 Ondara wallpapers."
check "new wallpaper shows under Backgrounds" has "$installed_menu" 'title = "New View"'
check "wallpaper in use stays the same" same "$(readlink "$installed_background")" "$before_bg"
check "personal wallpaper is still listed" has "$installed_menu" 'title = "Personal"'
check "downloads only wallpapers for installed themes" [ ! -e "$downloaded/unknown" ]
check "downloaded image matches the source" cmp -s "$fixture/New Glow.png" "$downloaded/ember/New Glow.png"
check "lists and downloads at the newest release's commit" bash -c "! grep -vE '$release_sha|/tags[?]' '$fixture/urls'"
check "never reads a branch" lacks "$fixture/urls" "/main"
check "skips formats other than PNG, JPEG, and WebP" [ ! -e "$downloaded/neon/Anim.gif" ]
check "skips a 0-0_ starting wallpaper it has under its old name" [ ! -e "$downloaded/ember/0-0_1-horizon.png" ]
printf '[{"name":"nightly","commit":{"sha":"%s"}}]\n' "$release_sha" >"$fixture/tags.json.only-nightly"
mv "$fixture/tags.json" "$fixture/tags.json.real"; mv "$fixture/tags.json.only-nightly" "$fixture/tags.json"
if run_refresh >"$WORK/out" 2>"$WORK/err"; then check "no release tag: refuses" false
else check "no release tag: refuses" has "$WORK/err" "Could not find an Ondara theme release"; fi
mv -f "$fixture/tags.json.real" "$fixture/tags.json"
run_refresh >"$WORK/out" 2>"$WORK/err"
check "refreshing again skips existing images" has "$WORK/out" "Ondara wallpapers are up to date."
rm "$HOME/.config/ondara/backgrounds/neon/Personal.png"
rmdir "$HOME/.config/ondara/backgrounds/neon"

check "init.lua selects ondara" has "$HOME/.config/nvim/init.lua" 'pcall(vim.cmd.colorscheme, "ondara")'
check "  and keeps your settings" has "$HOME/.config/nvim/init.lua" "vim.o.number = true"
check "Neovim starts in neon" same "$(XDG_STATE_HOME="$WORK/nvim-state" XDG_DATA_HOME="$WORK/nvim-data" nvim --headless -c 'lua io.stdout:write(vim.g.colors_name .. " " .. string.format("#%06x", vim.api.nvim_get_hl(0, {name = "Normal"}).fg))' -c q 2>&1 | grep -v 'nice(5)')" "ondara #d1d1d1"
check "a ~/.vimrc is made" has "$HOME/.vimrc" "silent! colorscheme ondara"
check "  that keeps Vim's defaults" has "$HOME/.vimrc" "source \$VIMRUNTIME/defaults.vim"
check "Vim starts in neon" same "$(/usr/bin/vim -u "$HOME/.vimrc" -i NONE -es -c 'put =g:colors_name' -c '%p' -c 'q!' 2>&1 | grep -x ondara)" ondara
# The theme-install link an older install made.
ln -s "$HOME/.local/share/ondara/theme-manager/bin/theme-install" "$HOME/.local/bin/theme-install"
"$ROOT/install.sh" --only themes,btop >/dev/null 2>&1
check "installing again removes the old theme-install link" [ ! -L "$HOME/.local/bin/theme-install" ]
check "installing again adds nothing twice" same "$(grep -c 'ondara/current' "$HOME/.config/ghostty/config")" 1
"$ROOT/install.sh" --only themes >/dev/null 2>&1
check "installing one part again keeps the apps an earlier install turned on" has "$HOME/.config/ondara/theme.conf" 'apps = ghostty borders omniwm ondara-menu neovim vim vscode starship btop'
"$HOME/.local/bin/theme-set" ember >/dev/null
"$ROOT/install.sh" --only themes,btop >/dev/null 2>&1
check "  and keeps the theme you had" same "$(cat "$HOME/.config/ondara/current/theme.name")" ember
echo "Renamed themes move over on install (Nord is Fjord, Kanagawa is Ukiyo)"
cfg="$HOME/.config/ondara" dl="$HOME/.local/state/ondara/downloaded-backgrounds"
printf 'nord\n' >"$cfg/current/theme.name"
mkdir -p "$cfg/backgrounds/nord" "$cfg/backgrounds/catppuccin-latte" "$cfg/themes/kanagawa" "$dl/tokyo-night"
touch "$cfg/backgrounds/nord/nord-07-mine.jpg" "$cfg/backgrounds/nord/Personal.png" \
    "$cfg/backgrounds/catppuccin-latte/catppuccin-latte-07-mine.jpg" "$dl/tokyo-night/tokyo-night-07-new.jpg"
printf 'background = #123456\n' >"$cfg/themes/kanagawa/ghostty.conf"
had_trusted=0; [[ -f "$cfg/trusted-themes" ]] && had_trusted=1
printf '%s\n' "$cfg/themes/kanagawa" >>"$cfg/trusted-themes"
"$ROOT/install.sh" --only themes,btop >/dev/null 2>&1
check "  the theme you had takes its new name" same "$(cat "$cfg/current/theme.name")" fjord
check "  your wallpapers move to the new folder" [ -f "$cfg/backgrounds/fjord/Personal.png" ]
check "  one named for the theme takes the new name" [ -f "$cfg/backgrounds/fjord/fjord-07-mine.jpg" ]
check "  catppuccin-latte's is not taken for catppuccin's" [ -f "$cfg/backgrounds/lavender-dawn/lavender-dawn-07-mine.jpg" ]
check "  downloaded wallpapers move too" [ -f "$dl/shibuya/shibuya-07-new.jpg" ]
check "  your changes to a theme move over" [ -f "$cfg/themes/ukiyo/ghostty.conf" ]
check "  and stay trusted" bash -c "grep -Fxq '$cfg/themes/ukiyo' '$cfg/trusted-themes' && ! grep -Fxq '$cfg/themes/kanagawa' '$cfg/trusted-themes'"
rm -rf "$cfg/backgrounds/fjord" "$cfg/backgrounds/lavender-dawn" "$cfg/themes/ukiyo" "$dl/shibuya"
if ((had_trusted)); then
    grep -Fxv "$cfg/themes/ukiyo" "$cfg/trusted-themes" >"$WORK/trusted" || true
    cat "$WORK/trusted" >"$cfg/trusted-themes"
else
    rm -f "$cfg/trusted-themes"
fi
printf 'no-such-theme\n' >"$HOME/.config/ondara/current/theme.name"
"$ROOT/install.sh" --only themes,btop >/dev/null 2>&1
check "  a theme that is gone becomes neon" same "$(cat "$HOME/.config/ondara/current/theme.name")" neon
"$HOME/.local/bin/theme-set" --external "$ext" omarchy-tokyo-test "Tokyo Test" >/dev/null
"$ROOT/install.sh" --only themes,btop >/dev/null 2>&1
check "  or the external theme you had" same "$(cat "$HOME/.config/ondara/current/theme.name")" omarchy-tokyo-test
check "  still external" same "$(cut -f1 "$HOME/.config/ondara/current/theme.external")" omarchy-tokyo-test
"$HOME/.local/bin/theme-set" ember >/dev/null
mkdir -p "$WORK/shared-state/wallpapers"
ONDARA_THEME_STATE_DIR="$WORK/shared-state" "$ROOT/uninstall.sh" --dry-run >"$WORK/dry" 2>&1
check "a state folder of another name loses only Ondara's files" bash -c "grep -q -- '-- $WORK/shared-state/wallpapers\$' '$WORK/dry' && ! grep -q -- '-- $WORK/shared-state\$' '$WORK/dry'"
"$ROOT/uninstall.sh" --dry-run >/dev/null
check "uninstall --dry-run changes nothing" [ -L "$HOME/.local/bin/theme-set" ]
"$ROOT/uninstall.sh" >"$WORK/uninstall.log" 2>&1
check "uninstalls" same "$?" 0
snapshot >"$WORK/after"
check "everything is as it was" cmp -s "$WORK/before" "$WORK/after"
cmp -s "$WORK/before" "$WORK/after" || diff "$WORK/before" "$WORK/after" | head -20
check "nothing left in Application Support" [ ! -e "$ONDARA_STATE_DIR" ]
"$ROOT/uninstall.sh" >"$WORK/again"
check "uninstalling again finds nothing" has "$WORK/again" "no ondara-theme-manager installed"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0))
