// The power options, opened from the power button while the amp does not
// respond: its power is unknown then, so the user says which command to send.
//
// Same owner contract as SourceListOverlay.qml: show()/close(), the Popup's own
// closed signal, and powerChosen(on).

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Popup {
    id: menu
    objectName: "powerMenu"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors

    signal powerChosen(bool on)

    // From the power button (274, 13) to 156, 51 in the flyout.
    x: -118
    y: 38
    width: 154
    height: 110
    padding: 6

    modal: false
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

    background: OverlayCardBackground { theme: menu.theme; colors: menu.colors }

    readonly property var options: [{ label: "Power on", on: true }, { label: "Power off", on: false }]
    // Where the rows start and how high each is, inside the padding.
    readonly property real firstRowY: 25.5
    readonly property int rowHeight: 36

    readonly property ListCursor cursor: ListCursor {
        count: menu.options.length
        onActivated: index => menu.powerChosen(menu.options[index].on)
    }

    function show(keyboard) {
        menu.cursor.reset(keyboard ? 0 : -1, keyboard);
        menu.open();
    }

    contentItem: FocusScope {
        focus: true
        Keys.onPressed: event => menu.cursor.handleKey(event)

        FlyoutLabel {
            objectName: "powerMenuTitle"
            theme: menu.theme
            x: 12
            boxY: 4
            boxHeight: 16
            text: "Power unknown"
            font.pixelSize: 12
            color: menu.colors.secondary
        }

        Repeater {
            model: menu.options

            delegate: Rectangle {
                id: option
                required property var modelData
                required property int index
                objectName: "powerOption:" + (modelData.on ? "on" : "off")

                y: menu.firstRowY + option.index * menu.rowHeight
                width: 142
                height: menu.rowHeight
                radius: menu.theme.radiusControl
                color: menu.cursor.filled(option.index) ? menu.colors.menuHover : "transparent"

                FlyoutLabel {
                    theme: menu.theme
                    x: 12
                    boxY: 9
                    boxHeight: 18
                    text: option.modelData.label
                    font.pixelSize: 14
                    color: menu.colors.ink
                    opacity: menu.cursor.filled(option.index) ? menu.theme.hoveredTextOpacity : 1.0
                }

                FocusRing {
                    colors: menu.colors
                    inside: true
                    controlRadius: option.radius
                    visible: menu.cursor.ringed(option.index)
                }

                MouseArea {
                    id: optionArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: mouse => menu.cursor.pointerMoved(option.index, optionArea.mapToItem(null, mouse.x, mouse.y))
                    onExited: menu.cursor.pointerLeft(-1)
                    onClicked: menu.powerChosen(option.modelData.on)
                }
            }
        }
    }
}
