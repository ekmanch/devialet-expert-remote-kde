// Fonts, sizes, radii and the volume icon map. No colours: those are in
// FlyoutPalette.qml (flyout) and ColorPalette.qml (OSD, settings window)
// and their instances. Plain QtObject, not `pragma Singleton` (this
// KPackage has no qmldir module); it holds nothing that needs syncing, so
// each file that needs it instantiates its own `Theme {}` (docs/DESIGN.md
// §3).
//
// Font files live in contents/fonts/ (assets/fonts/ is outside the
// KPackage payload) and load via
// `FontLoader { source: Qt.resolvedUrl("../fonts/...") }`, the same
// convention as org.kde.plasma.advanced-weather-widget. Every weight file
// of a family reports the same `font.family` with a distinct
// `font.weight`, so `font.family: theme.fontDisplay; font.weight:
// Font.DemiBold` selects the matching static face through Qt's normal
// weight matching.
import QtQuick

QtObject {
    id: theme

    // ---- Volume-level icon selection ----
    // Breakpoints match the Audio Devices applet's AudioIcon::forVolume()
    // (plasma-pa's src/audioicon.cpp): muted or percent<=0 -> mute, <=25 ->
    // low, <=75 -> medium, else high. Its overdrive tiers above 100 % have
    // no meaning here: volumeFraction is clamped to 0..1. Used by
    // VolumeToast.qml.
    readonly property var volumeIconSources: ({
        high: Qt.resolvedUrl("../icons/audio-volume-icons/volume-high.svg"),
        medium: Qt.resolvedUrl("../icons/audio-volume-icons/volume-medium.svg"),
        low: Qt.resolvedUrl("../icons/audio-volume-icons/volume-low.svg"),
        mute: Qt.resolvedUrl("../icons/audio-volume-icons/volume-mute.svg")
    })
    function volumeIconKindForFraction(fraction) {
        const percent = fraction * 100;
        if (percent <= 0) return "mute";
        if (percent <= 25) return "low";
        if (percent <= 75) return "medium";
        return "high";
    }

    // ---- Fonts ----
    // One file per weight in use. Fixed-weight files, not the variable ones
    // Google Fonts also offers: with those Qt ignored font.weight and
    // painted everything at their thinnest weight (docs/DESIGN.md §6).
    // Flyout: Figtree, and Manrope for the volume readout.
    readonly property FontLoader _ftRegular: FontLoader { source: Qt.resolvedUrl("../fonts/figtree_regular.ttf") }
    readonly property FontLoader _ftMedium: FontLoader { source: Qt.resolvedUrl("../fonts/figtree_medium.ttf") }
    readonly property FontLoader _ftSemibold: FontLoader { source: Qt.resolvedUrl("../fonts/figtree_semibold.ttf") }
    readonly property FontLoader _mrRegular: FontLoader { source: Qt.resolvedUrl("../fonts/manrope_regular.ttf") }
    // OSD, settings window and panel number: Space Grotesk, JetBrains Mono.
    readonly property FontLoader _sgSemibold: FontLoader { source: Qt.resolvedUrl("../fonts/space_grotesk_semibold.ttf") }
    readonly property FontLoader _sgBold: FontLoader { source: Qt.resolvedUrl("../fonts/space_grotesk_bold.ttf") }
    readonly property FontLoader _jbRegular: FontLoader { source: Qt.resolvedUrl("../fonts/jetbrains_mono_regular.ttf") }
    readonly property FontLoader _jbMedium: FontLoader { source: Qt.resolvedUrl("../fonts/jetbrains_mono_medium.ttf") }
    readonly property FontLoader _jbSemibold: FontLoader { source: Qt.resolvedUrl("../fonts/jetbrains_mono_semibold.ttf") }

    // Family names, available once a weight of each family has loaded.
    // "" (Qt's default UI font) while loading, rather than blank text.
    readonly property string fontUi: theme._ftRegular.status === FontLoader.Ready ? theme._ftRegular.font.family : ""
    // The flyout's volume readout only.
    readonly property string fontVolume: theme._mrRegular.status === FontLoader.Ready ? theme._mrRegular.font.family : ""
    // For `font.features` on every volume number: all digits equally wide.
    readonly property var tabularDigits: ({ "tnum": 1 })
    readonly property string fontDisplay: theme._sgSemibold.status === FontLoader.Ready ? theme._sgSemibold.font.family : ""
    readonly property string fontMono: theme._jbRegular.status === FontLoader.Ready ? theme._jbRegular.font.family : ""

    // ---- Spacing/sizing constants reused across the restyle ----
    // The flyout's fixed size in every state.
    readonly property int panelWidth: 320
    readonly property int panelHeight: 243
    readonly property int radiusLg: 16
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
