# Design

The settled decisions, each with its reason. How a part works, its values and its timings are in the code and the comments next to it, and are not repeated here. Code comments cite the section numbers, so keep them. Protocol facts are in `docs/protocol.md`, fixed bugs in `docs/known-gotchas.md`.

## 1. Architecture

**Rust + QML, with one exception: `shadow-plugin/`.** KWin's interfaces for a window's shadow and blur can only be reached from C++ (§6, §9). The widget must work without the plugin. It runs inside plasmashell, so keep it small: no I/O, no threads, no state of the amp. No other C++ or CMake: if a design seems to need more (cxx-qt or similar), stop and flag it.

**Panel-pinned applet, not a system tray item.** The tray hosts every applet in its own shared popup, with a back-arrow and title row that no hosted applet can remove. Never add `X-Plasma-NotificationArea*` keys to `metadata.json`: they are what makes an applet tray-eligible.

**All protocol logic is in `crates/protocol`, which does no I/O,** so it can be tested with byte fixtures and no hardware. The daemon and the CLI are thin shims around it.

**Commands go QML → `devialet-ctl`; state comes daemon → D-Bus → QML.** The CLI never talks to the daemon, and the daemon never sends to the amp. No polling, no status file.

**The daemon is a `systemd --user` unit,** not XDG autostart: it needs crash recovery and a state that can be queried. It has no async runtime.

**Daemon and protocol as a plugin inside plasmashell: rejected.** A crash would take down the whole panel, a Rust panic across the FFI boundary is undefined behaviour, and plugins have no hot reload. Do not revisit without a new reason.

**Binaries are installed by copy to `/usr/local/bin`.** It is on every default `PATH` on Arch, including the one systemd searches; `~/.local/bin` is not. So one unit file with a bare `ExecStart=` serves both `install.sh` and the AUR package.

**The AUR package is a separate install path** that never calls `install.sh`. It builds from the git tag, so anything `package()` uses must be committed before tagging. Pushing a `v*` tag makes CI update the PKGBUILD, which fails unless `plasmoid/metadata.json` has the same version.

**The same package is attached to each GitHub release,** built from the PKGBUILD in the tag and independent of the PKGBUILD update. The reasons are in `release-package.yml`.

**KDE Store distribution is not possible:** a `.plasmoid` cannot carry the daemon, the CLI or the unit.

## 2. D-Bus surface

Described member by member in `interface.rs`. The decisions behind it:

- **Never guess which amp is meant.** One known amp is used without asking; with several and none chosen, the widget shows not connected.
- **An mDNS name counts only for an IP already heard over UDP,** because the service type is not Devialet's own.
- **Only commands show the OSD, not changes seen on the amp.** So commands have signals of their own, which also lets other tools (an MPV script) show it.
- **Structured properties reach QML as an opaque `QDBusArgument`** (arrays of structs, dicts): no keys, no length. Scalars round-trip; for structured control data prefer a JSON string property.

## 3. State and behaviour

**The daemon owns pending command state,** so the panel icon, the flyout and the OSD always agree. Per-view copies diverged.

**Shared state is a root-anchored `QtObject`, forwarded as a `required property`.** It is created once at `main.qml`'s root, the one owner that outlives both representations. Never reach into a sibling's state. `required` makes a missed hand-off fail at load instead of silently diverging. Constants with nothing to keep in sync (`Theme.qml`) are instantiated per file instead.

**Every boot from standby gets the widget's startup volume,** whoever started it, and the display holds that value until the amp confirms it (gotchas #8, #9). A mains cycle while the amp is on is not covered: it goes silent while still reporting On, so there is no edge to see.

**Controls are disabled unless the amp is On** (gotcha #10). That goes for every input except power, so also for the panel's wheel and middle-click and for the settings clamp. Labels stay as last known, dimmed.

**Not responding: power opens a choice instead of toggling.** The last known power state of a silent amp may be wrong, so a toggle would be a guess. The command is sent blind, and the text says it was requested, not that the amp is powering on.

**The mute button shows the state, not the action** (owner's decision): always "Mute", muted by colour alone.

**The hard volume limit is enforced in the protocol crate,** so no caller can bypass it; QML range limiting is a convenience. The floor is UI-only and never reaches the wire.

**No casual gesture cycles sources,** because every source switch sends the startup volume (gotcha #5).

**Flyout lists are plain `QtQuick.Controls.Popup`s, not ComboBox.** Fixed place, size and row heights, so nothing has to be measured before `open()`. Restyling a ComboBox's popup broke three times: its ListView gets its model only once visible, and its height chases the delegates.

**The flyout is a `PlasmaCore.Dialog`, not the popup the shell would make,** because only a Dialog can drop the theme's frame and so be really transparent. It never sets `appletInterface`: with it, Plasma saves the popup's size in the applet's config on every close, and the next one opens cut off at that size.

**The flyout and the OSD have fixed window titles,** because both windows share the class of every other Plasma popup. People match KWin effects and window rules on them: never translate or change them.

## 4. Settings

**The settings are in a file of our own, not in Plasma's storage,** and `SettingsStore.qml` is the one owner of it. The file belongs to the user, not to one widget: two widgets share it, but do not see each other's changes until a restart.

**QML reads the file, `devialet-ctl settings` writes it,** so that the user's comments stay. Qt's own writer, like KConfig's, saves the file anew from the keys it knows: it deletes `;` lines and turns a `#` line into a key. Anything that makes `QtCore.Settings` write the file brings that back.

**What the widget reads is always valid,** whatever is in the file. If floor and ceiling clash, the floor gives way, because the ceiling is the safety limit.

**Hidden settings are only in the file, on purpose:** custom accents, a theme for the OSD alone, and whether to ask for blur. The widget never writes, repairs or resets them, so a typo stays to be corrected and Restore defaults leaves them alone. A new one needs an explanation block of its own in `settings.rs`, or files that already have the others never get it.

**The settings view is part of the flyout, and changes apply at once;** there is no Apply. A side-scroll slides to the next tab, a click or the keyboard switches without sliding (owner's decision).

**Launch at login is never stored:** it shows what systemd says. Restore defaults also enables it, because `install.sh` does.

**"Configure…" opens the settings view.** There is no `config.qml`, so Plasma has no page of ours to show. Its Keyboard Shortcuts and About pages cannot be removed, but nothing in the widget leads to them.

**The Add Widgets picker icon has to be installed into hicolor:** Plasma looks it up by name in the icon theme and ignores a file in the plasmoid.

## 5. QML rules

**No `Qt.AlignBaseline` in a row with a child whose text or font can change at runtime.** The shared baseline moves and drags the static siblings by a pixel or two; it happened three times. Use `Qt.AlignVCenter` on every child and pin the row's `Layout.preferredHeight` to the tallest child's implicit height across all its states, measured each time.

**Nothing moves when a value or state changes, or when a button is pressed.** Size elements to their worst case, give them fixed positions that do not depend on a label's width, right-align numbers with equally wide digits, and show a state by colour, not by another label, icon or font weight. Two exceptions in the settings, both the design's: the chosen tab is Semi Bold, and a switch's knob moves and grows.

**Executable-engine command strings come from a small, fixed set.** The engine is shared by all of plasmashell, and every never-seen string makes it slower until the shell restarts (a chime with a growing counter drove the UI thread to ~95 % CPU). Never put counters, timestamps or measured values in a command: wrap counters at a bound, let the program fetch its data itself, or keep the value space small. Count the distinct strings a new `connectSource()` call can produce and say so in a comment.

**Anything that takes the mouse goes above the text it covers:** Qt's text items take the hover even without a link. Our dimming is the only one, so no icon or label sits inside a disabled item, and a dimmed group whose parts overlap needs `layer.enabled`, or one shows through the other.

**Right after opening a list by mouse, no row is highlighted;** the check alone marks the chosen one (owner's decision, unlike the design's frames).

**Tab skips the volume row's `−` and `+`** (owner's decision), because the slider's arrow keys take the same steps. The settings steppers have no slider beside them, so theirs stay in the Tab order.

## 6. Themes

The theme covers the flyout and, unless it has one of its own, the OSD. The panel icon follows the Plasma theme instead (§8). Follow system picks Light or Dark only.

**Every colour is a typed `required` token, with the values of the design's Foundations page.** A forgotten colour is then an error when the palette loads, not a black item later. A new colour is a new token in every palette, never a literal in a component. Opacity is part of the palette, so nothing scales a colour's alpha afterwards. Branch on `colors.isLight` only for a different shape or mechanism, never to choose between two colours.

**The flyout has one fixed size and every position in it is fixed,** in every theme and state. What may move is listed in the harness allowlist.

**Only menus are opaque;** the amplifier and source lists and the settings view sit on the theme's own background. Decided after trying opaque lists on the desktop.

**Never paint our icons with `Kirigami.Icon`.** Inside plasmashell it prefers the user's icon theme, even for a full file URL, so our settings icon became Tela's gear. It does not happen in a standalone QML window: check icons in a real plasmashell. `LucideIcon.qml` relies on `QtQuick.Controls.impl` instead, a module Qt does not promise to keep.

### Blur

**The flyout and the OSD ask KWin for blur themselves,** so both work with KWin's own effect and no setup. The flyout does so only in Glass and Frosted, because nothing shows through the others. The OSD does in every theme: a Better Blur DX that force-blurs `org.kde.plasmashell` leaves a window that asks for itself alone, and would otherwise round the OSD's blur at the flyout's radius, which shows outside its round ends.

**The blur cannot fit round corners exactly:** a region has only whole logical pixels, and an app cannot tell KWin a corner radius (KWin 6.8.4, Better Blur DX 2.6.0). At 200 % that leaves steps of two screen pixels, visible when magnified. Only an effect that rounds the blur itself avoids them, which is what `requestBlur=false` is for.

**When testing blur,** look at the second showing, and change the desktop's theme while the flyout is open. The first showing looks right even when the request is lost afterwards.

### Fonts

**One file per weight, never a variable font:** Qt 6.12 paints every weight of Google's variable files at the thinnest.

**Test fonts with the user's own ones hidden:** an installed Figtree covers up a broken bundle. Point `FONTCONFIG_FILE` at a file that lists only `/usr/share/fonts`, and `XDG_CONFIG_HOME` at an empty directory. That file must also set `hintstyle` to `hintslight`, as desktops do, or digit widths are rounded and tests that measure text fail.

### OSD

**No words, and 40 px high** (owner's decision; the design drew 56). How long it shows and where are Plasma's own OSD's.

### Effects

Rules for `MultiEffect`:
1. Build effect items in a `Loader` with layers on from creation; toggling `layer.enabled` later stopped masking.
2. Soften the mask edge on solid strokes and text (`maskThresholdMin` 0.5, `maskSpreadAtMin` 1.0); the default is a hard, jagged cut. Do not force `layer.textureSize`.
3. A shadowed MultiEffect keeps its creation-time geometry: toggle the shadow after every size change, and test any resizable effect item through a resize.
4. Mask and shadow need two stages; one MultiEffect doing both misaligns the mask.

### Capture rule

Offscreen rendering paints effects blank, so pixel captures run on Wayland, and `grabToImage` output is composited onto a solid backdrop before judging. `scripts/test-qml.sh` runs offscreen and stays geometry-only.

## 7. Decided against

**Another flyout radius than 16 px.** It matches Better Blur DX's corner radius. Don't hand-replicate a desktop theme's corner curve.

**A blur or opacity setting in the settings view.** The theme is the only appearance control there; the blur switch is hidden because it only matters to people who have replaced KWin's blur effect, which the widget cannot detect. The widget neither ships nor configures one.

**Automatic text colour from the wallpaper.** Prototyped and dropped by the owner: open-ended calibration, out of scope. If it comes up again: `org.kde.PlasmaShell.grabContainmentImage` stalls the whole shell while it renders and cannot be called from the widget's own QML, and Plasma emits no wallpaper-changed signal.

**Boot coordination with the companion phone apps.** Observing the amp's own off → on edge covers every controller, needs no new transport, and would have to exist as the fallback anyway. Users who want the two startup volumes to agree set the same value in both apps.

**A hover tooltip on the panel icon.** The icon and the OSD already show everything it did.

**Not planned:** "Forget remembered amps" (known amps are never persisted); SAM, Night Mode, Bass and Treble (no known wire commands).

## 8. Panel icon

**One colour, the panel's own text colour,** so it follows any Plasma theme the way a symbolic icon does. The widget's own theme does not reach the panel.

**The level and the number show only while the volume is known.** Otherwise the icon collapses to the glyph alone, which already says which state it is; no dash stands in for the number.

**The mute slash is cut out of the glyph, not haloed in the panel's colour** as the design draws it: the real panel's colour cannot be known from QML (translucent, blurred or recoloured panels).

**The number has a fixed reserved width,** so the panel's other items never move when the volume changes. On a vertical panel it is always hidden. Its font, Manrope, was chosen on the real panel over the design's Figtree.

**The Speaker is drawn smaller than the other styles** (owner's decision): at full size it looked too large beside them.

## 9. Shadow, size and file picker

**KWin draws the flyout's shadow, outside the window.** Drawn inside the window it would need transparent margins, and Better Blur DX with `org.kde.plasmashell` force-blurred blurs those too, as a visible box, in every window that does not ask for blur itself (Better Blur DX 2.6.0, KWin 6.8.4). Shadows inside the card (slider thumb, menus) are fine. KWin's limits, and how the plugin works around them, are in `windowshadow.cpp`; the faint line that stays along the straight edges is KWin's scaling and shows only when magnified.

**The flyout never changes size while open.** It can, but in a test more than a quarter of the switches showed a stretched or misplaced in-between frame. Should that ever change: raise the `Layout.maximum*` hints before the minimums when growing and lower the minimums first when shrinking, because KWin ends the client with a protocol error if a commit ever has minimum > maximum.

**The file picker leaves the flyout open behind it** without any special handling; holding it open or reopening it adds nothing.
