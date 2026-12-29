// The card behind the power options: the opaque menu
// colour in every theme, radius 12 and the design's menu shadow
// (0 8 22 #00000044). No outline in any theme.
//
// Kirigami.ShadowedRectangle is what qqc2-desktop-style's own Popup.qml uses
// for its background, so this adds no new dependency class. The shadow is
// drawn outside the item's own bounds: the Popup's Overlay parent doesn't
// clip, and the flyout window cuts it off at its edge.

import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.ShadowedRectangle {
    id: card

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors

    radius: card.theme.radiusOverlay
    color: card.colors.menu
    // Kirigami fades its shadow faster than the design's blur: 28 here is
    // the closest match to the design's 22 (compared on Light).
    shadow.size: 28
    shadow.yOffset: 8
    shadow.xOffset: 0
    shadow.color: "#44000000"
}
