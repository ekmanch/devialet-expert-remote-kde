// Turns side-scrolling into single steps, for the settings tabs: one per mouse
// notch, one per touchpad swipe however far it goes.
//
// +1 is to the right, as the desktop's own scroll direction has it.

import QtQuick

QtObject {
    id: root

    signal step(int direction)

    // angleDelta of one mouse notch.
    readonly property int notch: 120
    // Pixels a swipe must cover, so that a slanted scroll does nothing.
    readonly property int swipe: 40

    property real travelled: 0
    // This swipe has made its step.
    property bool spent: false

    // The three values of a WheelEvent. Only a touchpad has scroll phases.
    function scroll(angleDelta, pixelDelta, phase) {
        const touchpad = phase !== Qt.NoScrollPhase;
        if (phase === Qt.ScrollBegin || phase === Qt.ScrollEnd) root.reset();
        if (Math.abs(angleDelta.x) <= Math.abs(angleDelta.y)) return;
        root._pause.restart();
        if (touchpad && root.spent) return;

        const moved = touchpad ? -pixelDelta.x : -angleDelta.x;
        const needed = touchpad ? root.swipe : root.notch;
        if (root.travelled * moved < 0) root.travelled = 0;
        root.travelled += moved;
        while (Math.abs(root.travelled) >= needed) {
            const direction = Math.sign(root.travelled);
            root.travelled -= direction * needed;
            root.step(direction);
            if (touchpad) {
                root.spent = true;
                return;
            }
        }
    }

    function reset() {
        root.travelled = 0;
        root.spent = false;
    }

    // In case the end of a swipe is never reported.
    readonly property Timer _pause: Timer {
        interval: 300
        onTriggered: root.reset()
    }
}
