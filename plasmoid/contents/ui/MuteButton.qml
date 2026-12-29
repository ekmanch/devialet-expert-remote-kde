// The mute button, right of the volume.
//
// It shows the ACTION a click performs, like its label: "Mute" with the
// crossed-out speaker while audible, "Unmute" with the speaker and waves
// while muted. The OSD is not interactive and shows the STATE instead
// (VolumeToast.qml).
//
// Sized for "Unmute" in both states and filled from the right, so neither the
// button nor its text's right edge moves when the label changes.

pragma ComponentBehavior: Bound

import QtQuick

FlyoutButton {
    id: muteButton
    objectName: "muteButton"

    // "available" is the power gate (known-gotchas #10): the amp drops commands
    // unless it is on. The label keeps its last-known text, dimmed.
    required property bool muted

    width: 96
    height: 36
    opacity: muteButton.available ? 1.0 : muteButton.theme.unavailableOpacity
    text: muteButton.muted ? "Unmute" : "Mute"
    fill: muteButton.down ? muteButton.colors.mutePress
        : muteButton.hovered ? muteButton.colors.controlHover : "transparent"

    LucideIcon {
        objectName: "muteIcon"
        x: muteLabel.x - 7 - 18
        y: 9
        glyph: muteButton.muted ? "volume-2" : "volume-x"
        size: 18
        color: muteButton.colors.ink
    }

    FlyoutLabel {
        id: muteLabel
        objectName: "muteLabel"
        theme: muteButton.theme
        // Whole half-pixels: the text and the icon left of it stay sharp.
        x: Math.round((muteButton.width - 10 - muteLabel.implicitWidth) * 2) / 2
        boxY: 9
        boxHeight: 18
        text: muteButton.text
        font.pixelSize: 14
        font.weight: muteButton.muted ? Font.DemiBold : Font.Medium
        color: muteButton.colors.ink
    }
}
