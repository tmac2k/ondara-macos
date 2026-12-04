# dotfiles

Config files, one folder per tool.

| File | Installed to |
| --- | --- |
| `ghostty/config.ghostty` | `~/.config/ghostty/config.ghostty` |
| `editors/ondara.vim` | `~/.vim/plugin/ondara.vim` |
| `editors/ondara.lua` | `~/.config/nvim/plugin/ondara.lua` |
| `ondara-menu/new-window.toml` | `~/.config/ondara-menu/commands/new-window.toml` |
| `ondara-menu/new-window` | `~/.config/ondara-menu/commands/new-window` |

Colors are not in these files. Ghostty reads
them from the current Ondara theme in `~/.config/ondara/current/theme/`,
which [ondara-theme-manager](../ondara-theme-manager/README.md) installs and
switches (`theme-set gruvbox`). It also themes btop and Ondara Menu. Neon is its default theme.

`install.sh` copies each file into place, backing up any different file it
replaces, and records what it did in
`~/Library/Application Support/ondara/dotfiles-installed.txt`. `uninstall.sh`
reads that record, removes the copies, and restores the backups. Both take
`--dry-run`. The top-level `install.sh` and `uninstall.sh` run them for you.

`install.sh` also runs `uninstall.sh --retired`, which removes files this
folder no longer ships (keeping a copy of one you edited).

To add a config, put it in a folder here and add a line to `FILES` in
`files.sh`.

Ghostty also reads `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`
after the file above, so a setting there (such as its own `theme`) wins. After
installing or uninstalling, a running Ghostty 1.2 or later is told to reload
(with `SIGUSR2`); an older one quits on that signal, so it gets a reminder to
press Cmd+Shift+, instead.

## New windows from anywhere

`ondara-menu/new-window.toml` gives Ondara Menu two system-wide shortcuts:

| Key | Opens |
| --- | --- |
| Option+Return | a new Ghostty window (Ghostty starts if it isn't running) |
| Option+Shift+Return | a new window of the default web browser |

They run `ondara-menu/new-window`, which asks Ghostty for a window through its
AppleScript `new window` (Ghostty 1.3 or later). For the browser it looks up
the app that opens https links: Safari gets `make new document`, Chromium and
Firefox browsers (Chrome, Brave, Edge, Arc, Dia, Vivaldi, Firefox, Zen, …) get
`--new-window`, and any other browser is just brought forward. macOS asks once
to let Ondara Menu control Ghostty, and Safari when it is the default.

The two commands are `hidden`, so they don't show up as rows in the launcher;
Keybinds lists the shortcuts.

OmniWM uses Option+Return by default to fill the free space. If you use both
apps, move that shortcut in OmniWM's Settings › Hotkeys to free Option+Return.
To change or drop one, edit its `hotkey` in
`~/.config/ondara-menu/commands/new-window.toml`; Ondara Menu applies it on save.

## htop

htop has no themes with custom colors: it draws with the terminal's 16 colors,
so in Ghostty it follows the current theme.

## Vim and Neovim

`editors/` holds Ondara's editor settings: line numbers in every window.
They go in each editor's `plugin` folder, which it loads at startup after your
own `~/.vimrc` or `init.lua` (LazyVim too), so your config files are left as
they are. They take effect the next time the editor starts.

For Neovim set up as a full IDE (LazyVim, for Java, JavaScript and
TypeScript, Node, and AWS), see [`neovim/`](../neovim/README.md). These
settings load along with it.
