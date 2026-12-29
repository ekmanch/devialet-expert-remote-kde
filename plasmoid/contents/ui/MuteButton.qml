// The mute toggle, right of the volume.
//
// It shows the STATE, not the action a click performs: always "Mute" with the
// crossed-out speaker, plain while the sound is on, in muteOn with an outline
// while muted. Only colours change, so nothing in it can move
// (docs/DESIGN.md §3).

pragma ComponentBehavior: Bound

import QtQuick

FlyoutButton {
    id: muteButton
    objectName: "muteButton"

    // "available" is the power gate (known-gotchas #10): the amp drops commands
    // unless it is on.
    required property bool muted

    // The last known state of an unavailable amp is not shown.
    readonly property bool on: muteButton.available && muteButton.muted
    readonly property color contentColor: muteButton.on ? muteButton.colors.muteOn : muteButton.colors.ink

    width: 78
    height: 36
    opacity: muteButton.available ? 1.0 : muteButton.theme.unavailableOpacity
    text: "Mute"
    checkable: true
    checked: muteButton.on
    fill: muteButton.down ? muteButton.colors.mutePress
        : muteButton.hovered ? muteButton.colors.controlHover : "transparent"
    ring: muteButton.on ? muteButton.colors.muteOn : "transparent"

    LucideIcon {
        objectName: "muteIcon"
        x: 10
        y: 9
        glyph: "volume-x"
        size: 18
        color: muteButton.contentColor
    }

    FlyoutLabel {
        objectName: "muteLabel"
        theme: muteButton.theme
        x: 35
        boxY: 9
        boxHeight: 18
        text: muteButton.text
        font.pixelSize: 14
        color: muteButton.contentColor
    }
}
