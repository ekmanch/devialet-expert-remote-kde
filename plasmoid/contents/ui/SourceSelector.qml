// The flyout's source row: cable icon, "Source", the current source's name and
// a chevron. The list it opens is SourceListOverlay.qml, a Popup that
// FlyoutContent parents to this row and opens and closes itself
// (docs/DESIGN.md §3).
//
// The name is right-aligned in a fixed box and elided, so its length moves
// nothing. Without a source to show there is a dash and no chevron.

pragma ComponentBehavior: Bound

import QtQuick

FlyoutButton {
    id: sourceSelector
    objectName: "sourceRow"

    // FlyoutContent.ampState: none | offline | booting | standby | on. The
    // row opens only while the amp is on (known-gotchas #10); the last-known
    // name stays shown, dimmed, in standby and during a boot.
    required property string ampState
    // Raw array of {name, index, enabled, selected} objects - see
    // FlyoutContent's unwrapSources()/fetchSourcesFresh() for how this stays
    // fresh.
    required property var sources
    required property int activeSourceIndex
    required property string activeSourceName
    required property bool listOpen

    // Filtered here (this component owns the source model), handed to
    // SourceListOverlay by the owner.
    readonly property var enabledSources: sourceSelector.sources.filter(function (s) { return s.enabled; })
    readonly property bool interactive: sourceSelector.ampState === "on" && sourceSelector.enabledSources.length > 0

    // "" = nothing to show.
    readonly property string displayName: {
        if (sourceSelector.ampState === "none" || sourceSelector.ampState === "offline") return "";
        if (sourceSelector.activeSourceName !== "") return sourceSelector.activeSourceName;
        for (let i = 0; i < sourceSelector.enabledSources.length; i++) {
            if (sourceSelector.enabledSources[i].index === sourceSelector.activeSourceIndex) return sourceSelector.enabledSources[i].name;
        }
        return "";
    }

    width: 304
    height: 36
    available: sourceSelector.interactive
    opacity: sourceSelector.interactive ? 1.0 : sourceSelector.theme.unavailableOpacity
    text: "Source"
    description: sourceSelector.displayName
    fill: sourceSelector.hovered || sourceSelector.listOpen ? sourceSelector.colors.menuHover : "transparent"

    LucideIcon {
        objectName: "sourceIcon"
        x: 12
        y: 9.5
        glyph: "cable"
        size: 17
        color: sourceSelector.colors.ink
    }

    FlyoutLabel {
        objectName: "sourceTitle"
        theme: sourceSelector.theme
        x: 38
        boxY: 9
        boxHeight: 18
        text: "Source"
        font.pixelSize: 14
        color: sourceSelector.colors.ink
    }

    FlyoutLabel {
        objectName: "sourceRowName"
        theme: sourceSelector.theme
        x: 98
        boxY: 9
        boxHeight: 18
        width: (sourceSelector.displayName !== "" ? 270 : 292) - 98
        horizontalAlignment: Text.AlignRight
        text: sourceSelector.displayName !== "" ? sourceSelector.displayName : "—"
        font.pixelSize: 14
        color: sourceSelector.colors.ink
    }

    LucideIcon {
        objectName: "sourceCaret"
        visible: sourceSelector.displayName !== ""
        x: 279
        y: 11.5
        glyph: "chevron-down"
        size: 13
        color: sourceSelector.colors.ink
    }
}
