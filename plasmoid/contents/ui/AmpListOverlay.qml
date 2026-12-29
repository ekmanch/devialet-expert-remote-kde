// The amplifier list. It fills the flyout under the header, on the theme's own
// background: FlyoutContent hides what it covers while it is open, so this
// Popup paints no background of its own.
//
// Three amps are visible, more scroll. "None" stays at the bottom.
//
// A QtQuick.Controls Popup, not a second PlasmaCore.Dialog: its content is
// reparented into the flyout window's own Overlay, so no new native window
// opens and the flyout's hideOnWindowDeactivate / requestActivate focus
// handling is not disturbed (docs/DESIGN.md §3).
//
// Same owner contract as SourceListOverlay.qml: show()/close(), the Popup's own
// closed signal, and ampChosen(ip), "" for None.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Popup {
    id: overlay
    objectName: "ampListOverlay"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    required property var knownAmps
    required property string ampIp

    signal ampChosen(string ip)

    // From the device button (8, 13) to 0, 51 in the flyout.
    x: -8
    y: 38
    width: overlay.theme.panelWidth
    height: overlay.theme.panelHeight - 51
    padding: 0

    modal: false
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

    // What it covers disappears at once, so the list appears at once.
    enter: null
    exit: null
    background: null

    readonly property int rowHeight: 46
    // "None" comes after the amps.
    readonly property int noneRow: overlay.knownAmps.length

    readonly property int chosenRow: {
        if (overlay.ampIp === "") return overlay.noneRow;
        for (let i = 0; i < overlay.knownAmps.length; ++i) {
            if (overlay.knownAmps[i].ip === overlay.ampIp) return i;
        }
        return -1;
    }

    readonly property ListCursor cursor: ListCursor {
        count: overlay.knownAmps.length + 1
        onActivated: index => overlay.choose(index)
        onKeyboardMoved: index => overlay.reveal(index)
    }

    function show(keyboard) {
        overlay.cursor.reset(keyboard ? Math.max(0, overlay.chosenRow) : -1, keyboard);
        flick.contentY = 0;
        overlay.open();
        overlay.reveal(overlay.chosenRow);
    }

    // Scrolls just far enough that the row is fully visible.
    function reveal(row) {
        if (row < 0 || row >= overlay.knownAmps.length) return;
        const top = row * overlay.rowHeight;
        const lowest = Math.max(0, flick.contentHeight - flick.height);
        flick.contentY = Math.min(lowest, Math.max(top + overlay.rowHeight - flick.height, Math.min(flick.contentY, top)));
    }

    function choose(row) {
        if (row === overlay.noneRow) overlay.ampChosen("");
        else if (row >= 0 && row < overlay.knownAmps.length) overlay.ampChosen(overlay.knownAmps[row].ip);
    }

    component Row: Rectangle {
        id: row
        required property int rowIndex
        x: 8
        width: 304
        height: overlay.rowHeight
        radius: overlay.theme.radiusControl
        color: overlay.cursor.filled(row.rowIndex) ? overlay.colors.menuHover : "transparent"

        LucideIcon {
            objectName: "ampRowTick"
            x: 276
            y: 14.5
            glyph: "check-light"
            size: 17
            color: overlay.colors.ink
            visible: row.rowIndex === overlay.chosenRow
        }

        FocusRing {
            colors: overlay.colors
            inside: true
            controlRadius: row.radius
            visible: overlay.cursor.ringed(row.rowIndex)
        }
    }

    contentItem: FocusScope {
        focus: true
        Keys.onPressed: event => overlay.cursor.handleKey(event)

        FlyoutLabel {
            objectName: "ampListEmpty"
            visible: overlay.knownAmps.length === 0
            theme: overlay.theme
            boxY: 60
            boxHeight: 18
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "No amplifiers found"
            font.pixelSize: 14
            color: overlay.colors.secondary
        }

        Flickable {
            id: flick
            objectName: "ampListFlick"
            width: parent.width
            height: 3 * overlay.rowHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: overlay.knownAmps.length * overlay.rowHeight

            Repeater {
                model: overlay.knownAmps

                delegate: Row {
                    id: ampOption
                    required property var modelData
                    required property int index
                    objectName: "ampOption:" + modelData.ip
                    rowIndex: ampOption.index
                    y: ampOption.index * overlay.rowHeight

                    readonly property string displayName: modelData.modelName !== "" ? modelData.modelName
                        : modelData.deviceName !== "" ? modelData.deviceName : modelData.ip
                    // A name that does not fit is written out on two lines
                    // while the row is highlighted.
                    readonly property bool expanded: nameLabel.truncated && overlay.cursor.currentIndex === ampOption.index

                    Rectangle {
                        objectName: "ampOptionDot"
                        x: 11
                        y: 19
                        width: 8
                        height: 8
                        radius: 4
                        color: ampOption.modelData.online ? overlay.colors.connected : overlay.colors.powerOff
                    }

                    FlyoutLabel {
                        id: nameLabel
                        objectName: "ampOptionName"
                        theme: overlay.theme
                        x: 27
                        boxY: 6.5
                        boxHeight: 17
                        width: 241
                        // Hidden by opacity: a hidden Text would stop
                        // reporting whether it is truncated.
                        opacity: ampOption.expanded ? 0 : 1
                        text: ampOption.displayName
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: overlay.colors.ink
                    }

                    FlyoutLabel {
                        objectName: "ampOptionFullName"
                        visible: ampOption.expanded
                        theme: overlay.theme
                        x: 27
                        boxY: 1
                        // Of the first of the two lines.
                        boxHeight: 14
                        width: 241
                        text: ampOption.displayName
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        lineHeightMode: Text.FixedHeight
                        lineHeight: 14
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        color: overlay.colors.ink
                    }

                    FlyoutLabel {
                        objectName: "ampOptionDetails"
                        theme: overlay.theme
                        x: 27
                        boxY: ampOption.expanded ? 30 : 24.5
                        boxHeight: 15
                        width: (ampOption.index === overlay.chosenRow ? 268 : 298) - 27
                        text: ampOption.modelData.ip
                            + (ampOption.modelData.online ? " · Connected" : " · Not responding")
                            + (ampOption.modelData.modelName !== "" ? "" : " · name unresolved")
                        font.pixelSize: 12
                        color: overlay.colors.secondary
                    }
                }
            }

            // One area for all rows: an amp update rebuilds the rows, and a
            // press must survive that.
            MouseArea {
                id: rowArea
                objectName: "ampListArea"
                x: 8
                width: 304
                height: flick.contentHeight
                hoverEnabled: true
                function rowAt(y) { return Math.floor(y / overlay.rowHeight); }
                onPositionChanged: mouse => overlay.cursor.pointerMoved(rowArea.rowAt(mouse.y), rowArea.mapToItem(null, mouse.x, mouse.y))
                onExited: overlay.cursor.pointerLeft(-1)
                onClicked: mouse => overlay.choose(rowArea.rowAt(mouse.y))
            }
        }

        ThinScrollBar {
            objectName: "ampListScrollBar"
            x: 311
            colors: overlay.colors
            target: flick
        }

        Rectangle {
            objectName: "ampListDivider"
            x: 8
            y: 138
            width: 304
            height: 1
            color: overlay.colors.divider
        }

        Row {
            id: noneOption
            objectName: "ampNoneRow"
            rowIndex: overlay.noneRow
            y: 142

            FlyoutLabel {
                theme: overlay.theme
                x: 11
                boxY: 6.5
                boxHeight: 17
                text: "None"
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: overlay.colors.ink
            }

            FlyoutLabel {
                theme: overlay.theme
                x: 11
                boxY: 24.5
                boxHeight: 15
                text: "Don't connect to any amplifier"
                font.pixelSize: 12
                color: overlay.colors.secondary
            }

            MouseArea {
                id: noneArea
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: mouse => overlay.cursor.pointerMoved(overlay.noneRow, noneArea.mapToItem(null, mouse.x, mouse.y))
                onExited: overlay.cursor.pointerLeft(-1)
                onClicked: overlay.choose(overlay.noneRow)
            }
        }
    }
}
