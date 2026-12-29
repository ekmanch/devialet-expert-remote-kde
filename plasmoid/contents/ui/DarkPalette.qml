// The dark palette of the OSD. See ColorPalette.qml for what each token is
// for.

import QtQuick

ColorPalette {
    isLight: false

    // ---- Surfaces and controls ----
    surface: "#181818"
    surface3: "#1e1e1e"

    // ---- Accent (the original flyout mockup's :root) ----
    copperBright: "#e3a06a"
    copperDim: "#8a5c39"

    // ---- Text ----
    text: "#f2f0ec"
    textDim: "#9a9a9f"
    textFaint: "#5c5c60"

    // OSD toast (VolumeToast.qml) background: a fixed translucent graphite
    // gradient with alpha 0.94. Dark keeps this pair rather than the v2
    // mockups' flat #121212 at 0.96 / opaque.
    osdGradientTop: Qt.rgba(23 / 255, 23 / 255, 26 / 255, 0.94)
    osdGradientBottom: Qt.rgba(18 / 255, 18 / 255, 20 / 255, 0.94)

    // ---- Controls ----
    accentFill: "#c17f4e"
    cardShadow: "transparent"                      // no control shadows in dark
    controlBorder: Qt.rgba(1, 1, 1, 0.08)
    // Unused in dark (flat text); the flat colours.
    readoutGradientStart: "#e3a06a"
    readoutGradientEnd: "#e3a06a"
    readoutGlow: "transparent"
    // Gold text is unused in dark (flat copperBright); mutedFill = textFaint.
    goldTextStart: "#e3a06a"
    goldTextMid: "#e3a06a"
    goldTextEnd: "#e3a06a"
    mutedFill: "#5c5c60"
}
