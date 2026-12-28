# Phase 20 spike (TODO.md 20.0.0)

A throwaway applet, "Phase 20 spike", that answers the questions in 20.0.0 on
the real desktop. It has its own ID (`com.ekmanch.spike20flyout`) and its own
conf file (`~/.config/devialet-expert-remote-spike.conf`), sends nothing to the
amplifier and never touches the installed widget. Every open, close, resize and
file-picker event is logged with the prefix `[spike20]`.

Install, from the repo root (no Plasma restart needed the first time):

    kpackagetool6 --type Plasma/Applet --install tools/spike-flyout-20/plasmoid

Read the log:

    journalctl --user -b --no-pager | grep spike20

Remove, after taking the widget off every panel:

    kpackagetool6 --type Plasma/Applet --remove com.ekmanch.spike20flyout
    rm ~/.config/devialet-expert-remote-spike.conf

The answers go into `docs/DESIGN.md`.
