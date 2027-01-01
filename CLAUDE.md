# CLAUDE.md

## Project

KDE Plasma panel widget (Plasmoid) that controls a Devialet Expert Pro 140
amplifier over UDP. Rust + QML; the only C++ is `shadow-plugin/`.

Control only: volume, mute, power and source. No SAM, Night Mode, Bass or
Treble (their UDP bytes are not reverse-engineered).

Two sibling apps speak the same protocol, and known gotchas are shared truth
across all three:
- Android (Kotlin), the source of truth for the protocol:
  https://github.com/ekmanch/devialet-expert-remote
- Flutter, in progress: https://github.com/ekmanch/devialet-expert-remote-app

## Reference docs

- `docs/DESIGN.md` — how the widget works and why: architecture, D-Bus,
  state and behaviour, settings, QML rules, themes, what was decided
  against, panel icon, shadow. **Settled — read it before changing any of
  those areas, and don't re-derive or relitigate what it records.** Add a
  rule there when a new decision is made.
  - When a change makes something in it untrue, correct or remove that text
    in the same change.
  - If it contradicts the code, don't silently follow either one: check the
    git history, and ask me if it's still unclear.
  - It is for decisions, reasons and pitfalls, not descriptions of what the
    code already shows.
- `docs/protocol.md` — the spec for the networking layer. Follow it exactly;
  don't reconstruct packets from guesswork. Anything marked "inferred, not
  confirmed" has to be verified against the real amp before being relied on.
- `docs/known-gotchas.md` — bugs already found and fixed in the three apps.
  Check it before any networking or state change, in particular the source
  index that is not the command value (#3) and the startup volume forced
  after every source switch (#5).
- `docs/devialet_source_mapping.md` — how the source mapping was found.
- `docs/app-overview.md` — the original Android app. Its platform-specific
  parts don't transfer.
- `docs/context-on-*.md` — old investigation records, mostly overtaken.
- `TODO.md` — open work, and what the phase numbers in comments mean.
- `devialet-expert-remote-design/devialet-desktop.figcraft`, in the private
  sibling repo (locally `/mnt/media/github/own/devialet-expert-remote-design/`)
  — the design source for the flyout, its settings view, the OSD and the
  panel icon. Read it with FigCraft: "Screens (dark)", "(light)", "(glass)"
  and "(frosted)" hold one frame per mockup, named "Screen › state"
  (Flyout › Source list); colours and type are on "Foundations", reused
  parts on "Components", the panel's states on "Panel icon". Read it only;
  I edit the design myself.
  - The mockups show one example of each screen and pattern, not every
    state. Something the widget has and the mockup doesn't is not a
    mistake: never remove or change it for that reason.
  - If the widget and the mockup disagree on something the task doesn't
    mention, leave the widget as it is and tell me.
  - "Mockup vNN" in code comments records where a value came from, in
    retired files. It is not a pointer to the current design.

## Working style

- Prefer flagging ambiguity over guessing, especially for protocol and state
  behaviour: ask if `docs/` doesn't cover it.
- Verify protocol and daemon changes against the real amp before building UI
  on them.
- Keep commits scoped to one concern at a time.
- Never add files as tracked, commit, or push. I do that myself after
  checking that everything works as I expect.
- If a prompt and `TODO.md` disagree on a phase's status, the prompt wins.

## Where things are

- `crates/` holds the logic (protocol, daemon, CLI, chime), `plasmoid/` the
  UI. `docs/DESIGN.md` §1 says what each crate is for.
- `plasmoid/` and `systemd/` are shaped by their tools (`kpackagetool6`,
  `systemctl --user`), not by project convention: don't nest or "clean up".
- `assets/` holds source files outside the package; the plasmoid bundles its
  own copies of fonts and icons. `assets/icons/hicolor/` is the Add Widgets
  picker icon.
- `tools/flyout-harness/` is the capture harness (see its README);
  `tools/spike-flyout-20/` the throwaway applet behind `docs/DESIGN.md` §9.
- `AGENTS.md` is a symlink to this file.

## Testing

- `cargo test`: fixed byte fixtures, no network or hardware. The source remap
  table is tested against hardcoded bytes on purpose (gotcha #3).
- `scripts/test-qml.sh` runs `tests/qml/tst_*.qml` against the real plasmoid
  QML, offscreen, on a private session bus with fakes for the daemon
  (`tools/flyout-harness/fakeamp.py`) and the settings portal. It never
  touches the real daemon, amp or settings file; nothing needs stopping.
  - Geometry and state only, no pixels (`docs/DESIGN.md` §6, capture rule).
  - Drive daemon pushes by emitting `ampProps.propertiesChanged()` one
    property per call, in `emit_all()` order: that is the real message shape.
  - Keep the `org.kde.desktop` controls style (the default one hid a real
    layout bug) and the bus without service activation (an auto-started
    portal outlives the run and hangs the script).
- A flyout change should also pass the harness, which captures it in every
  state and all four themes, in the desktop or in a hidden Plasma session.
- **`spectacle` from a non-interactive shell needs
  `QT_QPA_PLATFORM=wayland`.** Otherwise the picture is fully transparent,
  with exit code 0. Fail hard on an all-transparent capture.
- The OSD renders under `/usr/lib/qt6/bin/qml` on Wayland (put the Dialog's
  `mainItem` into a plain Window); icons need a real plasmashell.

## Loading changes into the live widget

Everything installed is a copy, so an edit in the repo does nothing to the
running widget. `./install.sh` installs all parts; one at a time:

- `plasmoid/`, icon-only changes included (Plasma caches QML and icons per
  process, so the restart is needed; it briefly takes down the whole panel
  and desktop):

  ```
  kpackagetool6 --type Plasma/Applet --upgrade plasmoid/
  systemctl --user restart plasma-plasmashell.service
  ```

- Rust binaries: `scripts/install-binaries.sh`.
- `shadow-plugin/`: `scripts/install-shadow-plugin.sh`, then restart the
  shell. To try it without installing, start the shell of a hidden session
  with `QML_IMPORT_PATH=target/shadow-plugin/qml`.

A new plasmoid with an old `devialet-ctl` saves no settings: install both.
Don't replace the installed copy with a symlink to `plasmoid/` without asking
first; it would stop rehearsing the real install path.

**The settings file** `~/.config/devialet-expert-remote.conf` is my own. Tests
and captures get theirs through `XDG_CONFIG_HOME`. The widget doesn't notice
a hand edit until plasmashell restarts.

## When something looks broken

- **Every control jumps back to the old value in under a second:** no command
  was sent, and the daemon's 400 ms mask falls back as designed. Suspect the
  shared dependency, not one control's logic: `devialet-ctl` missing or
  unreadable, or shadowed by a leftover in `~/.local/bin`, which comes before
  `/usr/local/bin` on plasmashell's PATH. QML only logs the failure:

  ```
  journalctl --user -b | grep devialet-ctl     # exit 127 = not on PATH
  devialet-ctl --help                          # must print usage (exit 1)
  ls -la /proc/$(systemctl --user show devialet-remote-daemon.service -p MainPID --value)/exe
                                               # must not say "(deleted)"
  ```

  Fix: `./install.sh`.
- **Garbled text, same length as the real one,** after `uninstall.sh` +
  `install.sh`: the running shell still has the deleted font files mapped.
  Restart plasmashell.
- **The flyout opens cut off after a shell restart:** something wrote
  `popupWidth` / `popupHeight` into the applet's config, which only a popup
  with `appletInterface` set does (`docs/DESIGN.md` §3). Delete both keys
  from the applet's `[Configuration]` group in
  `~/.config/plasma-org.kde.plasma.desktop-appletsrc` with `kwriteconfig6
  --delete` and restart the shell. To verify, check that the keys are absent
  after a restart, not that their values are unchanged.
- **Testing the AUR package on this machine:** run `./uninstall.sh` first, or
  the copies in `~/.local`, `~/.config` and `/usr/local/bin` shadow it.

## Environment

- CachyOS (Arch), KDE Plasma on Wayland. Rust comes from pacman, no rustup.
  `rust-version = "1.75"` is an arbitrary conservative floor; raise it if
  something needs newer.
- Qt 6's QML tools (`qml`, `qmllint`, `qmltestrunner`) are in
  `/usr/lib/qt6/bin/`, not on `PATH`.
- Dependencies: re-check changelogs before bumping, don't blindly
  `cargo update`. No serde or JSON.
  - `zbus` 5: its default features already include `blocking-api` and
    `async-io`; no extra flags.
  - `async-io`: a direct dependency because zbus's `<property>_changed()`
    emitters are `async fn` even under the blocking API. The daemon drives
    each with `async_io::block_on(...)`; its loop stays synchronous.
  - `socket2`: only for `SO_REUSEADDR` before bind.
