// Text in the flyout: one line, elided, never rich text (device and source
// names come from the network).
//
// Placed by the design's line box: boxY and boxHeight are the text layer's y
// and line height in the design, and the font's own line is centred in it. Not
// by implicitHeight, which Qt rounds up to whole pixels.

import QtQuick
import QtQuick.Controls

Label {
    id: label

    required property Theme theme
    required property real boxY
    required property real boxHeight

    // The font's ascent + descent, in em. Figtree's.
    property real fontLine: 1.2

    y: Math.round(2 * label.boxY + label.boxHeight - label.font.pixelSize * label.fontLine) / 2
    font.family: label.theme.fontUi
    font.weight: Font.Medium
    textFormat: Text.PlainText
    wrapMode: Text.NoWrap
    maximumLineCount: 1
    elide: Text.ElideRight
}
