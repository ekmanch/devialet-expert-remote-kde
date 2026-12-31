// The volume OSD's shadow, drawn by KWin outside the window like the flyout's
// (FlyoutShadow.qml, docs/DESIGN.md §9), and its request for blur (§6).
// VolumeToast.qml loads it through a Loader, so without the C++ plugin only
// these two are missing.

import com.ekmanch.devialetremote

WindowShadow {
    // The two drop shadows on every "Volume OSD ›" frame of the design, the
    // same in all four themes.
    layers: [
        { y: 5, blur: 16, color: "#44000000" },
        { y: 1, blur: 5, color: "#11000000" }
    ]
}
