# Design

How the widget works and why: the settled decisions. Each rule is stated with its reason; the investigations behind them are in the git history of `CLAUDE.md` and `TODO.md` (before the 2026-10 condensing). Protocol facts are in `docs/protocol.md`, fixed bugs in `docs/known-gotchas.md`.

## 1. Architecture

**Rust + QML, with one exception: `shadow-plugin/`.** A small C++ QML module (Qt Quick and KWindowSystem, built with CMake) that gives the flyout and the OSD their shadow and lets them ask for blur, because KWin's interfaces for both can only be reached from C++ (§9; the shadow was the owner's call on 2026-12-30). It does nothing else, and the widget must work without it. No other C++ and no other use of CMake: if a design seems to need more (cxx-qt or similar), stop and flag it.

**Panel-pinned applet, not a system tray item.** The tray hosts every applet inside its own shared popup, which draws a back-arrow and title row that no hosted applet can remove; the flyout must be our own panel, edge to edge. `metadata.json` therefore has no `X-Plasma-NotificationArea*` keys (they are what makes an applet tray-eligible). The user adds the widget through "Add Widgets", like Digital Clock.

**Three Rust binaries around one pure library.**
- `crates/protocol`: zero I/O (no sockets, files or async). Packet building, CRC16, `dbConvert`, the source remap table, model-name parsing. Everything else is a thin I/O shim around it, so the protocol is testable with byte fixtures and no hardware.
- `devialet-ctl`: single-shot command CLI. Builds one packet, sends it, exits. Takes `--ip` per call and never talks to the daemon. Its `settings` command sends nothing and saves the widget's settings file (section 4).
- `devialet-remote-daemon`: the one long-running process. Owns UDP port 45454, parses every broadcast, keeps per-amp state. Plain synchronous Rust on a blocking `recv_from` loop; no async runtime (zbus's blocking API drives its async signal emitters with a local `async_io::block_on`, which is not a runtime).
- `devialet-chime`: plays the volume chime (Phase 10); reads its volumes from the daemon over D-Bus.

**Commands go QML → `devialet-ctl`; state comes daemon → D-Bus → QML.** QML runs the CLI through `Plasma5Support.DataSource`'s executable engine and reads state from session-bus properties (`PropertiesChanged` push via zbus, `Plasma.DBusProperties` in QML). No polling, no status file.

**The daemon runs as a `systemd --user` unit**, `Restart=on-failure`, wanted by the Plasma session. Not XDG autostart: the daemon needs crash recovery and a queryable state (`systemctl --user is-active / is-enabled`).

**In-process alternative (daemon and protocol as a cxx-qt plugin inside plasmashell) rejected.** A crash would take down the whole panel, Rust panics across the FFI boundary are undefined behaviour unless guarded at every entry, and plugins have no hot reload. Do not revisit without a new reason. The shadow plugin does run inside plasmashell, which is one more reason to keep it small: no I/O, no threads, no state of the amp.

**Binaries are installed by copy to `/usr/local/bin`.** It is on every default `PATH` on Arch (login shells, SDDM, systemd's `ExecStart` search path); `~/.local/bin` is not (it only appears through fish), and `cargo install` writes state and is Arch's fallback, not its rule. Because systemd resolves a bare `ExecStart=` against `/usr/local/bin`, the unit file uses `ExecStart=devialet-remote-daemon` and serves both `install.sh` and the AUR package unchanged. `./install.sh` runs `scripts/install-binaries.sh` → `install-daemon-unit.sh` → `install-plasmoid.sh` → `install-shadow-plugin.sh`; the exit code is the failing step, no rollback, each step leaves a valid state.

**The shadow plugin goes into Qt's own QML folder** (`/usr/lib/qt6/qml/com/ekmanch/devialetremote/` on Arch), from `install.sh` too. plasmashell searches no other place without `QML_IMPORT_PATH` in its environment, which would take a login script and a new login. `install.sh` does it last, because everything else works without it.

**The AUR package (`packaging/aur/`) is a separate install path.** It installs under `/usr` itself (plasmoid to `/usr/share/plasma/plasmoids/<id>/`, binaries to `/usr/bin` via `cargo build --frozen --release` + `install`, the shadow plugin with `cmake --install`, unit to `/usr/lib/systemd/user/`), never calls `install.sh`, and its `.install` hook only prints the `systemctl --user enable --now` line. The source is the git tag with a `makepkg -g` checksum of `git archive`, not GitHub's tarball, so anything `package()` uses must be committed before tagging.

**KDE Store distribution is not possible.** A `.plasmoid` can only carry the plasmoid, not the daemon, the CLI or the unit (Phase 15, abandoned).

## 2. D-Bus surface

Bus name `com.ekmanch.DevialetRemote`, object `/com/ekmanch/DevialetRemote/Amp`, interface `com.ekmanch.DevialetRemote.Amp1`, session bus.

- **Primary-amp properties** (`DeviceName`, `AmpIp`, `Online`, `Power`, `PowerState`, `Muted`, `VolumeRaw`, `VolumeDb`, `ActiveSourceIndex`, `ActiveSourceName`, `Sources`) describe whichever amp is selected.
- **Discovery:** `KnownAmps` lists every amp ever heard as `(ip, device_name, online, model_name)`, never pruned; a silent amp flips to `online = false` after 8 s. `SelectedAmpIp` (`""` = nothing explicitly chosen) and `SelectAmp(ip)` (`""` clears; an unheard IP is accepted, as manual entry). The selection is persisted by the daemon.
- **Auto-select:** with nothing chosen and exactly one known amp, that amp drives the primary properties; with zero or two or more, they show the not-connected state rather than guessing.
- **Model name** is resolved over mDNS (`_spotify-connect._tcp`, `mdns-sd` crate), trusted only for an IP already heard over UDP, resolved once and never cleared. `DeviceName` is `model_name` if known, else the raw UDP name.
- **Power** is three-state (`Off` / `Booting` / `On`); `BeginPowerOnBoot(ip)` starts tracking a boot, which falls back to Off after a 20 s `BOOT_TIMEOUT`, also for a selected amp not yet heard.
- **`NotifyVolumeCommand` / `NotifyMuteCommand`** record the widget's optimistic value (see section 3) and emit `VolumeCommandNotified` / `MuteCommandNotified`, so a command from another tool (an MPV script) shows the widget's OSD. Changes the daemon only observes from the amp never take that path, and the widget filters its own echoes in `PendingAmpState.qml`.
- **`BootObserved(ip)`** fires on the off → on edge of an amp's own status stream, whoever started the boot, and goes out before that packet's `PropertiesChanged` round so a listener can arm itself ahead of the `On` push (same connection, in order). The widget arms its post-boot hold on it (section 3) and ignores it for a boot it started itself. `PendingAmpState.qml` holds the one `SignalWatcher` for the interface (Plasma's has no member filter and warns on every unhandled signal) and forwards this one as a QML signal.
- **Structured properties reach QML as an opaque `QDBusArgument`** (arrays of structs, dicts): no keys, no length. Scalars round-trip; for structured control data prefer a JSON string property.

## 3. State and behaviour

**The daemon owns pending command state.** After `NotifyVolumeCommand` / `NotifyMuteCommand`, `VolumeDb` / `Muted` show the commanded value until a broadcast confirms it or 400 ms pass (`PENDING_COMMAND_TIMEOUT`), then fall back to the amp. One owner means every surface (panel icon, flyout, OSD) shows the same value; per-view copies diverged before Phase 5.

**Shared cross-view state is a root-anchored `QtObject`, forwarded as a `required property`.** `PendingAmpState`, `SettingsStore`, `VolumeSettings` and `ThemeSettings` are instantiated once at `main.qml`'s root (the one owner that outlives both representations) and passed down `CompactRepresentation → FlyoutPopup → FlyoutContent`. Never reach into a sibling's state; there is no QML singleton in this KPackage. `required` makes a missed hand-off fail at load instead of silently diverging. Per-file constants with nothing to keep in sync (`Theme.qml`) are re-instantiated per file instead.

**Post-boot volume hold.** The amp misreports its volume after a boot and drops volume commands sent too early (gotchas #8, #9), so once a boot confirms, the startup volume is sent 500 ms later and the display holds that value until a confirmed match after the send, or 1.5 s (`PendingAmpState.qml`). Every standby boot takes this path, not only the widget's own: a power click arms it at click time, a boot started elsewhere (phone app, IR remote, front panel) arms it on the daemon's `BootObserved` signal, which precedes the `On` push (`FlyoutContent.qml` `noteObservedBoot`). The widget's startup volume therefore applies to every boot it sees; a companion app sending its own startup volume a moment later changes nothing when the values agree and lands as a normal push when they don't. A mains cycle is not covered: the amp goes silent while still reporting On, so there is no edge to observe.

**The flyout shows one of five states,** `FlyoutContent.ampState`: `none`, `offline`, `booting`, `standby`, `on`, checked in that order, except that a boot the widget knows about stays `booting` through the amp's silence.

**Controls are disabled unless the amp is On** (gotcha #10). Every input except power (slider, −/+, mute, source row, panel wheel, middle-click, the settings clamp) requires `powerState === "On"`; in the flyout they also require the amp to be answering (`ampState === "on"`). They are dimmed as the design's Measurements say (0.48 buttons and source row, 0.46 the slider row) with last-known labels kept. Power stays live while Off and is disabled while Booting and with no amp chosen.

**Not responding: power opens a choice instead of toggling.** The daemon keeps the last known power state of a silent amp, so a toggle would be a guess. The power button opens Power on / Power off, the choice is sent blind, and "Power on requested" stays under "Not responding" until the amp answers or another one is chosen (`powerRequest`). It does not read "Powering on…", because nothing says the amp heard it.

**The mute button is a toggle that shows the state, not the action** (the owner's call on 2026-12-29; until then it switched between "Mute" and "Unmute"). It always reads "Mute" with the crossed-out speaker. While muted, the icon, the label and a 1 px outline inside the edge take `muteOn`; hover and press only change the background. Without an answering amp that is on it is the plain dimmed "Mute", whatever the last known state was. Screen readers get a checkable button, checked while muted. The checked state always follows `PendingAmpState.muted`: Qt flips a checkable button by itself on a click, so `FlyoutButton.qml` binds it again after each one.

**The hard volume limit is enforced in the protocol crate.** The volume constructor clamps to the configured hard limit itself (`hard_limit_db`), so no caller can bypass it; QML range limiting is a convenience, not the safety. The floor is UI-only and never reaches the wire. A changed limit is saved at once, but the amp is brought within it in one command, 800 ms after the last step (`VolumeSettings.limitsSettled`), so it does not follow every click of a stepper. Choosing an amp and powering it on still clamp at once.

**Every source switch sends the startup volume** (gotcha #5), so no casual gesture is bound to cycling sources.

**Flyout overlay lists are plain `QtQuick.Controls.Popup`s, not ComboBox.** The amp list, source list and power options are Popups we own, at a fixed place and size with fixed row heights, so nothing has to be measured before `open()`. `FlyoutContent.qml` holds one bool per list, opens and closes them imperatively and keeps them mutually exclusive. Restyling a ComboBox's popup broke three times: its ListView gets its model only once visible and its height chases the delegates.

**The flyout is a `PlasmaCore.Dialog` with `NoBackground`.** It is the only popup class that drops the theme's frame and so allows real transparency; `AppletPopup` (`PlasmaWindow`) has no `NoBackground`. The Dialog deliberately leaves `appletInterface` unset, so it never writes `popupWidth` / `popupHeight` into the applet's config.

**The flyout and the OSD have fixed window titles,** `Devialet Expert Remote Flyout` and `Devialet Expert Remote OSD`. Nothing shows them; KWin effects and window rules match on them, because both windows have the class of every other Plasma popup (`org.kde.plasmashell`) and without a title of their own KWin reports `plasmashell`. Never translate or change them: a rule someone has made would stop matching.

## 4. Settings

**`SettingsStore.qml` owns every setting** (Phase 20.3.0): keys, defaults, validation and the file, `~/.config/devialet-expert-remote.conf`. Nothing else reads `Plasmoid.configuration`, except `main.qml` for the first-run copy. Settings change only through `write()`, which takes all settings that depend on each other in one call, validates the result as a whole and shows readers one change, with nothing in between. The file belongs to the user, not to one widget: two widgets would share it, but would not see each other's changes until a restart.

**The file is read with `QtCore.Settings` and written by `devialet-ctl settings`** (the owner's call on 2026-12-31), so that the user's comments stay. Qt's own writer, like KConfig's, saves the file anew from the keys and values it knows: it deletes `;` lines and turns a `#` line into a key. The command changes only the lines of the settings it is given and replaces the file in one step. So `_file` in `SettingsStore.qml` must stay without properties and `setValue()`: either makes Qt write the file. Saving runs beside the widget, one command at a time. A change counts at once; if saving fails, the journal says so and the next change saves it too.

**What the widget reads is always valid,** whatever is in the file. A missing, damaged or out-of-range value reads as its default, and a bad one is replaced in the file at the next start. If floor and ceiling clash, the floor gives way (its default, or 1 dB below the ceiling), because the ceiling is the safety limit; the startup volume moves to the nearer limit.

**First run:** with none of our keys in the file (no file, or one that cannot be parsed), the settings are copied once from Plasma's old storage, whose keys and defaults (`main.xml`) stay in the package for one release for this. The old opacity becomes a theme: Dark, or Follow system on a dark desktop, turns into Frosted at 45 to 79 % and Glass below 45 %; everything else keeps its theme. For Follow system this waits for the desktop's answer (`SystemScheme.qml`).

**The settings view is part of the flyout** (`SettingsView.qml`, Phase 20.4.0): 320 × 243 on every tab, on the theme's own background. It always opens on the General tab, and the flyout always opens on the main view. Escape and the back arrow go one step back: list, confirmation, settings, main view, closed. Changes apply and are saved at once; there is no Apply. A side-scroll moves one tab per notch or swipe (`SideScroll.qml`), and does nothing while a list is open or the confirmation is shown. It slides the rows and the tab underline over in 200 ms, whatever Plasma's animation speed unless that is off; a click or the keyboard switches at once (the owner's call on 2026-12-29). Moving rows take no clicks.

**Launch at login shows what systemd says,** and stores nothing. The last answer stays up while the next one is on its way, so the switch does not flicker. A click shows at once and goes back if systemd refuses, with the reason in the row until the settings are opened again. Restore defaults also enables it, because `install.sh` does.

**"Configure…" opens the settings view, not a window** (Phase 20.5.0). `main.qml` replaces Plasma's `configure` action with its own, keeping Plasma's translated text, and the action opens the flyout on the settings view. There is no `config.qml`, so Plasma has no page of ours to show. Its Keyboard Shortcuts and About pages cannot be removed, but nothing in the widget leads to them.

**The Add Widgets picker icon is a theme icon, not a bundled file.** `KPlugin.Icon` is resolved by name through `QIcon::fromTheme`, so the icon is installed into hicolor (`~/.local/share/icons/` by `install-plasmoid.sh`, `/usr/share/icons/` by the PKGBUILD). The panel icon is a separate mechanism again: drawn in QML, not an icon file (section 8).

## 5. QML rules

**No `Qt.AlignBaseline` in a row with a child whose text or font can change at runtime.** The shared baseline moves with that child's metrics and drags its static siblings by a pixel or two; it happened three times (the since-removed hover tooltip, toast). Use `Qt.AlignVCenter` on every child and pin the row's `Layout.preferredHeight` to the tallest child's measured implicit height across all its states. Measure it each time; a borrowed number left a 1 px shift.

**Size elements that change content to their worst case.** Buttons whose label or icon changes, and readouts that swap between a number and a word, get a fixed size so nothing beside them moves. The same holds inside a control: no icon or text may visibly move when a button is pressed. Give them fixed positions that do not depend on the label's width, and show a state by colour, not by another label, icon or font weight (`MuteButton.qml`). Two exceptions in the settings, both the design's: the chosen tab is Semi Bold, and a switch's knob moves and grows. A stepper's value is right-aligned with equally wide digits, so the last digit and "dB" stay put from 0 to −96. A picker has a fixed width and shortens a long name.

**Executable-engine command strings come from a small, fixed set.** The engine is shared by all of plasmashell, and every never-seen command string adds a key to every executable DataSource's property map and rebuilds its metaobject, a cost that grows until the shell restarts (a chime with a growing `--tick N` drove the UI thread to ~95 % CPU). Never put counters, timestamps or measured values in a command string: wrap counters at a measured bound (`--tick k`, k < 16), let the program fetch per-call data itself, or keep the value space small (one string per volume step). Count the distinct strings a new `connectSource()` call can produce and say so in a comment.

**A flyout button is never `enabled: false` itself.** `FlyoutButton.qml` is an Item whose inner button is disabled while the icon and label sit outside it, so our own dimming is the only one. That inner button lies above the icon and label, with only the fill below them: Qt's text items take the hover even without a link, and a button under them stopped looking hovered wherever there was text. Anything that takes the mouse goes above the text it covers. A dimmed group whose parts overlap (the slider's fill and thumb) needs `layer.enabled` as well, or one shows through the other.

**One highlighted row per list, moved by pointer and keyboard alike** (`ListCursor.qml`): filled under the pointer, a 2 px ring under the keyboard. With the pointer off the rows, and right after opening by mouse, no row is highlighted; the check alone marks the chosen one (the owner's call on 2026-12-29, where the design's frames also fill the chosen row). The first pointer position seen after opening is ignored, or a list opened by keyboard under a resting pointer loses its ring. Closing a list hands the focus back to its button.

**Tab skips the volume row's `−` and `+`** (`tabStop` in `FlyoutButton.qml`): it goes Mute, slider, Source, because the slider's arrow keys already take the same steps. The buttons keep everything else, with the mouse and for screen readers (the owner's call on 2027-01-01). The settings steppers have no slider beside them, so their buttons stay in the Tab order.

**The lists have their own scroll bar** (`ThinScrollBar.qml`): an attached Controls `ScrollBar` sets its own position and size and cannot be placed as the design has it.

**Flyout text is placed by its line box, on half pixels** (`FlyoutLabel.qml`), as the design tool does. Centring by the font's own height put 12 px text one device pixel too high.

## 6. Themes

Follow system / Light / Dark / Glass / Frosted (setting `theme`, default `system`). Follow system picks Light or Dark only. The theme covers the flyout, settings view included, and the OSD, unless the hidden `osdTheme` gives that one its own; the panel icon follows the Plasma theme instead (section 8). `docs/context-on-light-theme-arc-phase-17.md` records how the first light theme came about; most of what it styles is gone.

**`ThemeSettings.qml` picks the palettes** (root-anchored, one owner for the flyout and the OSD): `flyoutPalette` and `osdPalette`, each one of the same four. They are the same one unless the OSD has a theme of its own (below).

**Follow system** reads the XDG portal's `org.freedesktop.appearance color-scheme` once plus a change watcher (`SystemScheme.qml`): `1` dark, `2` light; anything else, an error or no reply in 2 s falls back to `Kirigami.Theme.backgroundColor`'s brightness. Starts dark.

**Every colour is a typed `required` token,** and `Theme.qml` holds none (fonts, sizes, radii and opacities). A forgotten colour is an error when the palette loads, not a black item later. A new colour is a new token in every palette of its type, never a literal in a component. Branch on `colors.isLight` only for a different shape or mechanism (a bolder icon, a gradient or effect against a flat fill), never to choose between two colours.

**A custom accent per theme is hidden on purpose:** `accentLight`, `accentDark`, `accentGlass` and `accentFrosted` in the settings file, set by hand and not shown in the settings. `SettingsStore.accents` only reads them. They are not among its settings, so it never writes, repairs or resets them: a typo stays in the file to be corrected, and Restore defaults leaves them alone. Each palette binds the tokens that show its accent to `accent`: the slider's fill and handle in Light, where Mute and the play button stay amber, and everything champagne in the other three.

**The OSD's own theme is hidden in the same way:** `osdTheme` in the settings file, `light`, `dark`, `glass` or `frosted`, read by `SettingsStore.osdTheme` and never written. Anything else, `system` included, means the OSD follows the flyout. It selects the whole palette, so that theme's custom accent comes with it. The harness's `themeOverride` wins over it, so a capture shows both in the theme it asks for.

**The switch for the blur is hidden in the same way:** `requestBlur` in the settings file, on by default. With `false` neither the flyout nor the OSD asks for blur (below), so that another blur effect can handle both. The widget cannot detect such an effect.

**The settings file explains the hidden settings itself:** `devialet-ctl settings` adds comments with the allowed values and the settings commented out, in two blocks, and puts a block back at the next start if its first line is gone. The text is `EXPLANATION` in `settings.rs`, the README shows the same lines, and a test compares its default accents with the palettes. A new hidden setting gets a block of its own: files that already have the others would never get it otherwise.

### Blur

**The flyout (in Glass and Frosted) and the OSD ask KWin for blur** (`ownBlur` in the shadow plugin), so both work with KWin's own blur effect and no setup. The flyout does so since 2026-12-31, the owner's call: before, it needed Better Blur DX. In Light and Dark the flyout asks for none, because nothing shows through. The OSD asks in every theme: a Better Blur DX that force-blurs `org.kde.plasmashell` leaves a window that asks for blur itself alone, and would otherwise round the OSD's blur at the flyout's 16 px, which shows outside its ends of 20.
- **They ask for every logical pixel whose centre is inside the card,** so the blur ends at most half a pixel from the edge, inside or outside. An exact fit is impossible: a region has only whole logical pixels, and an app cannot tell KWin a corner radius (KWin 6.8.4, Better Blur DX 2.6.0). Asking only for the pixels completely inside left an edge without blur of up to one pixel, which showed as dark dashes and steps on the OSD's round ends; asking for more puts light specks outside.
- **At 200 % that leaves steps of two screen pixels on the round corners,** visible when magnified over a bright background. An effect that rounds the blur itself has none, which is what `requestBlur=false` is for: Better Blur DX with radius 16 for the flyout, and the owner's fork of it with a rule of radius 20 for the OSD.
- **The plugin repeats the request before every frame** (`QQuickWindow::afterAnimating`). `PlasmaCore.Dialog` takes it back whenever the window is shown, moved or resized and when the desktop's theme changes, and both count from the next frame on. Repeating it only when the window was exposed or resized lost the flyout's blur when the desktop's theme changed while it was open. When testing, look at the second showing too: the first one looks right without any of this.
- Without the plugin there is no shadow and no blur, and nothing else changes.

### Flyout

**Four palettes with the design's values** (Phase 20.1.0). `FlyoutPalette.qml` is the token type; `FlyoutPaletteLight/Dark/Glass/Frosted.qml` hold the values of the design's Foundations page, token for token. One token is ours: `stepperValue`, the accent, but Ink in Light. `settingsAccent` is only for the play button. Opacity is part of the palette (Glass 30 %, Frosted 60 %, the others opaque), so nothing scales a colour's alpha afterwards. `FlyoutSurface.qml` paints the fill, a `Shape` because Dark's gradient runs at 165°.

**A fixed 320 × 243 with every position fixed,** in every theme and state, so nothing moves with the digits, the state or a mute. The harness allowlist (`tools/flyout-harness/expected-20.json`) lists the few things that may.

**The amplifier list and the source list fill the flyout on the theme's own background** in all four themes, decided after trying opaque ones on the desktop (2026-12-29). They paint nothing behind their rows; `FlyoutContent.qml` hides what they cover instead: the amplifier list everything below the header, the source list everything above the divider. The Source row stays and closes its list again.

**Only menus are opaque,** with a shadow and no outline (`OverlayCardBackground.qml`): the power options, and the lists inside settings (`SettingsMenu.qml`). A settings list opens below its picker, the theme and panel icon lists on top of the Theme picker, both in the same place, and one with no room for all its rows scrolls: the sound theme list shows two. The settings view itself, including its Restore defaults confirmation, uses the theme's own background. A hovered name is painted at 85 % in menus and at full strength in the two lists that fill the flyout.

**Icons are Lucide files, never painted with `Kirigami.Icon`.** Inside plasmashell it looks a file's base name up in the user's icon theme first, even for a full file URL: with Tela our `settings.svg` became Tela's smaller, filled gear, and with a test theme that has all our names every icon was replaced. It does not happen in a standalone QML window, so check it in a real plasmashell. `LucideIcon.qml` uses `IconImage` (`QtQuick.Controls.impl`, a module Qt does not promise to keep) with only `source` set, which paints exactly that file; its `name` would search the theme. It also snaps the icon to whole device pixels, because the design centres many icons on half pixels.

### Fonts

**Bundled as one file per weight, never as a variable font.** From Google's variable files Qt 6.12 ignored `font.weight` and painted every weight at the thinnest one (only `font.variableAxes` moved it), so any label that forgot the axis would look wrong.

**Test fonts with the user's own ones hidden:** an installed Figtree covers up a broken bundle. Point `FONTCONFIG_FILE` at a file that lists only `/usr/share/fonts`, and `XDG_CONFIG_HOME` at an empty directory. That file must also set `hintstyle` to `hintslight`, as desktops do. Without it the font engine rounds every digit's width, and tests that measure text fail although nothing is wrong.

### OSD

**A 320 × 40 pill in the theme's own colours and fonts** (`VolumeToastCard.qml`, its window is `VolumeToast.qml`): icon, level bar and volume, and no words. Muting changes the icon and dims the bar, and the volume stays. Nothing moves with the volume or a mute: every part has a fixed place, and the number is right-aligned with equally wide digits. When it appears, its 1.8 s and its place are Plasma's own OSD's. The height is the owner's call on 2026-12-30: the design drew 56, and everything in it kept its size.

### Effects

The panel icon's mute slash is a `MultiEffect` mask, built by these rules, which come from the first light theme's gold effects:
1. Build effect items in a `Loader` with layers on from creation; toggling `layer.enabled` later stopped masking.
2. Soften the mask edge on solid strokes and text (`maskThresholdMin` 0.5, `maskSpreadAtMin` 1.0); the default is a hard, jagged cut. Do not force `layer.textureSize`.
3. A shadowed MultiEffect keeps its creation-time geometry: toggle the shadow after every size change, and test any resizable effect item through a resize.
4. Mask and shadow need two stages; one MultiEffect doing both misaligns the mask.

### Capture rule

Offscreen rendering uses the software scenegraph and paints effects blank, so pixel captures run on Wayland and `grabToImage` output is composited onto a solid backdrop before judging. `scripts/test-qml.sh` runs offscreen and stays geometry-only.

## 7. Decided against

**Flyout radius stays 16 px**, on the main and the settings view (the older mockups draw 12, the Phase 20 design 16; the owner confirmed 16 on 2026-12-28; it matches Better Blur DX's corner radius and the 7.14.0 precedent). The old Darkly corner seam came from Darkly's Bezier frame corner under our circular one; the `NoBackground` Dialog removed the frame, so it is gone. Don't hand-replicate a theme's corner curve.

**No blur setting in the flyout's settings view.** The theme is the only appearance control there. Whether the widget asks for blur at all is a hidden setting (`requestBlur`, section 6), because it only matters to people who have replaced KWin's blur effect. The widget neither ships nor configures one.

**Real transparency is impossible on a shell-managed popup** (`AppletPopup` has no `NoBackground`; a theme's translucent frame is the theme's doing), which is why the flyout is a hand-built `Dialog` (section 3).

**No automatic text colour from the wallpaper.** Prototyped on 2026-09-30 and dropped by the owner (open-ended calibration, out of scope); fixed colours per theme instead. If it comes up again: `org.kde.PlasmaShell.grabContainmentImage` stalls the whole shell while it renders and cannot be called from the widget's own QML, and Plasma emits no wallpaper-changed signal.

**No boot coordination with the companion phone apps.** Considered on 2026-10-29 for the phone-initiated boot that showed the misreported -42 dB: a side channel telling the widget that a boot is coming and which startup volume the phone will set. Dropped for observing the amp's own off → on edge instead, which covers every controller (IR remote and front panel included), needs no new transport (phone-side broadcast or mDNS from a backgrounded app is unreliable, and the observed-edge path would have to exist as the fallback anyway) and leaves the Kotlin and Flutter apps untouched. Users who want the two startup volumes to agree set the same value in both apps.

**No hover tooltip on the panel icon.** Removed by the owner on 2026-11-10 (Phase 19.11.0): since the Phase 19 icon shows the state and the volume itself and the OSD confirms every change, the tooltip repeated both and only covered the desktop on hover. `main.qml` keeps `toolTipMainText` / `toolTipSubText` at `""` so the shell's default tooltip (metadata Name/Comment) stays silent too.

**Not planned:** "Forget remembered amps" (known amps are never persisted, and the active one could never be forgotten); SAM, Night Mode, Bass and Treble (no known wire commands).

## 8. Panel icon

Spec: the "Panel icon" page in `devialet-desktop.figcraft` (`devialet-expert-remote-design` repo).

**The panel icon is drawn in QML, in one colour.** `PanelGlyph.qml` paints with `Shape` on a 24-unit grid, every stroke and fill in the `color` it is handed: `Kirigami.Theme.textColor` on the panel, so it follows any Plasma theme the way a symbolic icon does. No colour is hardcoded and no palette is involved; the widget's Theme setting does not reach the panel. The glyph is sized like its neighbours' icons (`Kirigami.Units.iconSizes.roundedIconSize` of the applet's cell), and the number and gap scale with it (the mockup's 20 px glyph, 14 px number, 6 px gap). `Plasmoid.icon` is left at its default, the `metadata.json` icon.

**Five styles, five states.** Dial is a 270° arc with a hub, Level a ring that fills from the bottom, Needle the Dial's arc with a needle, Knob an arc around a disc with a notch, and Speaker a loudspeaker with three waves (one lights above the floor, two from a third of the range, three from two thirds). `PanelIcon.qml` derives the state: no amp (`AmpIp` empty) is the same dashed ring for every style; Off is the empty outline at 35 %, with needle and notch at the floor and all three waves drawn; Booting is the same outline pulsing, the only animation, steady at 60 % when the desktop's animations are off (`Kirigami.Units.longDuration` is 0); On shows the level, with a slash and faded when muted. Dial and Level fade their level to 28 %. The other three fade as one picture to 44 %, so their unlit parts (32 %) stay fainter than the lit ones. The Speaker is drawn at 92 % around the glyph's centre, strokes included (the owner's call on 2026-12-30, in the design since then too): as first drawn it was 8 % wider than the Dial, and its solid body made it look too large on the real panel.

**The level and the number show only while the volume is known** (the amp is On). Off, booting and no amp show the empty outline, or the dashed ring, and no number at all: the icon collapses to the glyph alone, which already says which state it is. No dash stands in for the number.

**The mute slash is cut out of the glyph, not haloed in the panel's colour.** The mockup draws a panel-coloured halo under the slash; the real panel's colour cannot be known from QML (translucent, blurred or recoloured panels), so the halo stroke is an inverted `MultiEffect` mask instead: the same picture on an opaque panel, and correct on every other. Built by the section 6 effect rules (in a `Loader`, layers on from creation, mask threshold 0.5 / spread 1.0).

**The knob's notch is a hole too, but without a mask:** it is part of the disc's own outline, so the panel shows through it in every state and muting still needs only the one effect. Needle and notch are turned by computing their points, not with the item's `rotation`: `Shape.CurveRenderer` leaves edges that are straight across or down in the path itself unsmoothed, and rotating the item turned those into visible stairs.

**The number has a fixed reserved width whenever it is shown** (normal, muted): the wider of the floor and the ceiling as whole dB, plus the unit, so the panel's other items never move when the volume changes. They shift once when the number appears or goes, which is rare. The width is measured on one number of that length, so the number needs tabular digits: Manrope's default ones are not equally wide. Manrope for the number and Figtree for the "dB", like the flyout's readout: chosen on the real panel (2026-12-30) over the design's all-Figtree number. Whole dB (`Math.round`) with a small "dB", left-aligned, faded to 40 % when muted. On a vertical panel it is always hidden, whatever the setting.

**Settings:** `panelIconStyle` (`dial` / `level` / `needle` / `knob` / `speaker`, default `dial`) and `panelIconShowVolume` (default on), read directly by `CompactRepresentation.qml`, their only consumer. The settings list shows each style's icon beside its name, and so does the closed picker for the chosen one (the owner's call on 2026-12-30), which is why that picker is as wide as the Theme picker. They are drawn by the same `PanelGlyph.qml` in the menu's ink, always at half volume whatever the amp is doing.

## 9. Phase 20 spike: what the real desktop does

Measured on 2026-12-28 with the throwaway applet in `tools/spike-flyout-20/` (Plasma 6.8.4, Qt 6.12.1, Better Blur DX 2.6.0 with `org.kde.plasmashell` force-blurred, 200 % scale).

**A shadow drawn inside the flyout window shows as a blurred box, in all four themes.** Better Blur DX blurs the whole rectangle of a force-blurred window that requests no blur of its own, transparent margins included, and matches by window class, so Light and Dark get the box too. The widget cannot detect it. Shadows inside the card (slider thumb, menus) are unaffected.

**So KWin draws the flyout's shadow, outside the window** (`KWindowShadow`, in `shadow-plugin/`; decided on 2026-12-30). The window stays 320 × 243 without margins, there is no box, and it is the same in all four themes. The values are the design's two drop shadows, `shadowWide` and `shadowTight` in the palettes: weaker in Light, equal in the other three. Checked on the real desktop (HDR, Better Blur DX) and in a hidden session at 100, 125, 150 and 200 %. What to know before changing it:
- **Nothing of it may lie under the card,** or it shows through Glass and Frosted. One pixel of a KWin shadow tile is one *logical* pixel at every scale, smoothed when scaled up (KWin 6.8.4), so KWin cannot cut the shadow along a round corner finely enough: it gets only the pixels the card does not touch.
- **The flyout paints the rest itself,** a thin sliver between the card's round corners and KWin's part, inside its own window at the screen's resolution. Without it a light arc stays along each corner.
- Along the straight edges the first screen pixel stays too light and the second too dark, by about 5 % opacity. That is KWin's scaling too; it shows only when magnified.
- The shadow also falls on the panel: hardly visible with the panel at the top, stronger at the bottom, where it points at the panel.
- Only `FlyoutShadow.qml` and `OsdShadow.qml` import the plugin, each loaded by a `Loader`. Without the plugin the flyout has no shadow and no blur, and nothing else changes.
- The OSD's shadow works the same way, with its own two layers from the design, equal in all four themes. Its ends are half circles, so there is no straight part between two corner tiles: they are one pixel shorter than the radius.

**The flyout can change size while open.** 342 × 316 and 320 × 243 were switched 20 times on the top panel and 25 times on the bottom one. In the 60 fps recordings, 6 and 7 of those switches had one in-between frame: the new content stretched or cut to the old size, or the new width still at the old position (11 px sideways). The rest changed in one step. The height causes such a frame as well, so equal widths would not remove it. **Decided on 2026-12-29:** the settings view is 320 × 243 like the main view, so the flyout never changes size while open. Should that ever change: raise the `Layout.maximum*` hints before the minimums when growing and lower the minimums first when shrinking: KWin ends the client with a protocol error if a commit ever has minimum > maximum. Left and right panels are checked in 20.8.0.

**The file picker needs no special handling.** A `FileDialog` whose `parentWindow` is the flyout leaves it open behind the picker, on the settings view, after choosing and after cancelling, and clicking elsewhere closes the flyout as usual afterwards. Holding it open and reopening it also work but add nothing. Keep the picker in a `Loader` outside the flyout and call `requestActivate()` on the flyout when it is done.

**"Configure…" can open the settings view.** `Plasmoid.setInternalAction("configure", action)` replaces Plasma's action, also with `main.xml` still in the package and no `config.qml`. The flyout can be opened straight from `onTriggered`, without a delay, and stays open.

**`QtCore.Settings` with `location` works from plasmashell.** The widget only reads with it (section 4), through `value()`:
- Everything from the file is text (`"false"` is truthy), and an unquoted comma makes a list. `_read()` converts, and range, an empty string and unknown names are ours to check too.
- A line without `=` does no harm, but a missing quote hides everything up to the next one, or the end of the file. That includes a `#` line, which is no comment to Qt (only `;` is), although the widget's own comments use it as most Linux files do. So `start()` saves what it does not find as `key?=value`: the command closes the quote and adds only what is really missing, and the widget reads the file again.
- A first run is a file with none of our keys: `value(key) === undefined` for each.
