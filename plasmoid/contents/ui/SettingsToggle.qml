// A switch in the settings view. The track never changes; the knob is small and
// on the left when off, larger and on the right when on.
//
// Shows "checked" and only asks for a change, through clicked().

import QtQuick

FlyoutButton {
    id: toggle

    // False while the flyout is hidden or Plasma's animations are off.
    required property bool animate

    width: 36
    height: 21
    radius: 10.5
    opacity: toggle.available ? 1.0 : toggle.theme.unavailableOpacity
    checkable: true
    fill: toggle.colors.switchTrack

    Rectangle {
        id: knob
        objectName: "knob"

        readonly property int duration: toggle.animate ? 130 : 0
        property real centre: toggle.checked ? 25.5 : 10.5
        property real size: toggle.checked ? 15 : 12
        Behavior on centre { NumberAnimation { duration: knob.duration; easing.type: Easing.InOutQuad } }
        Behavior on size { NumberAnimation { duration: knob.duration; easing.type: Easing.InOutQuad } }
        Behavior on color { ColorAnimation { duration: knob.duration } }

        x: knob.centre - knob.size / 2
        y: (toggle.height - knob.size) / 2
        width: knob.size
        height: knob.size
        radius: knob.size / 2
        color: toggle.checked ? toggle.colors.switchOn : toggle.colors.switchOff
    }
}
