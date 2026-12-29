// The flyout's top row: the device button (status dot, amp name, chevron) that
// opens the amplifier list, the settings button and the power button.
//
// Signal-up only: FlyoutContent opens the lists, the settings and sends the
// power commands.
//
// Every child sits at the design's own position. Nothing here is laid out
// from its content, so no name, state or font can move a neighbour.

pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: header
    objectName: "ampHeader"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    // FlyoutContent.ampState: none | offline | booting | standby | on.
    required property string ampState
    required property string headerName
    required property bool listOpen
    required property bool powerMenuOpen
    // False while the flyout is hidden or Plasma's animations are off.
    required property bool animate

    // Where the focus returns; the first and last also place their popup.
    readonly property alias deviceItem: deviceButton
    readonly property alias settingsItem: settingsButton
    readonly property alias powerItem: powerButton

    signal toggleRequested()
    signal settingsRequested()
    signal powerRequested()

    width: header.theme.panelWidth
    height: 51

    FlyoutButton {
        id: deviceButton
        objectName: "deviceButton"
        theme: header.theme
        colors: header.colors
        x: 8
        y: 13
        width: 214
        height: 36
        text: header.headerName
        fill: deviceButton.hovered || header.listOpen ? header.colors.menuHover : "transparent"
        onClicked: header.toggleRequested()

        Rectangle {
            id: ampDot
            objectName: "ampDot"
            x: 10.5
            y: 14
            width: 8
            height: 8
            radius: 4
            color: header.ampState === "none" ? "transparent"
                : header.ampState === "offline" ? header.colors.powerOff
                : header.ampState === "booting" ? header.colors.starting
                : header.ampState === "on" ? header.colors.connected : header.colors.standby
            border.width: header.ampState === "none" ? 2 : 0
            border.color: header.colors.standby

            readonly property bool pulsing: header.animate && header.ampState === "booting"
            property real pulseOpacity: 1.0
            opacity: ampDot.pulsing ? ampDot.pulseOpacity : 1.0
            SequentialAnimation on pulseOpacity {
                running: ampDot.pulsing
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.35; duration: 550; easing.type: Easing.InOutQuad }
                NumberAnimation { from: 0.35; to: 1.0; duration: 550; easing.type: Easing.InOutQuad }
            }
        }

        FlyoutLabel {
            objectName: "ampName"
            theme: header.theme
            x: 27
            boxY: 8
            boxHeight: 20
            width: 156
            text: header.headerName
            font.weight: Font.DemiBold
            font.pixelSize: 15
            font.letterSpacing: -0.24
            color: header.colors.ink
        }

        // Stays as it is while the list is open, as in the design.
        LucideIcon {
            objectName: "ampCaret"
            x: 190.5
            y: 11.5
            glyph: "chevron-down"
            size: 13
            color: header.colors.ink
        }
    }

    FlyoutButton {
        id: settingsButton
        objectName: "settingsButton"
        theme: header.theme
        colors: header.colors
        x: 239
        y: 13
        width: 34
        height: 36
        text: "Settings"
        fill: settingsButton.hovered ? header.colors.menuHover : "transparent"
        onClicked: header.settingsRequested()

        LucideIcon {
            objectName: "settingsIcon"
            x: 8.5
            y: 9.5
            glyph: "settings"
            size: 17
            color: header.colors.secondary
        }
    }

    // Acts on what a click does: red turns the amp off, green turns it on.
    // While the amp does not respond its power is unknown, so the button has
    // no such colour and opens the power options instead. Inert, not just
    // dimmed, during a boot: the primary guard against click-spam, the
    // daemon's BeginPowerOnBoot no-op is only a backstop.
    FlyoutButton {
        id: powerButton
        objectName: "powerButton"
        theme: header.theme
        colors: header.colors
        x: 274
        y: 13
        width: 36
        height: 36
        radius: 18
        available: header.ampState !== "none" && header.ampState !== "booting"
        opacity: powerButton.available ? 1.0 : header.theme.unavailableOpacity
        text: header.ampState === "offline" ? "Power options" : header.ampState === "on" ? "Turn off" : "Turn on"

        readonly property bool hot: powerButton.available && (powerButton.hovered || powerButton.visualFocus)
        readonly property bool turnsOff: header.ampState === "on"
        readonly property bool coloured: powerButton.hot && header.ampState !== "offline"

        fill: powerButton.coloured ? (powerButton.turnsOff ? header.colors.offHoverFill : header.colors.onHoverFill)
            : (header.powerMenuOpen || powerButton.hot) ? header.colors.menuHover : "transparent"
        ring: !powerButton.coloured ? "transparent"
            : powerButton.turnsOff ? header.colors.offHoverRing : header.colors.onHoverRing
        onClicked: header.powerRequested()

        LucideIcon {
            objectName: "powerIcon"
            x: 9.5
            y: 9.5
            // Light's coloured icon is drawn a little heavier.
            glyph: powerButton.coloured && header.colors.isLight ? "power-bold" : "power"
            size: 17
            color: powerButton.coloured ? (powerButton.turnsOff ? header.colors.powerOff : header.colors.powerOn)
                : header.powerMenuOpen ? header.colors.ink : header.colors.secondary
        }
    }
}
