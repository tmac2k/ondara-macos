# dotfiles

Config files, one folder per tool.

| File | Installed to |
| --- | --- |
| `ghostty/config.ghostty` | `~/.config/ghostty/config.ghostty` |
| `editors/ondara.vim` | `~/.vim/plugin/ondara.vim` |
| `editors/ondara.lua` | `~/.config/nvim/plugin/ondara.lua` |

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
