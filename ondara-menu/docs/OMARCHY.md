# Omarchy themes

Appearance › **Themes** lists every theme you have, in name order: Ondara's
own (the launcher's TOML themes, [THEMES.md](THEMES.md), or with the theme
manager installed the desktop themes that style every app) and the Omarchy
themes you imported from the [Omarchy](https://github.com/omacom/omarchy)
ecosystem. Pick any of them the same way. Applying an Omarchy theme styles the
launcher and, with the theme manager installed, every app the theme manager
styles and the wallpaper, just as a Ondara theme does.

Imported themes are named "Omarchy <Name>" (Omarchy Tokyo Night), so they
never read like one of Ondara's. A community theme with the same name as an
official one gets "(Community)" after it.

Only the menu is shared. Behind it the two stay separate libraries with
separate storage, parsers, and installers: Ondara's themes are always there,
offline, and never depend on the Omarchy integration. Only one theme styles
the launcher at a time, and the launcher always knows which provider it came
from (`ondara-menu theme provider`).

## Using it

| Where | What |
| --- | --- |
| Themes | every theme, Ondara's and imported; ↩ applies. On an Omarchy theme, ⇥ for Update, Show in Finder, Uninstall |
| Import Omarchy Themes › Import All Official Themes | install every official theme not installed yet, with its wallpapers (asks first). Ondara's themes built on the same palettes have names of their own (Fjord, Ember, Lavender Dusk, …) and their own wallpapers, so Omarchy's Nord, Gruvbox, Catppuccin and the rest are installed beside them |
| Import Omarchy Themes › Import All Community Themes | install every catalog theme not installed yet (asks first; this can take a few minutes) |
| Import Omarchy Themes › Official Themes | the themes in Omarchy's repository, plus official themes Omarchy has since dropped, from the release the community catalog names (Osaka Jade from v4.0.6, say). ↩ installs and applies one; on an installed one ↩ updates it |
| Import Omarchy Themes › Community Themes | the omarchytheme.com catalog, plus a few themes Ondara bundles (`OmarchyCatalogFormat.bundledCommunity`, such as Robzee84); type to search by name, author, or description. ↩ as for official themes |
| Import Omarchy Themes › Install from Git | type or paste an `https://` URL, then ↩ |
| Import Omarchy Themes › Install from Copied URL | install the repository whose `https://` URL is on the clipboard |
| Import Omarchy Themes › Import Local Theme… | pick a folder with a `colors.toml` |
| Import Omarchy Themes › Check for Updates | fetch newer versions of everything installed |
| Import Omarchy Themes › Download / Refresh Theme List | fetch both lists (official and community) |
| Uninstall Custom Themes | one row per imported theme, and Uninstall All Custom Themes at the top; each asks first. Only there while something is imported. Ondara's own themes can't be uninstalled here |

Installs, updates, uninstalls, and list refreshes run one at a time, in the
order you asked for them. The status row at the top of Import Omarchy Themes
says what is running ("Installing 3 of 18 · Nord · then 1 more"), and both
sections show "Working…" meanwhile. When some themes in an Import All fail,
the result says how many and why (the first three); the rest are installed.

Selecting an Omarchy theme row previews it on the launcher right away,
before anything is installed when the catalog lists its colors. ↩ installs
(if needed) and applies: the launcher at once, then the rest of the desktop
in the background (below). Moving off the row, Escape, or closing the
launcher puts back the theme you had; previews never touch the other apps.
Picking one of Ondara's themes, or switching the desktop theme with
`theme-set`, goes back to Ondara's provider. Your Omarchy pick is remembered
for next time, and nothing is uninstalled.

Uninstalling the theme in use switches the desktop to Ondara's default theme
(neon) and the launcher to Ondara's theme.

## Every app and the wallpaper

With the Ondara theme manager installed (`~/.local/bin/theme-set`), applying
an Omarchy theme runs

```sh
theme-set --external "<its folder in the Omarchy library>" omarchy-<name> "<Theme Name>"
```

which treats the folder as someone else's theme and uses it in place:

| What | From the Omarchy theme |
| --- | --- |
| Ghostty, Terminal, the window borders, Neovim and Vim (the `ondara` colorscheme), the Starship prompt | rendered from its `colors.toml` by the theme manager's templates, like any Ondara theme |
| btop | its own `btop.theme` when it ships one, else rendered |
| VS Code | the Ondara color theme rendered from its `colors.toml`. Its `vscode.json` (a Marketplace extension to install) is ignored: Ondara never installs an extension for a theme. See the theme manager's [VS Code](../../ondara-theme-manager/README.md#vs-code) |
| Wallpaper | its `backgrounds/` (still images), first one first; `theme-bg-next` and Appearance › Backgrounds cycle through them. A theme with none (or only videos or Git LFS files) gets one drawn from its background and accent colors, so the wallpaper always changes |
| macOS light or dark mode | its `mode`, or a `light.mode` file |
| The launcher | the Omarchy theme's own look, from its `[launcher]` colors (below) |

Its own `ghostty.conf`, `neovim.lua` (a LazyVim plugin spec),
`hyprland.*`, scripts, and every other file are not used: they can run
programs. Neovim and Vim get the theme's colors through the theme manager's
`ondara` colorscheme instead. `theme-current` shows the Omarchy theme's name,
and `theme-refresh` re-applies it. The theme manager remembers your last
Ondara theme in `current/native.name`; `theme-set --native` goes back to it.

`[omarchy] desktop = false` in config.toml keeps Omarchy themes on the
launcher only. Without the theme manager they style only the launcher.

A theme installed without its wallpapers (before they were kept, after
Omarchy moved its built-in themes' wallpapers to
[omarchy-themes-backgrounds](https://github.com/omacom/omarchy-themes-backgrounds)
in November 2026, or when GitHub refused the download, such as at its hourly
limit) is marked
incomplete. Applying it fetches it again in the background and applies it
once more when the wallpapers arrive; Check for Updates does the same for all.
The wallpaper changes on every Space.

The same from a terminal:

```sh
ondara-menu omarchy official                     # official themes (i = installed)
ondara-menu omarchy install tokyo-night          # official theme, then apply
ondara-menu omarchy community lumon              # search the community catalog
ondara-menu omarchy install lumon                # a community theme by slug
ondara-menu omarchy install https://github.com/OldJobobo/omarchy-lumon-theme
ondara-menu omarchy import ~/themes/my-theme     # copy a local folder in
ondara-menu omarchy check ~/themes/my-theme      # would it install? copies nothing
ondara-menu omarchy list                         # installed (* active), with notes
ondara-menu omarchy apply official:nord
ondara-menu omarchy update [<id>]
ondara-menu omarchy remove <id>
ondara-menu omarchy remove --all                 # every installed Omarchy theme
ondara-menu theme provider                       # ondara <theme> | omarchy <id>
```

Add `--no-apply` to an install to only install.

## The launcher's look

On the launcher an Omarchy theme changes the colors and light/dark mode only,
through Ondara's **appearance contract** (`ThemeAppearance` in
`OndaraMenuCore`). Fonts, sizes, layout, effects, key bindings, and commands
stay as they are. Ondara's built-in default theme supplies everything else.

| Launcher token | From the Omarchy theme |
| --- | --- |
| background | `[launcher] background` in `shell.toml`, else `background` (or `color0`) |
| foreground (titles, search text) | `[launcher] text`, else `foreground` (or `color7`), moved to 4.5:1 contrast if needed |
| muted, placeholder, hint | `dark_foreground`, else a background/foreground blend, at 3:1 |
| accent, caret, breadcrumb | `accent`, else `blue`, else `color4` |
| selection background | `[launcher] selected-background`, else `selection`, else `selection_background`, else `lighter_background` |
| selection text | the first of `[launcher] selected-text`, `selection_foreground`, accent, `bright_foreground`, foreground that reads at 4.5:1 |
| border | `[launcher] border` (a color or gradient), else `muted`, else `color8` |
| separator | `lighter_background` |
| error, warning | `red`/`color1`, `yellow`/`color3`, at 3:1 |
| light or dark | `mode`, else a `light.mode` file, else the background's brightness |

A theme from before `colors.toml` (only an `alacritty.toml`, like
Justikun/omarchy-osaka-jade-theme) gets a `colors.toml` made from its
alacritty colors, the way Omarchy does it; the `alacritty.toml` itself is not
kept. An official theme Omarchy no longer ships is installed from the release
the catalog names and stays at that release; Update does not move it.

`[menu]` is used when a `shell.toml` has no `[launcher]`. Values that refer to
something Ondara cannot resolve (`hyprland.active-border-foreground`, template
text) are skipped and the palette fills in, with a note in `omarchy list`.
Legacy names (`bg`, `fg`, `dark_bg`, `light_fg`, ...) are read; the modern
name wins when both are set. Colors may be `#rgb`, `#rrggbb`, `#rrggbbaa`,
`rgb(rrggbb)`, `rgba(rrggbbaa)`, or `rgba(r, g, b, a)`.

## Storage

```text
~/Library/Application Support/ondara-menu/
├── integrations/omarchy/
│   ├── themes/<name>-<hash>/    .ondara-record.json, colors.toml, shell.toml, light.mode, btop.theme, preview.*, backgrounds/
│   ├── metadata/<name>-<hash>.json  records from older builds, migrated when the theme is replaced
│   ├── catalog-cache.json       the last official and community listings
│   └── staging/                 imports in progress
└── settings/active-theme.json   which provider and theme style the launcher
```

Ondara's own themes stay where they always were (`~/.config/ondara-menu`,
`~/.config/ondara`); nothing here reads or writes them. Each theme's metadata
holds where it came from, the Git commit (`sourceRevision`), the adapter
version that validated it, when, its status, and the **last appearance that
validated**. Applying a theme reads only that file: no TOML parsing, no
network. Equal names from different sources are separate themes
(`official:nord`, `git:github.com/someone/omarchy-nord-theme:root`,
`local:nord`).

`active-theme.json`:

```json
{
  "activeTheme" : { "provider" : "omarchy", "themeId" : "official:nord" },
  "lastSelected" : { "ondara" : "ondara", "omarchy" : "official:nord" }
}
```

The Ondara provider's theme is still `theme =` in config.toml; a missing or
unreadable `active-theme.json` means Ondara's theme.

## Safety

Themes from Git, catalogs, and folders are untrusted data.

- Only an allowlist is copied: `colors.toml` (64 KB), `shell.toml` (256 KB),
  `light.mode`, `btop.theme` (64 KB, colors only), `vscode.json` (4 KB; kept,
  but nothing reads it), `preview.*`, and the still
  images in `backgrounds/` (still PNG, JPEG, or WebP by content, 25 MiB each,
  40 files and 300 MiB per theme, 8192 pixels per edge and 40 megapixels per image).
  The installed library is limited to 2 GiB. Scripts,
  Lua, terminal configs, and everything else stay behind and
  never run. The theme manager applies the folder with the same rules it has
  for themes from git, so a file Ondara kept can still only be color data.
- `colors.toml` is not kept as the theme wrote it. Ondara writes its own: the
  same keys, each a color, a gradient, or the mode, one per line. A value that
  is none of those is left out. A theme file with more than 1,024 keys and
  tables is refused.
- Symlinks are refused (a symlinked `colors.toml` or theme folder fails the
  import), and nothing is read outside the theme folder. A theme's name comes
  from its catalog entry, URL, or folder, never from its files, and is kept
  to one line without quotes or control characters.
- An official theme Omarchy no longer ships is taken only from an Omarchy
  release tag (`v4.0.6`) that the official repository has. The community
  catalog can name the release, not a branch or a commit.
- A theme the community catalog flags (`security_warnings`) says so on its
  row, asks for a second ↩ before it installs (`--yes` from the command
  line), and is left out of Import All Community Themes. So is a theme whose
  repository is at an IP address or a local host name.
- Git fetches a shallow clone over HTTPS with hooks and submodules disabled,
  checks the objects it receives, and asks the server to leave out files over
  25 MiB. Git ignores global and system configuration and skips credential prompts.
  Ondara reads allowlisted files as raw blobs, so Git never checks out the
  repository's work tree. During the fetch, each file is capped at 1 GiB and
  Ondara checks the clone's total size and file count during and after the
  fetch. Git commands have a two-minute timeout and bounded output. The
  importer also caps the count and total bytes of wallpaper blobs it reads.
  URLs with credentials, queries, or other transports are refused.
- Official wallpaper downloads share the per-theme byte limit and a
  five-minute request budget. Ordinary file downloads have individual limits.
- Every install stages and validates the files and their metadata, then commits
  the directory in one filesystem operation. CLI and menu changes use the same
  queue. A failed install or update leaves the previous files and appearance in place.
- Network and Git work runs off the main thread and never happens at startup,
  when the launcher opens, or when a theme is applied.

## When things go wrong

| Situation | What happens |
| --- | --- |
| Catalog or GitHub unreachable | The browser keeps the last cached list and shows the error on a status row; installed themes keep working offline |
| Omarchy changes its format | New or updated themes that no longer validate are refused with the reason; installed ones keep their last good appearance |
| The adapter is upgraded | Installed themes are revalidated in the background; one that fails is marked stale and keeps its last good appearance |
| The active Omarchy theme is gone or its metadata is unreadable | The launcher switches to Ondara's theme (config.toml's, else Ondara Dark) and the desktop to neon, says so in a toast, and `ondara-menu status` lists it |
| An install fails | The current theme stays; the error shows in the launcher |
| The theme manager cannot apply it (too old, a broken template) | The launcher keeps the Omarchy theme and says the other apps did not follow; the desktop keeps the theme it had |
| The active Omarchy theme is uninstalled | The desktop goes to Ondara's default theme (neon), the launcher to Ondara's theme |
| `[omarchy] enabled = false` | The Omarchy menu and commands are gone; Ondara's theme is shown; installed Omarchy themes and your Omarchy pick are kept for when it is turned back on |
| Built without it (`ONDARA_OMARCHY=0 tools/dev-build.sh`) | The same, at build time: the app does not contain the module |

Upstream checks: `tools/omarchy-compat.sh` downloads every official theme and
the community catalog as they are today and runs them through the adapter.
Run it after an Omarchy release.

## Known limitations

- The other apps follow an Omarchy theme only through the theme manager's
  templates: an Omarchy theme's hand-made configs for Ghostty or
  Neovim (and its LazyVim colorscheme plugin) are not used, because they can
  run programs. btop's is used.
- `shell.toml` is read for `[launcher]`/`[menu]` colors only; its sizes,
  fonts, spacing, and the other sections are ignored. Hyprland references
  inside it are not resolved.
- Wallpapers are still images only; intro videos, `icons.theme`,
  `keyboard.rgb`, `preview-unlock.png`, and Linux application configs are
  ignored.
- omarchy.org/themes is an HTML gallery without an API, so community discovery
  uses the third-party omarchytheme.com catalog. When that is down, use Install
  from Git with the theme's repository URL.
- Rows show colors as a live preview, not thumbnails; the preview image is
  stored for later use.
- GitHub limits unauthenticated API use to 60 requests an hour. Listing the
  official themes takes three; installing one from the list takes two (to
  list its wallpapers, in the theme's folder and in Omarchy's separate
  omarchy-themes-backgrounds repository, at a pinned commit of each) and
  downloads its files at those commits. Checking an official theme for
  updates takes none when it is current: the commits are asked of Git
  (`git ls-remote`), which the limit does not count, and of the API only
  where Git is unavailable. When the limit is spent, a theme installs without
  its wallpapers and is marked incomplete; the limit resets within the hour.
- Check for Updates follows the main Omarchy repository. New wallpapers in
  omarchy-themes-backgrounds alone arrive with the next Omarchy change.
- A theme in a subfolder of a Git repository works for GitHub links
  (`https://github.com/<owner>/<repo>/tree/<ref>/<path>`) only.
- Themes imported from a folder are copies; import again to update.
