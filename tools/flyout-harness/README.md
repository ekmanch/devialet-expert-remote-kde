# Flyout harness

Puts the flyout into every state that matters, and checks that nothing moves
that should not. Two halves:

- **Coordinates:** `plasmoid/contents/ui/LayoutProbe.qml` logs every item's
  position, size, visibility and text for each state as JSON lines to
  journald. The driver compares them between states. This catches a one-pixel
  shift on an element nobody was looking at.
- **Pictures:** `spectacle` captures each state, cropped to the flyout, and
  the pictures are compared exactly. One state is captured twice, to show how
  much changes by itself.

No input is simulated. State is driven over D-Bus: `fakeamp.py` takes the
daemon's bus name and a second one the probe listens to (`PopupOpen`,
`UiState` as a JSON string, `StateId`, `Seq`, `SettleMs`).

## Running it

```sh
H=tools/flyout-harness/harness.py
python3 $H states --set full              # list and count, no side effects
python3 $H run --set smoke                # → tools/flyout-harness/runs/<stamp>/
python3 $H run --set themes --expected tools/flyout-harness/expected-20.json
python3 $H run --vary vol,mute            # any dimensions
python3 $H report runs/<stamp> [--expected FILE]   # analyse again
python3 $H compare runs/<a> runs/<b>      # coordinates of two runs
```

Needs Python with PyGObject, Pillow and numpy, and `spectacle`. After a QML
change, install it and restart the shell first (CLAUDE.md).

| set | states | what |
|---|---|---|
| `smoke` | 13 | one of each kind, about 20 s |
| `amp`, `volume-mute`, `power`, `source`, `settings` | | one area each |
| `themes` | 152 | every area in all four themes, about 4 min |
| `full` | 522 | every combination, dark only, about 12 min |

A change to the flyout should pass `themes` with the allowlist, a change to
its layout `full` as well.

### In the desktop session

`run` stops `devialet-remote-daemon.service` and starts it again at the end,
also after Ctrl-C. Check afterwards that it is active and has the amplifier
selected. Keep your hands off the mouse and keyboard and keep the screen
saver from starting: a click elsewhere or a lock closes the flyout. The
desktop shows through Glass and Frosted, so put a plain window or wallpaper
behind the flyout before comparing pictures.

### In a hidden session

Leaves the desktop, the daemon and the settings alone, and is the better
choice for a long run. Start `kwin_wayland --virtual` with a `plasmashell`
in it under `dbus-run-session` with `tests/qml/session-bus.conf`, and run the
harness with the same environment and `--no-daemon-mgmt`: without that
switch it stops the real daemon, because the systemd user instance is shared.

- Give the session its own `XDG_CONFIG_HOME`, `XDG_DATA_HOME`,
  `XDG_CACHE_HOME` and `XDG_STATE_HOME`. Otherwise it writes into the real
  `kwinrc` and `kwinoutputconfig.json`.
- Put stubs for `devialet-ctl` and `devialet-chime` first on `PATH`.
  **`devialet-ctl` sends real UDP from any session.**
- For a 4K screen at 200 %, start it with `--width 1920 --height 1080
  --scale 2`. It may still come up at 100 %: check with `kscreen-doctor -o`
  and set it with `kscreen-doctor output.1.scale.2`.
- Set `hardLimitDb=0` in the session's `devialet-expert-remote.conf`. The
  flyout never shows more than the ceiling, so with the default of −20 the
  one-digit volume of `vol=0.0` is never on screen.
- Allow `spectacle` with `KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1`.

## States

A state is one value for each dimension in `scenarios.py`:

| dimension | what |
|---|---|
| `amp` | which amplifiers are known and chosen; `1offline` is Not responding |
| `vol`, `mute`, `pow`, `src` | what the amplifier reports |
| `list`, `slist`, `pmenu` | amplifier list, source list, power options |
| `view` | `main`, or the settings on one of their tabs |
| `theme` | `dark`, `light`, `glass`, `frosted` |

- A dimension the state does not show is `-` in its id and not varied. The
  settings show nothing of the amplifier but its power state, for instance.
- `pmenu`, `view` and `theme` are left out of an id at their default
  (`closed`, `main`, `dark`), so that older runs stay comparable.
- The interface state is set through plain properties of `FlyoutContent.qml`
  (`ampListOpen`, `settingsOpen`, `settingsTab`, `themeOverride`, …). The
  theme override is cleared at the end of a run, so no run depends on, or
  changes, the Theme setting. A property that does not exist is a warning in
  the report.

## Report

`runs/<stamp>/report.md`, and `summary.json` for programs:

1. The state captured twice: coordinates must be identical.
2. The flyout's size in every state: one row, 320 × 243.
3. Elements that move between two states that differ in one dimension only,
   first the unexpected ones, then those the allowlist permits.
4. How much of the picture changes for each of those pairs, with a red
   difference image in `diffs/`.
5. Warnings.

Exit code: 0 clean, 1 the same state measured differently twice, 2
unexpected moves, 3 the flyout is not the size its content asks for.

An element's key is the path of `objectName`s down to it, such as
`root/flyoutControls/volumeReadout/volumeNumber/dbUnitLabel`. Items without a
name, or with one that is not unique there, use their type and position
instead (`Row[2]`), which changes when a sibling is added: name what a rule
or a comparison refers to.

**Allowlist** (`expected-20.json`): `key` is a regular expression on that key,
`dim` the dimension it holds for (`*` for all), `note` why it may move. Add a
rule only for a move that is meant, and as narrow as it can be.

## Pitfalls

- `spectacle` needs `QT_QPA_PLATFORM=wayland` from a non-interactive shell;
  the harness sets it. Otherwise the picture is fully transparent, with exit
  code 0. The harness retries three times, then stops with an error.
- The "Powering on…" arc turns, so its pictures never match. `--noise-mask`
  captures every state twice and leaves out what differs by itself.
- The settle time, 600 ms, must be longer than every animation. After adding
  a slower one, compare a run at the default with one at `--settle-ms 1200`.
- `--keep-full` keeps whole-screen captures, and `_closed_full.png` always is
  one. `runs/` is not in git.
- Plasma's own popup type writes its size into the widget's settings when it
  closes. The flyout does not use it, but `run` still saves and restores both
  values, in case that ever changes.

## Looking at one state

```sh
fakeamp.py --list-states
fakeamp.py --state <id> --open [--ui themeOverride=glass]
fakeamp.py --state <id> --notify volume=-22.0     # shows the OSD once
```

Stop the real daemon first, and start it again afterwards.
