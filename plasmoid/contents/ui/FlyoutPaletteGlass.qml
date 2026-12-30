// The Glass theme: a 30 % dark tint. Hard to read over a white window by
// design; Frosted is the same theme for that case.
// Values: Foundations page of the design. Colours with alpha are #AARRGGBB.

import QtQuick

FlyoutPalette {
    id: colors

    isLight: false
    themeAccent: "#f1cd9e"

    // ---- Surface ----
    surfaceTop: "#4c0d1017"
    surfaceEnd: "#4c0d1017"
    menu: "#282b31"
    shadowWide: "#4a070914"
    shadowTight: "#29000000"

    // ---- Text and lines ----
    ink: "#faf9f5"
    secondary: "#d6d8dd"
    divider: "#29f1f3fa"

    // ---- Status ----
    connected: "#8bd8b3"
    standby: "#b6b5b9"
    starting: "#ffcf80"
    spinnerTrack: "#38ffcf80"

    // ---- Volume slider ----
    sliderFill: colors.accent
    sliderThumb: "#fffdf9"
    sliderTrack: "#6bdce1ec"

    // ---- Power button, on hover or focus ----
    powerOff: "#ff958b"
    offHoverFill: "#1aff958b"
    offHoverRing: "#9eff958b"
    powerOn: "#90ebbc"
    onHoverFill: "#1a90ebbc"
    onHoverRing: "#9e90ebbc"

    // ---- Controls ----
    controlHover: "#10ffffff"
    menuHover: "#12ffffff"
    mutePress: "#1ffaf9f5"
    muteOn: colors.accent
    stepPress: "#24faf9f5"

    // ---- Settings view ----
    switchTrack: "#12ffffff"
    switchOff: "#858b94"
    switchOn: "#c2c6cc"
    tabUnderline: "#d6d8dd"
    settingsAccent: colors.accent
    stepperValue: colors.accent
}
