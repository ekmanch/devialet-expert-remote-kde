// One bundled Lucide icon (contents/icons/lucide/, ISC licence, source copies
// and licence text in assets/icons/lucide/), painted in one flat `color`.
//
// The files are Lucide's own with the design's stroke width written in: 1.75
// on the 24 grid, 2 for plus, minus and check.

import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    id: icon

    // File name without the extension, e.g. "chevron-down".
    required property string glyph
    property real size: 17

    implicitWidth: icon.size
    implicitHeight: icon.size
    // Without this Kirigami paints 17 px as the 16 px standard size.
    roundToIconSize: false
    isMask: true
    source: Qt.resolvedUrl("../icons/lucide/" + icon.glyph + ".svg")
}
