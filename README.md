# omarchy-setup

My personal setup for [Omarchy](https://omarchy.org), the Arch Linux + Hyprland desktop.
It's mostly keybindings that put the web apps I live in one chord away, plus my bar, theme and package picks, and one script that applies them.

<!-- screenshot: desktop with the centred bar -->

## Try it in 3 steps

1. Install Omarchy by following the guide at [omarchy.org](https://omarchy.org).
2. Clone this repo:

   ```bash
   git clone https://github.com/MobitoTg/omarchy-setup.git
   cd omarchy-setup
   ```

3. Preview what it would change, then apply it:

   ```bash
   ./bootstrap.sh --dry-run --profile lite
   ./bootstrap.sh --profile lite
   ```

Swap `lite` for `laptop` or `desktop` to get more (see below). The dry run changes nothing. The real run asks before it starts, backs up every file it replaces, and asks for your password only when one of Omarchy's own installers needs it. Run it from a terminal on the desktop so it can set the theme and font. Running it again is safe: it only changes what differs.

## What you get

Every profile gets:

- **Keybindings** for web apps and tools (table below).
- **Bar layout**: clock in the centre, a world clock, and the [SysMon](https://github.com/kyeotic/sysmon) CPU/RAM widget.
- **Theme and font**: Tokyo Night; Liberation Mono on lite and desktop, JetBrainsMono Nerd Font on laptop.
- **Screensaver** text art.
- **Base packages**: VS Code, GitHub CLI (`github-cli`), `ttf-liberation`, `lazydocker`.

### Profiles

| Profile | For | Package groups | Extras |
|---|---|---|---|
| `lite` (default) | A first look, or older and low-RAM machines | none | nothing else |
| `laptop` | Any laptop | workstation, dictation | touchpad settings, disk and firmware tools (`smartmontools`, `ddrescue`, `lshw`, `ntfs-3g`, `ntfsprogs`, `fwupd`, `sshfs`, `nano`), dictation tweaks, a bar with battery and other widgets |
| `desktop` | A full workstation | desktop, photo, gaming, workstation, dictation | `SUPER + SHIFT + P` opens Darktable, Right Alt becomes a compose key |

If you leave out `--profile`, you get `lite`, or the profile you used last time.

### Package groups

| Group | Installs |
|---|---|
| `desktop` | `etcher-bin` (AUR), `postgresql`, `playerctl`, `linux-headers`, `usbutils`, `ethtool` |
| `photo` | `darktable`, `gphoto2`, `libraw`, `raw-thumbnailer` (AUR) |
| `gaming` | Steam (Omarchy's installer), `libretro-mupen64plus-next`, Xbox controller support (Omarchy's installer; it offers a reboot, so it runs last) |
| `workstation` | `kdenlive`, `obs-studio`, `xournalpp`, `clang`, `llvm`, `xorg-server-xvfb` |
| `dictation` | Voxtype voice dictation (Omarchy's installer) |
| `vpn` | NordVPN and Tailscale (Omarchy's installers). **Off unless you ask for it** |

Add groups to any profile with `--groups`, for example `./bootstrap.sh --profile lite --groups photo,vpn`. NordVPN is a paid service; logging in to either VPN is up to you afterwards (see [docs/apps.md](docs/apps.md)).

### Options

| Option | What it does |
|---|---|
| `--dry-run` | Print the plan; change nothing |
| `--profile NAME` | `lite`, `laptop` or `desktop` |
| `--groups a,b` | Extra package groups |
| `--webapps` | Add launcher entries (with icons) for the bound web apps. The keys work without this |
| `--browser` | Install Google Chrome (AUR, through Omarchy's installer), make it the default, and drop Omarchy's `--load-extension` Chrome flag (see [docs/apps.md](docs/apps.md)) |
| `--radio` | Add the Radio Atlas bar plugin, which uses the network (see below). Re-applies the bar layout, after a backup |
| `--bar`, `--theme` | Re-apply the bar layout or theme. Both are applied on the first run only, so later changes you make are kept |
| `--only a,b`, `--skip a,b` | Run or skip steps: `packages hypr font theme bar screensaver webapps browser voxtype services verify` |
| `--yes` | Don't ask for confirmation |

`scripts/drift.sh` is read-only. With the same options as bootstrap, it shows what's out of date on your machine. With `--scan-repo`, it greps every file and every commit of the repo for things that look like secrets or private details, which is handy if you fork it.

## Keybindings

| Key | Opens | Notes |
|---|---|---|
| `SUPER + SHIFT + N` | VS Code | Replaces the default editor binding |
| `SUPER + D` | Discord | New binding |
| `SUPER + SHIFT + C` | Claude | Replaces the default HEY Calendar binding |
| `SUPER + M` | [mbitopm.com](https://mbitopm.com), my portfolio | New binding |
| `SUPER + SHIFT + G` | GitHub | Replaces the default Signal binding |
| `SUPER + SHIFT + E` | eBay | Replaces the default HEY binding |
| `SUPER + SHIFT + A` | Amazon | Replaces the default ChatGPT binding |
| `SUPER + SHIFT + Z` | ChatGPT | Moved here to make room for Amazon |
| `SUPER + SHIFT + M` | Apple Music | Replaces the default Music (Spotify) binding |
| `SUPER + SHIFT + X` | Xbox Cloud Gaming | Replaces the default X binding |
| `SUPER + SHIFT + T` | X | Moved here to make room for Xbox |
| `SUPER + SHIFT + P` | Darktable | Desktop profile only. Replaces Google Photos |

More, including how to find and bind your own: [docs/keybindings.md](docs/keybindings.md). App, browser, dictation and VPN notes: [docs/apps.md](docs/apps.md).

### Borrow just the keybindings

You don't need the script for this. Copy the lines you like from [`config/hypr/mbito/bindings.lua`](config/hypr/mbito/bindings.lua) into your own `~/.config/hypr/bindings.lua`, minus the last `require(...)` line, and reload:

```bash
hyprctl reload
hyprctl configerrors   # should print nothing
```

Or let the script do only that: `./bootstrap.sh --only hypr`.

## Where things come from

- **Arch repos**: everything not marked otherwise.
- **Omarchy's own installers** (`omarchy install ...`): VS Code, Steam, Xbox controller support, Voxtype, NordVPN, Tailscale, and Chrome with `--browser`. These pull AUR packages too, not just Arch ones: VS Code (`visual-studio-code-bin`), NordVPN (`nordvpn-bin`), Xbox controller support (`xpadneo-dkms`) and Voxtype (`voxtype-bin`) are AUR packages that Omarchy ships prebuilt from its own package repo (pkgs.omarchy.org), and Chrome (`google-chrome`) is built from the AUR.
- **AUR, from this repo's lists**: `etcher-bin`, `raw-thumbnailer`.
- **Third-party bar plugins** from GitHub, each pinned to the commit below. Bar plugins run as unsandboxed code in the Omarchy shell, so the script installs exactly that commit:

  | Plugin | Profile | Repo | Commit |
  |---|---|---|---|
  | SysMon | all | [kyeotic/sysmon](https://github.com/kyeotic/sysmon) | `5971090e1d56` |
  | Battery | laptop | [AROICE-HQ/omarchy-battery](https://github.com/AROICE-HQ/omarchy-battery) | `50ce81e5f19e` |
  | Task manager | laptop | [rookepoole/omasys](https://github.com/rookepoole/omasys) | `00973d3b4109` |
  | Portwatch | laptop | [ZerubbabelT/portwatch](https://github.com/ZerubbabelT/portwatch) | `79d9d3705e47` |
  | Radio Atlas | opt-in, `--radio` | [AksharP5/omarchy-radio-atlas](https://github.com/AksharP5/omarchy-radio-atlas) | `d8f10a5a2187` |

  Radio Atlas is off unless you pass `--radio`, because it's the one plugin that talks to the internet: it streams third-party radio stations, looks them up on radio-browser.info, and runs a small local proxy for playback.

  SysMon also gets a small local patch that hides the GPU reading when there's no GPU to read ([config/omarchy/patches](config/omarchy/patches/README.md)).
- **Web app icons** (with `--webapps`) come from [Dashboard Icons](https://github.com/homarr-labs/dashboard-icons) via jsDelivr.

## Undo

- **Files**: everything the script replaces is copied first to `~/.local/share/omarchy-setup-backups/`, named after its path plus a timestamp (for example `config_hypr_bindings.lua.20261130-101500`). Copy a file back to restore it.
- **Keybindings**: restore your old `~/.config/hypr/bindings.lua` from the backups, delete `~/.config/hypr/mbito/`, remove the `require("hypr.mbito.input")` line from `~/.config/hypr/input.lua`, then run `hyprctl reload`.
- **Bar, theme, font**: restore `~/.config/omarchy/shell.json` from the backups, or reset with `omarchy refresh shell`. Pick a theme and font from the Omarchy menu.
- **Packages**: the first real run saves your installed package list to `~/.local/state/omarchy-setup/baseline-<date>.txt`. To list what was added since then, run `comm -13 <(sort ~/.local/state/omarchy-setup/baseline-*.txt) <(pacman -Qqe | sort)`. Remove what you don't want with `omarchy pkg remove`.
- **Bar plugins**: `omarchy plugin remove <id>`.
- A log of each run is in `~/.local/state/omarchy-setup/bootstrap.log`.

The script never touches SSH, your git identity, or system files directly. Package installs go through Omarchy's commands, which ask for your password themselves.

## Make it yours

Fork it, then edit `config/hypr/mbito/bindings.lua`, the lists in `packages/`, or a profile in `profiles/<name>/`. Always preview with `--dry-run` first. Found a bug or have an idea? Open an issue. I'd like to hear how it goes.

## License

[MIT](LICENSE)
