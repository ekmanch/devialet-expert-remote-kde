// The flyout's shadow, drawn by KWin outside the window (docs/DESIGN.md §9), and
// its request for blur (§6).
//
// Only this file and OsdShadow.qml need the C++ plugin (shadow-plugin/).
// FlyoutPopup.qml loads it through a Loader, so without the plugin only the
// shadow and the blur are missing: don't use this type, or import the module, anywhere else.

import QtQuick
import com.ekmanch.devialetremote

WindowShadow {
    id: shadow

    required property FlyoutPalette colors

    // The two drop shadows on every "Flyout ›" and "Settings ›" frame of the
    // design, bottom one first.
    layers: [
        { y: 12, blur: 25, color: shadow.colors.shadowWide },
        { y: 2, blur: 6, color: shadow.colors.shadowTight }
    ]
}
