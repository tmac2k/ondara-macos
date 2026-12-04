# OmniWM

[OmniWM](https://github.com/OmniNull/OmniWM) is Ondara's window manager. It
does niri-style scrolling columns and dwindle tiling, and it draws its own
border around the focused window. It needs macOS 26 or later on Apple silicon,
and version 0.9 or later: 0.8 brought its own menu bar, and 0.9 moved its
settings from TOML to Luau (`settings.luau` and `shell/shell.luau`), which is
what Ondara writes. A copy Ondara installed is upgraded to 0.9 automatically; one you
installed yourself is left for you to upgrade (its own updater, or
`brew upgrade --cask omniwm` if you used Homebrew). Until then, switching
themes leaves OmniWM's colors alone and says why.

```sh
./install.sh     # or: ./install.sh --dry-run
./install.sh --only omniwm   # OmniWM, Ondara Menu entries, and workspace keys
./install.sh --only logo        # Ondara's logo in the menu bar
./install.sh --only apple-logo  # back to the built-in Apple logo
./uninstall.sh
```

| What | Where |
| --- | --- |
| OmniWM | `/Applications/OmniWM.app`, from Homebrew (`brew install --cask omniwm`) unless it is already on the Mac |
| `ondara-omniwm` | `~/.local/bin`: start, stop, status, theme, restore-borders, menu. A command that runs and exits; nothing of Ondara's runs in the background |
| Workspace keys | Ctrl+Option+Left / Right for previous / next workspace, in `~/.config/omniwm/settings.luau` |
| Ondara Menu | Services › OmniWM: Start, Stop, Match Theme Colors, Edit Settings, and OmniWM's keys in Keybinds (`~/.config/ondara/menu/commands/omniwm.toml`) |
| Menu bar logo | Only if you choose it: Ondara's logo, in `~/.config/omniwm/shell/widgets/apple-menu` |
| Volume icon | In OmniWM's menu bar, the speaker icon without the percentage (`~/.config/omniwm/shell/widgets/volume`) |

macOS asks once to allow OmniWM under Privacy & Security › Accessibility and
Input Monitoring. OmniWM also needs "Displays have separate Spaces" on
(System Settings › Desktop & Dock); the installer tells you if it is off.

## Starting at login

OmniWM starts itself at login: turn that on once in OmniWM's settings (its
menu bar icon › Settings). macOS may ask you to allow it under System
Settings › General › Login Items. The installer reminds you. Older Ondara
installs started it with a login agent
(`~/Library/LaunchAgents/io.github.tmac2k.ondara.omniwm-login.plist`); the installer and
uninstaller remove it.

## Menu bar logo

When you pick Ondara Core, the installer asks which logo OmniWM's menu bar
shows: the built-in Apple logo (the default, which installs nothing) or
Ondara's logo, a dot inside a ring like ondara-gnome's, in the bar's text
color. With `--yes` or `--only core`, add `--logo ondara` for Ondara's.
Clicking either logo opens the Apple menu. The button appears when OmniWM's
bar replaces the macOS menu bar.

From this directory, use `./install.sh --only KEY` to switch just the logo.

| Logo | Top-level `--logo` value | OmniWM `--only` key |
| --- | --- | --- |
| Built-in Apple (default) | `apple` | `apple-logo` |
| Ondara | `ondara` | `logo` |

Older Ondara releases offered the Omarchy logo and Apple logo designs. Those
are no longer shipped: the installer and uninstaller remove one that is still
there, along with its images, and the built-in logo comes back unless you
choose Ondara's.

Uninstalling restores the built-in logo. Ondara uses the `-- Ondara:` marker
on the widget's first line to identify widgets it can replace or remove.

Because it takes the place of OmniWM's widget, a change OmniWM makes to its own
`apple-menu` in a later release does not show while Ondara's is there.

## The volume icon

OmniWM's `volume` widget shows a speaker icon and the volume as a percentage.
Ondara's, `shell/volume/init.luau`, shows the speaker icon alone: its waves
still give a rough idea of how loud it is, and clicking it (the output panel)
and scrolling over it (louder, quieter) work as before. The installer copies it
to `~/.config/omniwm/shell/widgets/volume/`, the same way as the logo. OmniWM
lets only its own widgets `require` its helpers, so the parts of its bar skin
and audio code the widget needs are copied into it (GPL-2.0, like OmniWM), and
it looks like the rest of the bar. A change OmniWM makes to its own `volume`
widget in a later release does not show while Ondara's is there.

It is on by default. To keep the percentage, turn off Ondara Core › Volume icon
only under Advanced in the top-level installer, or leave `volume` out of
`./install.sh --only` here. The uninstaller takes it away again, and a `volume`
widget of your own is never replaced or removed.

## Keybinds

Ondara Menu › Keybinds lists OmniWM's hotkeys. Ondara leaves the defaults as
they are and adds two that OmniWM leaves unassigned: Ctrl+Option+Left and Right
for the previous and next workspace. OmniWM writes `settings.luau` on its first
start, so `ondara-omniwm workspace-keys` sets them after that. It sets each one
once, and only if that hotkey is unassigned and no other hotkey uses the key, so
your own choices stay. `~/Library/Application Support/ondara/omniwm-workspace-keys.txt`
records what it set, and uninstalling takes those off unless you have changed them.

If you change a hotkey in OmniWM's Settings › Hotkeys, edit `KEYBINDS` in
`bin/ondara-omniwm` to match.

## Border colors from the theme

The theme manager renders `~/.config/ondara/current/theme/omniwm.toml` from
`themed/omniwm.toml.tpl`. A theme's `hyprland_active_border` gradient (or
its accent) becomes OmniWM's `[borders.color]` (the first color) and, when
there are two colors, a `[borders.gradient]` from top left to bottom right.
On every switch, `theme-set` runs `ondara-omniwm theme`. That command
changes only those values in `~/.config/omniwm/settings.luau`
(`borders.color` and `borders.gradient`, and it takes out a
`borders.darkColor` that would show over them) and writes the file
atomically, and OmniWM reloads it. It changes them in place, the way OmniWM's
own Settings window does, so the border width, glow, everything else, and any
code and comments of yours stay as they are. A fragment holding anything but
border colors is refused. If `settings.luau` is a link to your dotfiles, the
file it points to is changed and the link stays.

The values settings.luau and shell.luau had before Ondara first changed them
are kept in `~/Library/Application Support/ondara/omniwm-before/`, one file
each. Uninstalling OmniWM's part of Ondara, or the theme manager, puts them
back. Colors an older Ondara kept while OmniWM read TOML
(`omniwm-borders-before.toml`, `omniwm-text-before.toml`,
`omniwm-shell-before.tsv`) are moved there the first time it runs with 0.9.

## The bar's background from the theme

The same `omniwm.toml` carries a `[shell.theme]` table: the theme's mode and
a palette for OmniWM's shell, whose `background` is the theme's
`bar_background`. That is black for a dark theme and white for a light one,
unless the theme's `colors.toml` names another. `ondara-omniwm theme` writes
it as the shell theme `~/.config/omniwm/shell/themes/ondara.luau`, has the
shell profile in use in `shell.luau` (its `profile`, or `default`) use it
(`theme = "ondara"`), and fills the bar with its background
(`barFill = "background"`). The theme's `bar_text` goes in the same profile's
`workspaceBar.textColor` (OmniWM's Custom Text Color). The bar's popups take
their colors from the same shell theme. How solid the bar is stays with
OmniWM's Background Opacity.

OmniWM 0.9 no longer has a light or dark setting of its own: it follows
macOS, which `theme-set` switches with the theme.

Uninstalling puts the profile's theme, bar fill, and text color back as they
were and removes `ondara.luau`. OmniWM 0.9 no longer reads TOML shell themes,
so the `ondara.toml` an older Ondara wrote is removed too.
