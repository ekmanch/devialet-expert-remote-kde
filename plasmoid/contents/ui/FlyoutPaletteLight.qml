// The Light theme: opaque white.
// Values: Foundations page of the design. Colours with alpha are #AARRGGBB.

import QtQuick

FlyoutPalette {
    id: colors

    isLight: true
    // Volume only: Mute and the play button stay amber.
    themeAccent: "#688aa8"

    // ---- Surface ----
    surfaceTop: "#ffffff"
    surfaceEnd: "#ffffff"
    menu: "#ffffff"
    shadowWide: "#30070914"
    shadowTight: "#22000000"

    // ---- Text and lines ----
    ink: "#191c20"
    secondary: "#505863"
    divider: "#e4e7ec"

    // ---- Status ----
    connected: "#30bd79"
    standby: "#858b94"
    starting: "#e6960e"
    spinnerTrack: "#38e6960e"

    // ---- Volume slider ----
    sliderFill: colors.accent
    sliderThumb: colors.accent
    sliderTrack: "#d7dfe9"

    // ---- Power button, on hover or focus ----
    powerOff: "#f21636"
    offHoverFill: "#ffeaee"
    offHoverRing: "#f21636"
    powerOn: "#009f47"
    onHoverFill: "#e4f9ed"
    onHoverRing: "#009f47"

    // ---- Controls ----
    controlHover: "#0c131825"
    menuHover: "#0c131825"
    mutePress: "#1f191c20"
    muteOn: "#f3a257"
    stepPress: "#24191c20"

    // ---- Settings view ----
    switchTrack: "#e4e7ec"
    switchOff: "#858b94"
    switchOn: "#505863"
    tabUnderline: "#383838"
    settingsAccent: "#f3a257"
    stepperValue: "#191c20"
}
