// Which palette the widget paints: the Theme setting resolved to one of
// four themes, Light, Dark, Glass and Frosted. Follow system picks Light or
// Dark only.
//
// Root-anchored in main.qml and forwarded (main.qml -> CompactRepresentation
// -> FlyoutPopup -> FlyoutContent, and CompactRepresentation -> VolumeToast),
// so that the OSD has the flyout's theme unless the settings file gives it
// one of its own (docs/DESIGN.md §6).

import QtQuick

QtObject {
    id: ts

    // SettingsStore.theme: "system" (default) | "light" | "dark" |
    // "glass" | "frosted". Any other value is treated like "dark".
    required property string mode

    // What the desktop's colour scheme says when mode is "system". Starts
    // true (dark) and changes only when a value arrives; main.qml binds it
    // to SystemScheme.dark (the XDG portal reader).
    property bool systemDark: true

    // SettingsStore.accents: the user's own accent for some of the themes.
    property var accents: ({})

    // SettingsStore.osdTheme: the OSD's own theme, "" to follow the flyout's.
    property string osdTheme: ""

    // SettingsStore.requestBlur: false leaves the blur to another effect. The
    // OSD goes by this alone, in every theme (docs/DESIGN.md §6).
    property bool requestBlur: true
    // Nothing shows through Light and Dark, so there is nothing to blur.
    readonly property bool flyoutBlur: ts.requestBlur && ts.flyoutPalette.surfaceTop.a < 1

    // Harness-only: when non-empty (any `mode` value), wins over `mode` and
    // `osdTheme`, so captures can pin a theme without writing KConfig. Set through
    // FlyoutContent.themeOverride (a Harness1.UiState key); the harness
    // clears it on teardown so it never outlives a run.
    property string harnessOverride: ""

    readonly property string effectiveMode: ts.harnessOverride !== "" ? ts.harnessOverride : ts.mode
    // "light" | "dark" | "glass" | "frosted"
    readonly property string resolvedTheme: {
        if (ts.effectiveMode === "system") return ts.systemDark ? "dark" : "light";
        return ts._flyoutPalettes[ts.effectiveMode] !== undefined ? ts.effectiveMode : "dark";
    }

    readonly property string resolvedOsdTheme:
        ts.osdTheme !== "" && ts.harnessOverride === "" ? ts.osdTheme : ts.resolvedTheme

    readonly property var _flyoutPalettes: ({ light: ts._light, dark: ts._dark, glass: ts._glass, frosted: ts._frosted })
    readonly property FlyoutPalette _light: FlyoutPaletteLight { customAccent: ts.accents.light ?? "" }
    readonly property FlyoutPalette _dark: FlyoutPaletteDark { customAccent: ts.accents.dark ?? "" }
    readonly property FlyoutPalette _glass: FlyoutPaletteGlass { customAccent: ts.accents.glass ?? "" }
    readonly property FlyoutPalette _frosted: FlyoutPaletteFrosted { customAccent: ts.accents.frosted ?? "" }

    // One journal line per change (and at startup), so the resolution can
    // be checked from `journalctl --user` without a debugger.
    // (The bindings settle during creation and would fire both change
    // handlers once before onCompleted; `_started` keeps it to one line.)
    property bool _started: false
    onEffectiveModeChanged: if (ts._started) ts.logState()
    onResolvedThemeChanged: if (ts._started) ts.logState()
    onResolvedOsdThemeChanged: if (ts._started) ts.logState()
    Component.onCompleted: {
        ts._started = true;
        ts.logState();
    }
    function logState() {
        console.log("[ThemeSettings] mode", ts.mode, "effective", ts.effectiveMode,
                    "systemDark", ts.systemDark, "resolvedTheme", ts.resolvedTheme,
                    "resolvedOsdTheme", ts.resolvedOsdTheme);
    }

    readonly property FlyoutPalette flyoutPalette: ts._flyoutPalettes[ts.resolvedTheme]
    readonly property FlyoutPalette osdPalette: ts._flyoutPalettes[ts.resolvedOsdTheme]
}
