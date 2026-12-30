// QtTest for what the volume OSD shows (VolumeToastCard.qml), run by
// scripts/test-qml.sh. Its window is a PlasmaCore.Dialog and needs a real
// compositor.

import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

TestCase {
    id: tc
    name: "VolumeToast"
    when: windowShown
    width: 400
    height: 200

    Theme { id: testTheme }
    ThemeSettings { id: settings; mode: "dark" }
    VolumeToastCard {
        id: card
        width: implicitWidth
        height: implicitHeight
        theme: testTheme
        colors: settings.flyoutPalette
        volumeDb: -40
        fraction: 0.25
        muted: false
    }

    readonly property Item icon: findChild(card, "osdIcon")
    readonly property Item level: findChild(card, "osdLevel")
    readonly property Item track: findChild(card, "osdTrack")
    readonly property Item fill: findChild(card, "osdFill")
    readonly property Item volume: findChild(card, "osdVolume")
    readonly property Item unit: findChild(card, "osdUnit")

    function init() {
        settings.mode = "dark";
        settings.accents = {};
        show(-40, 0.25, false);
    }
    function show(db, fraction, muted) {
        card.volumeDb = db;
        card.fraction = fraction;
        card.muted = muted;
    }

    function test_size_in_every_theme_data() {
        return ["light", "dark", "glass", "frosted"].map(t => ({ tag: t }));
    }
    function test_size_in_every_theme(data) {
        settings.mode = data.tag;
        compare([card.width, card.height], [320, 40]);
        compare(testTheme.radiusOsd, card.height / 2);
        compare([level.x, level.width], [56, 153]);
        // As thick as the slider, and centred in the card.
        compare(track.height, data.tag === "light" ? 3 : 4);
        compare(level.y + track.y + track.height / 2, 20);
        compare(icon.y + icon.height / 2, 20);
    }

    function test_icon_data() {
        return [
            { tag: "floor", fraction: 0, muted: false, glyph: "volume" },
            { tag: "one step up", fraction: 0.01, muted: false, glyph: "volume-1" },
            { tag: "half", fraction: 0.5, muted: false, glyph: "volume-1" },
            { tag: "above half", fraction: 0.51, muted: false, glyph: "volume-2" },
            { tag: "ceiling", fraction: 1, muted: false, glyph: "volume-2" },
            { tag: "muted", fraction: 0.8, muted: true, glyph: "volume-x-osd" },
            { tag: "muted at the floor", fraction: 0, muted: true, glyph: "volume-x-osd" }
        ];
    }
    function test_icon(data) {
        show(-40, data.fraction, data.muted);
        compare(icon.glyph, data.glyph);
        compare(icon.color, data.muted ? card.colors.muteOn : card.colors.ink);
    }

    function test_muting_keeps_the_volume_and_dims_the_bar() {
        show(-32.5, 0.4, true);
        compare(volume.text, "−32.5");
        compare(volume.color, card.colors.ink);
        fuzzyCompare(level.opacity, 0.48, 0.001);
        fuzzyCompare(fill.width, 0.4 * 153, 0.01);
        show(-32.5, 0.4, false);
        compare(volume.text, "−32.5");
        compare(level.opacity, 1);
    }

    // Where the last digit ends and everything else is, for any content.
    function test_nothing_moves() {
        const places = () => [icon.x, icon.y, icon.width, level.x, level.y, track.y, track.width,
            volume.x, volume.y, volume.width, volume.height, volume.horizontalAlignment, unit.x, unit.y, unit.width];
        const expected = places();
        for (const db of [-96, -50, -40, -11.5, -9.5, 0, undefined]) {
            for (const muted of [false, true]) {
                show(db, db === undefined ? 0 : (db + 96) / 96, muted);
                compare(places(), expected, db + " " + muted);
                verify(volume.contentWidth <= volume.width, db + " is " + volume.contentWidth + " wide");
            }
        }
    }

    function test_the_bar_and_mute_take_the_custom_accent() {
        show(-40, 0.25, true);
        settings.accents = { dark: "#7688c8" };
        compare(fill.color, "#7688c8");
        compare(icon.color, "#7688c8");
        settings.mode = "light";
        settings.accents = { light: "#7688c8" };
        compare(fill.color, "#7688c8");
        compare(icon.color, "#f3a257");
    }
}
