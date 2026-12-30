// QtTest for the panel icon (Phase 19, docs/DESIGN.md §8), run by
// scripts/test-qml.sh. Geometry and state only (offscreen paints Shapes
// and effects blank): the five states, which parts each state shows, the
// number's fixed reserved width, the glyph alone while the volume is not
// known, and the vertical-panel rule.

import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

// The icon sits beside the TestCase, not inside it: a TestCase is an
// invisible Item, so every child of it reports `visible: false`.
Item {
    id: root
    width: 300
    height: 80

    PanelIcon {
        id: icon
        glyphSize: 20
        floorDb: -45
        ceilingDb: -10
    }

    TestCase {
        id: tc
        name: "PanelIcon"
        when: windowShown

        readonly property var styles: ["dial", "level", "needle", "knob", "speaker"]

        function init() {
            icon.style = "dial";
            icon.showNumber = true;
            icon.vertical = false;
            icon.hasAmp = true;
            icon.powerState = "On";
            icon.muted = false;
            icon.volumeDb = -22;
            icon.fraction = 23 / 35;
            icon.floorDb = -45;
            icon.ceilingDb = -10;
        }

        function part(name) { return findChild(icon, name); }

        function test_state_data() {
            return [
                { tag: "normal", hasAmp: true, power: "On", muted: false, state: "normal" },
                { tag: "muted", hasAmp: true, power: "On", muted: true, state: "muted" },
                { tag: "off", hasAmp: true, power: "Off", muted: false, state: "off" },
                // Mute is not shown for an amp that is off or booting.
                { tag: "off, muted flag set", hasAmp: true, power: "Off", muted: true, state: "off" },
                { tag: "booting", hasAmp: true, power: "Booting", muted: false, state: "booting" },
                { tag: "booting, muted flag set", hasAmp: true, power: "Booting", muted: true, state: "booting" },
                { tag: "no amp", hasAmp: false, power: "Off", muted: false, state: "none" },
                // No amp wins over a stale PowerState.
                { tag: "no amp, stale On", hasAmp: false, power: "On", muted: true, state: "none" }
            ];
        }
        function test_state(data) {
            icon.hasAmp = data.hasAmp;
            icon.powerState = data.power;
            icon.muted = data.muted;
            compare(icon.glyphState, data.state);
        }

        // The level and the number only show while the volume is known.
        function test_level_and_number_follow_volume_known_data() {
            return [
                { tag: "normal", hasAmp: true, power: "On", known: true },
                { tag: "off", hasAmp: true, power: "Off", known: false },
                { tag: "booting", hasAmp: true, power: "Booting", known: false },
                { tag: "no amp", hasAmp: false, power: "Off", known: false }
            ];
        }
        function test_level_and_number_follow_volume_known(data) {
            icon.hasAmp = data.hasAmp;
            icon.powerState = data.power;
            compare(icon.volumeKnown, data.known);
            compare(icon.numberShown, data.known);
            compare(part("volumeNumber").visible, data.known);
            if (data.known)
                compare(part("number").text, "−22");
            icon.style = "dial";
            compare(part("arcLevel").visible, data.known);
            icon.style = "level";
            compare(part("levelFillPartial").visible, data.known);
        }

        function test_on_without_a_volume_yet_is_the_glyph_alone() {
            icon.volumeDb = undefined;
            compare(icon.glyphState, "normal");
            verify(!icon.volumeKnown);
            verify(!icon.numberShown);
            verify(!part("volumeNumber").visible);
            compare(icon.implicitWidth, icon.glyphSize);
        }

        function test_dial_parts() {
            icon.style = "dial";
            verify(part("arcTrack").visible);
            verify(part("dialHub").visible);
            verify(!part("levelRing").visible);
            verify(!part("dashedRing").visible);
            icon.powerState = "Off";
            verify(part("arcTrack").visible);
            verify(part("dialHub").visible);
            verify(!part("arcLevel").visible);
            fuzzyCompare(part("body").opacity, 0.35, 1e-9);
        }

        function test_level_parts() {
            icon.style = "level";
            verify(part("levelRing").visible);
            verify(!part("arcTrack").visible);
            verify(!part("dialHub").visible);
            // Floor: an empty ring. Ceiling: the whole disc.
            icon.fraction = 0;
            verify(!part("levelFillPartial").visible);
            verify(!part("levelFillFull").visible);
            icon.fraction = 1;
            verify(!part("levelFillPartial").visible);
            verify(part("levelFillFull").visible);
        }

        // Which parts each style paints with a known volume, and which are
        // left when the amp is off.
        function test_parts_of_each_style_data() {
            return [
                { tag: "dial", on: ["arcTrack", "arcLevel", "dialHub"], off: ["arcTrack", "dialHub"] },
                { tag: "level", on: ["levelRing", "levelFillPartial"], off: ["levelRing"] },
                { tag: "needle", on: ["arcTrack", "arcLevel", "needle"], off: ["arcTrack", "needle"] },
                { tag: "knob", on: ["arcTrack", "arcLevel", "knobDisc"], off: ["arcTrack", "knobDisc"] },
                { tag: "speaker", on: ["speaker"], off: ["speaker"] }
            ];
        }
        function test_parts_of_each_style(data) {
            const all = ["dashedRing", "arcTrack", "arcLevel", "dialHub", "needle", "knobDisc", "speaker",
                "levelRing", "levelFillFull", "levelFillPartial"];
            const shown = () => all.filter(name => part(name).visible).sort();
            icon.style = data.tag;
            compare(shown(), data.on.slice().sort());
            icon.powerState = "Off";
            compare(shown(), data.off.slice().sort());
            icon.powerState = "Booting";
            compare(shown(), data.off.slice().sort());
        }

        // Needle and notch point at the end of the level, and rest at the
        // floor while there is none.
        function test_needle_and_notch_point_at_the_end_of_the_level() {
            const glyph = part("glyph");
            for (const style of ["needle", "knob"]) {
                icon.style = style;
                icon.powerState = "On";
                for (const [fraction, angle] of [[0, 135], [0.5, 270], [1, 405]]) {
                    icon.fraction = fraction;
                    compare(glyph.pointerAngle, angle);
                }
                icon.powerState = "Off";
                compare(glyph.pointerAngle, 135);
                icon.powerState = "Booting";
                compare(glyph.pointerAngle, 135);
            }
            // At half volume the tips are straight above the center.
            icon.powerState = "On";
            icon.fraction = 0.5;
            fuzzyCompare(glyph.pointerX(5.2, 0), 10, 1e-9);
            fuzzyCompare(glyph.pointerY(5.2, 0), (12 - 5.2) * 20 / 24, 1e-9);
        }

        // In whole and half dB from -50 to -20, as the design's steps.
        function test_speaker_waves_data() {
            return [
                { tag: "at the floor", db: -50, waves: 0 }, { tag: "just above it", db: -49.5, waves: 1 },
                { tag: "17 %", db: -45, waves: 1 }, { tag: "below a third", db: -40.5, waves: 1 },
                { tag: "a third", db: -40, waves: 2 }, { tag: "below two thirds", db: -30.5, waves: 2 },
                { tag: "two thirds", db: -30, waves: 3 }, { tag: "at the ceiling", db: -20, waves: 3 }
            ];
        }
        function test_speaker_waves(data) {
            const glyph = part("glyph");
            icon.style = "speaker";
            // As VolumeSettings.fractionFor().
            icon.fraction = (data.db + 50) / 30;
            const alphas = () => [1, 2, 3].map(wave => glyph.waveColor(wave).a.toFixed(2)).join(" ");
            const lit = [1, 2, 3].map(wave => wave <= data.waves ? "1.00" : "0.32").join(" ");
            compare(alphas(), lit);
            icon.muted = true;
            compare(alphas(), lit);
            icon.muted = false;
            icon.powerState = "Off";
            compare(alphas(), "1.00 1.00 1.00");
        }

        // Smaller than the design's drawing, around the same center.
        function test_speaker_is_drawn_smaller() {
            const speaker = part("speaker");
            for (const size of [18, 20, 22]) {
                icon.glyphSize = size;
                fuzzyCompare(speaker.width, 0.92 * size, 1e-9);
                fuzzyCompare(speaker.height, 0.92 * size, 1e-9);
                fuzzyCompare(speaker.x + speaker.width / 2, size / 2, 1e-9);
                fuzzyCompare(speaker.y + speaker.height / 2, size / 2, 1e-9);
            }
            icon.glyphSize = 20;
        }

        // Dial and Level fade their level alone; the others fade as one
        // picture, under a slash at full strength.
        function test_muted_fade_data() {
            return [
                { tag: "dial", level: 0.28, whole: 1 }, { tag: "level", level: 0.28, whole: 1 },
                { tag: "needle", level: 1, whole: 0.44 }, { tag: "knob", level: 1, whole: 0.44 },
                { tag: "speaker", level: 1, whole: 0.44 }
            ];
        }
        function test_muted_fade(data) {
            const glyph = part("glyph");
            icon.style = data.tag;
            compare(glyph.levelOpacity, 1);
            icon.muted = true;
            fuzzyCompare(glyph.levelOpacity, data.level, 1e-9);
            const effect = findChild(glyph, "mutedBody");
            fuzzyCompare(effect.opacity, data.whole, 1e-9);
            compare(part("slash").opacity, 1);
        }

        // No amp is the same dashed ring for every style.
        function test_no_amp_is_the_dashed_ring_for_every_style() {
            icon.hasAmp = false;
            for (const style of tc.styles) {
                icon.style = style;
                verify(part("dashedRing").visible);
                verify(!part("arcTrack").visible);
                verify(!part("dialHub").visible);
                verify(!part("levelRing").visible);
                verify(!part("needle").visible);
                verify(!part("knobDisc").visible);
                verify(!part("speaker").visible);
            }
        }

        function test_muted_slash_and_cutout() {
            verify(!part("slash").visible);
            verify(!part("mutedCutout").active);
            verify(part("body").visible);
            icon.muted = true;
            verify(part("slash").visible);
            verify(part("mutedCutout").active);
            // Painted through the cut-out instead.
            verify(!part("body").visible);
            fuzzyCompare(part("volumeNumber").opacity, 0.4, 1e-9);
            icon.muted = false;
            verify(!part("mutedCutout").active);
            verify(part("body").visible);
            fuzzyCompare(part("volumeNumber").opacity, 1.0, 1e-9);
        }

        function test_booting_without_animation_is_steady() {
            icon.powerState = "Booting";
            icon.animate = false;
            fuzzyCompare(part("body").opacity, 0.6, 1e-9);
            icon.animate = true;
        }

        // The reserved width: nothing beside the icon moves while a number
        // is shown (normal, muted), whatever the volume or the style.
        function test_width_is_fixed_while_a_number_is_shown() {
            const width = icon.implicitWidth;
            verify(width > icon.glyphSize);
            for (const db of [-45, -22.5, -10, -9, 0]) {
                icon.volumeDb = db;
                compare(icon.implicitWidth, width);
            }
            icon.muted = true;
            compare(icon.implicitWidth, width);
            icon.style = "level";
            compare(icon.implicitWidth, width);
            icon.muted = false;
            compare(icon.implicitWidth, width);
        }

        // The reserved width is one number's, so it only holds for the others
        // while every digit is equally wide. Manrope's default digits are not;
        // its tabular ones are.
        function test_every_number_fits_its_reserved_width_data() {
            return [
                { tag: "20 px glyph", glyphSize: 20 },
                { tag: "22 px glyph", glyphSize: 22 },
                { tag: "32 px glyph", glyphSize: 32 }
            ];
        }
        function test_every_number_fits_its_reserved_width(data) {
            const number = part("number");
            icon.glyphSize = data.glyphSize;
            compare(number.font.family, "Manrope");
            compare(part("unit").font.family, "Figtree");
            const widths = {};
            for (let db = -96; db <= 0; db++) {
                icon.volumeDb = db;
                const length = number.text.length;
                if (widths[length] === undefined)
                    widths[length] = number.implicitWidth;
                fuzzyCompare(number.implicitWidth, widths[length], 0.1, number.text);
                if (db >= icon.floorDb && db <= icon.ceilingDb)
                    verify(part("volumeNumber").naturalWidth <= part("volumeNumber").implicitWidth, number.text);
            }
            icon.glyphSize = 20;
        }

        // No known volume: the number is removed and the icon collapses to
        // the glyph alone, in every style.
        function test_collapses_to_the_glyph_without_a_known_volume_data() {
            return [
                { tag: "off", hasAmp: true, power: "Off" },
                { tag: "booting", hasAmp: true, power: "Booting" },
                { tag: "no amp", hasAmp: false, power: "Off" }
            ];
        }
        function test_collapses_to_the_glyph_without_a_known_volume(data) {
            const numbered = icon.implicitWidth;
            for (const style of tc.styles) {
                icon.style = style;
                icon.hasAmp = true;
                icon.powerState = "On";
                compare(icon.implicitWidth, numbered);
                icon.hasAmp = data.hasAmp;
                icon.powerState = data.power;
                verify(!icon.numberShown);
                verify(!part("volumeNumber").visible);
                compare(icon.implicitWidth, icon.glyphSize);
            }
            // The reserved width is back, unchanged, with the number.
            icon.hasAmp = true;
            icon.powerState = "On";
            verify(icon.numberShown);
            compare(icon.implicitWidth, numbered);
        }

        function test_reserve_fits_the_wider_range_end() {
            compare(icon.reserveText, "−45");
            const width = icon.implicitWidth;
            icon.volumeDb = -45;
            verify(part("number").implicitWidth + part("unit").implicitWidth < part("volumeNumber").implicitWidth + 1);
            icon.floorDb = -9;
            icon.ceilingDb = 0;
            compare(icon.reserveText, "−9");
            verify(icon.implicitWidth < width);
            icon.floorDb = -96;
            compare(icon.reserveText, "−96");
            compare(icon.implicitWidth, width);
        }

        function test_number_off_leaves_the_glyph_alone() {
            icon.showNumber = false;
            verify(!icon.numberShown);
            verify(!part("volumeNumber").visible);
            compare(icon.implicitWidth, icon.glyphSize);
            compare(icon.implicitHeight, icon.glyphSize);
        }

        // Always hidden on a vertical panel, whatever the setting.
        function test_vertical_panel_never_shows_the_number() {
            icon.vertical = true;
            icon.showNumber = true;
            verify(!icon.numberShown);
            verify(!part("volumeNumber").visible);
            compare(icon.implicitWidth, icon.glyphSize);
        }

        function test_number_format_data() {
            return [
                { tag: "-22", db: -22, text: "−22" },
                { tag: "-22.4", db: -22.4, text: "−22" },
                { tag: "-9", db: -9, text: "−9" },
                { tag: "0", db: 0, text: "0" },
                { tag: "-0.4 rounds to 0", db: -0.4, text: "0" },
                { tag: "-96", db: -96, text: "−96" }
            ];
        }
        function test_number_format(data) {
            compare(part("volumeNumber").format(data.db), data.text);
        }

        function test_scales_with_the_glyph() {
            icon.glyphSize = 20;
            compare(icon.gap, 6);
            compare(part("volumeNumber").fontPixelSize, 14);
            compare(part("glyph").width, 20);
            icon.glyphSize = 32;
            compare(part("glyph").width, 32);
            compare(icon.implicitHeight, 32);
            icon.glyphSize = 20;
        }
    }
}
