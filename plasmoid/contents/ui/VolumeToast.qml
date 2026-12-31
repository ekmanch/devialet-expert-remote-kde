// The volume OSD's window: a short confirmation of a volume or mute command.
// What it shows is VolumeToastCard.qml. The behaviour copies Plasma's own OSD
// (plasma-workspace's shell/osd.cpp and OsdItem.qml):
//
// - Timing: 1800 ms fixed dismiss, OsdItem.qml's `timeout` default.
// - Rapid repeat: like Osd::showOsd(), every show snaps the content to the
//   new value (no queueing, no fade replay) and restarts the same timer.
// - Placement: `type: OnScreenDisplay` gives the window the same Wayland
//   role the native OSD uses, and Dialog skips its own setPosition() for
//   that type, so the compositor places it (bottom centre), not us.
// - Flags: no Qt.ToolTip. Dialog only strips Qt::Dialog for an OSD, and
//   Qt::ToolTip seeks a transient parent the same way, which makes the
//   position follow whatever last had focus. Like the native OsdWindow we
//   set WindowDoesNotAcceptFocus directly and get WindowTransparentForInput
//   through `outputOnly: true`.
//
// PlasmaCore.Dialog has a real NoBackground hint (the shell's PlasmaWindow
// popups have none), which is what allows the custom card
// (docs/DESIGN.md §3).

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.core as PlasmaCore

PlasmaCore.Dialog {
    id: toast

    readonly property Theme theme: Theme {}
    required property ThemeSettings themeSettings

    // ---- Content state (set via show() below) ----
    property var volumeDb: undefined
    property real fraction: 0
    property bool muted: false

    // For KWin effects and window rules, not shown anywhere
    // (docs/DESIGN.md §3). Never translate or change it.
    title: "Devialet Expert Remote OSD"
    type: PlasmaCore.Dialog.OnScreenDisplay
    flags: Qt.WindowDoesNotAcceptFocus
    outputOnly: true
    backgroundHints: PlasmaCore.Dialog.NoBackground
    hideOnWindowDeactivate: false

    function show(volumeDb, fraction, muted) {
        toast.volumeDb = volumeDb;
        toast.fraction = fraction;
        toast.muted = muted;
        dismissTimer.restart();
        toast.visible = true;
    }

    mainItem: Item {
        implicitWidth: card.implicitWidth
        implicitHeight: card.implicitHeight

        // In here because Dialog's default property (mainItem) is a single
        // QQuickItem*: a bare child of the Dialog would fail with "Cannot
        // assign object of type Timer to property of type QQuickItem*".
        Timer {
            id: dismissTimer
            interval: 1800
            onTriggered: toast.visible = false
        }

        // Under the card. Without the C++ plugin the file fails to load and
        // the OSD just has no shadow and asks for no blur.
        Loader {
            anchors.fill: parent
            Component.onCompleted: setSource("OsdShadow.qml", {
                radius: toast.theme.radiusOsd,
                ownBlur: Qt.binding(() => toast.themeSettings.requestBlur)
            })
        }

        VolumeToastCard {
            id: card
            anchors.fill: parent
            theme: toast.theme
            colors: toast.themeSettings.osdPalette
            volumeDb: toast.volumeDb
            fraction: toast.fraction
            muted: toast.muted
        }
    }
}
