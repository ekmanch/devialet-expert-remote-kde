# TODO

Open work, and one line per finished phase. Tick items while a phase is under way; when it is finished, replace it with one line under "Done". Decisions and pitfalls go in `docs/DESIGN.md`, not here.

## Open

- [ ] 14.1.0 Submit to the AUR and install it with a helper on a clean Arch system. Needs a new release first: the PKGBUILD installs files that v1.2.0 does not have.
- [ ] Owner check of the OSD in the live widget, in all four themes: its edge over the usual windows and wallpapers, and scrolling fast
- [ ] The verification harness can leave the real daemon down: restart it from its enabled state and assert it owns the bus name after every run

Not decided:

- [ ] Option for the OSD to follow the desktop's appearance instead of the widget's theme (owner idea)

## Done

Code comments and older docs cite these numbers. The details are in this file's history: `git show 5adc386:TODO.md` for the full record up to Phase 17 (investigations, measurements, decisions), `git show e4f1207:TODO.md` for 18 to 20.

- 1 Protocol crate, daemon and CLI
- 2 Minimal plasmoid
- 3 Functional controls; multi-amp daemon, systemd unit, mDNS names
- 4 First styling, amp picker, settings page, panel scroll and middle-click
- 5 Daemon-owned pending state
- 7 Flyout rebuilt as our own popup, in the end on `PlasmaCore.Dialog`; verification harness
- 8 Volume limits and startup volume
- 9 Transparency
- 10 Volume chime
- 11 Settings page: launch at login, defaults, wording
- 12 Flyout action row
- 13 Install scripts and v1.0.0
- 14 AUR package (submission open, see above)
- 15 KDE Store: abandoned
- 16 OSD for commands sent by other tools
- 17 Light theme
- 18 Startup volume for boots the widget did not start
- 19 Panel icon redesign
- 20 Precision redesign: four themes, settings inside the flyout, shadow and blur; then the new OSD and the hidden settings
