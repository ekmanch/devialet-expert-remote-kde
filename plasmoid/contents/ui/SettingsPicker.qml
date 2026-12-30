// A choice in the settings view: the current value and a chevron, and the list
// it opens. Its width is fixed, so the chevron stays put whatever is chosen.
//
// Shows "value" and only asks for a change, through chosen().

import QtQuick

FlyoutButton {
    id: picker

    // What is chosen, for screen readers.
    required property string name
    // SettingsMenu.options
    required property var options
    required property var value
    // The list's place, relative to the picker. By default 3 px below it, with
    // the right edges in line.
    property int menuWidth: 144
    property real menuX: picker.width - picker.menuWidth
    property real menuY: picker.height + 3
    property int visibleRows: picker.options.length
    // Shown for a value that is not among the options.
    property string fallbackLabel: ""

    readonly property alias listOpen: menu.visible
    readonly property var chosenOption: picker.options.find(option => option.value === picker.value)
    readonly property string label: picker.chosenOption?.label ?? picker.fallbackLabel
    // The chosen option's panel icon, "" for a list without icons.
    readonly property string panelIcon: picker.chosenOption?.panelIcon ?? ""

    signal chosen(var value)

    height: 27
    radius: picker.theme.radiusSm
    text: picker.name
    description: picker.label
    fill: picker.hovered ? Qt.tint(picker.colors.menuHover, picker.colors.controlHover) : picker.colors.menuHover

    onClicked: {
        if (menu.visible) menu.close();
        else menu.show(picker.visualFocus);
    }
    // Another tab, the main view or a closed flyout.
    onVisibleChanged: if (!picker.visible) menu.close()
    onAvailableChanged: if (!picker.available) menu.close()

    // As in the list, at half volume, but a little smaller.
    Loader {
        x: 10
        y: 6
        active: picker.panelIcon !== ""
        sourceComponent: PanelGlyph {
            objectName: "pickerPanelIcon"
            size: 15
            style: picker.panelIcon
            fraction: 0.5
            color: picker.colors.ink
        }
    }

    FlyoutLabel {
        objectName: "pickerLabel"
        theme: picker.theme
        x: picker.panelIcon !== "" ? 31 : 11
        boxY: 5
        boxHeight: 17
        width: chevron.x - 3 - x
        text: picker.label
        font.pixelSize: 13
        color: picker.colors.ink
    }

    LucideIcon {
        id: chevron
        objectName: "pickerChevron"
        x: picker.width - 20
        y: 7
        glyph: "chevron-down"
        size: 13
        color: picker.colors.ink
    }

    SettingsMenu {
        id: menu
        objectName: "settingsMenu"
        x: picker.menuX
        y: picker.menuY
        width: picker.menuWidth
        theme: picker.theme
        colors: picker.colors
        options: picker.options
        value: picker.value
        visibleRows: picker.visibleRows
        onClosed: if (menu.cursor.keyboard && picker.visible) picker.focusFromKeyboard()
        onChosen: value => {
            menu.close();
            picker.chosen(value);
        }
    }
}
