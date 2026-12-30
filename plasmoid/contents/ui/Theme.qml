// Fonts, sizes, radii and opacities. No colours: those are in
// FlyoutPalette.qml and its instances. Plain QtObject, not `pragma Singleton` (this
// KPackage has no qmldir module); it holds nothing that needs syncing, so
// each file that needs it instantiates its own `Theme {}` (docs/DESIGN.md
// §3).
//
// Font files live in contents/fonts/ (assets/fonts/ is outside the
// KPackage payload) and load via
// `FontLoader { source: Qt.resolvedUrl("../fonts/...") }`, the same
// convention as org.kde.plasma.advanced-weather-widget. Every weight file
// of a family reports the same `font.family` with a distinct
// `font.weight`, so `font.family: theme.fontUi; font.weight:
// Font.DemiBold` selects the matching static face through Qt's normal
// weight matching.
import QtQuick

QtObject {
    id: theme

    // ---- Fonts ----
    // One file per weight in use. Fixed-weight files, not the variable ones
    // Google Fonts also offers: with those Qt ignored font.weight and
    // painted everything at their thinnest weight (docs/DESIGN.md §6).
    // Figtree, and Manrope for the volume number in the flyout, the OSD and
    // the panel.
    readonly property FontLoader _ftRegular: FontLoader { source: Qt.resolvedUrl("../fonts/figtree_regular.ttf") }
    readonly property FontLoader _ftMedium: FontLoader { source: Qt.resolvedUrl("../fonts/figtree_medium.ttf") }
    readonly property FontLoader _ftSemibold: FontLoader { source: Qt.resolvedUrl("../fonts/figtree_semibold.ttf") }
    readonly property FontLoader _mrRegular: FontLoader { source: Qt.resolvedUrl("../fonts/manrope_regular.ttf") }

    // Family names, available once a weight of each family has loaded.
    // "" (Qt's default UI font) while loading, rather than blank text.
    readonly property string fontUi: theme._ftRegular.status === FontLoader.Ready ? theme._ftRegular.font.family : ""
    // The volume numbers.
    readonly property string fontVolume: theme._mrRegular.status === FontLoader.Ready ? theme._mrRegular.font.family : ""
    // For `font.features` on every volume number: all digits equally wide.
    readonly property var tabularDigits: ({ "tnum": 1 })

    // ---- Spacing/sizing constants reused across the restyle ----
    // The flyout's fixed size in every state.
    readonly property int panelWidth: 320
    readonly property int panelHeight: 243
    readonly property int radiusLg: 16
    // The volume OSD: round ends, at its height of 40.
    readonly property int radiusOsd: 20
    // The flyout's buttons, and the rows of its lists and power options.
    readonly property int radiusControl: 9
    readonly property int radiusSm: 8

    // ---- Opacities of the flyout's design ----
    // A control that cannot be used right now. The volume row has its own.
    readonly property real unavailableOpacity: 0.48
    // The name in a menu row under the pointer (not in the amplifier and
    // source list, which fill the flyout).
    readonly property real hoveredTextOpacity: 0.85

    // ---- Overlay cards ----
    // PowerMenu.qml. Not Kirigami.Units.cornerRadius, which has nothing to do with these
    // self-drawn cards.
    readonly property int radiusOverlay: 12
}
