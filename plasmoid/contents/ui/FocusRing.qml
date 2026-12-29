// The keyboard focus outline: 2 px in Ink. Outside a control it leaves a 2 px
// gap; in a list it runs along the row's inside edge.

import QtQuick

Rectangle {
    id: ring

    required property FlyoutPalette colors
    // Corner radius of the control the ring belongs to.
    property real controlRadius: 9
    property bool inside: false

    anchors.fill: parent
    anchors.margins: ring.inside ? 0 : -4
    radius: ring.controlRadius + (ring.inside ? 0 : 4)
    color: "transparent"
    border.width: 2
    border.color: ring.colors.ink
}
