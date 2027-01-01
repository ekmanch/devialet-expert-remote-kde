// Base of every button in the flyout: a filled shape, the keyboard focus
// outline, and Enter as well as Space.
//
// An Item around the button rather than a button itself: icon and label are
// children of this Item, which is never disabled, so nothing in them can
// react to that on top of the design's opacity. "available" switches only the
// button inside.
//
// From bottom to top: the fill, the owner's icon and label, the button. The
// button has to be above the text: Qt's text items take the hover even
// without a link, and a button under them loses its own.
//
// The button is the Templates type, so no desktop style paints under it.

import QtQuick
import QtQuick.Templates as T

Item {
    id: root

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    property bool available: true
    // For screen readers; a visible label is the owner's own child.
    property string text: ""
    property string description: ""
    property real radius: root.theme.radiusControl
    property color fill: "transparent"
    // 1 px line inside the edge; transparent = none.
    property color ring: "transparent"
    // Focus outline along the inside edge instead of outside.
    property bool focusInside: false
    property bool autoRepeat: false
    // False: Tab passes it by. Mouse and screen readers still reach it.
    property bool tabStop: true
    // A toggle, for screen readers. "checked" is the owner's state: a click
    // only asks for a change, through clicked().
    property bool checkable: false
    property bool checked: false

    readonly property alias hovered: button.hovered
    readonly property alias down: button.down
    // Focused by the keyboard, not by a click.
    readonly property alias visualFocus: button.visualFocus

    signal clicked()

    function focusFromKeyboard() {
        button.forceActiveFocus(Qt.TabFocusReason);
        // A closing Popup has already handed the focus back, for a reason of
        // its own that shows no outline.
        button.focusReason = Qt.TabFocusReason;
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.fill
        border.width: root.ring.a > 0 ? 1 : 0
        border.color: root.ring
    }

    T.AbstractButton {
        id: button
        objectName: "button"
        z: 1
        anchors.fill: parent
        enabled: root.available
        activeFocusOnTab: root.tabStop
        // By default a platform setting decides this.
        hoverEnabled: true
        text: root.text
        autoRepeat: root.autoRepeat
        autoRepeatDelay: 300
        autoRepeatInterval: 100
        checkable: root.checkable
        checked: root.checked
        Accessible.name: root.text
        Accessible.description: root.description
        onClicked: {
            root.clicked();
            // Qt has flipped it by itself; follow the owner's state again,
            // also when the command did not go out.
            button.checked = Qt.binding(() => root.checked);
        }

        // Holding the key repeats only where holding the mouse button does.
        function keyClick(event) {
            if (!event.isAutoRepeat || button.autoRepeat) button.click();
        }
        Keys.onReturnPressed: event => button.keyClick(event)
        Keys.onEnterPressed: event => button.keyClick(event)

        FocusRing {
            objectName: "focusRing"
            colors: root.colors
            controlRadius: root.radius
            inside: root.focusInside
            visible: button.visualFocus
        }
    }
}
