// The source list. It fills the flyout above the source row
// (SourceSelector.qml), on the theme's own background: FlyoutContent hides
// what it covers while it is open, so this Popup paints no background of its
// own. The row stays in place under it and closes it again.
//
// Six sources are visible, more scroll.
//
// Not a ComboBox popup - see docs/DESIGN.md §3. No wheel handler on purpose:
// every source switch sends the startup volume (known-gotchas #5).
//
// Inputs "enabledSources" (already filtered by SourceSelector) and
// "activeSourceIndex"; outputs the Popup's own closed signal and
// sourceChosen(index, name). The owner (FlyoutContent) parents this Popup to
// the source row, drives show()/close() off its own sourceListOpen state and
// never binds "visible" (a closePolicy dismissal calls close() imperatively
// and would break such a binding).

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Popup {
    id: overlay
    objectName: "sourceListOverlay"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    // Array of {name, index, enabled, selected} - enabled ones only.
    required property var enabledSources
    required property int activeSourceIndex

    signal sourceChosen(int index, string name)

    readonly property int rowHeight: 28

    // From the source row (8, 193) to 0, 0 in the flyout, down to the divider.
    x: -8
    y: -193
    width: overlay.theme.panelWidth
    height: 182
    padding: 0

    modal: false
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

    // What it covers disappears at once, so the list appears at once.
    enter: null
    exit: null
    background: null

    readonly property int chosenRow: {
        for (let i = 0; i < overlay.enabledSources.length; ++i) {
            if (overlay.enabledSources[i].index === overlay.activeSourceIndex) return i;
        }
        return -1;
    }

    readonly property ListCursor cursor: ListCursor {
        count: overlay.enabledSources.length
        onActivated: index => overlay.choose(index)
        onKeyboardMoved: index => overlay.reveal(index)
    }

    // Opens with the chosen source in view, and the focus ring on it when
    // opened by keyboard.
    function show(keyboard) {
        overlay.cursor.reset(keyboard ? Math.max(0, overlay.chosenRow) : -1, keyboard);
        flick.contentY = 0;
        overlay.open();
        overlay.reveal(overlay.chosenRow);
    }

    // Scrolls just far enough that the row is fully visible.
    function reveal(row) {
        if (row < 0) return;
        const top = row * overlay.rowHeight;
        const lowest = Math.max(0, flick.contentHeight - flick.height);
        flick.contentY = Math.min(lowest, Math.max(top + overlay.rowHeight - flick.height, Math.min(flick.contentY, top)));
    }

    // Bounds-checked against the model this component owns.
    function choose(row) {
        if (row < 0 || row >= overlay.enabledSources.length) return;
        const chosen = overlay.enabledSources[row];
        overlay.sourceChosen(chosen.index, chosen.name);
    }

    contentItem: FocusScope {
        focus: true
        Keys.onPressed: event => overlay.cursor.handleKey(event)

        // Unreachable through the row (disabled without enabled sources) but
        // kept so a programmatic open never shows a bare flyout.
        FlyoutLabel {
            objectName: "sourceListEmpty"
            visible: overlay.enabledSources.length === 0
            theme: overlay.theme
            boxY: 83
            boxHeight: 18
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "No sources"
            font.pixelSize: 14
            color: overlay.colors.secondary
        }

        Flickable {
            id: flick
            objectName: "sourceListFlick"
            y: 8
            width: parent.width
            height: 6 * overlay.rowHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: overlay.enabledSources.length * overlay.rowHeight

            Repeater {
                model: overlay.enabledSources

                delegate: Rectangle {
                    id: sourceOption
                    required property var modelData
                    required property int index
                    objectName: "sourceOption:" + modelData.index

                    x: 8
                    y: sourceOption.index * overlay.rowHeight
                    width: 304
                    height: overlay.rowHeight
                    radius: overlay.theme.radiusControl
                    color: overlay.cursor.filled(sourceOption.index) ? overlay.colors.menuHover : "transparent"

                    SourceGlyph {
                        objectName: "sourceOptionGlyph:" + sourceOption.modelData.index
                        x: 12
                        y: 5.5
                        size: 17
                        sourceName: sourceOption.modelData.name
                        color: overlay.colors.ink
                    }

                    FlyoutLabel {
                        objectName: "sourceOptionName:" + sourceOption.modelData.index
                        theme: overlay.theme
                        x: 38
                        boxY: 5
                        boxHeight: 18
                        // Up to the check, or to the row's own margin.
                        width: (sourceOptionTick.visible ? sourceOptionTick.x - 6 : sourceOption.width - 6) - x
                        text: sourceOption.modelData.name
                        font.pixelSize: 14
                        color: overlay.colors.ink
                    }

                    LucideIcon {
                        id: sourceOptionTick
                        objectName: "sourceOptionTick:" + sourceOption.modelData.index
                        x: 276
                        y: 5.5
                        glyph: "check-light"
                        size: 17
                        color: overlay.colors.ink
                        visible: sourceOption.modelData.index === overlay.activeSourceIndex
                    }

                    FocusRing {
                        colors: overlay.colors
                        inside: true
                        controlRadius: sourceOption.radius
                        visible: overlay.cursor.ringed(sourceOption.index)
                    }
                }
            }

            // One area for all rows: a source update rebuilds the rows, and a
            // press must survive that.
            MouseArea {
                id: rowArea
                objectName: "sourceListArea"
                x: 8
                width: 304
                height: flick.contentHeight
                hoverEnabled: true

                function rowAt(y) { return Math.floor(y / overlay.rowHeight); }
                onPositionChanged: mouse => overlay.cursor.pointerMoved(rowArea.rowAt(mouse.y), rowArea.mapToItem(null, mouse.x, mouse.y))
                onExited: overlay.cursor.pointerLeft()
                onClicked: mouse => overlay.choose(rowArea.rowAt(mouse.y))
            }
        }

        ThinScrollBar {
            objectName: "sourceListScrollBar"
            x: 311
            y: flick.y
            colors: overlay.colors
            target: flick
        }
    }
}
