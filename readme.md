# Dotfiles

One chezmoi setup for macOS and Fedora Silverblue (the [os_build](https://github.com/bourbonfgiles/os_build) image).

**One command sets up a machine; one palette themes it; the cluster starts empty for kube_local.**

![What manages what: chezmoi for home files, Homebrew for CLI tools, Flatpak for Linux GUI apps, the os_build image for Linux system config and system apps, k3d for an empty 4-node cluster, and one palette for the theme](docs/images/model.svg)

## Model

- **Home files → chezmoi** (`home/` source state via `.chezmoiroot`).
- **CLI tools → Homebrew** (`brewfile`), shared across targets with small per-OS sections.
- **GUI apps → Homebrew Casks on macOS, native Flatpak on Linux** (`flatpaks`).
- **Ghostty, Albert, BPF tools** → Homebrew cask (Ghostty) on macOS; the os_build image on Linux.
- **Gaming** → native Steam, gamescope and MangoHud in the os_build image; Discord is a Flatpak.
- **Containers** → Apple `container` and brew Podman on macOS; the OS's own `podman` on Linux. k3d uses rootful Podman on both.
- **Local Kubernetes** → a 4-node k3d cluster on rootful Podman, empty until the `kube_local` repo bootstraps it. See [kubernetes.md](kubernetes.md).
- **kubectl plugins** → `30-krew` installs `access-matrix` and `rbac-tool` for reading RBAC from the terminal.
- **Linux system config** → the [os_build](https://github.com/bourbonfgiles/os_build) image: DNS over TLS, and k3d's rootful `podman.socket`, logging and `kube.internal` DNS. dotfiles writes `$HOME` there, plus three sudo steps: `00-hostname` sets the hostname, `70-login-shell` adds brew's zsh to `/etc/shells` and runs `chsh`, and `80-dns` sets wired connections to ignore DHCP DNS (`nmcli`, `resolvectl revert`).
- **GNOME desktop** → Dash to Dock + Tiling Shell on Linux from `dconf/`, pinned apps, tray icons (AppIndicator), no suspend on AC (the KVM keyboard dies after resume); Hammerspoon on macOS.
- **Hyprland** → a second session beside GNOME, installed by os_build. `~/.config/hypr/` (`hyprland.lua`, `hypridle.conf`, `hyprlock.conf`) and `~/.config/quickshell/` (the top bar and the desktop panels either side) are themed from `.chezmoidata.toml`: Super is the modifier (Alt is left to apps), with GNOME's keys where there's an equivalent (Albert on Super+Space; the dropdown Ghostty is Super+` here, Alt+` in GNOME), the bar in place of Dash to Dock, Space Bar and the tray.
- **Theme** → one palette in `home/.chezmoidata.toml` colours the terminal, TUIs, Neovim, GNOME and Zen. See [Theme](#theme).

Flatpak **overrides** are applied by chezmoi under `~/.local/share/flatpak/overrides/`.

## Quick start

```bash
sh -c "$(curl -fsSL https://raw.githubusercontent.com/bourbonfgiles/dotfiles/master/bootstrap.sh)"
```

`bootstrap.sh` installs Homebrew, git and chezmoi, then `chezmoi init --apply` clones this repo to
`~/repos/personal/dotfiles`, saves where the repo is in `~/.config/chezmoi/chezmoi.toml`, and applies everything. After that:

```bash
chezmoi diff     # what would change, scripts included
chezmoi apply
```

## Setup scripts

`home/.chezmoiscripts/`, in name order after files are written.

| Script | OS | Does | Runs again when |
| --- | --- | --- | --- |
| `00-hostname` | macOS, Linux | The static hostname from `[data.machine]` (`sudo`); skipped without one | the hostname changes |
| `05-github` | all | SSH key (waits while you add it to GitHub), SSH remote for this repo, clones `kube_local` | never |
| `10-brew` | all | Trusts the taps, `brew bundle` | `brewfile` changes |
| `20-flatpaks` | Linux | Installs `flatpaks`, skipping apps already installed system-wide; makes Neovide the default for text and code files | the list changes |
| `30-krew` | all | `access-matrix`, `rbac-tool` | the script changes |
| `35-gnome-extensions` | Linux | Installs every extension `40-gnome` enables (Dash to Dock, Tiling Shell, Blur my Shell, AppIndicator and the rest) per-user from extensions.gnome.org, at the newest release for the running Shell | the list changes |
| `40-gnome` | Linux | Enables exactly its extensions (any other is switched off); Dash to Dock's pinned apps; loads `dconf/`; accent colour, gaps, corners and Space Bar colours from the palette; Albert on Super+Space; dropdown Ghostty on Alt+` (Cmd+`'s key on a PC keyboard); fast key repeat; no suspend on AC | `dconf/` or the palette changes |
| `50-fonts` | Linux | JetBrainsMono Nerd Font, the latest release checked against its published SHA-256 (macOS uses casks) | never |
| `55-zen` | all | Palette `userChrome.css` in every Zen profile, and the pref that makes Zen read it | the palette changes |
| `60-neovim` | all | Installs the plugins at `lazy-lock.json`'s versions | `lazy-lock.json` changes |
| `65-spotify` | Linux | The palette in Spotify through Spicetify, once Spotify has been opened | the palette changes |
| `70-login-shell` | Linux | brew zsh in `/etc/shells` and as the login shell (`sudo`) | never |
| `80-dns` | macOS, Linux | macOS: Cloudflare DoT profile to approve. Linux: wired connections ignore the router's DNS (`sudo`) | never |
| `85-fitness` | Linux | The running log's path unit (`fitness-update.path`) is started by its drive's mount instead of at login, so its watch is on the mounted folder; a no-op until the unit is linked or without `[data.fitness]` | every apply |
| `90-podman-machine` | macOS | Rootful 8 GB Podman machine for k3d | never |

To run a `run_once_` script again, `chezmoi state delete-bucket --bucket=scriptState`, then `chezmoi apply`.

## Chezmoi layout

`.chezmoiroot` → `home/`:

```text
home/
  dot_zshrc              → ~/.zshrc
  dot_gitconfig.tmpl     → ~/.gitconfig   (from .chezmoidata.toml)
  dot_config/…           → ~/.config/…
  dot_local/share/flatpak/overrides/… → flatpak overrides
  dot_config/eza/theme.yml.tmpl → ~/.config/eza/theme.yml (palette)
```

Git identity:

- **Personal** (committed): `home/.chezmoidata.toml` → global `~/.gitconfig`. Commits and tags are signed with `~/.ssh/id_ed25519` when it exists (`gpg.format ssh`); `~/.config/git/allowed_signers` lets `git log --show-signature` check them. The key is on GitHub as a signing key.
- **Work** (work machines only, not in git): add `[data.git.work]` `name`, `email` and `dir` to `~/.config/chezmoi/chezmoi.toml` by hand; `chezmoi init` keeps them. That writes `~/.config/git/config-work`, included only for repos under `dir` via `includeIf`; work commits aren't signed.

## Machine-only data

Kept out of Git in `~/.config/chezmoi/chezmoi.toml`, added by hand (`[data.machine]` is asked for by `chezmoi init`) and kept by `chezmoi init`. Back the file up: a new
machine gets these back only from a copy.

| Table | Keys | Writes |
| --- | --- | --- |
| `[data.machine]` | `hostname` | The static hostname (`00-hostname`), so an OS image's new default can't rename the machine. Left blank, `chezmoi init` asks again next time |
| `[data.git.work]` | `name`, `email`, `dir` (the folder work repos are in) | `~/.config/git/config-work` (above) |
| `[data.weather]` | `latitude`, `longitude` | The Quickshell weather panel's spot |
| `[data.fitness]` | `book` (the workbook), `mount` (the drive it is on), `weather` (`lat`, `lon`, `from`), `plan` (routes, hills, holidays, races) | `~/.local/share/fitness/local.json` (all but `mount`), and `~/.config/systemd/user/fitness-update.path.d/local.conf`: the workbook's lock file to watch, bound to the drive's mount. The keys and their shape are in the fitness repo's `local.example.json` |

## Repository structure

```text
home/                 Chezmoi source state
  .chezmoiscripts/    Setup scripts
brewfile              Homebrew packages
flatpaks              Flathub app IDs
dconf/                GNOME extension dconf
bootstrap.sh          Fresh-machine entry
docs/images/          Card diagrams, from cards.py
```

## Notes (Fedora Silverblue)

- chezmoi writes `$HOME`, except `00-hostname`, `70-login-shell` and `80-dns`, which use sudo (above). Install software via Homebrew.
- `35-gnome-extensions` installs the extensions `40-gnome` enables (Dash to Dock, Tiling Shell, Blur my Shell, Steal My Focus and the rest) from extensions.gnome.org, skipping any the OS ships in `/usr/share` or that are already installed.
- Plain Silverblue lacks what the os_build image adds (DNS over TLS, the k3d socket); rebase onto it or add them by hand.
- Neovim config is chezmoi-managed; `60-neovim` only restores plugins. Neovide's Flatpak sandbox links to `~/.config/nvim`. lazy.nvim's luarocks support is off (its Lua build needs readline headers Fedora Silverblue lacks); plugins that ship rockspecs get their dependencies as ordinary plugins instead.

## Notes (brew on macOS)

Tap installs such as `brew install hashicorp/tap/*` can fail with `could not read Username for 'https://github.com'`: brew's git has no stored GitHub credential and won't prompt. Make brew's git (only) use SSH:

```ini
# /opt/homebrew/etc/gitconfig (Linuxbrew: /home/linuxbrew/.linuxbrew/etc/gitconfig)
[credential]
    helper = osxkeychain

[url "git@github.com:"]
    insteadOf = https://github.com/
```

## Ghostty

Config is split under `home/dot_config/ghostty/`:

- `config` — includes the fragments
- `appearance` (font, blur, padding; colours from `themes/palette`) / `input` / `quake` / `platform`
- `quake` is a template: Ghostty's quick terminal (``cmd+` ``) on macOS. GNOME has no wlr-layer-shell, so on Linux the Quake Terminal extension drops Ghostty down on ``alt+` `` instead, the same key position as ``cmd+` `` (`40-gnome`).

## Theme

`home/.chezmoidata.toml` holds the palette (`[palettes.*]`), the active one (`theme.palette`), font, font size per OS (Ghostty and Neovide), gap and corner radius. Templates use roles (`bg`, `surface`, `accent`, `warn`…), never hues, so a new palette is one table. Switch with `theme.palette = "gruvbox-material"`, then `chezmoi apply`.

| Generated | From the palette |
| --- | --- |
| `ghostty/themes/palette` | the 16 ANSI colours; bat, yazi, bottom, lazygit and motd mostly draw with these |
| `starship.toml`, `eza/theme.yml`, `k9s/skins/palette.yaml`, `lazygit`, `bottom`, `yazi`, `cava`, `fastfetch` | hex colours where a tool wants more than ANSI |
| `zsh/palette.zsh` | `FZF_DEFAULT_OPTS`, `BAT_THEME=ansi` |
| `nvim/lua/plugins/colorscheme.lua` | the palette's own colourscheme plugin, transparent in Ghostty, solid in Neovide |
| `40-gnome`, `55-zen` | accent colour, gaps, corners, Space Bar, Zen |
| `hypr/hyprland.lua`, `hypr/hyprlock.conf` | Hyprland's borders, gaps, corners and background; the lock screen |

- **GNOME accent** is one of 9 names (`gnome_accent`), the nearest to `accent`. GTK 4 and libadwaita apps get the palette from `gtk-4.0/gtk.css`: only libadwaita's documented colour variables, no widget CSS, which breaks between releases.
- **Extensions** are per-user, so they change without an image rebuild. One can lag a GNOME upgrade; GNOME disables it until its author releases for the new Shell, then updates it itself.
- **Starship** shows k3d contexts in `comment` and any other kube context in `warn`.
- `rice` opens cava, cbonsai and pipes.sh in their own Ghostty windows (Ghostty can't open splits from the command line) and runs fastfetch.

## Diagrams

SVGs in `docs/images/`, generated by `docs/images/cards.py`. Edit the text
there and run `python3 docs/images/cards.py`.
