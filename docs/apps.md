# Omarchy App Setup

Installing packages, setting the default browser, turning on dictation, and configuring NordVPN and Tailscale. Companion to [keybindings.md](keybindings.md). `bootstrap.sh` runs these for you when you ask for them (`--browser`, the dictation group, `--groups vpn`); these notes explain what it runs.

---

## 1. Installing packages

**Omarchy wrapper.** Covers the official repos and the AUR. This is what the menu calls:

```bash
omarchy pkg add package-name
```

**yay.** Same coverage, direct. Use this when you want to see build output and PKGBUILD prompts:

```bash
yay -S package-name
```

Do not put `sudo` in front of `yay`. It calls `sudo` itself at the install step, and building as root is a bad idea.

Search before installing:

```bash
yay -Ss keyword
```

**pacman.** Official repos only, and it needs `sudo`:

```bash
sudo pacman -S github-cli
```

### The package name is not always the command

```bash
yay -S google-chrome
which google-chrome-stable
```

The package is `google-chrome`. The binary is `google-chrome-stable`. Check with `which` after any install before you write the name into a script or a binding.

---

## 2. Default browser

Omarchy's browser hotkey calls the system default rather than naming a browser directly. Change the default and the existing hotkey follows.

Check what is set:

```bash
omarchy default browser
```

Set it (this also updates the XDG handlers, and offers to install the browser if it is missing):

```bash
omarchy default browser chrome
```

---

## 3. Dictation

Dictation is opt-in. The keybinding ships by default, the binary does not, so a fresh machine returns `voxtype: command not found`.

Install it from a terminal:

```bash
omarchy install dictation voxtype
```

or through the Omarchy menu: **Install > AI > Dictation**. That pulls a base English model of about 150MB and sets up the service.

Current Omarchy uses `ALT + SPACE` and Right Alt for dictation. Machines that were set up earlier also keep the old keys, **F9 hold** and a `SUPER + CTRL + X` toggle, which an Omarchy migration added. The toggle has a known bug: releasing Ctrl and Super before X aborts the dictation.

Pick a different model:

```bash
voxtype setup model
```

All settings live in `~/.config/voxtype/config.toml`.

---

## 4. NordVPN (opt-in)

`bootstrap.sh` installs NordVPN and Tailscale only with `--groups vpn`. NordVPN is a paid service.

**There is no GUI.** NordVPN on Linux is CLI only. No window, no tray icon, nothing in the launcher.

Confirm the install:

```bash
which nordvpn
pacman -Q | grep -i nord
```

If the package shows but `which` comes up empty, the shell has not rehashed. Open a new terminal.

The CLI talks to a daemon, and it errors on everything if that daemon is down:

```bash
systemctl status nordvpnd
```

Omarchy's installer installs the package, enables the daemon, and adds you to the `nordvpn` group in one go (it asks for your password, then offers a reboot):

```bash
omarchy install service nordvpn
```

The group takes effect at next login, not immediately.

Then check your account and connect:

```bash
nordvpn account
nordvpn login
nordvpn status
nordvpn connect
```

Bare `connect` picks the fastest nearby server. Add a country or city to override:

```bash
nordvpn connect united_states
nordvpn connect new_york
```

Optional hotkey, since there is no app to open:

```lua
-- NordVPN connect. No GUI exists, so this runs the CLI in a terminal.
o.bind("SUPER + SHIFT + V", "VPN Connect", "alacritty -e nordvpn connect")
```

---

## 5. Tailscale (opt-in)

```bash
omarchy install service tailscale
sudo tailscale up
```

The installer adds the package, enables `tailscaled`, and creates a web app for the admin console. Logging in (`tailscale up`) is a manual step on each machine.

---

## 6. Trackpad right click

Three ways, on a typical laptop clickpad:

- Two fingers on the pad, then click or tap. This is the libinput default.
- Click the bottom-right corner. The driver splits the one physical button into zones.
- A physical right button, if your laptop has one.

The first two are Hyprland and Omarchy defaults today. The laptop profile pins them in `profiles/laptop/hypr/input.lua`:

```lua
touchpad = {
  natural_scroll = false,
  tap_to_click = true,
  clickfinger_behavior = true,
},
```

`clickfinger_behavior` makes finger count decide the button instead of position. Turn it off to use the corner zones instead.

## 7. Chrome: "Access Denied" on some sites

Omarchy writes `~/.config/chrome-flags.conf` with a `--load-extension=` line for its bundled extensions. Sites behind Akamai bot protection (nba.com, for one) then show "Access Denied", even in incognito. With `--browser`, `bootstrap.sh` removes that line (after a backup) and keeps the other flags. Fully quit and reopen Chrome afterwards.
