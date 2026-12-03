<div align="center">

# Ondara

**A themed, keyboard-first desktop for macOS, set up with one command.**

A launcher, a tiling window manager, good terminals, and one theme that
restyles all of it at once. Removing it is just as easy.

![version](https://img.shields.io/badge/version-0.1.0-7aa2f7)
![macOS](https://img.shields.io/badge/macOS-26%2B-black?logo=apple)
![status](https://img.shields.io/badge/status-alpha-e0af68)

</div>

---

## Quick start

Open **Terminal** (the one that comes with macOS) and paste:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tmac2k/ondara-macos/main/install.sh)"
```

You don't need to clone anything or install git. Choose what you want, check
the summary, and confirm. Nothing is installed until you confirm.

When it finishes, press **⌥ Space** (Option-Space) to open Ondara Menu.

## Uninstall

In **Terminal**, run either of these:

```sh
~/.local/share/ondara/source/uninstall.sh
```

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tmac2k/ondara-macos/main/uninstall.sh)"
```

You'll see a list of everything Ondara set up, all checked. Uncheck anything
you want to keep, then confirm. Everything you leave checked is removed, and
the configs Ondara replaced come back. Once nothing of Ondara is left, its
downloaded copy is deleted too.

> [!IMPORTANT]
> Uninstall from macOS's own **Terminal** app, not Ghostty. The
> uninstaller has to quit that app, which would stop it partway through.

---

## What you get

Pick any mix of these when you install. **Ondara Core** is on by default.

| Category | Includes |
| --- | --- |
| 🧩 **Ondara Core** | Ondara Menu (launcher), [OmniWM](https://github.com/BarutSRB/OmniWM) tiling window manager with a choice of [menu bar logos](omniwm/README.md#menu-bar-logo) and a speaker icon for volume, the Ghostty terminal, btop, htop, the Starship prompt, the theme manager and its themes, and Homebrew if you don't have it |
| 🛠 **Developer** | Neovim set up as an IDE for Java, JavaScript/TypeScript, Node, and AWS ([LazyVim](https://www.lazyvim.org)), Node.js, Java 25 (Temurin), Rancher Desktop, and VS Code in your theme's colors |
| 🤖 **AI** | GitHub Copilot in Neovim, and [Claude Code](https://code.claude.com) with its Neovim integration ([details](neovim/README.md#the-ai-tools)) |
| 🎮 **Gaming** | Moonlight, plus a mouse profile with no acceleration that applies only inside Moonlight (LinearMouse) |
| 🌐 **Other** | Firefox |

**Advanced** in the installer lists every item separately, so you can turn
each one on or off.

### One theme for everything

```sh
theme-set catppuccin
```

Switches Ghostty, OmniWM's focus border, Ondara Menu, btop, Neovim (LazyVim too),
Vim, VS Code, the Starship prompt, the wallpaper, and light/dark mode, all
live. The themes come from [ondara-themes](https://github.com/tmac2k/ondara-themes),
shared with [Ondara for GNOME](https://github.com/tmac2k/ondara-gnome): `neon` (the
default), `catppuccin`, `catppuccin-latte`, `gruvbox`, `rose-pine`, `glacier`,
`night-shift`, `solaris-dark`, `solaris-light`, `everforest`, `white`, `dark`,
`hackerman`, and twenty popular ones (Tokyo Night, Dracula, Nord, Kanagawa,
Solarized, GitHub, One Dark and Light, and more; 33 in all). Ondara Menu can also install the rest of
[Omarchy's themes](ondara-menu/docs/OMARCHY.md)
(Appearance › Import Omarchy Themes); they join Ondara's own under Appearance › Themes.

---

## Requirements

- **macOS**. OmniWM needs **macOS 26 or later on Apple silicon**, and version
  **0.8 or later** for its own menu bar; Ondara upgrades a copy it installed.
  On any other Mac, Ondara installs everything except the window manager.
- **An administrator account**, if Homebrew isn't installed yet. Homebrew's
  installer asks for your password once, and may add the Xcode Command Line
  Tools, which can take a few minutes.

## Install options

Options go after a `_`. Put `ONDARA_REF` in front to choose a version:

```sh
# Install categories without any questions
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tmac2k/ondara-macos/main/install.sh)" _ --only core,developer

# Ondara Core only, no questions
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tmac2k/ondara-macos/main/install.sh)" _ --yes

# A specific release (installs come from releases only, never a branch)
ONDARA_REF=0.1.0 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tmac2k/ondara-macos/main/install.sh)"
```

| Option | What it does |
| --- | --- |
| *(none)* | Menus: pick categories or single items, review, install |
| `--yes` | Installs Ondara Core without asking anything |
| `--only LIST` | Installs these categories without asking: `core`, `developer`, `ai`, `gaming`, `other` |
| `--logo WHICH` | Sets the OmniWM menu bar logo for Ondara Core. Choose `omarchy`, `apple`, `colorful-apple`, `rainbow-blinds`, `white-blinds`, `black-apple`, or `black-blinds`. |
| `--version` | Prints the Ondara version |

To update, run the install command again. It downloads the new version and
installs anything new.

<details>
<summary><b>Working from a clone</b> (for contributors)</summary>

```sh
git clone --recurse-submodules https://github.com/tmac2k/ondara-macos.git
cd ondara

./install.sh                          # menus
./install.sh --yes                    # Ondara Core, no questions
./install.sh --only core,developer    # these categories, no questions

./uninstall.sh                        # review and remove
./uninstall.sh --yes                  # remove everything found
```

Uninstalling leaves the clone itself in place.

</details>

---

## How it behaves

<details>
<summary><b>Installing</b></summary>

- **Your existing setup is respected.** An app that's already on your Mac is
  left as it is. A config Ondara replaces is backed up next to itself first.
- **Each part installs as one step**, and its output goes to a log. Anything
  that still needs you at the end, such as an Accessibility permission, is
  listed for you.
- **Java 25 asks for your password**, so when it's selected the developer
  tools install in the foreground.
- **Homebrew on Apple silicon.** A marked block in `~/.zprofile` puts `brew`
  on your PATH. When you run the installer from zsh, it ends by telling you to
  run `exec zsh -l`, so `brew` and the prompt work in that window right away.
- **OmniWM starts itself** once you turn on "start at login" in its own
  settings. Ondara runs nothing in the background for it.
- **The themes are pinned.** In a clone, `themes/` is the ondara-themes
  submodule. The curl installer downloads the ondara-themes release named in
  `themes.lock` and checks its SHA-256 before using it.

</details>

<details>
<summary><b>Uninstalling</b></summary>

- **It removes only what Ondara added.** Anything that was on your Mac before
  stays, and so does each app's own data (Firefox profiles, for example).
- **Configs are restored.** A config you edited after installing is kept as
  `<name>.bak.<timestamp>`.
- **Apps are quit first.** Their login agents are stopped and the apps are
  quit before anything is deleted. Neovim is left open so you don't lose
  unsaved work.
- **Your password is asked for once**, and only when something is in a
  system folder (Java 25, Rancher Desktop's helper files, Homebrew, the
  Command Line Tools).
- **Everything goes back to how it was.** btop, Ondara Menu, VS Code's colors,
  the wallpaper, light/dark mode, and OmniWM's border colors all return to
  their settings from before Ondara. Your `.zshrc` loses Ondara's Starship
  block, and `exec zsh -l` (or a new window) brings back your old prompt.
- **OmniWM and LinearMouse** are removed only if Ondara installed them. OmniWM
  keeps its settings, and your other LinearMouse profiles stay.
- **Homebrew goes last**, and only if Ondara installed it and you haven't
  installed anything else with it. Press `d` on any item in the list to see
  exactly what it removes.

</details>

<details>
<summary><b>Project layout</b></summary>

Each folder has its own `install.sh` and `uninstall.sh`. The top-level
scripts run them in order.

| Folder | What it does |
| --- | --- |
| [`homebrew/`](homebrew) | Installs Homebrew if it's missing, and adds the PATH block to `~/.zprofile` |
| [`ondara-menu/`](ondara-menu) | The launcher app, the `ondara-menu` command, and its font |
| [`omniwm/`](omniwm/README.md) | OmniWM, plus `ondara-omniwm` for themed borders and the menu's keybinds |
| [`dotfiles/`](dotfiles) | Configs, copied to where each tool reads them |
| [`apps/`](apps) | Ghostty, btop, htop, Neovim, Moonlight, and Firefox |
| [`neovim/`](neovim/README.md) | Ondara's LazyVim config and what it needs, GitHub Copilot, and Claude Code |
| [`moonlight-mouse/`](moonlight-mouse/README.md) | The LinearMouse profile for Moonlight |
| [`ondara-theme-manager/`](ondara-theme-manager) | `theme-set`, and the macOS-only templates (OmniWM, Ondara Menu) |
| `themes/` | The [ondara-themes](https://github.com/tmac2k/ondara-themes) submodule: palettes, wallpapers, shared templates |
| [`developer/`](developer/README.md) | Node.js, Java 25, Rancher Desktop, VS Code, and the Starship prompt |

The curl installer keeps its copy of Ondara in `~/.local/share/ondara/source`.

</details>

---

## Versioning

Ondara follows [Semantic Versioning](https://semver.org). The current
version is in [`VERSION`](VERSION) (0.1.0), and releases are tagged `vX.Y.Z`.
While Ondara is at **0.x**, any release can change how things behave or
install.
