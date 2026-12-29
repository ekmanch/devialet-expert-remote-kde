// The 3 px scroll bar of the flyout's lists. Takes no room from the rows; the
// area that takes the mouse is wider than the bar.
//
// Not a QtQuick.Controls ScrollBar: attached to a Flickable, that one sets its
// own position and cannot sit outside the rows.

import QtQuick

Item {
    id: bar

    required property FlyoutPalette colors
    required property Flickable target

    width: 9
    height: bar.target.height
    visible: bar.target.contentHeight > bar.target.height

    Rectangle {
        objectName: "scrollBarHandle"
        x: 3
        y: bar.target.visibleArea.yPosition * bar.height
        width: 3
        height: bar.target.visibleArea.heightRatio * bar.height
        radius: 1.5
        color: bar.colors.sliderTrack
    }

    MouseArea {
        anchors.fill: parent
        preventStealing: true

        // Centres the bar on the pointer.
        function follow(y) {
            const longest = bar.target.contentHeight - bar.target.height;
            const wanted = y / bar.height * bar.target.contentHeight - bar.target.height / 2;
            bar.target.contentY = Math.max(0, Math.min(longest, wanted));
        }
        onPressed: mouse => follow(mouse.y)
        onPositionChanged: mouse => follow(mouse.y)
    }
}
