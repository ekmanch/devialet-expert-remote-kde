// Which palettes the widget paints: the Theme setting resolved to one of
// four themes, Light, Dark, Glass and Frosted. Follow system picks Light or
// Dark only.
//
// Root-anchored in main.qml and forwarded (main.qml -> CompactRepresentation
// -> FlyoutPopup -> FlyoutContent, and CompactRepresentation -> VolumeToast),
// because the flyout and the OSD must never disagree about the theme
// (docs/DESIGN.md §3). The settings page cannot reach main.qml's root and
// resolves its own palette from the desktop's scheme (§6).

import QtQuick

QtObject {
    id: ts

    // Plasmoid.configuration.theme: "system" (default) | "light" | "dark" |
    // "glass" | "frosted". Any other value is treated like "dark".
    required property string mode

    // What the desktop's colour scheme says when mode is "system". Starts
    // true (dark) and changes only when a value arrives; main.qml binds it
    // to SystemScheme.dark (the XDG portal reader).
    property bool systemDark: true

    // Harness-only: when non-empty (any `mode` value), wins over `mode`, so
    // captures can pin a theme without writing KConfig. Set through
    // FlyoutContent.themeOverride (a Harness1.UiState key); the harness
    // clears it on teardown so it never outlives a run.
    property string harnessOverride: ""

    readonly property string effectiveMode: ts.harnessOverride !== "" ? ts.harnessOverride : ts.mode
    // "light" | "dark" | "glass" | "frosted"
    readonly property string resolvedTheme: {
        if (ts.effectiveMode === "system") return ts.systemDark ? "dark" : "light";
        return ts._flyoutPalettes[ts.effectiveMode] !== undefined ? ts.effectiveMode : "dark";
    }

    readonly property var _flyoutPalettes: ({ light: ts._light, dark: ts._dark, glass: ts._glass, frosted: ts._frosted })
    readonly property FlyoutPalette _light: FlyoutPaletteLight {}
    readonly property FlyoutPalette _dark: FlyoutPaletteDark {}
    readonly property FlyoutPalette _glass: FlyoutPaletteGlass {}
    readonly property FlyoutPalette _frosted: FlyoutPaletteFrosted {}
    readonly property ColorPalette _osdDark: DarkPalette {}
    readonly property ColorPalette _osdLight: LightPalette {}

    // One journal line per change (and at startup), so the resolution can
    // be checked from `journalctl --user` without a debugger.
    // (The bindings settle during creation and would fire both change
    // handlers once before onCompleted; `_started` keeps it to one line.)
    property bool _started: false
    onEffectiveModeChanged: if (ts._started) ts.logState()
    onResolvedThemeChanged: if (ts._started) ts.logState()
    Component.onCompleted: {
        ts._started = true;
        ts.logState();
    }
    function logState() {
        console.log("[ThemeSettings] mode", ts.mode, "effective", ts.effectiveMode,
                    "systemDark", ts.systemDark, "resolvedTheme", ts.resolvedTheme);
    }

    readonly property FlyoutPalette flyoutPalette: ts._flyoutPalettes[ts.resolvedTheme]
    // The OSD has only a light and a dark look; Glass and Frosted use the
    // dark one. Its own binding, so a setting for the OSD alone would be one
    // key and this line.
    readonly property ColorPalette osdPalette: ts.resolvedTheme === "light" ? ts._osdLight : ts._osdDark
}
