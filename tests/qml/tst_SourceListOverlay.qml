// QtTest geometry tests for the real SourceListOverlay.qml, run by
// scripts/test-qml.sh. Geometry only, no pixels: the offscreen platform the
// script uses renders effects blank, but item positions and sizes are exact
// there.
//
// The overlay is parented to a stand-in source row at the real one's place in
// the 320 x 243 flyout. The list fills the flyout above that row: six sources
// (the real amp's) fit without scrolling, a longer list scrolls, and the chosen source is in view when it opens, even as the last row
// (the real amp's AIR slot, index 14).

pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

TestCase {
    id: tc
    name: "SourceListOverlay"
    width: 320
    height: 243
    visible: true
    when: windowShown

    // The real amp's enabled sources (harness scenarios.SOURCE_TABLE).
    readonly property var sixSources: [
        { name: "Optical 1", index: 0, enabled: true, selected: false },
        { name: "UPnP", index: 1, enabled: true, selected: false },
        { name: "Roon Ready", index: 2, enabled: true, selected: false },
        { name: "AirPlay", index: 3, enabled: true, selected: false },
        { name: "Spotify", index: 4, enabled: true, selected: false },
        { name: "AIR", index: 14, enabled: true, selected: false }
    ]
    readonly property var threeSources: sixSources.slice(0, 3)
    readonly property var eightSources: sixSources.concat([
        { name: "Coaxial 1", index: 15, enabled: true, selected: false },
        { name: "Phono", index: 16, enabled: true, selected: false }
    ])

    Theme { id: testTheme }
    FlyoutPaletteDark { id: testColors }

    // Stand-in for the source row.
    Item {
        id: row
        x: 8
        y: 193
        width: 304
        height: 36
    }

    Component {
        id: overlayComponent
        SourceListOverlay {
            theme: testTheme
            colors: testColors
            enabledSources: tc.sixSources
            activeSourceIndex: 0
        }
    }
    Component { id: glyphComponent; SourceGlyph {} }
    SignalSpy { id: chosenSpy; signalName: "sourceChosen" }

    property var overlay: null

    function part(name) { return findChild(overlay.contentItem, name); }

    function openWith(sources, activeIndex, keyboard) {
        overlay = createTemporaryObject(overlayComponent, row, {
            enabledSources: sources,
            activeSourceIndex: activeIndex
        });
        verify(overlay, "overlay created");
        chosenSpy.clear();
        chosenSpy.target = overlay;
        overlay.show(keyboard === true);
        tryVerify(function () { return overlay.opened; }, 2000, "overlay opened");
        return part("sourceListFlick");
    }

    function cleanup() {
        chosenSpy.target = null;
        if (overlay) overlay.close();
        overlay = null;
    }

    function test_fills_the_flyout_above_the_row_data() {
        return [
            { tag: "three", sources: threeSources, scrolls: false },
            { tag: "six", sources: sixSources, scrolls: false },
            { tag: "eight", sources: eightSources, scrolls: true }
        ];
    }
    function test_fills_the_flyout_above_the_row(data) {
        const flick = openWith(data.sources, data.sources[0].index);
        compare(row.x + overlay.x, 0);
        compare(row.y + overlay.y, 0);
        compare(overlay.width, 320);
        compare(overlay.height, 182);
        compare(overlay.background, null, "on the flyout's own background");
        const inFlyout = item => { const p = item.mapToItem(tc, 0, 0); return [p.x, p.y, item.width, item.height].join(" "); };
        compare(inFlyout(flick), "0 8 320 168");
        data.sources.forEach((s, i) => compare(inFlyout(part("sourceOption:" + s.index)), "8 " + (8 + i * 28) + " 304 28", s.name));
        compare(flick.contentHeight > flick.height, data.scrolls);
        const bar = part("sourceListScrollBar");
        compare(bar.visible, data.scrolls);
        compare(findChild(bar, "scrollBarHandle").mapToItem(tc, 0, 0).x, 314);
        compare(flick.contentY, 0, "the first source is chosen, so the list is at the top");
    }

    function test_chosen_source_is_in_view_and_checked_data() {
        return eightSources.map(function (s) { return { tag: s.name, sourceIndex: s.index }; });
    }
    function test_chosen_source_is_in_view_and_checked(data) {
        const flick = openWith(eightSources, data.sourceIndex);
        const rowItem = part("sourceOption:" + data.sourceIndex);
        const top = rowItem.mapToItem(flick, 0, 0).y;
        verify(top >= 0 && top + rowItem.height <= flick.height, "row at " + top + " in a viewport of " + flick.height);
        verify(part("sourceOptionTick:" + data.sourceIndex).visible);
        compare(rowItem.color.a, 0, "the check alone marks it");
    }

    // Nothing is highlighted once the pointer is off the rows, wherever it left.
    function test_highlight_goes_with_the_pointer() {
        openWith(threeSources, 0);
        const last = part("sourceOption:2");
        const filled = () => threeSources.filter(s => part("sourceOption:" + s.index).color.a > 0).map(s => s.name);
        mouseMove(last, 20, 10);
        mouseMove(last, 22, 12);
        tryVerify(() => filled().join() === "Roon Ready");
        mouseMove(last, 22, 40);
        tryVerify(() => filled().length === 0);
        verify(part("sourceOptionTick:0").visible);
    }

    // The highlight follows the pointer, the check stays.
    function test_highlight_follows_the_pointer() {
        openWith(threeSources, 0);
        const second = part("sourceOption:1");
        mouseMove(second, 20, 10);
        mouseMove(second, 22, 12);
        tryVerify(() => Qt.colorEqual(second.color, testColors.menuHover));
        compare(part("sourceOption:0").color.a, 0);
        verify(part("sourceOptionTick:0").visible);
        verify(!part("sourceOptionTick:1").visible);
        mouseClick(second);
        compare(chosenSpy.count, 1);
        compare(chosenSpy.signalArguments[0][0], 1);
        compare(chosenSpy.signalArguments[0][1], "UPnP");
    }

    function test_keyboard_moves_scrolls_and_chooses() {
        const flick = openWith(eightSources, 0, true);
        verify(overlay.cursor.ringed(0), "opened with the ring on the chosen source");
        for (let i = 0; i < 9; ++i) keyClick(Qt.Key_Down);
        verify(overlay.cursor.ringed(7), "stops at the last row");
        compare(flick.contentY, flick.contentHeight - flick.height, "and shows it");
        keyClick(Qt.Key_Up);
        keyClick(Qt.Key_Return);
        compare(chosenSpy.count, 1);
        compare(chosenSpy.signalArguments[0][0], 15);
    }

    function test_glyph_by_name_data() {
        return [
            { tag: "Optical 2", kind: "optical" }, { tag: "UPnP", kind: "upnp" }, { tag: "Roon Ready", kind: "roon" },
            { tag: "AirPlay", kind: "airplay" }, { tag: "Spotify", kind: "spotify" }, { tag: "AIR", kind: "air" },
            { tag: "Phono", kind: "optical" }, { tag: "", kind: "optical" }
        ];
    }
    function test_glyph_by_name(data) {
        const glyph = createTemporaryObject(glyphComponent, tc, { sourceName: data.tag });
        compare(glyph.kind, data.kind);
    }
}
