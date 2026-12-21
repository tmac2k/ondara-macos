# ondara-theme-manager

One command switches every themed app on the Mac to one palette and
wallpaper, live, without restarting anything:

```sh
theme-set ember               # or "Ember"
theme-set lavender-dawn      # everything flips to light, macOS included
theme-bg-next                # the theme's next wallpaper
```

Or pick one in Ondara Menu under **Appearance › Themes** (Ctrl+Option+Shift+Space
goes straight there), and a wallpaper under **Appearance › Backgrounds**
(Ctrl+Option+Space). Every theme there styles every app, the menu included.
Once you have synced a [custom theme collection](#custom-theme-collections),
**Sync Custom Themes** in Appearance fetches it again.
Choose **Refresh All Wallpapers** in Appearance to fetch missing images for all
installed built-in themes from ondara-themes. The menu footer shows the
refresh status and download count. Your current wallpaper and personal
wallpapers stay in place. **Refresh Theme** in Themes reapplies your local
template edits.

The 34 built-in themes, with their palettes, wallpapers and the app
templates every platform shares, come from
[ondara-themes](https://github.com/tmac2k/ondara-themes) (the `themes/`
submodule at the top of this repository), the same ones
[Ondara for GNOME](https://github.com/tmac2k/ondara-gnome) uses: **Neon**
(black, violet to cyan, with neon city wallpapers; the default), Lavender Dusk
(Catppuccin Mocha), Lavender Dawn (Catppuccin Latte, light), Ember (Gruvbox),
Petal (Rosé Pine Dawn, light), Sora (deep blue-black and
an ethereal cyan, from [Sora](https://soratheme.com/)), Night Shift (dark teal
on teal-black, with cinematic teal wallpapers), Solaris Dark (the purple CDE
desktop of Sun's Solaris workstations), Solaris Light (its daytime twin: Rosé
Pine Dawn's paper and ink with its purple as the accent, on lavender),
Mossbank (Omarchy's Everforest palette, with a plain backdrop instead of
a photo), Chalk (light: Braun-style off-white and black ink with one
signal orange, after Dieter Rams), Dark (monochrome: the #1e1e1e gray of
macOS Recovery, grays up to white, and system blue only as the accent), and
Mainframe (Omarchy's Hackerman: green on navy, with the teal wallpapers),
plus twenty popular palettes: Shibuya and Shibuya Day (Tokyo Night and Tokyo
Night Day), Dracula, Fjord (Nord), Ukiyo and Ukiyo Day (Kanagawa and Kanagawa
Lotus), One Dark and One Light, Monokai Pro, Solarized Dark and Light, GitHub
Dark and Light, Ayu Mirage, Night Owl, Nightfox, Material Palenight, Ember
Light (Gruvbox Light), Mossbank Light (Everforest Light), and Parchment
(Flexoki Light). The themes built on a palette with a name of its own go by
Ondara names, so none shares a name with the original or with Omarchy's theme
of it; up to ondara-themes 0.6.0 they were named after the palette, and
installing moves a saved choice, your changes and your wallpapers to the new
name. A
theme's `wallpaper` key in colors.toml names the wallpaper it starts on.

The rest of Omarchy's official themes (Matte Black and others) are not built in: Ondara Menu's Import Omarchy Themes installs the
current ones, and Uninstall Custom Themes removes them again.

## Install

The top-level `./install.sh` includes it. On its own:

```sh
./install.sh                          # everything
./install.sh --only themes,btop   # themes is always installed; btop and desktop are optional
./install.sh --dry-run
./uninstall.sh                        # puts back everything it changed
```

It copies the commands, templates, and themes to
`~/.local/share/ondara/theme-manager`, links the commands into `~/.local/bin`,
wires each app (below), and applies neon, or reapplies the theme you
already had. Plain Bash 3.2 and the tools macOS ships; no Homebrew needed.

## Commands

Each is a small script in `bin/` with a `# ondara:summary=` line on top and
`--help`.

| Command | Does |
| --- | --- |
| `theme-set <name>` | switch to a theme; `--background <image>` shows that image in place of the wallpaper it starts on |
| `theme-set --external <folder> <name> [<label>]` | show a theme kept elsewhere (Ondara Menu's Omarchy themes), in place, with the rules for someone else's theme ([below](#themes-from-other-providers)) |
| `theme-set --native` | back to the last of Ondara's own themes (nothing when one is showing) |
| `theme-refresh` | apply the current theme again, keeping the wallpaper (after editing a template) |
| `theme-list` | every theme, built-in and yours, by display name (`--names` for folder names) |
| `theme-current` | the current theme's display name (`--name` for its folder name) |
| `theme-bg-next` | the current theme's next wallpaper, wrapping around |
| `theme-bg-set <image>` | any image as the wallpaper |
| `theme-bg-list [<theme>]` | a theme's wallpapers: path, title, and `start` for the one showing or the one it starts on, tab-separated |
| `theme-bg-refresh` | download missing wallpapers for built-in themes and refresh the menu |
| `theme-pick`, `theme-bg-pick` | pick in the terminal: fzf with previews when installed, else a numbered menu |
| `theme-remove <name>` | delete one of your themes |
| `theme-sync-custom [<git-url>]` | install your custom theme collection from a git repository, and sync it again later; `--remove` takes away what it added ([below](#custom-theme-collections)) |
| `theme-color <key>` | a color of the current theme; `--all` for the whole palette, `--file` for any colors.toml |
| `theme-osc` | recolor the terminal you run it in through escape codes |
| `theme-starship` | the Starship prompt for zsh in the theme's colors: `status`, `enable`, `disable`, `match on\|off`, `set <theme>`, `icons nerd\|plain`, `preview`, `list`, `apply` ([below](#starship)) |
| `theme-vscode` | VS Code in the theme's colors: `status`, `enable`, `disable`, `apply` ([below](#vs-code)) |

## Where things live

| Path | |
| --- | --- |
| `~/.config/ondara/themes/<name>/` | your themes, and files that overlay a built-in theme of the same name |
| `~/.config/ondara/themed/*.tpl` | your templates; they win over the built-in ones |
| `~/.config/ondara/backgrounds/<name>/` | more wallpapers for a theme |
| `~/.config/ondara/custom-themes-repo`, `collections/` | your custom theme collection's URL, and a record of the themes and wallpapers it added |
| `~/.config/ondara/hooks/theme-set.d/` | scripts run after each switch, with the theme name as `$1` (see `notify.sample`) |
| `~/.config/ondara/theme.conf` | which apps follow the theme |
| `~/.config/ondara/current/theme/` | the current theme, every generated config in one folder |
| `~/.config/ondara/current/theme.name`, `background` | its name, and a link to the wallpaper showing |
| `~/.config/ondara/current/theme.external`, `native.name` | the external theme showing (name, label, folder), and the last Ondara theme |
| `~/.config/ondara/starship/` | Ondara's Starship config, its `init.zsh`, and your prompt settings ([below](#starship)) |
| `~/.local/state/ondara/vscode.txt` | what Ondara changed in VS Code, so `theme-vscode disable` and uninstall undo exactly that |
| `~/.local/state/ondara/downloaded-backgrounds/<name>/` | wallpapers fetched by Refresh All Wallpapers |
| `~/.config/ondara/menu/commands/themes.toml` | the Appearance › Themes list in Ondara Menu, and the wallpapers Next Background goes through |
| `~/.local/state/ondara/`, `~/.cache/ondara/` | locks, and the pickers' thumbnails |

The current theme is in `~/.config/ondara` rather than `~/.local/state`
because Ondara Menu already reads `~/.config/ondara/current/theme/ondara-menu.toml`.

## Themes

A theme is a folder named in kebab-case; the display name comes from it
(`shibuya-day` is "Shibuya Day"; a word with a digit in it is kept as is).

- `colors.toml`: the palette, the single source of truth (below).
- `backgrounds/` holds the wallpapers. Selecting the theme loads its default, which you can set with `wallpaper` in `colors.toml`. Next Background cycles in file name order.
- `preview.png` is the picker's thumbnail. The default wallpaper is used when there's no preview.
- Any generated file, written by hand (`ghostty.conf`, `btop.theme`, ...): it
  wins over the template.
- `neovim.lua`: a LazyVim spec that names a colorscheme plugin.
- `<file>.<section>.toml`: replaces one `[section]` of a generated TOML file,
  such as `ondara-menu.colors.toml` for the launcher's `[colors]`.

A theme in `~/.config/ondara/themes` with the name of a built-in one is laid
over it, so you can change one file of a built-in theme.

### colors.toml

```toml
mode = "dark"                 # or "light": sets macOS light/dark mode too
accent = "#7aa2f7"
selection = "#292e42"
muted = "#414868"
background = "#1a1b26"        # also dark_background, darker_background, lighter_background
foreground = "#a9b1d6"        # also dark_foreground, light_foreground, bright_foreground
red = "#f7768e"               # yellow orange green cyan blue magenta brown, and bright_ versions
hyprland_active_border = "rgba(bb9af7ff) rgba(7aa2f7ff) 45deg"   # optional window border gradient
inactive_border = "#24283b"   # optional
bar_text = "#bb9af7"          # optional: the text on OmniWM's workspace bar (cyan by default)
bar_background = "#000000"    # optional: OmniWM's workspace bar itself (black for a dark theme, white for a light one)
success = "#9ece6a"           # optional: the prompt after a command that worked (green by default)
error = "#f7768e"             # optional: after one that failed (red)
warning = "#e0af68"           # optional: Git changes (yellow)
```

`lib/palette.awk` (`theme-color --all`) fills in the rest: aliases (`bg`,
`fg`, `purple`, `cursor`, `selection_background`, ...), the ANSI slots
`color0` to `color15` (0 background, 1-6 the colors, 7 foreground, 8 muted,
9-14 the bright colors, 15 bright_foreground), and blends for missing keys.
For Vim and Neovim there are also `comment`, `shade` (cursor line, panels),
`dim_background` (inactive windows), `diff_background`, and `line_highlight_border`. A theme may set
any alias or slot itself; Neon sets `cursor`, `color0`, `color7`, `color8`,
and the four editor shades. Every value must be a hex color (or, for `mode`, dark
or light; `name` is the theme's name for people); anything else is dropped with a warning, so only hex digits ever
reach a generated config. A theme with only an `alacritty.toml` has its
palette read from that.

### Templates

`<output>.tpl` renders to `<output>` in the current theme, once per switch.
The templates every platform shares (Ghostty, btop, Vim, Neovim, VS Code, the
Starship palette) are in ondara-themes' `templates/`; the macOS-only ones
(OmniWM, Ondara Menu, LazyVim's spec) are in `themed/` here. The Vim and
Neovim templates give every theme the same highlight design, by role
(keywords color 1, defines 2, types 3, functions 4, strings 5, constants 6).
On macOS both leave the background to the terminal (the `transparent` render
variable is 1), so Ghostty's opacity and blur show through; set
`vim.g.ondara_transparent = false` in Neovim or `let g:ondara_transparent = 0`
in Vim (before the colorscheme loads) for the theme's solid background. For
each output, a file the theme ships wins, then your template, then `themed/`,
then the shared one. Shared templates stick to `{{ key }}` and
`{{ readable ... }}` so every platform can render them; the forms below beyond
those are for macOS-only templates.

| Placeholder | Gives |
| --- | --- |
| `{{ accent }}` | `#7aa2f7` |
| `{{ accent_strip }}`, `{{ accent_rgb }}`, `{{ accent_argb }}` | `7aa2f7`, `122,162,247`, `0xff7aa2f7` |
| `{{ mix background foreground 30% }}` | a blend (also `mix_strip`, `mix_rgb`, `mix_argb`; `0.3` works too) |
| `{{ toml_gradient hyprland_active_border accent }}` | `["#bb9af7", "#7aa2f7"]` |
| `{{ omniwm_borders hyprland_active_border accent }}` | OmniWM's `[borders.color]` table (the first color), plus `[borders.gradient]` when there are two |
| `{{ omniwm_color workspaceBar.textColor bar_text }}` | `bar_text` as an OmniWM color table named `[workspaceBar.textColor]` |
| `{{ readable accent background 3 }}` | `accent`, or `accent` moved toward black or white just far enough for a WCAG contrast of 3 against `background` |
| `{{ gradient_start key fallback }}`, `{{ shell_gradient ... }}`, `{{ hypr_gradient ... }}` | the first color; colors and angle; Hyprland's form |
| `{{ theme }}`, `{{ theme_name }}`, `{{ mode }}` | `shibuya-day`, `Shibuya Day`, `light` |

## Apps

`theme.conf` lists the apps that follow the theme. Each reloader runs in
parallel after a switch, reads the current theme, and does nothing when its
app is not installed or not running.

| App | How it reads the theme | After a switch |
| --- | --- | --- |
| Ghostty | `config-file = ?"~/.config/ondara/current/theme/ghostty.conf"` in its config | `SIGUSR2` reloads it (1.2 and later) |
| btop | `color_theme = "current"`: `~/.config/btop/themes/current.theme` links to the theme's `btop.theme` | `SIGUSR2` reloads it (1.3 and later) |
| OmniWM (0.9 or later) | `ondara-omniwm theme` puts `omniwm.toml`'s border colors in `~/.config/omniwm/settings.luau` (`borders.color`, `borders.gradient`), changing those values in place, and its `[workspaceBar.textColor]` in the profile in use in `~/.config/omniwm/shell/shell.luau` (OmniWM's Custom Text Color; width, glow, the rest, and your own code stay; the values from before Ondara come back on uninstall). Its `[shell.theme]` becomes the shell theme `~/.config/omniwm/shell/themes/ondara.luau`, which that profile uses and fills the bar with: a black bar for a dark theme, a white one for a light theme | OmniWM reloads both files when they change |
| Ondara Menu | its theme is set to `ondara`, which reads `ondara-menu.toml` | it watches the file; set back to `ondara` if its config named another theme |
| Neovim | the `ondara` colorscheme: `~/.config/nvim/colors/ondara.lua` links to the theme's `neovim-colors.lua`, and a block in `init.lua` (or `init.vim`) selects it | every running Neovim showing it loads it again |
| Neovim with LazyVim | `~/.config/nvim/lua/plugins/theme.lua` links to the theme's `neovim.lua`: `ondara`, or a colorscheme plugin the theme names | the next time it starts |
| Vim | the `ondara` colorscheme: `~/.vim/colors/ondara.vim` links to the theme's `vim-colors.vim`, and a block in `~/.vimrc` selects it (a new vimrc also keeps Vim's defaults) | the next time it starts: the Vim that comes with macOS cannot be reached while it runs |
| VS Code | the **Ondara** color theme, a local extension in `~/.vscode/extensions/ondara.ondara-theme` rendered from the theme; selected in `workbench.colorTheme`, with JetBrainsMono Nerd Font in the editor and terminal | the extension's colors are rewritten and VS Code reloads them in open windows ([below](#vs-code)) |
| macOS appearance | the theme's `mode` | System Events sets dark or light |
| Wallpaper | `current/background` | set on every display through NSWorkspace |
| htop | draws with the terminal's 16 colors | follows the terminal |
| Starship (zsh) | once on (`theme-starship enable`), zsh sets `STARSHIP_CONFIG` to `~/.config/ondara/starship/starship.toml`, written from the theme's `starship-palette.toml` | the file is rewritten; Starship reads it at the next prompt |

macOS asks once to let the theme manager control System Events. Terminal.app
is never touched: it keeps its own profiles and colors.
The wallpaper changes on every Space: macOS sets the one each display is
showing, then the theme manager copies that picture to the others in macOS's
wallpaper store and restarts WallpaperAgent, so the desktop redraws once.
The first install keeps a copy of that store, and uninstall puts back the
picture each Space and display had before (a dynamic or aerial wallpaper
included) wherever Ondara's is still showing; one you chose since stays.

`theme-osc` is not sent to every open terminal: colors set by escape codes
would stop Ghostty from taking later themes from its config.

## Starship

`theme-starship` puts the Starship prompt on zsh in the theme's colors. The
developer installer (`developer/`) installs Starship and runs
`theme-starship enable` for you; on its own:

```sh
theme-starship                 # status: not installed, installed, on, or needs attention (with the fix)
theme-starship enable          # turn it on for zsh
theme-starship preview --all   # sample prompts for every theme; nothing changes
theme-starship set ember       # this prompt whatever the Ondara theme (matching off)
theme-starship match on        # follow the Ondara theme again (the default)
theme-starship icons plain     # no Nerd Font symbols
theme-starship disable         # take Ondara's lines out again
```

**What enable changes.** Ondara's files are in `~/.config/ondara/starship/`:
`starship.toml` (the config, written by Ondara; your own
`~/.config/starship.toml` is never touched), `init.zsh` (sets `STARSHIP_CONFIG` to
it and starts Starship once), `settings.conf` (`match`, `theme`, `icons`), and
`enabled.txt` (what enable changed). Your `.zshrc` (in `$ZDOTDIR`, as zsh sees it, when set)
gets one marked block that sources `init.zsh`, after a backup to
`.zshrc.ondara-backup.<time>`:

`init.zsh` also turns on bright `ls` colors: `CLICOLOR`, `LSCOLORS` (macOS's
own `ls -G`), and `LS_COLORS` (GNU tools: `eza`, coreutils `ls`, `grep
--color`, ...) — bold directories, symlinks, and executables, in the basic 8
ANSI slots rather than hex, so no per-theme rendering is needed: a terminal's
bold colors already follow its own bright ANSI palette, and Ghostty sets that
from the theme's `bright_*` colors ([above](#colorstoml)), so `ls` comes out
theme-matched automatically. A `CLICOLOR`, `LSCOLORS`, or `LS_COLORS` you set
yourself (here or earlier in your zsh startup) is kept.

```zsh
# >>> ondara starship (added by theme-starship; theme-starship disable removes it)
[[ -r "$HOME/.config/ondara/starship/init.zsh" ]] && source "$HOME/.config/ondara/starship/init.zsh"
# <<< ondara starship
```

Before it changes anything, enable looks through `.zshenv`, `.zprofile`, `.zshrc`, and
`.zlogin` for a `starship init` of yours, a `STARSHIP_CONFIG`, another
prompt (Powerlevel10k, an Oh My Zsh theme, Pure, Spaceship, Oh My Posh), and
for your own `starship.toml`. If it finds any, it says what and where, changes
nothing, and exits 3; `theme-starship enable --use-ondara` goes ahead. With
your own `starship init` line, Ondara leaves it in charge and only points it at
Ondara's config, so Starship never starts twice (`init.zsh` also checks that it
is not already running). A `.zshrc` that is a symlink (a dotfiles repository) is
not edited: add the one line yourself (enable then counts it as on), or allow
`--edit-symlinked` to append the block to the file it points to. Enabling again only
refreshes the files.

**When it shows.** A new shell (a new tab, or `exec zsh`) picks up enable or
disable. Theme changes after that show at the next prompt in every open shell,
because Starship reads its config each time.

**Matching.** On by default: `theme-set` (and Ondara Menu's Appearance › Themes)
rewrites `starship.toml` with the new theme's colors. `theme-starship set <theme>`
turns matching off and keeps that prompt through any theme change;
`match off` keeps whatever shows now. With `theme-pick`, the preview pane
shows each theme's prompt too while Starship is on.

**Safety.** The config is built next to the old one, checked (well-formed
lines, all nine colors, and, when Starship is installed, Starship rendering
it with no config warning), then moved over it in one step; anything that
fails keeps the previous config. A failure during `theme-set` is reported
(`theme: the Starship prompt kept its old colors; retry with theme-starship apply`)
while the other apps switch as usual. A theme from git cannot bring its own
`starship-palette.toml`: its prompt colors come from its `colors.toml`.

**Disable** takes the block out, unless you edited it (it then says so and
leaves it, harmless without `init.zsh`), removes `init.zsh` and `starship.toml`,
deletes a `.zshrc` it made that is now empty, and deletes its backup when the
`.zshrc` is back to exactly that. Your settings stay for next time. It never
uninstalls Starship; uninstalling the theme manager disables it the same way.

### The prompt

One layout for every theme, two lines (shown with `icons plain`):

```
~/code/ondara on main [!?] via node v26.13.0 took 12s
❯
```

The folder (up to 3 levels, from the repository root), the Git branch and
state, Node.js, Java, Python, Rust, or Go when the folder is a project for it,
the time a command took over 2 s, and `❯`, or `✗` after a failure. User and host
only over SSH or as root; no cloud accounts, no custom commands. With
`icons plain` the symbols become text (`via node v26.13.0`).

The colors come from ondara-themes' `templates/starship-palette.toml.tpl`, rendered for every
theme like any other template (so a new theme, or an Omarchy theme applied
with `theme-set --external`, gets a prompt with nothing else to do), and each
is moved just far enough to read on the theme's background (WCAG 4.5 for
text, 3 for the rest, 2 for separators):

| Role | From | Used for |
| --- | --- | --- |
| `text` | `foreground` | user and host |
| `secondary` | `dark_foreground` | how long a command took |
| `directory` | `accent` | the folder |
| `branch` | `magenta` | the Git branch |
| `success` | `success` (`green`) | `❯` |
| `error` | `error` (`red`) | `✗`, read-only folders |
| `changes` | `warning` (`yellow`) | Git status and state |
| `runtime` | `cyan` | Node.js, Java, ... versions |
| `separator` | `comment` | the words on, via, took |

Every theme and its prompt colors (`theme-starship list`; the prompt themes
share the theme's id):

| Theme | text | secondary | directory | branch | success | error | changes | runtime | separator |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| neon (dark) | `#d1d1d1` | `#707070` | `#ba5aff` | `#5ea2ff` | `#5ac8ff` | `#ff4f9a` | `#905aff` | `#5ac8ff` | `#555555` |
| lavender-dusk (dark) | `#cdd6f4` | `#a6adc8` | `#89b4fa` | `#f5c2e7` | `#a6e3a1` | `#f38ba8` | `#f9e2af` | `#94e2d5` | `#64687d` |
| lavender-dawn (light) | `#4c4f69` | `#6c6f85` | `#1e66f5` | `#c764ad` | `#3d9829` | `#d20f39` | `#be7919` | `#179299` | `#a5a7b4` |
| ember (dark) | `#ebdbb2` | `#a89984` | `#d79921` | `#b16286` | `#98971a` | `#d13a34` | `#d79921` | `#689d6a` | `#76705f` |
| petal (Rosé Pine Dawn, light) | `#575279` | `#797593` | `#c27571` | `#907aa9` | `#286983` | `#b4637a` | `#bb7e2a` | `#c27571` | `#b0aab5` |
| sora (dark) | `#c8d0e0` | `#9aa4b8` | `#80c8e0` | `#b0a0d8` | `#90c8a0` | `#c46c78` | `#d4b878` | `#78b8b0` | `#586478` |
| solaris-dark (dark) | `#ddd3e8` | `#9a8fab` | `#b48ee6` | `#c39be8` | `#8fbf8f` | `#e0707f` | `#e3c47a` | `#7cc4c4` | `#6f6283` |
| solaris-light (light) | `#575279` | `#797593` | `#907aa9` | `#907aa9` | `#286983` | `#b4637a` | `#bb7e2a` | `#56949f` | `#9893a5` |
| night-shift (dark) | `#d0d8d7` | `#8a999c` | `#3a9e9e` | `#8a7fc0` | `#6fa58a` | `#c8484c` | `#c9b07a` | `#3fa7a7` | `#4f6870` |

Neon's six hues all run violet to cyan, so it sets `success` (its cyan),
`error` (a neon pink), and `warning` (violet) itself. A theme can also ship its own
`starship-palette.toml` with the nine `role = "#rrggbb"` lines.

## VS Code

`theme-vscode` puts Visual Studio Code in the theme's colors. The developer
installer (`developer/`) installs VS Code and runs `theme-vscode enable`; with
VS Code already installed, the theme manager's own install wires it as it does
every other app.

```sh
theme-vscode           # status: installed, following the theme, the color theme showing
theme-vscode enable    # VS Code follows the theme (adds vscode to theme.conf) and shows it now
theme-vscode apply     # show the current theme again
theme-vscode disable   # your color theme from before comes back; Ondara's extension goes
```

**Which VS Code theme.** Each theme renders ondara-themes' `templates/vscode-theme.json.tpl`
(ported from [Omarchy](https://github.com/basecamp/omarchy)'s, MIT) from its
palette, like any template. It is installed as a local extension, **Ondara**,
in `~/.vscode/extensions/ondara.ondara-theme` and listed in VS Code's
`extensions.json`. Its version comes from the colors, and VS Code watches the
file, so a switch recolors open windows without a reload.

**Nothing from the Marketplace.** A VS Code extension is code that runs in
VS Code, so Ondara never installs one for a theme. Omarchy's themes ship a
`vscode.json` naming a Marketplace theme (`enkia.tokyo-night` for Tokyo
Night); it is ignored, and VS Code shows the Ondara theme drawn from the
theme's colors, like every other app.

**Fonts.** A color theme can't carry a font, so Ondara sets them in
`settings.json`, the same for every theme: `editor.fontFamily` is
JetBrainsMono Nerd Font (the debug console and chat follow the editor) and
`terminal.integrated.fontFamily` its fixed-pitch Mono variant,
each falling back to Menlo. A font you pick after Ondara set one stays yours.

**What changes.** Only `workbench.colorTheme` and those two fonts in
`~/Library/Application Support/Code/User/settings.json`. That file may have
comments and trailing commas, so those lines are edited as text and everything
else stays as written; a `settings.json` that is a symlink stays one. VS Code
Insiders, VSCodium, and Cursor are not touched.

**Disable and uninstall** put back the color theme and fonts you had before
Ondara, unless you picked others since. They also remove the Ondara extension, any
Marketplace theme an older Ondara installed for a theme (VS Code uninstalls it,
or Ondara takes it out of its registry when VS Code is gone already), and a
`settings.json` or folders Ondara made that hold nothing else.

## Themes from git

Install a theme from a Git URL in Ondara Menu (Appearance › Import Omarchy Themes ›
Install from Git), which clones over HTTPS only, with hooks, submodules, and
symlinks off; see [Omarchy themes](../ondara-menu/docs/OMARCHY.md). There is
no command line installer.

User themes in `~/.config/ondara/themes` are restricted by default, including
archives, Git worktrees, and symlinked folders. Only colors and images are
used: `colors.toml`, `alacritty.toml` (its palette, then it is dropped),
`btop.theme`, `ondara-menu*.toml`, `preview.*`, and images in `backgrounds/`.
Lua, terminal configs, scripts, and file symlinks are skipped.

To allow executable configuration from a theme you wrote or reviewed, add
its absolute path as one line in `~/.config/ondara/trusted-themes`, for example:

```sh
printf '%s\n' "$HOME/.config/ondara/themes/my-theme" >> ~/.config/ondara/trusted-themes
```

Trust applies to future changes in that folder too. Remove its line to revoke
trust, then apply the theme again; `theme-remove` removes the line with the
folder. Bundled themes are trusted; external-provider
themes remain restricted regardless of this list.

## Custom theme collections

A collection is a git repository, private or public, with an
`ondara-themes.json` at its root listing custom themes kept in it, wallpapers
for Ondara's own themes, and Omarchy themes on GitHub. The format is described
in [ondara-custom-themes](https://github.com/tmac2k/ondara-custom-themes).

```sh
theme-sync-custom git@github.com:you/your-themes.git   # the first time
theme-sync-custom                                      # again, later
theme-sync-custom --remove                             # take it all away
```

Your collection is fetched with your own git setup (ssh keys, credential
helpers), so an ssh URL or a private repository works; nothing prompts
(`GIT_TERMINAL_PROMPT=0`), so an ssh key needs to be in the agent or the
keychain. The URL is kept in `~/.config/ondara/custom-themes-repo`, and from
then on Appearance › **Sync Custom Themes** in Ondara Menu runs it again and
shows the result as a notification. Syncing another URL replaces the
collection you had.

- `themes[]` with a `colors.toml` become themes in
  `~/.config/ondara/themes/<name>/` (`name` sets it, else the folder's), not
  trusted: only the `#rrggbb` colors (and `mode`) of `colors.toml` are kept,
  `light.mode` makes the theme light, and `backgrounds/` gives its wallpapers.
  A name that is one of Ondara's themes, or of a theme of yours, is skipped.
- `themes[]` with `extends` copy their `backgrounds/` into
  `~/.config/ondara/backgrounds/<theme>/`, beside that theme's own
  wallpapers. A wallpaper of yours with the same file name is never replaced,
  and an `extends` naming no theme is skipped.
- `omarchy[]` themes are fetched over HTTPS from GitHub without your git
  config or credentials, as Ondara Menu fetches them, at `ref` if given, and
  installed the same way: `colors.toml` (or the palette of an
  `alacritty.toml`), `light.mode`, and `backgrounds/`. They are named after
  `name`, or the repository (`omarchy-osaka-jade-theme` is Osaka Jade).

Nothing is checked out: the files are read from git's objects (only regular
files directly in the folders named, under 64 KB for text and 32 MB for an
image, at most 100 images a theme), images must be PNG, JPEG or WebP by
their contents, and nothing in a collection runs. A file over its limit is
not downloaded whole, a collection lists at most 200 themes, and one sync
fetches at most 4 GB. A theme that cannot be fetched is skipped, keeping the
copy an earlier sync installed. An Omarchy theme whose `ref` is not a commit
follows its branch: each sync says so, and says when it has moved; give the
commit as `ref` to keep it as you reviewed it. `collections/<id>.list`
records each theme folder and wallpaper a sync added, and the commit each
Omarchy theme was at; the next sync removes
those the collection no longer lists, and `--remove` all of them, but a
wallpaper you have since changed stays. When the current theme goes, Ondara
switches to neon, as `theme-remove` does.

`ondara-themes.json` is read with `osascript -l JavaScript` (always on
macOS; `lib/collection.js`), or with `node` where there is no `osascript`
(`ONDARA_JSON_NODE=1` forces node).

## Themes from other providers

Ondara Menu keeps Omarchy themes in a library of its own and shows one with
`theme-set --external <folder> <name> <label>`. The folder is used where it
is, always as someone else's theme: only `colors.toml` (or the palette of an
`alacritty.toml`), `btop.theme`, `ondara-menu*.toml`, `preview.*`, the
images in `backgrounds/` are used, and a `light.mode` file makes it light.
Every template renders from its palette as for any theme, so every app,
light/dark mode, and the wallpaper follow it. It is not listed among your
themes, cannot take the name of one, and Ondara Menu keeps showing the
Omarchy theme on the launcher. `theme-current` prints its label;
`theme-refresh` and `theme-bg-next` work on it. `theme-set <name>` or
`theme-set --native` (your last Ondara theme) switch back.

## How a switch works

`theme-set` takes a numbered ticket, then a lock (`shlock`), so quick
switches queue and the newest choice wins: an older one still waiting steps
aside. It stages the theme in `current/next-theme` (built-in files, then
yours), renders the templates there, swaps it into `current/theme` with two
renames, moves to the next wallpaper (theme-refresh keeps it), updates the
Ondara Menu lists, and releases the lock. Then the reloaders run in parallel
(each stopped after 20 s if stuck), then the hooks, and the pickers'
thumbnails are refreshed in the background.

Wallpapers are shown from where they are installed rather than copied into
the current theme, so macOS always has a path that stays put. A theme with no
wallpapers gets one drawn from its background and accent colors
(`~/.local/state/ondara/wallpapers/`, the 20 newest kept), so a switch always
changes the wallpaper.

## Making themes

Add a folder to `~/.config/ondara/themes/` with a `colors.toml`, run
`theme-set <name>`, and adjust. To ship one with Ondara on every platform,
add it to [ondara-themes](https://github.com/tmac2k/ondara-themes) (its
`tools/make-backgrounds.py <name>` draws wallpapers from the palette), tag a
release, and run `scripts/pin-themes.sh X.Y.Z` here.

## Tests

```sh
tests/test.sh
tests/starship-test.sh
```

Both run in a throwaway HOME, with every app reloader turned off (Starship's
tests use a stand-in `starship`), so nothing on your Mac changes. The
custom theme collection tests use a local bare repository, and a stand-in
`git` that clones "GitHub" repositories from local folders.
`ONDARA_STARSHIP_SCHEMA=config-schema.json tests/starship-test.sh` also checks
every generated key against Starship's published schema.
