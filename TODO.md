# TODO

Build order for devialet-expert-remote-kde. Architecture decisions are in CLAUDE.md; this file is sequencing and status only.

The detailed record of every phase up to Phase 17 (investigations, measurements, owner decisions) that code comments and CLAUDE.md cite as "TODO.md's Phase X entry" is in this file's history at commit `5adc386` (`git show 5adc386:TODO.md`).

## Phase 1: Protocol, daemon and CLI

- [x] Cargo workspace with the protocol crate, the daemon and `devialet-ctl`, verified against the real amp

## Phase 2: Minimal plasmoid

A bare plasmoid bound to the daemon's D-Bus properties, with one working command.

- [x] 2 Live volume display and a −1 dB button round-tripped to the real amp
- [x] 2.5 Cleanup: `devialet-ctl` resolved through `PATH`; the D-Bus reactivity claim labelled as inference

## Phase 3: Functional controls and the daemon

Every control working against the real amp with default styling, and the daemon made multi-amp, supervised and mDNS-aware.

- [x] 3 Volume slider and steps, mute, power and source picker on real D-Bus properties
- [x] 3.5 Multi-amp daemon support
- [x] 3.6 systemd user unit: create, enable and verify
- [x] 3.7 mDNS amp model name resolution

## Phase 4: Styling, amp picker, settings page and panel input

The copper/graphite look, the move from system tray to panel applet, the first settings page and the panel icon's scroll and middle-click.

- [x] 4.0 Main view restyled to the flyout mockup
- [x] Panel-pinned applet instead of a system tray item
- [x] 4.1 Amp picker UI
- [x] 4.2 Amp selection persisted in the daemon
- [x] 4.2.1 Settings trigger: gear icon instead of dots
- [x] 4.2.2 Wider click and drag target on the volume slider
- [x] 4.2.3 Power button hover green when off
- [x] 4.2.4 Power button hover red when on
- [x] 4.2.5 Panel icon: Glow Dot variant
- [x] 4.3.0 Three-state `PowerState` with boot tracking in the daemon
- [x] 4.3.1 Booting presentation in the widget
- [x] 4.4.0 General page added to Plasma's ConfigDialog
- [x] 4.4.0.1 General category icon in the settings sidebar
- [ ] 4.4.0.2 About page polish, including its own icon (superseded by Phase 20, which removes the settings window)
- [x] 4.4.1 Full settings page UI, controls not yet wired
- [x] 4.4.2 Volume step size wired
- [x] 4.4.2.1 Blur row moved below Transparency and dimmed with it
- [x] 4.4.2.2 Blur background setting removed
- [x] 4.4.3 Transparency on/off wired and persisted
- [x] 4.5.0 Scroll over the panel icon to adjust volume, with an on-screen indicator
- [x] 4.5.1 Scroll over the volume slider
- [x] 4.5.2 Middle-click the panel icon to mute
- [x] 4.5.3 Tooltip and OSD polish and positioning
- [x] 4.11 Custom panel icon

## Phase 5: Daemon-owned pending state

Optimistic volume and mute state moved into the daemon, so every surface shows the same value.

- [x] 5.0.0 Daemon-owned pending `VolumeDb` / `Muted`
- [x] 5.0.1 One shared, root-anchored QML consumer
- [x] 5.0.2 Cut over, then delete what is redundant
- [x] 5.0.3 Live verification across every consumer

## Phase 7: Flyout rebuild

The flyout rebuilt as a hand-made popup, first on `AppletPopup`, then on `PlasmaCore.Dialog` for real transparency.

- [x] 7.0.0 AppletPopup infrastructure spike
- [x] 7.1.0 The spike promoted into the real flyout shell
- [x] 7.2.0 Verification harness
- [x] 7.3.0 Amp header and amp list
- [x] 7.4.0 Volume block: readout, source chip, slider
- [x] 7.5.0 Action row: mute and power
- [x] 7.6.0 Source selector and footer
- [x] 7.7.0 Full-suite verification gate
- [x] 7.8.0 Cutover
- [x] 7.9.0 Dialog + `Overlay.overlay` spike
- [x] 7.10.0 FlyoutPopup rebuilt on `PlasmaCore.Dialog`
- [x] 7.11.0 Full re-verification
- [x] 7.12.0 Darkly corner-radius mismatch (gone on its own)
- [x] 7.13.0 Cleanup
- [x] 7.14.0 Amp list and source selector restyled to the updated mockup

## Phase 8: Volume limits

Floor, hard limit and startup volume as persisted settings, with the hard limit enforced in the protocol crate.

- [x] 8.0.0 Persistence and settings UI for the three dB values
- [x] 8.0.1 Startup volume wired through `devialet-ctl`
- [x] 8.1.0 Hard-limit clamp in the shared protocol crate
- [x] 8.2.0 Slider spans floor to hard limit
- [x] 8.3.0 Settings page blocks an invalid floor/ceiling order and self-heals
- [x] 8.4.0 Immediate clamp when a limit changes

## Phase 9: Transparency

The transparency setting wired through to the flyout's gradient and its controls.

- [x] 9.0.0 Design pass: how transparency reaches `Theme.qml`
- [x] 9.1.0 Flyout gradient wired
- [x] 9.1.1 Control and overlay opacity track the panel alpha, with a Darkly colour update
- [x] 9.1.2 Transparency slider: scroll to adjust and a larger hit target

## Phase 10: Volume feedback chime

A volume-compensated chime after volume changes, like Plasma's Audio Devices applet, with its own settings.

- [x] 10.0.0 Investigation: Audio Devices feedback parity
- [x] 10.1.0 Volume-compensated chime (spike, merged)
- [x] 10.1.1 Chime settings UI
- [x] 10.1.2 Chime on/off wired
- [x] 10.1.3 Chime sound source wired

## Phase 11: Settings page

Launch at login and the page's shipped defaults and wording.

- [x] 11.0.0 Launch at login reads and writes the real systemd state
- [x] 11.1.0 Amplifiers section removed (known amps are never persisted)
- [x] Shipped defaults reviewed (transparency 90 %, floor −50 dB)
- [x] Setting names and descriptions per mockup v28; asset and mockup folders reorganised

## Phase 12: Flyout action row

- [x] 12.0.0 Mockup v12: mute icon follows state, weighted action buttons

## Phase 13: Install and v1.0.0

An install script for the binaries, the systemd unit and the plasmoid, then the first release.

- [x] 13.0.0 `devialet-ctl` and `devialet-chime` built and placed on `PATH`
- [x] 13.0.1 Plasmoid install step
- [x] 13.0.2 systemd user unit install
- [x] 13.0.3 Combined `install.sh`
- [x] 13.0.4 Uninstall script
- [x] Flyout cursor: pointing hand on the amp header only (mockup v14)
- [x] 13.0.5 README rewrite
- [x] Custom plasmoid icon in the Add Widgets picker
- [x] 13.1.0 Tag v1.0.0 and the GitHub release

## Phase 14: AUR

- [x] 14.0.0 PKGBUILD, install hook and `.SRCINFO`
- [ ] 14.1.0 Submit to the AUR and install it with a helper on a clean Arch system

## Phase 15: KDE Store

- [x] 15.0.0 Abandoned: a `.plasmoid` cannot carry the daemon, the CLI or the systemd unit

## Phase 16: OSD for PC-originated commands

- [x] 16.0.0 A daemon signal for volume/mute commands sent by other tools, so they show the widget's OSD

## Phase 17: Light theme

A Dark / Light / Follow system setting across the flyout, OSD, tooltip and settings page. Spec: the Flyout, Volume OSD and Settings frames in `devialet-desktop.figcraft` (`devialet-expert-remote-design` repo); design and decisions in `docs/context-on-light-theme-arc-phase-17.md`.

- [x] 17.0.0 Record the arc
- [x] 17.0.1 Two-context `Kirigami.Theme` measurement
- [x] 17.0.2 Gradient rendering spike
- [x] 17.1.0 Scroll hint removed
- [x] 17.1.1 Source list scrolls correctly
- [x] AIR source name shown as the acronym
- [x] 17.2.0 Speaker glyphs bundled
- [x] 17.3.0 Flyout mute button shows the action
- [x] 17.4.0 Fixed 11:14 action-button split
- [x] 17.5.0 Outer borders removed
- [x] 17.6.0 Larger status dots
- [x] 17.7.0 Painted source glyphs
- [x] 17.8.0 Painted ticks
- [x] 17.9.0 OSD icon box with a transparent fill (dark)
- [x] 17.10.0 Copper gradient bars on the dark OSD and tooltip (dropped)
- [x] 17.11.0 Typed palette, no visual change
- [x] 17.12.0 `ThemeSettings`, the kcfg key and the flyout chain
- [x] 17.13.0 Theme forwarded to the toast and tooltip
- [x] 17.14.0 Settings page components take a forwarded palette
- [x] 17.15.0 `SystemScheme.qml` portal reader
- [x] 17.16.0 `SegmentedControl.qml` extracted
- [x] 17.17.0 Theme row
- [x] 17.18.0 Follow-system status line
- [x] 17.19.0 `LightPalette` and the light flyout base
- [x] 17.19.1 Light-glass spike
- [x] 17.19.2 Fixed-k light controls
- [x] 17.19.3 Light flyout re-based on mockup v22
- [x] 17.20.0 Light readout and wordmark
- [x] 17.21.0 Light gold glyphs and dots
- [x] 17.21.1 Six sources without a scrollbar
- [x] 17.22.0 Light OSD
- [x] 17.23.0 Light tooltip
- [x] 17.24.0–17.27.0 Light settings page
- [x] 17.28.0 Wrap-up
- [x] 17.29.0 Rust tests re-run on `main`

## Phase 18: Observed boots

The post-boot volume hold and startup-volume send for boots the widget did not start (phone app, IR remote, front panel). Owner report 2026-10-29: a phone-initiated boot showed the amp's misreported -42 dB until the phone's own startup send landed. The daemon reports the off → on edge of an amp's status stream as `BootObserved`; the widget arms the Phase 8.0.1 path on it. A side channel to the phone apps was considered and dropped (`docs/DESIGN.md` §7).

- [x] 18.0.0 Daemon `BootObserved(ip)` signal on the off → on edge, emitted before the packet's `PropertiesChanged`
- [x] 18.1.0 Widget arms the startup volume and the post-boot hold on `BootObserved`; verified on the real amp with a CLI power cycle

## Phase 19: Panel icon redesign

The copper dot replaced by a monochrome glyph in the panel's text colour, in two styles (Dial, Level) and five states, with an optional volume number beside it and a Panel Icon section on the settings page. Spec: the "Panel icon" page and the Settings frames in `devialet-desktop.figcraft` (`devialet-expert-remote-design` repo); rules in `docs/DESIGN.md` §8.

- [x] 19.0.0 `PanelGlyph.qml`: the Dial and Level glyphs in all five states
- [x] 19.1.0 `PanelVolumeNumber.qml` and `PanelIcon.qml`: the volume number with a fixed reserved width, hidden on vertical panels
- [x] 19.2.0 kcfg keys `panelIconStyle` and `panelIconShowVolume` (defaults Dial, on)
- [x] 19.3.0 Cutover: the panel shows `PanelIcon` instead of the copper dot; scroll and middle-click unchanged
- [x] 19.4.0 Settings page: Panel Icon section (Icon style, Show volume next to icon, Preview)
- [x] 19.5.0 Settings page: "Opacity" slider label and the new Transparency description
- [x] 19.6.0 Settings page: Title Case for the "Icon Style" and "Show Volume Next to Icon" rows
- [x] 19.7.0 Settings page: the Theme description says "the widget when it's open" instead of "popup"
- [x] 19.8.0 `CLAUDE.md`: the `docs/DESIGN.md` description names §8 "Panel icon"
- [x] 19.9.0 Removed the unused `devialet_icon_glow_dot.svg`
- [x] 19.10.0 No number while the volume is not known (amp off, booting, no amp): the panel icon collapses to the glyph alone, no dash
- [x] 19.11.0 Hover tooltip removed (`VolumeHoverTooltip.qml` and its mockup): the icon and the OSD already show everything it did

## Phase 20: Precision redesign and in-flyout settings

A new look for the flyout and the panel number, in four themes (Light, Dark, Glass, Frosted), and settings moved into the flyout. There is no separate settings window any more: every change applies at once and is stored in a conf file. Design: `devialet-desktop.figcraft` in the `devialet-expert-remote-design` repo; exact colours, type and measurements are on its Foundations page. The volume OSD is not part of this phase and keeps its current look. The mockup's example values are not defaults: keep the widget's own.

Known limits, settled before the phase: the widget cannot ask for the blur behind Glass and Frosted (that needs C++), nor detect whether it is on. It comes from Better Blur DX with `org.kde.plasmashell` force-blurred. Both themes stay plain fills of 30% and 60%, with no fallback that pretends to detect it. Glass is hard to read over a white window by design: Frosted is the same theme at a higher opacity for exactly that case.

- [x] 20.0.0 Spike on the real desktop, before building. Answers in `docs/DESIGN.md` §9, the applet in `tools/spike-flyout-20/`; left and right panels moved to 20.8.0:
  - Can Glass and Frosted keep the design's drop shadow? It needs transparent margins inside the window, and force-blur may blur those too. If so, drop the shadow on these two themes.
  - The flyout keeps a fixed size (the user never resizes it), but the settings view is 342 × 316 and the main view 320 × 243. Does it switch between the two sizes cleanly while open, on every panel edge? If the change in width shows as a sideways jump, keep settings at 320 wide.
  - Does the file picker close the flyout, and does holding it open or reopening it on the settings view work?
  - Can the applet replace Plasma's own `configure` action, so that "Configure…" in the right-click menu opens the flyout's settings view (as plasma-pa does)?
  - Does `QtCore.Settings` with `location` create, read and write the file from plasmashell, with real booleans and numbers back after a restart?
- [x] 20.1.0 Themes, fonts and icons. Four palettes from the Foundations page replace the copper/graphite and light-gold ones in the flyout, and the theme values become `system`, `light`, `dark`, `glass`, `frosted` (Follow system picks Light or Dark only). Bundle Figtree and Manrope (Google Fonts) and the Lucide icons with their licences. Bundled as fixed-weight files, because Qt paints the variable ones at their thinnest weight (`docs/DESIGN.md` §6); tabular digits on every volume number. Dark's 165° gradient needs `QtQuick.Shapes`. Remove the palettes, gold effects, glyphs and fonts nothing uses afterwards; the OSD still needs its own colours, Space Grotesk and JetBrains Mono, and shows its dark look on Glass and Frosted.
- [x] 20.2.0 Flyout rebuilt to the "Flyout › …" frames, at 320 × 243, with corner radius 16 and no shadow around the flyout in any theme (§9), with all of today's behaviour kept: pending-command mask, boot and post-boot hold, hard limit, wheel pacing, drag, disabled states, Not responding, No amplifier, the "None" row in the amplifier list. Every frame in the design is final. Fixed positions, so nothing moves when the digits, Mute/Unmute or the state change. Lists stay inside the flyout and scroll when longer. Every control works by keyboard with the 2 px focus outline; animations stop when Plasma's animations are off.
  - The source list shows an icon before each name, the same six as before the redesign. Bring back the shapes and the name matching of `SourceGlyph.qml` from before commit 30dd260, in Ink and without the gold effect (`ThemedSourceGlyph.qml` stays deleted). A name it doesn't know gets the Optical icon. The closed Source row keeps the cable icon.
  - The amplifier button is 214 × 36 from x 8 and the Source row button 304 × 36 from x 8, both radius 9; what is inside them stays where it was.
  - The amplifier list and the source list fill the flyout on the theme's own background, in all four themes. The source list fills it above the Source row and hides the header, the volume and mute; the divider and the highlighted row stay, and clicking the row again or Esc closes it. Rows are 28 high and 304 wide at x 8, radius 9, starting at y 8; six are visible, then it scrolls. Hovered names stay at full strength in these two lists; only menus use 85%.
  - The icons are painted without `Kirigami.Icon`, which put the icon theme's own "settings" gear in place of ours (`docs/DESIGN.md` §6).
  - Not responding has a red circled exclamation mark to the left of the text (Lucide `circle-alert`, 16 px, stroke 2, the `power-off` colour) in all four themes. The text stays in Ink, and the status dot is red. "Power on requested" lines up under the text. Not connected has no icon. Bundle `circle-alert.svg` with the other Lucide icons.
  - No dark edge, outline or shadow on text or icons in any theme, Glass and Frosted included.
  - Menus (the power options here, the settings lists in 20.4.0) are opaque and have a shadow and no outline in all four themes. The shadow is drawn inside the flyout, so the rule against a shadow around it still stands (§9). The highlight follows the pointer, the check stays on the chosen value, and keyboard focus is a 2 px ring inside the row.
- [x] 20.3.0 Settings store. One root-level owner reads and writes `~/.config/devialet-expert-remote.conf` through `QtCore.Settings`, with keys, defaults and validation in that one place; everything that reads `Plasmoid.configuration` reads it instead. A missing, damaged or out-of-range value falls back to its default, and floor < ceiling and startup within both always hold.
  - First run with no conf file (check before `Settings` writes its defaults, `docs/DESIGN.md` §9): copy every setting from the old Plasma storage once, so nobody loses theirs. Keep `main.xml` for one release as the source only. Transparency off or opacity 80% and up keeps the old theme; Dark (or Follow system resolving to Dark) at 45 to 79% becomes Frosted and below 45% Glass; Light stays Light.
  - The conf file has no change notification: a hand edit is picked up at the next Plasma start. Say so in the README.
  - The settings window keeps working until 20.5.0: `main.qml` passes what it writes to Plasma's storage on to the store.
- [x] 20.4.0 Settings view in the flyout, 320 × 243 like the main view, to the "Settings › …" frames: a back arrow and three tabs, General (theme, panel icon, show volume in panel, launch at login), Volume (step, startup and source switch, floor, ceiling) and Feedback (chime, its three sound sources, play). The gear opens it and the back arrow or Esc returns; reopening the flyout starts on the main view. The settings view, including the Restore defaults confirmation, uses the theme's own background in all four themes, like the main view, and the height is the same on every tab. The opacity slider is already gone from the settings window (20.1.0); Glass and Frosted replace it.
  - Side-scrolling anywhere over the settings view switches tabs: right for the next one, left for the previous one, stopping at the first and last. One mouse notch or one touchpad swipe moves one tab. It does nothing while a drop-down list is open, and never changes the volume or a setting. The rows and the tab underline slide over, as on Libri's Coming soon page; a click or the keyboard switches at once.
  - The footer has Restore defaults, the version and a GitHub link. Restore defaults asks for confirmation first, with the focus on Cancel. The link's arrow is Lucide `arrow-up-right`, which is not bundled yet.
  - The chosen tab has a 2 px underline and Semi Bold text; no filled segment, and no background on hover.
  - Lists follow the menu rules in 20.2.0. The theme list covers its own picker, the others open below theirs.
  - No icon or text may visibly move when a control is pressed or its value changes, as in the main view (`docs/DESIGN.md` §5). This goes for every settings control.
  - The sound theme picker has a fixed width of 120 and the audio file button one of 144; longer names are shortened by an ellipsis.
  - Switches have the same grey track on and off. The knob is small and on the left when off, larger and on the right when on.
  - New colours in all four palettes: `switch-track`, `switch-off`, `switch-on` and `tab-underline`. In Glass and Frosted `switch-track` has the same value as `menuHover`; Dark and Light have their own. `settingsAccent` keeps its values, but only for the play button (all four themes) and the stepper values (Dark, Glass and Frosted; Ink in Light). Switches no longer use it.
  - The Feedback tab's third row is "Sound theme" (the system theme's name, or a picker) or "Audio file" (a button with the file's name, or "Choose…"). The fourth is "Preview chime"; only its play button is clickable. There is no note or help text.
  - Changes apply and are saved at once. Steppers stop where the limits meet, and moving a limit takes the startup volume along when it has to. A limit that would move the amp's current volume is applied only once the stepping has paused, so the amp does not follow every click. Restoring defaults writes as one change.
  - Launch at login still asks systemd for its state and shows a failure in its row.
- [x] 20.5.0 Remove the settings window: `config.qml`, `ConfigGeneral.qml`, the components and icons only it used, and the `settingsWindow` hand-over in `main.qml`. Point "Configure…" to the settings view as found in 20.0.0. Plasma's own Keyboard Shortcuts and About pages cannot be removed, but then nothing in the widget leads to them.
- [x] 20.6.0 Panel number in Manrope with tabular digits, its "dB" in Figtree, behaviour unchanged. The design shows the number in Figtree; Manrope was chosen on the real panel (2026-12-30).
- [x] 20.7.0 Tests and docs. QtTest for the store (first run, migration, bad values, limits, restore) and the settings view, updated geometry tests, new harness allowlist for the four themes. Rewrite `docs/DESIGN.md` §4 and §6, and update `CLAUDE.md` (layout, design file pages, config notes), the README text and screenshots, and the AUR package: `PKGBUILD` installs the Figtree, Manrope and Lucide licence texts (ISC, partly MIT). It builds from the next release tag on, because v1.2.0 does not have those files.
- [ ] 20.8.0 Owner check on the real desktop and amp. **Remind the owner to look specifically at the edge of the flyout with its shadow (20.9.0), in all four themes.** Also: the main and settings views on a left and a right panel (not covered by 20.0.0; both are the same size, so the flyout must not move or resize), all four themes over a bright and a dark window, volume spans of 15, 30 and 42 dB, horizontal and vertical panel, 100% and a fractional scale, keyboard only, migration from the installed version, and every setting surviving a Plasma restart.
- [x] 20.9.0 Shadow around the flyout, in all four themes, with the design's values. KWin draws it outside the window, so force-blur has no transparent margins to show as a box (`docs/DESIGN.md` §9). That needs a small C++ plugin, `shadow-plugin/`, the one exception to "no C++"; without it the flyout just has no shadow. The OSD got its shadow with the new design below.

## After Phase 20

- [x] New volume OSD from the "Volume OSD › …" frames, in all four themes, with the design's shadow and its own blur region (`docs/DESIGN.md` §6). The old palettes, gold effects, Space Grotesk and JetBrains Mono are gone.
- [x] OSD 40 px high instead of 56, with round ends of 20
- [x] OSD blur fits its round ends more closely: no more dark dashes and steps along them in Glass and Frosted (`docs/DESIGN.md` §6)
- [x] Steel blue (`#688AA8`) as the Light theme's accent
- [x] Hidden setting: a custom accent colour per theme, only in the conf file
- [x] Hidden setting: a theme of its own for the OSD (`osdTheme`), only in the conf file
- [x] The conf file keeps the user's comments and explains the hidden settings
- [ ] Owner check of the OSD in the live widget, in all four themes: its edge over the usual windows and wallpapers, and scrolling fast
- [x] New README pictures with the new OSD and the Light theme's steel blue slider: `osd.png`, `osd-themes.png` (new, all four themes), `themes.png` and `demo.gif`
- [x] Fixed window titles for the flyout and the OSD, so that KWin effects and window rules can tell them apart (`docs/DESIGN.md` §3)
- [x] `osd-themes.png` retaken with the owner's Better Blur DX fork, which rounds the OSD's blur smoothly (rule: radius 20); the README names the fork as optional
- [x] The flyout asks for its own blur in Glass and Frosted, so KWin's own blur effect is enough for it too (`docs/DESIGN.md` §6)
- [x] Hidden setting: `requestBlur=false`, only in the conf file, for people who use another blur effect
- [x] Tab skips the `−` and `+` volume buttons: Mute, slider, Source

## Later

- [ ] The verification harness can leave the real daemon down: restart it from its enabled state and assert it owns the bus name after every run
- [ ] Option for the OSD to follow the desktop's appearance instead of the widget's theme (owner idea, not decided)
