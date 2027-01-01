// QtTest for the real FlyoutContent.qml: what each amp state shows, allows and
// sends, run by scripts/test-qml.sh. Geometry and state only, no pixels (see
// tst_SourceListOverlay.qml).
//
// The commands are read off runCtl(), which is replaced by a recorder, so
// nothing is started. The daemon's pushes are set as the properties they end up
// in.

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

TestCase {
    id: tc
    name: "Flyout"
    width: 320
    height: 243
    // A TestCase is hidden by default, and so would the flyout in it be.
    visible: true
    when: windowShown

    readonly property var amps: [["192.0.2.1", "Devialet Expert 140 Pro", true], ["192.0.2.2", "Devialet Expert 220 Pro", false],
        ["192.0.2.3", "Devialet Expert 1000 Pro Dual Mono · Listening Room", true], ["192.0.2.4", "Devialet · Library", true],
        ["192.0.2.5", "", true]].map(a => ({ ip: a[0], deviceName: a[1], modelName: a[1], online: a[2] }))
    readonly property var sources: ["Optical 1", "UPnP", "Roon Ready"].map((n, i) => ({ name: n, index: i, enabled: true, selected: i === 0 }))

    SoundThemes { id: soundThemes }
    VolumeSettings {
        id: settings
        floorDb: -50; hardLimitDb: -20; stepDb: 1; startupVolumeDb: -40
        chimeEnabled: false; chimeSourceMode: "follow"; chimePinnedTheme: ""; chimeSoundFile: ""
        chimePinnedThemePath: ""; soundThemes: soundThemes
    }
    PendingAmpState { id: pending }
    ThemeSettings { id: themes; mode: "dark" }
    SettingsStore { id: store; location: StandardPaths.writableLocation(StandardPaths.TempLocation) + "/flyout.conf" }

    Component {
        id: flyoutComponent
        FlyoutContent {
            property var sent: []
            width: implicitWidth
            height: implicitHeight
            pendingAmpState: pending
            volumeSettings: settings
            themeSettings: themes
            settingsStore: store
            // Never the real one (see fakesystemctl.sh).
            daemonAutostart.systemctl: "sh " + String(Qt.resolvedUrl("fakesystemctl.sh")).replace("file://", "")
            function runCtl(args) { sent = sent.concat([args]); }
            function beginPowerOnBoot() { sent = sent.concat(["BeginPowerOnBoot"]); }
        }
    }

    // FlyoutPopup.qml has the same one: it closes the flyout's window.
    Shortcut {
        id: windowEscape
        property int count: 0
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: if (!tc.flyout.stepBack()) windowEscape.count += 1
    }

    property var flyout: null

    function init() {
        themes.mode = "dark";
        flyout = createTemporaryObject(flyoutComponent, tc, { plasmoidItem: null });
        verify(flyout);
        // The fake daemon's first reply lands here, not over the test's state.
        wait(150);
        flyout.popupVisible = true;
        setAmp("On", true);
    }

    function setAmp(powerState, online) {
        flyout.lastPowerChangeAtMs = 0;
        flyout.deviceName = "Devialet Expert 140 Pro";
        flyout.ampIp = "192.0.2.1";
        flyout.online = online;
        flyout.powerState = powerState;
        flyout.power = powerState !== "Off";
        flyout.sources = tc.sources;
        flyout.activeSourceIndex = 0;
        flyout.activeSourceName = "Optical 1";
        flyout.knownAmps = tc.amps;
        pending.ampIp = "192.0.2.1";
        pending.muted = false;
        pending.volumeDb = -40;
        flyout.sent = [];
    }
    function setNoAmp() {
        setAmp("Off", false);
        flyout.ampIp = "";
        flyout.deviceName = "";
        pending.ampIp = "";
        pending.volumeDb = undefined;
    }

    function part(name) { return findChild(flyout, name); }
    function place(item) {
        const p = item.mapToItem(flyout, 0, 0);
        return [p.x, p.y, item.width, item.height].join(" ");
    }
    // The press area of one of the flyout's buttons.
    function button(name) { return findChild(part(name), "button"); }

    // Nothing else here loads the window, and an error in it leaves the panel
    // icon without a flyout.
    function test_window_compiles() {
        const window = Qt.createComponent("../../plasmoid/contents/ui/FlyoutPopup.qml");
        compare(window.status, Component.Ready, window.errorString());
    }

    // ---- states

    function test_state_data() {
        return [
            { tag: "on", power: "On", online: true, state: "on", shown: "volumeNumber", dot: "connected", controls: true, powerLive: true },
            { tag: "standby", power: "Off", online: true, state: "standby", shown: "standbyLabel", dot: "standby", controls: false, powerLive: true },
            { tag: "booting", power: "Booting", online: true, state: "booting", shown: "poweringOn", dot: "starting", controls: false, powerLive: false },
            { tag: "quiet during a boot", power: "Booting", online: false, state: "booting", shown: "poweringOn", dot: "starting", controls: false, powerLive: false },
            // The daemon keeps the last-known "On" of an amp that went quiet.
            { tag: "not responding, last known on", power: "On", online: false, state: "offline", shown: "notResponding", dot: "powerOff", controls: false, powerLive: true },
            { tag: "not responding, last known off", power: "Off", online: false, state: "offline", shown: "notResponding", dot: "powerOff", controls: false, powerLive: true }
        ];
    }
    function test_state(data) {
        setAmp(data.power, data.online);
        compare(flyout.ampState, data.state);
        for (const name of ["volumeNumber", "standbyLabel", "poweringOn", "notResponding", "notConnectedLabel"])
            compare(part(name).visible, name === data.shown, name);
        verify(Qt.colorEqual(part("ampDot").color, themes.flyoutPalette[data.dot]));
        for (const name of ["muteButton", "volumeDownButton", "volumeUpButton", "sourceRow"])
            compare(button(name).enabled, data.controls, name);
        compare(part("volumeSlider").enabled, data.controls);
        compare(button("powerButton").enabled, data.powerLive);
        const known = data.state !== "offline";
        compare(part("volumeFill").visible, known);
        compare(part("volumeThumb").visible, known);
        compare(part("sourceRowName").text, known ? "Optical 1" : "—");
        compare(part("sourceCaret").visible, known);

        // Repeated in the functions: a queued repeat or wheel tick may still
        // arrive after the state changed.
        flyout.stepVolume(1);
        flyout.releaseVolume(-30);
        flyout.toggleMute();
        flyout.selectSource(1, "UPnP");
        compare(flyout.sent.length > 0, data.controls);
    }

    function test_no_amplifier() {
        setNoAmp();
        compare(flyout.ampState, "none");
        compare(part("ampName").text, "Choose amplifier");
        verify(part("notConnectedLabel").visible);
        compare(part("ampDot").color.a, 0);
        compare(part("ampDot").border.width, 2);
        verify(!part("volumeThumb").visible);
        verify(!button("powerButton").enabled);
        verify(button("deviceButton").enabled && button("settingsButton").enabled);
        compare(part("sourceRowName").text, "—");
        compare(flyout.sent.length, 0);
    }

    // Opacities multiply; this is what is painted.
    function test_unavailable_opacities() {
        setAmp("Off", true);
        fuzzyCompare(part("muteButton").opacity, 0.48, 1e-9);
        fuzzyCompare(part("sourceRow").opacity, 0.48, 1e-9);
        fuzzyCompare(part("volumeBlock").opacity, 0.46, 1e-9);
        fuzzyCompare(part("volumeDownButton").opacity, 0.55, 1e-9);
        compare(part("powerButton").opacity, 1);
        setAmp("Booting", true);
        fuzzyCompare(part("powerButton").opacity, 0.48, 1e-9);
        setAmp("On", true);
        for (const name of ["muteButton", "sourceRow", "volumeBlock", "volumeDownButton", "powerButton"])
            compare(part(name).opacity, 1, name);
    }

    // ---- nothing moves

    function test_fixed_places() {
        const names = { deviceButton: "8 13 214 36", settingsButton: "239 13 34 36", powerButton: "274 13 36 36",
            muteButton: "230 71 78 36", volumeBlock: "16 125 288 42", volumeSlider: "58 125 204 42",
            sourceDivider: "16 182 288 1", sourceRow: "8 193 304 36" };
        const check = when => {
            compare(flyout.implicitWidth, 320, when);
            compare(flyout.implicitHeight, 243, when);
            for (const name in names) compare(place(part(name)), names[name], name + ", " + when);
            // The only one that depends on the theme, around the same centre line.
            compare(place(part("volumeTrack")), themes.mode === "light" ? "65 144.5 190 3" : "65 144 190 4", "volumeTrack, " + when);
            compare(part("volumeFill").height, part("volumeTrack").height, "volumeFill, " + when);
            compare(part("volumeThumb").mapToItem(flyout, 7, 7).y, 146, "volumeThumb, " + when);
        };
        check("on");
        pending.muted = true;
        check("muted");
        pending.volumeDb = -20;
        check("another volume");
        for (const theme of ["light", "glass", "frosted"]) { themes.mode = theme; check(theme); }
        setAmp("Off", true);
        check("standby");
        setAmp("Booting", true);
        check("booting");
        setAmp("On", false);
        check("not responding");
        setNoAmp();
        check("no amp");
    }

    function test_readout_width_does_not_follow_the_digits() {
        const unit = part("dbUnitLabel");
        pending.volumeDb = -40;
        const x = unit.x;
        for (const db of [-21, -31, -38, -47]) {
            pending.volumeDb = db;
            compare(part("dbValueLabel").text, "−" + (-db) + ".0");
            fuzzyCompare(unit.x, x, 0.01, db);
        }
    }

    // ---- the mute button

    // What may never change: text, icon and every position.
    function muteLayout() {
        const label = part("muteLabel");
        return [label.text, label.font.pixelSize, label.font.weight, part("muteIcon").glyph,
            place(part("muteButton")), place(part("muteIcon")), place(label)].join(" | ");
    }
    // Everything painted in a colour, except the background.
    function checkMuteColours(muted, when) {
        const palette = themes.flyoutPalette;
        const colour = muted ? palette.muteOn : palette.ink;
        verify(Qt.colorEqual(part("muteLabel").color, colour), "label, " + when);
        verify(Qt.colorEqual(part("muteIcon").color, colour), "icon, " + when);
        verify(Qt.colorEqual(part("muteButton").ring, muted ? palette.muteOn : "transparent"), "outline, " + when);
    }

    function test_mute_changes_only_colours_data() {
        return [{ tag: "dark", muteOn: "#f1cd9e" }, { tag: "light", muteOn: "#f3a257" },
            { tag: "glass", muteOn: "#f1cd9e" }, { tag: "frosted", muteOn: "#f1cd9e" }];
    }
    function test_mute_changes_only_colours(data) {
        themes.mode = data.tag;
        verify(Qt.colorEqual(themes.flyoutPalette.muteOn, data.muteOn));
        const layout = muteLayout();
        compare(part("muteLabel").text, "Mute");
        compare(part("muteLabel").font.weight, Font.Medium);
        compare(part("muteIcon").glyph, "volume-x");
        compare(place(part("muteIcon")), "240 80 18 18");
        compare(part("muteLabel").mapToItem(flyout, 0, 0).x, 265);
        verify(!part("muteLabel").truncated);
        checkMuteColours(false, "sound on");
        pending.muted = true;
        compare(muteLayout(), layout);
        checkMuteColours(true, "muted");
    }

    function test_mute_hover_and_press_change_only_the_background_data() {
        return [{ tag: "sound on", muted: false }, { tag: "muted", muted: true }];
    }
    function test_mute_hover_and_press_change_only_the_background(data) {
        pending.muted = data.muted;
        const mute = part("muteButton");
        const layout = muteLayout();
        const check = (fill, when) => {
            verify(Qt.colorEqual(mute.fill, fill), "background, " + when);
            compare(muteLayout(), layout, when);
            checkMuteColours(data.muted, when);
        };
        mouseMove(flyout, 160, 240);
        check("transparent", "at rest");
        mouseMove(mute, 40, 18);
        check(themes.flyoutPalette.controlHover, "hovered");
        mousePress(mute, 40, 18);
        check(themes.flyoutPalette.mutePress, "pressed");
        // Let go outside: no click.
        mouseMove(flyout, 160, 240);
        mouseRelease(flyout, 160, 240);
        check("transparent", "left");
        compare(flyout.sent, []);
    }

    function test_unavailable_mute_is_plain_data() {
        return [{ tag: "standby", power: "Off", online: true }, { tag: "booting", power: "Booting", online: true },
            { tag: "not responding", power: "On", online: false }, { tag: "no amp" }];
    }
    function test_unavailable_mute_is_plain(data) {
        const layout = muteLayout();
        if (data.power) setAmp(data.power, data.online); else setNoAmp();
        pending.muted = true;
        compare(muteLayout(), layout);
        checkMuteColours(false, data.tag);
        fuzzyCompare(part("muteButton").opacity, 0.48, 1e-9);
        verify(!button("muteButton").checked);
    }

    // What a screen reader is told. The state is the pending one, never the
    // button's own.
    function test_mute_is_a_toggle() {
        const mute = button("muteButton");
        compare(mute.Accessible.name, "Mute");
        verify(mute.checkable && !mute.checked);
        mouseClick(mute);
        compare(flyout.sent, ["mute on"]);
        verify(pending.muted && mute.checked);
        // The amp's answer, or a mute from elsewhere.
        pending.muted = false;
        verify(!mute.checked);
        pending.muted = true;
        verify(mute.checked);
        // Held at one value from outside, it does not flip with the click.
        part("muteButton").checked = true;
        mouseClick(mute);
        verify(mute.checked);
        verify(!button("volumeUpButton").checkable);
    }

    // The thumb's centre runs the whole track, 65 to 255.
    function test_thumb_travel_data() {
        return [{ tag: "floor", db: -50, x: 65 }, { tag: "-40", db: -40, x: 65 + 190 / 3 }, { tag: "hard limit", db: -20, x: 255 }];
    }
    function test_thumb_travel(data) {
        pending.volumeDb = data.db;
        const thumb = part("volumeThumb");
        fuzzyCompare(thumb.mapToItem(flyout, 7, 7).x, data.x, 0.01);
        compare(thumb.mapToItem(flyout, 7, 7).y, 146);
    }

    // ---- hover

    // Everywhere on the button, its text and icons included: a text item takes
    // the hover from whatever lies under it.
    function test_hover_covers_the_whole_button_data() {
        return ["deviceButton", "settingsButton", "powerButton", "muteButton", "volumeDownButton", "volumeUpButton", "sourceRow"]
            .map(name => ({ tag: name }));
    }
    function test_hover_covers_the_whole_button(data) {
        const item = part(data.tag);
        for (let y = 3; y < item.height; y += 6) {
            for (let x = 3; x < item.width; x += 6) {
                mouseMove(item, x, y);
                verify(item.hovered, "hovered at " + x + ", " + y);
            }
        }
        verify(item.fill.a > 0, "and shows it");
        mouseMove(flyout, 160, 240);
        verify(!item.hovered);
    }

    // ---- the power button

    function test_power_button_toggles_a_known_amp() {
        mouseClick(button("powerButton"));
        compare(flyout.sent, ["power off"]);
        setAmp("Off", true);
        mouseClick(button("powerButton"));
        compare(flyout.sent, ["BeginPowerOnBoot", "power on"]);
        compare(flyout.ampState, "booting");
        mouseClick(button("powerButton"));
        compare(flyout.sent.length, 2, "inert during the boot");
    }

    function test_power_options_data() {
        return [
            { tag: "on", text: "Power on requested", sent: ["BeginPowerOnBoot", "power on"], state: "Booting" },
            { tag: "off", text: "Power off requested", sent: ["power off"], state: "Off" }
        ];
    }
    function test_power_options(data) {
        setAmp("On", false);
        mouseClick(button("powerButton"));
        compare(flyout.powerMenuOpen, true);
        compare(flyout.sent, [], "the button itself sends nothing");
        const menu = findChild(flyout, "powerMenu");
        tryVerify(() => menu.opened);
        const option = findChild(menu.contentItem, "powerOption:" + data.tag);
        compare(place(option), data.tag === "on" ? "162 82.5 142 36" : "162 118.5 142 36");
        mouseClick(option);
        compare(flyout.powerMenuOpen, false);
        compare(flyout.sent, data.sent);
        compare(flyout.powerState, data.state);
        // Nothing has answered: still "Not responding", plus the request.
        compare(flyout.ampState, "offline");
        verify(part("powerRequestLabel").visible);
        compare(part("powerRequestLabel").text, data.text);
        flyout.online = true;
        compare(flyout.powerRequest, "", "an answer ends it");
        compare(flyout.ampState, data.tag === "on" ? "booting" : "standby");
    }

    function test_request_ends_with_another_amp() {
        setAmp("Off", false);
        flyout.requestPower(true);
        compare(flyout.powerRequest, "on");
        flyout.ampIp = "192.0.2.2";
        compare(flyout.powerRequest, "");
    }

    function test_power_menu_closes_when_the_amp_answers() {
        setAmp("On", false);
        flyout.powerMenuOpen = true;
        flyout.online = true;
        compare(flyout.powerMenuOpen, false);
        compare(flyout.sent, []);
    }

    // ---- lists

    function test_one_list_at_a_time() {
        flyout.sourceListOpen = true;
        flyout.ampListOpen = true;
        compare(flyout.sourceListOpen, false);
        flyout.sourceListOpen = true;
        compare(flyout.ampListOpen, false);
        flyout.powerState = "Off";
        compare(flyout.sourceListOpen, false, "closes with the amp");
        flyout.ampListOpen = true;
        flyout.popupVisible = false;
        compare(flyout.ampListOpen, false, "closes with the flyout");
    }

    function test_amp_list() {
        mouseClick(button("deviceButton"));
        compare(flyout.ampListOpen, true);
        compare(part("flyoutControls").visible, false);
        const list = findChild(flyout, "ampListOverlay");
        const content = list.contentItem;
        const flick = findChild(content, "ampListFlick");
        compare(place(findChild(content, "ampOption:192.0.2.1")), "8 51 304 46");
        compare(place(flick), "0 51 320 138");
        compare(place(findChild(content, "ampListDivider")), "8 189 304 1");
        compare(place(findChild(content, "ampNoneRow")), "8 193 304 46");
        verify(findChild(content, "ampListScrollBar").visible, "five amps scroll");
        verify(findChild(findChild(content, "ampOption:192.0.2.1"), "ampRowTick").visible);
        const quiet = findChild(content, "ampOption:192.0.2.2");
        compare(findChild(quiet, "ampOptionDetails").text, "192.0.2.2 · Not responding");
        verify(Qt.colorEqual(findChild(quiet, "ampOptionDot").color, themes.flyoutPalette.powerOff));
        const unnamed = findChild(content, "ampOption:192.0.2.5");
        compare(findChild(unnamed, "ampOptionName").text, "192.0.2.5");
        compare(findChild(unnamed, "ampOptionDetails").text, "192.0.2.5 · Connected · name unresolved");
        // The device button closes it again instead of reopening it.
        mouseClick(button("deviceButton"));
        compare(flyout.ampListOpen, false);
        compare(part("flyoutControls").visible, true);
    }

    function test_source_list() {
        const covered = ["ampHeader", "volumeReadout", "muteButton", "volumeBlock"];
        mouseClick(button("sourceRow"));
        compare(flyout.sourceListOpen, true);
        for (const name of covered) verify(!part(name).visible, name + " is covered");
        // The way back stays, in place and highlighted.
        verify(part("sourceDivider").visible && part("sourceRow").visible);
        compare(place(part("sourceRow")), "8 193 304 36");
        verify(Qt.colorEqual(part("sourceRow").fill, themes.flyoutPalette.menuHover));
        mouseClick(button("sourceRow"));
        compare(flyout.sourceListOpen, false);
        for (const name of covered) verify(part(name).visible, name + " is back");
        compare(flyout.sent, []);
    }

    function test_long_name_is_written_out_when_highlighted() {
        flyout.ampListOpen = true;
        const list = findChild(flyout, "ampListOverlay");
        const longRow = findChild(list.contentItem, "ampOption:192.0.2.3");
        const full = findChild(longRow, "ampOptionFullName");
        verify(!full.visible);
        mouseMove(longRow, 100, 10);
        mouseMove(longRow, 102, 12);
        tryVerify(() => full.visible);
        compare(full.lineCount, 2);
        verify(!full.truncated);
        compare(longRow.height, 46);
        const shortRow = findChild(list.contentItem, "ampOption:192.0.2.1");
        mouseMove(shortRow, 100, 10);
        tryVerify(() => !full.visible);
        verify(!findChild(shortRow, "ampOptionFullName").visible);
    }

    function test_no_amplifiers_found() {
        setNoAmp();
        flyout.knownAmps = [];
        flyout.ampListOpen = true;
        const content = findChild(flyout, "ampListOverlay").contentItem;
        verify(findChild(content, "ampListEmpty").visible);
        verify(!findChild(content, "ampListScrollBar").visible);
        verify(findChild(findChild(content, "ampNoneRow"), "ampRowTick").visible);
    }

    // ---- keyboard

    function test_tab_reaches_every_control() {
        flyout.forceActiveFocus();
        const order = ["deviceButton", "settingsButton", "powerButton", "muteButton", "volumeSlider", "sourceRow"];
        for (const name of order) {
            keyClick(Qt.Key_Tab);
            const item = part(name);
            verify(item.visualFocus, name + " has the keyboard focus");
            const ring = findChild(item, "focusRing");
            verify(ring.visible && ring.border.width === 2, name + " shows it");
        }
        for (const name of order.slice(0, -1).reverse()) {
            keyClick(Qt.Key_Tab, Qt.ShiftModifier);
            verify(part(name).visualFocus, name + " has the keyboard focus going back");
        }
    }

    // Tab passes them by; the mouse and screen readers do not.
    function test_volume_buttons_without_a_tab_stop_data() {
        return [{ tag: "volumeDownButton", name: "Volume down", step: -1 }, { tag: "volumeUpButton", name: "Volume up", step: 1 }];
    }
    function test_volume_buttons_without_a_tab_stop(data) {
        const b = button(data.tag);
        compare(b.activeFocusOnTab, false);
        compare(b.Accessible.name, data.name);
        verify(!b.Accessible.ignored);
        mouseClick(b);
        compare(flyout.sent, ["volume " + (-40 + data.step) + " --hard-limit-db -20"]);
        // Held: the first repeat comes after 300 ms, the next ones every 100.
        flyout.sent = [];
        mousePress(b);
        tryVerify(() => flyout.sent.length >= 3);
        mouseRelease(b);
    }

    function test_no_focus_ring_after_a_click() {
        mouseClick(button("muteButton"));
        verify(!findChild(part("muteButton"), "focusRing").visible);
    }

    function test_arrow_keys_step_the_volume() {
        part("volumeSlider").forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Right);
        compare(flyout.sent, ["volume -39 --hard-limit-db -20"]);
        // Past the pacer's interval; the fake daemon's own volume may have
        // arrived meanwhile.
        wait(40);
        pending.volumeDb = -39;
        keyClick(Qt.Key_Down);
        compare(flyout.sent[1], "volume -40 --hard-limit-db -20");
        compare(flyout.sent.length, 2, "a step each, no drag result on top");
    }

    function test_enter_and_space_press_once() {
        part("muteButton").focusFromKeyboard();
        keyClick(Qt.Key_Return);
        compare(flyout.sent, ["mute on"]);
        keyClick(Qt.Key_Space);
        compare(flyout.sent, ["mute on", "mute off"]);
    }

    // The first Escape closes an open list, the second the flyout.
    function test_escape_closes_the_list_first_data() {
        return [{ tag: "ampListOpen" }, { tag: "sourceListOpen" }, { tag: "powerMenuOpen" }];
    }
    function test_escape_closes_the_list_first(data) {
        if (data.tag === "powerMenuOpen") setAmp("On", false);
        flyout.forceActiveFocus();
        windowEscape.count = 0;
        flyout[data.tag] = true;
        wait(250);
        keyClick(Qt.Key_Escape);
        tryCompare(flyout, data.tag, false);
        compare(windowEscape.count, 0);
        keyClick(Qt.Key_Escape);
        compare(windowEscape.count, 1);
    }

    function test_list_by_keyboard_returns_the_focus() {
        part("sourceRow").focusFromKeyboard();
        keyClick(Qt.Key_Return);
        const list = findChild(flyout, "sourceListOverlay");
        tryVerify(() => list.opened);
        verify(list.cursor.ringed(0));
        keyClick(Qt.Key_Down);
        verify(list.cursor.ringed(1));
        keyClick(Qt.Key_Escape);
        tryCompare(flyout, "sourceListOpen", false);
        tryVerify(() => part("sourceRow").visualFocus);
        compare(flyout.sent, []);
        keyClick(Qt.Key_Return);
        tryVerify(() => list.opened);
        keyClick(Qt.Key_Down);
        keyClick(Qt.Key_Return);
        compare(flyout.sent, ["source 1 --hard-limit-db -20 --startup-volume-db -40"]);
        compare(part("sourceRowName").text, "UPnP");
    }
}
