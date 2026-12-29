// "Restore all defaults?", under the settings header in place of the tabs.
// Signal-up only.

pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: confirm

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    required property real defaultCeilingDb

    signal cancelled()
    signal confirmed()

    // Always with its outline, so that it shows which button Enter presses.
    function focusCancel() { cancelButton.focusFromKeyboard(); }

    FlyoutLabel {
        theme: confirm.theme
        x: 16
        boxY: 55
        boxHeight: 23
        text: "Restore all defaults?"
        font.weight: Font.DemiBold
        font.pixelSize: 18
        font.letterSpacing: -0.35
        color: confirm.colors.ink
    }

    FlyoutLabel {
        theme: confirm.theme
        x: 16
        boxY: 86
        // Of the first of the two lines.
        boxHeight: 18
        text: "All settings will reset immediately, including\ntheme, sound and launch at login."
        font.pixelSize: 13
        lineHeightMode: Text.FixedHeight
        lineHeight: 18
        maximumLineCount: 2
        color: confirm.colors.secondary
    }

    FlyoutLabel {
        objectName: "restoreCeiling"
        theme: confirm.theme
        x: 16
        boxY: 130
        boxHeight: 18
        text: "The volume ceiling will be " + String(confirm.defaultCeilingDb).replace("-", "−") + " dB."
        font.pixelSize: 13
        color: confirm.colors.secondary
    }

    component ConfirmButton: FlyoutButton {
        id: confirmButton
        required property color textColor

        theme: confirm.theme
        colors: confirm.colors
        y: 197
        width: 139
        height: 34

        FlyoutLabel {
            theme: confirm.theme
            boxY: 8
            boxHeight: 18
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: confirmButton.text
            font.pixelSize: 14
            color: confirmButton.textColor
        }
    }

    ConfirmButton {
        id: cancelButton
        objectName: "restoreCancel"
        x: 16
        text: "Cancel"
        focusInside: true
        fill: cancelButton.hovered ? Qt.tint(confirm.colors.menuHover, confirm.colors.controlHover) : confirm.colors.menuHover
        textColor: confirm.colors.ink
        onClicked: confirm.cancelled()
    }

    // Its outline is outside: along the inside it would be ink on ink.
    ConfirmButton {
        id: restoreButton
        objectName: "restoreConfirm"
        x: 165
        text: "Restore defaults"
        fill: Qt.alpha(confirm.colors.ink, restoreButton.hovered ? 0.88 : 1.0)
        textColor: confirm.colors.menu
        onClicked: confirm.confirmed()
    }
}
