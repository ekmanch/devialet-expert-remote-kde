// The colour-token type for the volume OSD and the settings window. The
// flyout uses FlyoutPalette.qml; what only the settings window needs goes
// away with it (Phase 20.5.0).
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
    required property color divider

    // ---- Accent ----
    required property color copper
    required property color copperBright
    required property color copperDim

    // ---- Text ----
    required property color text
    required property color textDim
    required property color textFaint

    // ---- Status ----
    required property color dangerBright

    // ---- OSD toast background (alpha baked in) ----
    required property color osdGradientTop
    required property color osdGradientBottom

    // ---- Controls ----
    // Fill of the toast's bar and the settings slider (dark: copper; light:
    // flat #e2b865, not light `copper`).
    required property color accentFill
    // Card shadow under controls; transparent in dark, which has none.
    required property color cardShadow
    // Resting border of the toast's icon box and the settings controls.
    // Dark: same value as `divider`.
    required property color controlBorder

    // ---- Light-theme gradient text (GradientText.qml) ----
    // Left -> right sweep of the toast's dB value, and its glow. Light only;
    // dark paints it flat (copperBright) and carries that in both stops.
    required property color readoutGradientStart
    required property color readoutGradientEnd
    required property color readoutGlow

    // ---- Light OSD toast ----
    // The three-stop sweep of the toast's "Muted" word (`--gold-text`; the
    // settings page headings use the same one). Light only.
    required property color goldTextStart
    required property color goldTextMid
    required property color goldTextEnd
    // Fill of the toast bar while muted.
    required property color mutedFill

    // ---- Settings page (ConfigGeneral.qml) ----
    // Light values are the configDialog mockup's (v30).
    // Sound-theme dropdown list: card and row hover.
    required property color listBackground
    required property color listHover
    // Value text inside controls (slider percent, dB stepper value).
    required property color controlValueText
    // Brand mark (BrandMark.qml): ring sweep, the ring's inside, disk sweep.
    // 145 degree sweeps in light, one flat colour per shape in dark.
    required property color brandRingStart
    required property color brandRingMid
    required property color brandRingEnd
    required property color brandRingInner
    required property color brandDiskStart
    required property color brandDiskMid
    required property color brandDiskEnd
    // Switch (SettingsSwitch.qml): off track, border, knob per state, knob
    // shadow, and the "on" track (left -> right sweep in light).
    required property color switchOff
    required property color switchBorder
    required property color switchKnobOff
    required property color switchKnobOn
    required property color switchKnobShadow
    required property color switchOnStart
    required property color switchOnMid
    required property color switchOnEnd
    // Selected segment (SegmentedControl.qml): fill, 1 px outline (light
    // only), label.
    required property color segmentActiveFill
    required property color segmentActiveBorder
    required property color segmentActiveText
}
