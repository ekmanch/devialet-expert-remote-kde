// The Dark theme: opaque, the only one with a gradient (FlyoutSurface.qml).
// Values: Foundations page of the design. Colours with alpha are #AARRGGBB.

import QtQuick

FlyoutPalette {
    id: colors

    isLight: false
    themeAccent: "#f1cd9e"

    // ---- Surface ----
    surfaceTop: "#2c3037"
    surfaceEnd: "#202227"
    menu: "#282b31"
    shadowWide: "#4a070914"
    shadowTight: "#29000000"

    // ---- Text and lines ----
    ink: "#faf9f5"
    secondary: "#c2c6cc"
    divider: "#41444a"

    // ---- Status ----
    connected: "#8bd8b3"
    standby: "#b6b5b9"
    starting: "#ffcf80"
    spinnerTrack: "#38ffcf80"

    // ---- Volume slider ----
    sliderFill: colors.accent
    sliderThumb: "#fffdf9"
    sliderTrack: "#7c828b"

    // ---- Power button, on hover or focus ----
    powerOff: "#ff958b"
    offHoverFill: "#1aff958b"
    offHoverRing: "#9eff958b"
    powerOn: "#90ebbc"
    onHoverFill: "#1a90ebbc"
    onHoverRing: "#9e90ebbc"

    // ---- Controls ----
    controlHover: "#10ffffff"
    menuHover: "#393d44"
    mutePress: "#1ffaf9f5"
    muteOn: colors.accent
    stepPress: "#24faf9f5"

    // ---- Settings view ----
    switchTrack: "#41444a"
    switchOff: "#858b94"
    switchOn: "#c2c6cc"
    tabUnderline: "#c2c6cc"
    settingsAccent: colors.accent
    stepperValue: colors.accent
}
