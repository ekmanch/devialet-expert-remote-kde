// Which row of an open list is highlighted, and by what.
//
// The pointer and the keyboard move the same row, so there is only ever one:
// under the pointer it is filled, under the keyboard it has the focus ring.
// The chosen row (the one with the check) is the owner's business.

import QtQuick

QtObject {
    id: cursor

    property int count: 0
    // -1 = no row.
    property int currentIndex: -1
    property bool keyboard: false
    // Scene position of the pointer when last seen, to tell a moving pointer
    // from a list that opens or scrolls under a resting one. Null until it is
    // seen for the first time after opening.
    property var lastPointer: null

    signal activated(int index)
    // The keyboard moved to this row; the owner scrolls it into view.
    signal keyboardMoved(int index)

    function filled(index) { return !cursor.keyboard && index === cursor.currentIndex; }
    function ringed(index) { return cursor.keyboard && index === cursor.currentIndex; }

    function reset(index, keyboard) {
        cursor.keyboard = keyboard;
        cursor.currentIndex = index;
        cursor.lastPointer = null;
    }

    function pointerMoved(index, scenePoint) {
        const last = cursor.lastPointer;
        cursor.lastPointer = scenePoint;
        if (last === null || (last.x === scenePoint.x && last.y === scenePoint.y)) return;
        cursor.keyboard = false;
        cursor.currentIndex = index;
    }

    // No row is highlighted then: falling back to the chosen one made the
    // highlight jump across the list, to a row its check already marks.
    function pointerLeft() {
        if (!cursor.keyboard) cursor.currentIndex = -1;
    }

    function moveTo(index) {
        if (cursor.count === 0) return;
        cursor.keyboard = true;
        cursor.currentIndex = Math.max(0, Math.min(cursor.count - 1, index));
        cursor.keyboardMoved(cursor.currentIndex);
    }

    function handleKey(event) {
        const none = cursor.currentIndex < 0;
        switch (event.key) {
        case Qt.Key_Down:
        case Qt.Key_Tab:
            cursor.moveTo(none ? 0 : cursor.currentIndex + 1);
            break;
        case Qt.Key_Up:
        case Qt.Key_Backtab:
            cursor.moveTo(none ? cursor.count - 1 : cursor.currentIndex - 1);
            break;
        case Qt.Key_Home:
            cursor.moveTo(0);
            break;
        case Qt.Key_End:
            cursor.moveTo(cursor.count - 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!event.isAutoRepeat && !none) cursor.activated(cursor.currentIndex);
            break;
        default:
            return;
        }
        event.accepted = true;
    }
}
