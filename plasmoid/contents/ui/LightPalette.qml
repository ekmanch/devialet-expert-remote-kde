// The light palette of the OSD toast (ThemeSettings.osdPalette). Values
// from the flyout mockup v22 (`body[data-mode="light"]` :61-84 and
// `body[data-theme="gold"]` :95-107) unless noted. Pure white surfaces,
// near-black text, gold accents; see ColorPalette.qml for each token.
//
// The OSD mockup still lists the older dim/faint text (#6e6a64 / #a29d95);
// the owner chose the darker pair below.

import QtQuick

ColorPalette {
    isLight: true

    // ---- Surfaces and controls ----
    surface: "#ffffff"                             // --surface
    surface3: "#ece9e4"                            // --surface-3 (slider/bar track)

    // ---- Accent (gold) ----
    copperBright: "#9c6d20"                        // --copper-bright
    copperDim: "#e2c88f"                           // --copper-dim / --active-border

    // ---- Text ----
    text: "#1c1a17"
    // Darkened in mockup v21 (v22 :69-73) so they stay legible over a
    // translucent, blurred backdrop.
    textDim: "#3f3a33"
    textFaint: "#524c45"

    // ---- OSD toast (opaque white in light) ----
    osdGradientTop: "#ffffff"
    osdGradientBottom: "#ffffff"

    // ---- Controls ----
    accentFill: "#e2b865"                          // --accent-fill (flat gold)
    cardShadow: Qt.rgba(20 / 255, 16 / 255, 10 / 255, 0.10)      // --card-shadow
    controlBorder: Qt.rgba(28 / 255, 24 / 255, 18 / 255, 0.10)   // --btn-border (v22 :76)

    // ---- Gradient text ----
    readoutGradientStart: "#dca136"                              // .vol-value (v22 :111)
    readoutGradientEnd: "#f3cf7c"
    readoutGlow: Qt.rgba(199 / 255, 154 / 255, 46 / 255, 0.35)   // text-shadow 0 0 14px (v22 :115)

    // ---- OSD toast (OSD mockup v4 :104-105) ----
    goldTextStart: "#a8710b"                                     // --gold-text, stops 0 / 55 % / 100 %
    goldTextMid: "#d99a1f"
    goldTextEnd: "#efc36a"
    mutedFill: "#d8d3cb"                                         // --muted-fill
}
