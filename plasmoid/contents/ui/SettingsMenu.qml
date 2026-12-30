// The drop-down list of a SettingsPicker: opaque, with a shadow, rows of 28.
// More options than visibleRows scroll.
//
// Same owner contract as PowerMenu.qml: show()/close(), the Popup's own closed
// signal, and chosen(value).

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Popup {
    id: menu

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    // [{value, label}], and "panelIcon", a PanelGlyph style, for a panel icon
    // before the label.
    required property var options
    required property var value
    required property int visibleRows

    signal chosen(var value)

    readonly property int rowHeight: 28

    padding: 6
    height: menu.visibleRows * menu.rowHeight + 2 * menu.padding

    modal: false
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

    background: OverlayCardBackground { theme: menu.theme; colors: menu.colors }

    readonly property int chosenRow: menu.options.findIndex(option => option.value === menu.value)

    readonly property ListCursor cursor: ListCursor {
        count: menu.options.length
        onActivated: index => menu.choose(index)
        onKeyboardMoved: index => menu.reveal(index)
    }

    function show(keyboard) {
        menu.cursor.reset(keyboard ? Math.max(0, menu.chosenRow) : -1, keyboard);
        flick.contentY = 0;
        menu.open();
        menu.reveal(menu.chosenRow);
    }

    // Scrolls just far enough that the row is fully visible.
    function reveal(row) {
        if (row < 0) return;
        const top = row * menu.rowHeight;
        const height = menu.visibleRows * menu.rowHeight;
        const lowest = Math.max(0, menu.options.length * menu.rowHeight - height);
        flick.contentY = Math.min(lowest, Math.max(top + menu.rowHeight - height, Math.min(flick.contentY, top)));
    }

    function choose(row) {
        if (row >= 0 && row < menu.options.length) menu.chosen(menu.options[row].value);
    }

    contentItem: FocusScope {
        focus: true
        Keys.onPressed: event => menu.cursor.handleKey(event)

        Flickable {
            id: flick
            objectName: "menuFlick"
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: menu.options.length * menu.rowHeight

            Repeater {
                model: menu.options

                delegate: Rectangle {
                    id: option
                    required property var modelData
                    required property int index
                    objectName: "menuOption:" + modelData.value

                    y: option.index * menu.rowHeight
                    width: flick.width
                    height: menu.rowHeight
                    radius: menu.theme.radiusSm
                    color: menu.cursor.filled(option.index) ? menu.colors.menuHover : "transparent"

                    // Always at half volume, whatever the amplifier is doing.
                    Loader {
                        x: 9
                        y: 5
                        active: option.modelData.panelIcon !== undefined
                        sourceComponent: PanelGlyph {
                            objectName: "menuPanelIcon"
                            size: 18
                            style: option.modelData.panelIcon
                            fraction: 0.5
                            color: menu.colors.ink
                        }
                    }

                    FlyoutLabel {
                        objectName: "menuLabel"
                        theme: menu.theme
                        x: option.modelData.panelIcon !== undefined ? 36 : 10
                        boxY: 5.5
                        boxHeight: 17
                        width: tick.x - 4 - x
                        text: option.modelData.label
                        font.pixelSize: 13
                        color: menu.colors.ink
                        opacity: menu.cursor.filled(option.index) ? menu.theme.hoveredTextOpacity : 1.0
                    }

                    LucideIcon {
                        id: tick
                        objectName: "menuTick"
                        x: option.width - 24
                        y: 7
                        glyph: "check"
                        size: 14
                        color: menu.colors.ink
                        visible: option.index === menu.chosenRow
                    }

                    FocusRing {
                        colors: menu.colors
                        inside: true
                        controlRadius: option.radius
                        visible: menu.cursor.ringed(option.index)
                    }
                }
            }

            MouseArea {
                id: rowArea
                objectName: "menuArea"
                width: flick.width
                height: flick.contentHeight
                hoverEnabled: true
                function rowAt(y) { return Math.floor(y / menu.rowHeight); }
                onPositionChanged: mouse => menu.cursor.pointerMoved(rowArea.rowAt(mouse.y), rowArea.mapToItem(null, mouse.x, mouse.y))
                onExited: menu.cursor.pointerLeft()
                onClicked: mouse => menu.choose(rowArea.rowAt(mouse.y))
            }
        }

        // In the padding, beside the rows.
        ThinScrollBar {
            objectName: "menuScrollBar"
            x: flick.width - 2
            colors: menu.colors
            target: flick
        }
    }
}
