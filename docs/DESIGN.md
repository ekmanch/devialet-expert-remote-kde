# Design

How the widget works and why: the settled decisions, each with its reason. Code comments cite the section numbers, so keep them. Protocol facts are in `docs/protocol.md`, fixed bugs in `docs/known-gotchas.md`.

## 1. Architecture

**Rust + QML, with one exception: `shadow-plugin/`.** A small C++ QML module that gives the flyout and the OSD their shadow and lets them ask for blur, because KWin's interfaces for both can only be reached from C++ (§6, §9). The widget must work without it. It runs inside plasmashell, so keep it small: no I/O, no threads, no state of the amp. No other C++ or CMake: if a design seems to need more (cxx-qt or similar), stop and flag it.

**Panel-pinned applet, not a system tray item.** The tray hosts every applet in its own shared popup, with a back-arrow and title row that no hosted applet can remove. `metadata.json` therefore has no `X-Plasma-NotificationArea*` keys, which are what makes an applet tray-eligible.

**Rust binaries around one pure library.**
- `crates/protocol`: zero I/O (no sockets, files or async), so the protocol is testable with byte fixtures and no hardware. Everything else is a thin I/O shim around it.
- `devialet-ctl`: single-shot CLI. Builds one packet, sends it, exits. Takes `--ip` per call and never talks to the daemon. Its `settings` command sends nothing and saves the settings file (§4).
- `devialet-remote-daemon`: the one long-running process. Owns UDP port 45454, parses every broadcast, keeps per-amp state. Synchronous, on a blocking `recv_from` loop, with no async runtime.
- `devialet-chime`: plays the volume chime; reads its volumes from the daemon over D-Bus.

**Commands go QML → `devialet-ctl`; state comes daemon → D-Bus → QML.** QML runs the CLI through `Plasma5Support.DataSource`'s executable engine and gets state as `PropertiesChanged` pushes (`Plasma.DBusProperties`). No polling, no status file.

**The daemon is a `systemd --user` unit,** not XDG autostart: it needs crash recovery and a state that can be queried.

**Daemon and protocol as a plugin inside plasmashell: rejected.** A crash would take down the whole panel, a Rust panic across the FFI boundary is undefined behaviour, and plugins have no hot reload. Do not revisit without a new reason.

**Binaries are installed by copy to `/usr/local/bin`.** It is on every default `PATH` on Arch, including systemd's `ExecStart` search path; `~/.local/bin` is not. The unit file can therefore say `ExecStart=devialet-remote-daemon` and serve both `install.sh` and the AUR package. `install.sh` has no rollback: each step leaves a valid state, and the exit code is the failing step.

**The shadow plugin goes into Qt's own QML folder** (`/usr/lib/qt6/qml/com/ekmanch/devialetremote/`). plasmashell searches no other place without `QML_IMPORT_PATH` in its environment, which would take a login script.

**The AUR package (`packaging/aur/`) is a separate install path.** It installs under `/usr` itself and never calls `install.sh`; its `.install` hook only prints the `systemctl --user enable --now` line. Its source is the git tag, not GitHub's tarball (whose checksum can change), so anything `package()` uses must be committed before tagging. Pushing a `v*` tag makes CI update the PKGBUILD, and that fails unless `plasmoid/metadata.json` has the same version.

**KDE Store distribution is not possible:** a `.plasmoid` cannot carry the daemon, the CLI or the unit.

## 2. D-Bus surface

Bus name `com.ekmanch.DevialetRemote`, object `/com/ekmanch/DevialetRemote/Amp`, interface `com.ekmanch.DevialetRemote.Amp1`, session bus. Members are in `interface.rs`; what their signatures do not say:

- **The primary-amp properties** (`DeviceName`, `PowerState`, `VolumeDb`, `Sources`, …) describe whichever amp is selected.
- **Discovery:** `KnownAmps` lists every amp heard since the daemon started and is never pruned; a silent amp goes `online = false` after 8 s. `SelectAmp("")` clears the selection, and an unheard IP is accepted, as manual entry. The daemon persists the selection.
- **Auto-select:** with nothing chosen and exactly one known amp, that one is used; with zero or several, the widget shows not connected rather than guessing.
- **Model name:** resolved over mDNS (`_spotify-connect._tcp`), trusted only for an IP already heard over UDP, resolved once and never cleared. `DeviceName` falls back to the raw UDP name.
- **Power** is three-state (`Off` / `Booting` / `On`). `BeginPowerOnBoot(ip)` starts tracking a boot, which falls back to Off after 20 s, also for a selected amp not yet heard.
- **`NotifyVolumeCommand` / `NotifyMuteCommand`** record an optimistic value (§3) and emit `VolumeCommandNotified` / `MuteCommandNotified`, so a command from another tool (an MPV script) shows the widget's OSD. Changes the daemon only observes from the amp never take that path. The widget filters its own echoes in `PendingAmpState.qml`.
- **`BootObserved(ip)`** fires on the off → on edge of an amp's own status stream, whoever started the boot, and goes out before that packet's `PropertiesChanged`, so a listener can arm itself ahead of the `On` push. `PendingAmpState.qml` holds the one `SignalWatcher` for the interface, because Plasma's has no member filter and warns on every unhandled signal.
- **Structured properties reach QML as an opaque `QDBusArgument`** (arrays of structs, dicts): no keys, no length. Scalars round-trip; for structured control data prefer a JSON string property.

## 3. State and behaviour

**The daemon owns pending command state.** After a `Notify*Command`, `VolumeDb` / `Muted` show the commanded value until a broadcast confirms it or 400 ms pass, then fall back to the amp. One owner means the panel icon, the flyout and the OSD always agree; per-view copies diverged.

**Shared state is a root-anchored `QtObject`, forwarded as a `required property`.** `PendingAmpState`, `SettingsStore`, `VolumeSettings` and `ThemeSettings` are created once at `main.qml`'s root, the one owner that outlives both representations, and passed down `CompactRepresentation → FlyoutPopup → FlyoutContent`. Never reach into a sibling's state. `required` makes a missed hand-off fail at load instead of silently diverging. Constants with nothing to keep in sync (`Theme.qml`) are instantiated per file instead.

**Post-boot volume hold.** The amp misreports its volume after a boot and drops volume commands sent too early (gotchas #8, #9). So the startup volume is sent 500 ms after a boot confirms, and the display holds that value until a confirmed match after the send, or 1.5 s. Every standby boot takes this path: a power click arms it at once, a boot started elsewhere (phone app, IR remote, front panel) through `BootObserved`. A companion app sending its own startup volume a moment later lands as a normal push. A mains cycle is not covered: the amp goes silent while still reporting On, so there is no edge to see.

**The flyout shows one of five states,** `FlyoutContent.ampState`: `none`, `offline`, `booting`, `standby`, `on`, checked in that order, except that a boot the widget knows about stays `booting` through the amp's silence.

**Controls are disabled unless the amp is On** (gotcha #10). That goes for every input except power, so also for the panel's wheel and middle-click and for the settings clamp. In the flyout the amp must also be answering. Last-known labels stay, dimmed. Power works while Off and is disabled while Booting and with no amp chosen.

**Not responding: power opens a choice instead of toggling.** The last known power state of a silent amp may be wrong, so a toggle would be a guess. Power on / Power off is sent blind, and the flyout then says "Power on requested", not "Powering on…", because nothing says the amp heard it.

**The mute button is a toggle that shows the state, not the action** (owner's decision). It always reads "Mute" with the crossed-out speaker; muted is shown by colour alone. Without an answering amp that is on it is the plain dimmed "Mute". Qt flips a checkable button by itself on a click, so `FlyoutButton.qml` binds `checked` again after each one.

**The hard volume limit is enforced in the protocol crate.** The volume constructor clamps to it, so no caller can bypass it; QML range limiting is a convenience. The floor is UI-only and never reaches the wire. A changed limit is saved at once, but the amp is brought within it in one command, 800 ms after the last step, so it does not follow every click of a stepper. Choosing an amp and powering it on clamp at once.

**Every source switch sends the startup volume** (gotcha #5), so no casual gesture is bound to cycling sources.

**Flyout lists are plain `QtQuick.Controls.Popup`s, not ComboBox.** Fixed place, size and row heights, so nothing has to be measured before `open()`. `FlyoutContent.qml` holds one bool per list, opens and closes them imperatively and keeps them mutually exclusive. Restyling a ComboBox's popup broke three times: its ListView gets its model only once visible, and its height chases the delegates.

**The flyout is a `PlasmaCore.Dialog` with `NoBackground`,** the only popup class that drops the theme's frame and so allows real transparency; `AppletPopup`, which the shell would use, cannot. It deliberately leaves `appletInterface` unset: with it, Plasma writes `popupWidth` / `popupHeight` into the applet's config on every close and the next popup opens cut off at that size.

**The flyout and the OSD have fixed window titles,** `Devialet Expert Remote Flyout` and `Devialet Expert Remote OSD`. KWin effects and window rules match on them, because both windows share the class of every other Plasma popup (`org.kde.plasmashell`). Never translate or change them: it would break people's rules.

## 4. Settings

**`SettingsStore.qml` owns every setting:** keys, defaults, validation and the file, `~/.config/devialet-expert-remote.conf`. Plasma's own storage for widget settings (`Plasmoid.configuration`, a `main.xml`) is not used. Settings change only through `write()`, which takes settings that depend on each other in one call, validates the result as a whole and shows readers one change. The file belongs to the user, not to one widget: two widgets share it, but do not see each other's changes until a restart.

**The file is read with `QtCore.Settings` and written by `devialet-ctl settings`,** so that the user's comments stay. Qt's own writer, like KConfig's, saves the file anew from the keys it knows: it deletes `;` lines and turns a `#` line into a key. So `_file` in `SettingsStore.qml` must stay without properties and `setValue()`: either makes Qt write the file. A change counts at once; if saving fails, the journal says so and the next change saves it too.

**Reading with `QtCore.Settings` has traps:**
- Everything is text (`"false"` is truthy), and an unquoted comma makes a list. `_read()` converts; range, empty strings and unknown names are ours to check too.
- A missing quote hides everything up to the next one or the end of the file, `#` lines included (to Qt only `;` starts a comment). So `start()` saves what it does not find as `key?=value`: the command closes the quote and adds only what is really missing, and the widget reads the file again.

**What the widget reads is always valid.** A missing, damaged or out-of-range value reads as its default, and a bad one is replaced in the file at the next start. If floor and ceiling clash, the floor gives way, because the ceiling is the safety limit; the startup volume moves to the nearer limit.

**Hidden settings are only in the file, on purpose.** `SettingsStore` reads them and never writes, repairs or resets them, so a typo stays to be corrected and Restore defaults leaves them alone.
- `accentLight` / `accentDark` / `accentGlass` / `accentFrosted`: a custom accent per theme. In Light it colours the slider only, and Mute and the play button stay amber; in the other three it replaces everything champagne.
- `osdTheme`: `light`, `dark`, `glass` or `frosted` for the OSD alone, that theme's custom accent included. Anything else, `system` too, follows the flyout.
- `requestBlur`: `false` stops the flyout and the OSD from asking for blur (§6), for people with another blur effect. The widget cannot detect one.

`devialet-ctl settings` adds comments explaining them to the file, and puts a block back at the next start if its first line is gone. The text is `EXPLANATION` in `settings.rs`; the README shows the same lines. A new hidden setting needs a block of its own, or files that already have the others never get it.

**The settings view is part of the flyout,** the same 320 × 243 on every tab. It always opens on General, and the flyout always opens on the main view. Escape and the back arrow go one step back. Changes apply at once; there is no Apply. A side-scroll slides to the next tab, one per notch or swipe; a click or the keyboard switches without sliding (owner's decision).

**Launch at login shows what systemd says,** and stores nothing. The last answer stays up while the next one is on its way, so the switch does not flicker. Restore defaults also enables it, because `install.sh` does.

**"Configure…" opens the settings view.** `main.qml` replaces Plasma's action through `Plasmoid.setInternalAction("configure", …)`, and there is no `config.qml`. Plasma's Keyboard Shortcuts and About pages cannot be removed, but nothing in the widget leads to them.

**The Add Widgets picker icon is a theme icon.** `KPlugin.Icon` is looked up by name in the icon theme, so the file is installed into hicolor, not bundled in the plasmoid. The panel icon is drawn in QML instead (§8).

## 5. QML rules

**No `Qt.AlignBaseline` in a row with a child whose text or font can change at runtime.** The shared baseline moves and drags the static siblings by a pixel or two; it happened three times. Use `Qt.AlignVCenter` on every child and pin the row's `Layout.preferredHeight` to the tallest child's implicit height across all its states, measured each time.

**Nothing moves when a value or state changes, or when a button is pressed.** Size elements to their worst case, give them fixed positions that do not depend on a label's width, right-align numbers with equally wide digits, and show a state by colour, not by another label, icon or font weight. Two exceptions in the settings, both the design's: the chosen tab is Semi Bold, and a switch's knob moves and grows.

**Executable-engine command strings come from a small, fixed set.** The engine is shared by all of plasmashell, and every never-seen string makes it slower until the shell restarts (a chime with a growing `--tick N` drove the UI thread to ~95 % CPU). Never put counters, timestamps or measured values in a command: wrap counters at a bound (`--tick k`, k < 16), let the program fetch its data itself, or keep the value space small (one string per volume step). Count the distinct strings a new `connectSource()` call can produce and say so in a comment.

**A flyout button is never `enabled: false` itself.** `FlyoutButton.qml` is an Item whose inner button is disabled while the icon and label sit outside it, so our own dimming is the only one. The inner button lies above the icon and label: Qt's text items take the hover even without a link, so anything that takes the mouse goes above the text it covers. A dimmed group whose parts overlap (the slider's fill and thumb) needs `layer.enabled` as well, or one shows through the other.

**One highlighted row per list, moved by pointer and keyboard alike** (`ListCursor.qml`): filled under the pointer, a 2 px ring under the keyboard. With the pointer off the rows, and right after opening by mouse, none is highlighted; the check alone marks the chosen one (owner's decision, unlike the design's frames). The first pointer position after opening is ignored, or a list opened by keyboard under a resting pointer loses its ring. Closing a list hands the focus back to its button.

**Tab skips the volume row's `−` and `+`** (`tabStop` in `FlyoutButton.qml`; owner's decision), because the slider's arrow keys take the same steps. The buttons stay available to the mouse and to screen readers. The settings steppers have no slider beside them, so theirs stay in the Tab order.

**The lists have their own scroll bar** (`ThinScrollBar.qml`): an attached Controls `ScrollBar` sets its own position and size.

**Flyout text is placed by its line box, on half pixels** (`FlyoutLabel.qml`), as the design tool does. Centring by the font's own height put 12 px text one device pixel too high.

## 6. Themes

Follow system / Light / Dark / Glass / Frosted (setting `theme`, default `system`). Follow system picks Light or Dark only. The theme covers the flyout and the OSD, unless the hidden `osdTheme` gives the OSD one of its own (§4); the panel icon follows the Plasma theme instead (§8).

**Follow system** reads the XDG portal's `org.freedesktop.appearance color-scheme` (`SystemScheme.qml`): `1` dark, `2` light; anything else, an error or no reply in 2 s falls back to the brightness of `Kirigami.Theme.backgroundColor`.

**Every colour is a typed `required` token** in `FlyoutPalette.qml`, with the design's Foundations values in the four `FlyoutPalette*.qml`; `Theme.qml` holds no colours. A forgotten colour is then an error when the palette loads, not a black item later. A new colour is a new token in every palette, never a literal in a component. Opacity is part of the palette, so nothing scales a colour's alpha afterwards. Branch on `colors.isLight` only for a different shape or mechanism, never to choose between two colours.

**The flyout is a fixed 320 × 243 with every position fixed,** in every theme and state. The harness allowlist (`tools/flyout-harness/expected-20.json`) lists the few things that may move.

**The amplifier and source lists and the settings view sit on the theme's own background;** only menus are opaque (the power options, and the lists inside settings), with a shadow and no outline. Decided after trying opaque lists on the desktop. The two lists paint nothing behind their rows; `FlyoutContent.qml` hides what they cover.

**Icons are Lucide files, never painted with `Kirigami.Icon`.** Inside plasmashell it looks a file's base name up in the user's icon theme first, even for a full file URL, so our `settings.svg` became Tela's gear. It does not happen in a standalone QML window: check it in a real plasmashell. `LucideIcon.qml` uses `IconImage` (`QtQuick.Controls.impl`, a module Qt does not promise to keep) with only `source` set; its `name` would search the theme.

### Blur

**The flyout (in Glass and Frosted) and the OSD ask KWin for blur** (`ownBlur` in the shadow plugin), so both work with KWin's own effect and no setup. In Light and Dark nothing shows through the flyout, so it asks for none. The OSD asks in every theme: a Better Blur DX that force-blurs `org.kde.plasmashell` leaves a window that asks for itself alone, and would otherwise round the OSD's blur at the flyout's 16 px, which shows outside its ends of 20.
- **They ask for every logical pixel whose centre is inside the card.** An exact fit is impossible: a region has only whole logical pixels, and an app cannot tell KWin a corner radius (KWin 6.8.4, Better Blur DX 2.6.0). Asking for fewer pixels left dark dashes along the OSD's round ends; asking for more puts light specks outside.
- At 200 % that leaves steps of two screen pixels on round corners, visible when magnified. Only an effect that rounds the blur itself avoids them, which is what `requestBlur=false` is for.
- **The plugin repeats the request before every frame.** `PlasmaCore.Dialog` takes it back whenever the window is shown, moved or resized and when the desktop's theme changes. When testing, look at the second showing and at a theme change while open: the first showing looks right without any of this.

### Fonts

**Bundled as one file per weight, never as a variable font:** Qt 6.12 ignores `font.weight` on Google's variable files and paints every weight at the thinnest.

**Test fonts with the user's own ones hidden:** an installed Figtree covers up a broken bundle. Point `FONTCONFIG_FILE` at a file that lists only `/usr/share/fonts`, and `XDG_CONFIG_HOME` at an empty directory. That file must also set `hintstyle` to `hintslight`, as desktops do, or digit widths are rounded and tests that measure text fail.

### OSD

**A 320 × 40 pill** (`VolumeToastCard.qml`, its window is `VolumeToast.qml`): icon, level bar and volume, no words. Muting changes the icon and dims the bar, and the volume stays. Its 1.8 s and its place are Plasma's own OSD's. The height is the owner's decision; the design drew 56.

### Effects

Rules for `MultiEffect`, used for the panel icon's mute slash:
1. Build effect items in a `Loader` with layers on from creation; toggling `layer.enabled` later stopped masking.
2. Soften the mask edge on solid strokes and text (`maskThresholdMin` 0.5, `maskSpreadAtMin` 1.0); the default is a hard, jagged cut. Do not force `layer.textureSize`.
3. A shadowed MultiEffect keeps its creation-time geometry: toggle the shadow after every size change, and test any resizable effect item through a resize.
4. Mask and shadow need two stages; one MultiEffect doing both misaligns the mask.

### Capture rule

Offscreen rendering paints effects blank, so pixel captures run on Wayland, and `grabToImage` output is composited onto a solid backdrop before judging. `scripts/test-qml.sh` runs offscreen and stays geometry-only.

## 7. Decided against

**Another flyout radius than 16 px.** It matches Better Blur DX's corner radius. Don't hand-replicate a desktop theme's corner curve.

**A blur or opacity setting in the settings view.** The theme is the only appearance control there; `requestBlur` is hidden because it only matters to people who have replaced KWin's blur effect. The widget neither ships nor configures one.

**Automatic text colour from the wallpaper.** Prototyped and dropped by the owner: open-ended calibration, out of scope. If it comes up again: `org.kde.PlasmaShell.grabContainmentImage` stalls the whole shell while it renders and cannot be called from the widget's own QML, and Plasma emits no wallpaper-changed signal.

**Boot coordination with the companion phone apps.** Observing the amp's own off → on edge covers every controller, needs no new transport, and would have to exist as the fallback anyway. Users who want the two startup volumes to agree set the same value in both apps.

**A hover tooltip on the panel icon.** The icon and the OSD already show everything it did. `main.qml` keeps `toolTipMainText` / `toolTipSubText` at `""` so the shell's default tooltip stays silent too.

**Not planned:** "Forget remembered amps" (known amps are never persisted); SAM, Night Mode, Bass and Treble (no known wire commands).

## 8. Panel icon

Spec: the "Panel icon" page in `devialet-desktop.figcraft`.

**Drawn in QML, in one colour.** `PanelGlyph.qml` paints everything in the `color` it is handed: `Kirigami.Theme.textColor` on the panel, so it follows any Plasma theme the way a symbolic icon does. The widget's own theme does not reach the panel. The glyph is sized like its neighbours' icons, and the number and gap scale with it.

**The level and the number show only while the volume is known** (the amp is On). Otherwise the icon collapses to the glyph alone, which already says which state it is; no dash stands in for the number.

**Muted fades the level.** Dial and Level fade only their level; Needle, Knob and Speaker fade as one picture, so their unlit parts stay fainter than the lit ones. The Speaker is drawn at 92 % (owner's decision): at full size it looked too large beside the others.

**The mute slash is cut out of the glyph, not haloed in the panel's colour** as the design draws it: the real panel's colour cannot be known from QML (translucent, blurred or recoloured panels). It is an inverted `MultiEffect` mask, built by the §6 effect rules. The knob's notch is a hole in the disc's own outline, so it needs no second effect.

**Needle and notch are turned by computing their points, not with `rotation`:** `Shape.CurveRenderer` does not smooth edges that are straight across or down in the path itself, and rotating the item turned those into visible stairs.

**The number has a fixed reserved width:** the wider of the floor and the ceiling as whole dB, plus the unit, so the panel's other items never move when the volume changes. It is measured on one number of that length, so it needs tabular digits: Manrope's default ones are not equally wide. Manrope for the number was chosen on the real panel over the design's Figtree. On a vertical panel the number is always hidden.

**The style names in settings show each icon beside them,** always at half volume, whatever the amp is doing.

## 9. Shadow, size and file picker

Measured on the real desktop with Plasma and KWin 6.8.4, Qt 6.12.1 and Better Blur DX 2.6.0 with `org.kde.plasmashell` force-blurred.

**KWin draws the flyout's shadow, outside the window** (`KWindowShadow`, in `shadow-plugin/`). Drawn inside the window it would need transparent margins, and Better Blur DX blurs those too, as a visible box, in every window that does not ask for blur itself. Shadows inside the card (slider thumb, menus) are fine. Before changing it:
- **Nothing of it may lie under the card,** or it shows through Glass and Frosted. One pixel of a KWin shadow tile is one *logical* pixel at every scale, so KWin cannot cut the shadow along a round corner finely enough: it gets only the pixels the card does not touch.
- **The flyout paints the rest itself,** a thin sliver between the card's round corners and KWin's part, inside its own window. Without it a light arc stays along each corner.
- Along the straight edges the first screen pixel stays too light and the second too dark, by about 5 % opacity. That is KWin's scaling; it shows only when magnified.
- Only `FlyoutShadow.qml` and `OsdShadow.qml` import the plugin, each loaded by a `Loader`. Without the plugin there is no shadow and no blur, and nothing else changes.
- The OSD's ends are half circles, so there is no straight part between two corner tiles: they are one pixel shorter than the radius.

**The flyout never changes size while open.** It can, but in a test more than a quarter of the switches showed a stretched or misplaced in-between frame. Should that ever change: raise the `Layout.maximum*` hints before the minimums when growing and lower the minimums first when shrinking, because KWin ends the client with a protocol error if a commit ever has minimum > maximum.

**The file picker needs no special handling.** A `FileDialog` whose `parentWindow` is the flyout leaves it open behind the picker and afterwards. Keep the picker in a `Loader` outside the flyout and call `requestActivate()` on the flyout when it is done.
