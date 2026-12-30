// One bundled Lucide icon (contents/icons/lucide/, ISC licence, source copies
// and licence text in assets/icons/lucide/), painted in one flat `color`.
//
// The files are Lucide's own with the design's stroke width written in: 1.75
// on the 24 grid, 2 for plus, minus, check and circle-alert. Where the design
// uses an icon in more than one weight there is a second file: check-light is
// 1.75, power-bold is 2, minus-bold and plus-bold (the small ones in the
// settings) are 3. arrow-up-right is 1.25, for its one place, at 18 px. The
// OSD's speakers (volume, volume-1, volume-2, volume-x-osd) are 1.8.
//
// Not a Kirigami.Icon: in plasmashell that one looks a file's name up in the
// icon theme first, so a theme with a "settings" icon of its own (Tela) put
// that in place of ours (docs/DESIGN.md §6). IconImage paints the file it is
// given. Its `name`, which would look in the theme, is never set.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Controls.impl as Impl

Item {
    id: icon

    // File name without the extension, e.g. "chevron-down".
    required property string glyph
    property int size: 17
    property color color

    implicitWidth: icon.size
    implicitHeight: icon.size

    Impl.IconImage {
        objectName: "lucideImage"
        // The design centres many icons on half pixels; without this they
        // would be blurred at 100 % scale.
        x: Math.round(icon.x * Screen.devicePixelRatio) / Screen.devicePixelRatio - icon.x
        y: Math.round(icon.y * Screen.devicePixelRatio) / Screen.devicePixelRatio - icon.y
        width: icon.size
        height: icon.size
        sourceSize: Qt.size(icon.size, icon.size)
        source: Qt.resolvedUrl("../icons/lucide/" + icon.glyph + ".svg")
        color: icon.color
    }
}
