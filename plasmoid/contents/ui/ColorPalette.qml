// The colour-token type for the volume OSD. The flyout uses
// FlyoutPalette.qml.
//
// DarkPalette.qml and LightPalette.qml are instances that only assign
// values. Each token is `required`, so a palette that forgets one fails at
// creation with a named error instead of silently painting black.
//
// Consumers declare `required property ColorPalette colors`, so qmllint
// can check token names against this type. Not named Palette/palette:
// QtQuick already exports a `Palette` type and every Item has a built-in
// `palette` property.

import QtQuick

QtObject {
    id: cp

    // True for LightPalette. Branch on this only where the two themes need
    // different mechanisms (a gradient or effect against a flat fill),
    // never to choose between two colours.
    required property bool isLight

    // ---- Surfaces and controls ----
    required property color surface
    required property color surface3

    // ---- Accent ----
    required property color copperBright
    required property color copperDim

    // ---- Text ----
    required property color text
    required property color textDim
    required property color textFaint

    // ---- OSD toast background (alpha baked in) ----
    required property color osdGradientTop
    required property color osdGradientBottom

    // ---- Controls ----
    // Fill of the toast's bar.
    required property color accentFill
    // Card shadow under controls; transparent in dark, which has none.
    required property color cardShadow
    // Resting border of the toast's icon box.
    required property color controlBorder

    // ---- Light-theme gradient text (GradientText.qml) ----
    // Left -> right sweep of the toast's dB value, and its glow. Light only;
    // dark paints it flat (copperBright) and carries that in both stops.
    required property color readoutGradientStart
    required property color readoutGradientEnd
    required property color readoutGlow

    // ---- Light OSD toast ----
    // The three-stop sweep of the toast's "Muted" word (`--gold-text`).
    // Light only.
    required property color goldTextStart
    required property color goldTextMid
    required property color goldTextEnd
    // Fill of the toast bar while muted.
    required property color mutedFill
}
