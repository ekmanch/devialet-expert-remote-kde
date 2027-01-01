<img src="docs/media/gifs/demo.gif" alt="The flyout on a full desktop, changing between the Frosted, Glass, Dark and Light themes" width="100%">

*The flyout in its four themes: Frosted, Glass, Dark and Light.*

# Devialet Expert Remote — KDE Plasma 6 widget

Control your Devialet Expert Pro amplifier from your Plasma panel — volume, source, power, all live over UDP.

![Plasma 6.0+](https://img.shields.io/badge/plasma-6.0%2B-3daee9)
![Built with Rust & QML](https://img.shields.io/badge/built%20with-rust%20%26%20qml-dea584)
![License MIT](https://img.shields.io/badge/license-MIT-4c9a4c)

## Features

- **Live volume and mute** — scroll over the panel icon, middle-click it to mute, or use the flyout slider; the amplifier's own status broadcasts drive what you see, so the widget always shows the real level, including changes made from the remote or the front panel.
- **Source switching** — pick any of the amplifier's inputs from the flyout; the configured startup volume is applied after every switch and after every power-on the widget sees, whether started from the widget, a phone app, the remote or the front panel.
- **Power on and off** from the flyout, with the amplifier's real state reflected as it boots.
- **Volume feedback chime** — an optional short tone on every scroll tick, taken from your desktop's sound theme, a theme of your choice, or a custom file.
- **Volume OSD** — adjustments from the panel icon show a brief on-screen confirmation of the new level, in the widget's theme.
- **Configurable limits** — a slider floor, an absolute volume ceiling the amplifier is never sent past, a scroll step of 0.5, 1 or 2 dB, and a startup volume.
- **Four themes** — Light, Dark, and the see-through Glass and Frosted, or let the widget follow your desktop's light or dark color scheme.
- **Panel icon with the volume** — five styles that show the level (a dial, a filling ring, a needle, a knob or a speaker), with the volume in dB beside it if you like.
- **Multi-amp aware** — every Expert Pro broadcasting on your network is discovered automatically; pick the one to control from the flyout header.
- **Launch at login** — the background daemon runs as a `systemd --user` service, toggled straight from the settings.

## Screenshots

The widget is a normal panel applet: drag it onto any panel via **Add Widgets**, click it for the flyout, scroll it for volume.

The flyout is shown here in the **Glass** theme, except where noted. In Glass and Frosted what is behind the flyout and the volume OSD is blurred, and KWin's own blur effect is enough for that: the widget asks for the blur itself, so there is nothing to set up. If the effect is turned off in System Settings, both themes are see-through but not blurred. Dark and Light are solid and look the same either way.

### Using another blur effect

If you use another blur effect in place of KWin's, such as [Better Blur DX](https://github.com/xarblu/kwin-effects-better-blur-dx), set `requestBlur=false` in the widget's [settings file](#settings-file) and restart Plasma. The widget then asks for no blur, and you set it up in that effect. In Better Blur DX, add `org.kde.plasmashell` to the windows it blurs, with a corner radius of 16, which is the flyout's.

The blur that KWin draws can only end on whole pixels, so up close the round corners look slightly stepped. For perfectly smooth corners on both the flyout and the OSD, use [my fork of Better Blur DX](https://github.com/ekmanch/better-blur-dx), set up as above. The OSD's ends are rounder than the flyout's corners, and the fork can give it a radius of its own, 20. The normal Better Blur DX has one radius for all windows, so there some blur shows outside the OSD's ends. Add this rule to `~/.config/kwinrc`, then log out and back in:

```ini
[Effect-better-blur-dx][CornerRadiusRules][1]
Class=org.kde.plasmashell
Title=Devialet Expert Remote OSD
Radius=20
```

The pictures here were taken with Better Blur DX, the close-up of the [volume OSD in its four themes](#volume-osd) with the fork.

### The flyout

<img src="docs/media/screenshots/flyout-glass.png" alt="The flyout in the Glass theme over a sunset" width="100%">

*The flyout, top to bottom: the amplifier (click it to pick a different one) with settings and power, the current level with Mute, the slider and ± step buttons, and the active source.*

<img src="docs/media/screenshots/source-list.png" alt="The source list open in the flyout, in the Glass theme over a starry sky" width="100%">

*Click the source to see the amplifier's inputs, and pick another one.*

<img src="docs/media/screenshots/flyout-glass-kitchen.png" alt="The flyout in the Glass theme over a warm kitchen on a rainy evening" width="100%">

*Every value shown comes from the amplifier's own status broadcasts, so the flyout stays right even when the volume is changed from the physical remote.*

<img src="docs/media/screenshots/flyout-dark.png" alt="The flyout in the Dark theme over a snowy volcano" width="100%">

*The default look on a dark desktop: the Dark theme, solid and with no blur effect. On a light desktop the widget starts in Light instead.*

### The four themes

<img src="docs/media/screenshots/themes.png" alt="The flyout in the Light, Dark, Frosted and Glass themes, close up on the same wallpaper" width="100%">

*The same flyout on the same wallpaper in each theme. Glass lets the most of the desktop through, Frosted less.*

### Settings

<p align="center">
  <img src="docs/media/gifs/settings.gif" alt="Side-scrolling through the settings: General, Volume, Feedback and back" width="640">
</p>

*Swipe sideways on your touchpad, or side-scroll with your mouse, to slide between the tabs.*

<img src="docs/media/screenshots/settings.png" alt="The three settings tabs: General, Volume and Feedback" width="100%">

*The gear turns the flyout into its settings: General, Volume and Feedback. A change applies and is saved at once.*

### Volume OSD

<img src="docs/media/screenshots/osd.png" alt="The volume OSD over a snowy volcano" width="100%">

*Scroll over the panel icon to adjust, and the OSD in the lower part of the screen confirms the new level.*

<img src="docs/media/screenshots/osd-themes.png" alt="The volume OSD in the Light, Dark, Frosted and Glass themes, close up on the same wallpaper" width="100%">

*The OSD in each of the four themes. It follows the flyout's theme unless you give it one of its own.*

## Requirements

The [Arch package](#install) brings what it needs. The rows marked *`install.sh`* are only for that way of installing.

| Component | Version / notes |
|---|---|
| KDE Plasma | 6.0 or later |
| systemd | user session (`systemctl --user`), for the background daemon |
| Rust toolchain | *`install.sh`*: `cargo` — the installer builds the three binaries from source |
| CMake and a C++ compiler | *`install.sh`*: for the shadow of the flyout and the OSD and the blur behind them, a small plugin the installer builds; also needs the development files of Qt 6 Declarative and KWindowSystem, which on Arch come with Plasma (elsewhere `-dev` / `-devel` packages) |
| `kpackagetool6`, `jq`, `sudo` | *`install.sh`*: used by the installer; `kpackagetool6` ships with Plasma (package `kpackage` on Arch) |
| Devialet Expert Pro | on the same LAN as this machine; developed and tested on an Expert 140 Pro, protocol shared across the Expert / Expert Pro line |

## Install

There are three ways, the easiest first. The first two are for Arch Linux and distributions based on it, and install the same package. If you used `install.sh` before, [run `uninstall.sh` first](#from-installsh-to-the-package).

### Arch: the ready-built package

Download `devialet-expert-remote-kde-<version>-1-x86_64.pkg.tar.zst` from the [latest release](https://github.com/ekmanch/devialet-expert-remote-kde/releases/latest) and install it from the folder you saved it in:

```
sudo pacman -U ./devialet-expert-remote-kde-<version>-1-x86_64.pkg.tar.zst
```

It is built for an up-to-date system, so update yours first. To check the download, save the `.sha256` file next to it and run `sha256sum -c` on that file.

Then [start the daemon and add the widget](#after-installing-the-package).

### Arch: build the package yourself

This builds the latest release from source and installs it. It needs `git` and the `base-devel` package; `makepkg` installs the rest.

```
git clone https://github.com/ekmanch/devialet-expert-remote-kde.git
cd devialet-expert-remote-kde/packaging/aur
makepkg -si
```

### After installing the package

The package does not start the background daemon, so do that once:

```
systemctl --user enable --now devialet-remote-daemon.service
```

Then add **Devialet Expert Pro Remote** to a panel via **Add Widgets**.

**The package has no automatic updates.** It is not in the AUR or any other repository, so `pacman -Syu` and AUR helpers do not update it. For a new version, download and install the new package, or run `git pull` and `makepkg -si` again. Then restart the daemon and Plasma:

```
systemctl --user restart devialet-remote-daemon.service plasma-plasmashell.service
```

### From `install.sh` to the package

Run `./uninstall.sh` in your clone **before** you install the package. Otherwise pacman stops at a file that `install.sh` put in Qt's folder, and the other old copies would be used instead of the package's. Your settings are kept.

### Other distributions: `install.sh`

Clone the repository and run the installer. It builds the binaries, installs them to `/usr/local/bin`, installs and starts the daemon's `systemd --user` unit, installs the plasmoid, and builds the flyout's shadow plugin and installs it into Qt's QML folder. The first and the last step ask for `sudo`. It is safe to re-run after pulling changes — every step is idempotent, and it only restarts the daemon when the binary actually changed.

```
git clone https://github.com/ekmanch/devialet-expert-remote-kde.git
cd devialet-expert-remote-kde
./install.sh
```

Then add **Devialet Expert Pro Remote** to a panel via **Add Widgets**. If the widget was already on your panel before an upgrade, run `plasmashell --replace &` (or log out and back in) so Plasma loads the new version.

## Settings file

The widget keeps its settings in `~/.config/devialet-expert-remote.conf`. You can edit the file by hand, but the widget only reads it when Plasma starts: log out and back in, or run `systemctl --user restart plasma-plasmashell.service`. A value it cannot use is replaced by the default.

Your own comments in the file stay. Start them with `#`, on a line of their own. The widget only changes the lines of the settings you change.

Three small extras are only in the file: a theme of its own for the volume OSD, your own accent color for each theme, and a switch for the blur, for people who [use another blur effect](#using-another-blur-effect). The widget adds these lines to the file, so you only have to remove a `#` and change the value:

```ini
# Extras that are only set here, by hand. Remove the # in front of a
# setting to use it, then restart Plasma:
# systemctl --user restart plasma-plasmashell.service

# The volume OSD's own theme: light, dark, glass or frosted.
# Default: not set, the OSD follows the flyout's theme.
#osdTheme=glass

# The accent color of each theme: a color code such as #7FB8A4, or one of
# steel-blue (#688AA8), periwinkle (#7688C8) and dusty-rose (#C9708C).
# These are the defaults:
#accentLight=#688AA8
#accentDark=#F1CD9E
#accentGlass=#F1CD9E
#accentFrosted=#F1CD9E

# The blur behind the flyout (in Glass and Frosted) and the volume OSD. Leave
# this on with KWin's own blur effect, which needs no setup. If you use another
# blur effect in its place, such as Better Blur DX, set this to false and set up
# the blur there.
# Default: true.
#requestBlur=false
```

In Light the accent colors the volume slider and the OSD's bar. In the other themes it also colors Mute and the accents in the settings. An OSD with its own theme uses that theme's accent color. Restore defaults leaves these settings alone.

## Uninstall

If you installed the Arch package, stop the daemon and remove the package:

```
systemctl --user disable --now devialet-remote-daemon.service
sudo pacman -R devialet-expert-remote-kde
```

If you used `install.sh`, run `uninstall.sh`. It stops **and** disables the background daemon (`systemctl --user disable --now`) and deletes its unit file, removes the plasmoid and its picker icon, and deletes the shadow plugin and the three binaries — so nothing keeps running after it's gone. It is safe to re-run; anything already removed is skipped.

```
./uninstall.sh
```

Either way, two things are left in place (`uninstall.sh` names them when it finishes): the daemon's remembered amplifier selection in `~/.config/devialet-remote-daemon/`, and the widget's settings in `~/.config/devialet-expert-remote.conf` (settings from versions before that file are still inside Plasma's own `appletsrc`). If the widget is still on a panel, remove it there (right-click → Remove).

## Architecture

Three small parts in Rust and QML, and a C++ plugin for one detail:

- **The plasmoid** (`plasmoid/`) — QML for the panel icon, the flyout with its settings, and the OSD.
- **`devialet-remote-daemon`** — a small Rust service, run by `systemd --user`, that listens for the amplifier's UDP status broadcasts and publishes the current state over D-Bus. The plasmoid reads that state via property change notifications, so nothing polls.
- **`devialet-ctl`** — a single-shot Rust command the plasmoid runs for each action (volume, mute, power, source), sending one UDP command packet to the amplifier. It also saves the settings file. `devialet-chime` plays the volume feedback tone the same way.
- **The shadow plugin** (`shadow-plugin/`) — asks KWin to draw the shadow around the flyout and the OSD, and to blur what is behind their round shapes, which QML cannot do. Without it both work the same, just with no shadow and no blur.

Packet building and parsing live in a dependency-free protocol crate (`crates/protocol`), shared by the daemon and the CLI and covered by byte-exact tests. The protocol itself is documented in [`docs/protocol.md`](docs/protocol.md).

---

<sub>MIT License · Protocol reference: <a href="https://github.com/ekmanch/devialet-expert-remote">ekmanch/devialet-expert-remote</a> (the Android app this widget ports), which in turn builds on the community projects <a href="https://github.com/jprouty/devialet_expert">jprouty/devialet_expert</a> and <a href="https://github.com/gnulabis/devimote">gnulabis/devimote</a>. Not affiliated with Devialet.</sub>
