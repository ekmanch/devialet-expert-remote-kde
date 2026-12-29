// The volume number beside the panel glyph (docs/DESIGN.md §8; tray icon
// mockup v8 `.dv-num` :102-104 and widget() :342-350): whole dB in Manrope
// with tabular digits, and a small "dB" in Figtree at 0.7 em and 60 %, like
// the flyout's readout. Only ever a number: while the volume is not known
// PanelIcon hides it.
//
// `reserveText` fixes the width at that number's plus the unit (the mockup's
// RESERVE, :340), so nothing beside the number moves when its length
// changes; the text is left-aligned inside it. Empty sizes to the text.

pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property real volumeDb: 0
    // Mockup `.dv-num.faded`.
    property bool muted: false
    property color color: "black"
    property int fontPixelSize: 14
    property string reserveText: ""

    readonly property Theme theme: Theme {}

    // "−22" for -22.4: U+2212 and the rounded magnitude (mockup fmt(),
    // :339). The sign comes from the rounded value, so -0.4 is "0".
    function format(db) {
        const rounded = Math.round(db);
        return (rounded < 0 ? "−" : "") + Math.abs(rounded);
    }

    // `.u{margin-left:1px}`.
    readonly property int unitGap: 1
    readonly property real reservedWidth: Math.ceil(reserve.advanceWidth + root.unitGap + unit.implicitWidth)
    readonly property real naturalWidth: number.implicitWidth + root.unitGap + unit.implicitWidth

    implicitWidth: root.reserveText !== "" ? root.reservedWidth : Math.ceil(root.naturalWidth)
    implicitHeight: number.implicitHeight
    opacity: root.muted ? 0.4 : 1.0

    // Stands for every number of its length: the digits are equally wide.
    TextMetrics {
        id: reserve
        font: number.font
        text: root.reserveText
    }

    Text {
        id: number
        objectName: "number"
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.format(root.volumeDb)
        textFormat: Text.PlainText
        font.family: root.theme.fontVolume
        font.pixelSize: root.fontPixelSize
        font.features: root.theme.tabularDigits
        color: root.color
    }

    // On the number's baseline through an anchor: both are fonts whose
    // metrics never change at runtime, so the Qt.AlignBaseline rule
    // (docs/DESIGN.md §5) does not apply.
    Text {
        id: unit
        objectName: "unit"
        anchors.left: number.right
        anchors.leftMargin: root.unitGap
        anchors.baseline: number.baseline
        text: "dB"
        textFormat: Text.PlainText
        font.family: root.theme.fontUi
        font.pixelSize: Math.round(root.fontPixelSize * 0.7)
        color: root.color
        opacity: 0.6
    }
}
