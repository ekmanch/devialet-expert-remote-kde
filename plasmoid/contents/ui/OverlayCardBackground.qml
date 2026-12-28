// The floating-card background shared by AmpListOverlay.qml and
// SourceListOverlay.qml: the opaque menu colour in every theme, a 1 px
// divider border, radius 12 and the design's menu shadow (0 8 22 #00000044).
//
// Kirigami.ShadowedRectangle is what qqc2-desktop-style's own Popup.qml
// uses for its background, so this adds no new dependency class. The shadow
// is drawn outside the item's own bounds by design: the Popup's Overlay
// parent doesn't clip, and both cards sit 16 px inside the flyout.

import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.ShadowedRectangle {
    id: card

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors

    radius: card.theme.radiusOverlay
    color: card.colors.menu
    border.width: 1
    border.color: card.colors.divider
    shadow.size: 22
    shadow.yOffset: 8
    shadow.xOffset: 0
    shadow.color: "#44000000"
}
