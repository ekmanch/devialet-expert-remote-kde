// The colour-token type for the four themes of the flyout and the volume OSD
// (Phase 20, "Precision").
//
// Token names and values are the "Theme" variables on the design's
// Foundations page (devialet-desktop.figcraft); FlyoutPaletteDark, -Light,
// -Glass and -Frosted only assign them. Each token is `required`, so a
// palette that forgets one fails at creation with a named error.
//
// Glass and Frosted are the same theme at 30 % and 60 % opacity. The alpha
// is part of surfaceTop / surfaceEnd: nothing scales it afterwards.

import QtQuick

QtObject {
    id: palette

    // True for Light only. Branch on it only where Light needs a different
    // mechanism, never to choose between two colours.
    required property bool isLight

    // ---- Accent ----
    // The theme's own accent. Not a variable of the design, which repeats the
    // colour in each token that uses it.
    required property color themeAccent
    // The user's, from the settings file (SettingsStore.accents). "" for none.
    property string customAccent: ""
    // What the tokens below are bound to where they show the accent.
    readonly property color accent: palette.customAccent !== "" ? palette.customAccent : palette.themeAccent

    // ---- Surface ----
    // Start of the flyout fill, alpha included.
    required property color surfaceTop
    // End of the fill, reached at 87 %. Differs from surfaceTop in Dark only.
    required property color surfaceEnd
    // The power options and the settings' drop-down lists. Opaque in every
    // theme.
    required property color menu
    // The two layers of the shadow around the flyout (FlyoutShadow.qml). No
    // variables of their own in the design: they are on its frames.
    required property color shadowWide
    required property color shadowTight

    // ---- Text and lines ----
    // Device name, readout, mute, steps, source, focus outline.
    required property color ink
    // dB, gear, idle power button, helper text.
    required property color secondary
    required property color divider

    // ---- Status ----
    // Ready dot only.
    required property color connected
    // Standby dot, and the hollow one without an amp.
    required property color standby
    // Dot, progress arc and "Powering on…".
    required property color starting
    required property color spinnerTrack

    // ---- Volume slider, and the OSD's bar ----
    required property color sliderFill
    required property color sliderThumb
    required property color sliderTrack

    // ---- Power button, on hover or focus ----
    // Icon while the amp is on (a click turns it off); also everything that
    // says the amp does not respond.
    required property color powerOff
    required property color offHoverFill
    required property color offHoverRing
    // Icon in standby (a click turns it on).
    required property color powerOn
    required property color onHoverFill
    required property color onHoverRing

    // ---- Controls ----
    // Mute and the steps.
    required property color controlHover
    // Device, gear, source row, menu rows.
    required property color menuHover
    required property color mutePress
    // Mute button while muted: icon, label and outline. The OSD's icon too.
    required property color muteOn
    required property color stepPress

    // ---- Settings view ----
    // Track of a switch, the same on and off.
    required property color switchTrack
    // Knob of a switch that is off, and of one that is on.
    required property color switchOff
    required property color switchOn
    // The line under the chosen tab.
    required property color tabUnderline
    // Play button.
    required property color settingsAccent
    // Stepper values: settingsAccent, but ink in Light. No variable of its
    // own in the design.
    required property color stepperValue
}
