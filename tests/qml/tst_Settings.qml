// QtTest for the settings view inside the real FlyoutContent.qml: places,
// every control's effect on the store, the limits, launch at login and restore
// defaults. Run by scripts/test-qml.sh. Geometry and state only, no pixels.
//
// systemctl is fakesystemctl.sh, and nothing is played or sent.

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

TestCase {
    id: tc
    name: "Settings"
    width: 320
    height: 243
    visible: true
    when: windowShown

    readonly property string systemctl: "sh " + String(Qt.resolvedUrl("fakesystemctl.sh")).replace("file://", "")
    readonly property var soundThemes: [
        { id: "ocean", name: "Ocean", path: "/sounds/ocean.oga" }, { id: "freedesktop", name: "FreeDesktop", path: "/sounds/fd.oga" }]

    SettingsStore { id: store; location: StandardPaths.writableLocation(StandardPaths.TempLocation) + "/settings-view.conf" }
    // Without the real scan of the installed themes.
    SoundThemes {
        id: sounds
        function scan() {}
        function refreshDesktopTheme() {}
    }
    VolumeSettings {
        id: volume
        floorDb: store.volumeFloorDb; hardLimitDb: store.hardLimitDb; stepDb: store.volumeStepDb
        startupVolumeDb: store.startupVolumeDb; chimeEnabled: store.chimeEnabled
        chimeSourceMode: "follow"; chimePinnedTheme: ""; chimeSoundFile: ""; chimePinnedThemePath: ""
        soundThemes: sounds
    }
    PendingAmpState { id: pending }
    ThemeSettings { id: themes; mode: store.theme }

    Component {
        id: flyoutComponent
        FlyoutContent {
            property var sent: []
            property var played: []
            width: implicitWidth
            height: implicitHeight
            pendingAmpState: pending
            volumeSettings: volume
            themeSettings: themes
            settingsStore: store
            daemonAutostart.systemctl: tc.systemctl
            function runCtl(args) { sent = sent.concat([args]); }
            function playSound(path) { played = played.concat([path]); }
        }
    }
    Component { id: sideScrollComponent; SideScroll { } }
    SignalSpy { id: fileSpy; signalName: "chimeFileRequested" }

    // As in FlyoutPopup.qml.
    Shortcut {
        id: windowEscape
        property int count: 0
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: if (!tc.flyout.stepBack()) windowEscape.count += 1
    }

    property var flyout: null
    property var view: null

    function init() {
        store.write(store.defaults);
        store.write({ hardLimitDb: -20 });
        sounds.themes = tc.soundThemes;
        sounds.desktopTheme = "freedesktop";
        flyout = createTemporaryObject(flyoutComponent, tc, { plasmoidItem: null });
        view = part("settingsView");
        windowEscape.count = 0;
        // The fake daemon's first reply and systemctl's first answer.
        wait(150);
        tryCompare(view, "launchState", "enabled");
        flyout.popupVisible = true;
        flyout.openSettings(false);
        tryCompare(flyout.daemonAutostart, "state", "enabled");
    }
    function cleanup() {
        flyout.daemonAutostart.systemctl = tc.systemctl;
        if (view.launchState !== "enabled") {
            flyout.daemonAutostart.apply(true);
            tryCompare(view, "launchState", "enabled");
        }
    }

    function part(name) { return findChild(flyout, name); }
    function button(name) { return findChild(part(name), "button"); }
    function place(item) {
        const p = item.mapToItem(flyout, 0, 0);
        return [p.x, p.y, item.width, item.height].join(" ");
    }
    function menuOf(name) { return findChild(part(name), "settingsMenu"); }
    function openMenu(name) {
        mouseClick(button(name));
        const menu = menuOf(name);
        tryVerify(() => menu.opened);
        return menu;
    }
    function stepper(name, which) { return findChild(findChild(part(name), which), "button"); }
    function valueText(name) { return findChild(part(name), "stepValue").text; }

    // ---- in and out

    function test_gear_opens_and_back_returns() {
        flyout.closeSettings();
        verify(part("ampHeader").visible && part("flyoutControls").visible && !view.visible);
        mouseClick(button("settingsButton"));
        verify(flyout.settingsOpen && view.visible);
        verify(!part("ampHeader").visible && !part("flyoutControls").visible);
        compare([flyout.implicitWidth, flyout.implicitHeight], [320, 243]);
        mouseClick(button("settingsBack"));
        verify(!flyout.settingsOpen && part("ampHeader").visible);
    }

    function test_escape_goes_back_one_step_at_a_time() {
        view.tab = 1;
        openMenu("stepPicker");
        wait(250);
        keyClick(Qt.Key_Escape);
        tryCompare(view, "listOpen", false);
        verify(flyout.settingsOpen);
        mouseClick(button("restoreDefaults"));
        verify(view.confirming);
        keyClick(Qt.Key_Escape);
        verify(!view.confirming && flyout.settingsOpen);
        compare(view.tab, 1);
        keyClick(Qt.Key_Escape);
        verify(!flyout.settingsOpen);
        compare(windowEscape.count, 0);
        keyClick(Qt.Key_Escape);
        compare(windowEscape.count, 1);
    }

    function test_flyout_reopens_on_the_main_view() {
        view.tab = 1;
        const menu = openMenu("stepPicker");
        flyout.popupVisible = false;
        flyout.popupVisible = true;
        verify(!flyout.settingsOpen);
        tryCompare(menu, "visible", false);
        flyout.openSettings(false);
        compare(view.tab, 0);
        view.confirming = true;
        flyout.popupVisible = false;
        flyout.popupVisible = true;
        flyout.openSettings(false);
        verify(!view.confirming);
    }

    function test_keyboard_focus_goes_in_and_out() {
        flyout.closeSettings();
        part("settingsButton").focusFromKeyboard();
        keyClick(Qt.Key_Return);
        verify(part("settingsBack").visualFocus);
        keyClick(Qt.Key_Return);
        verify(!flyout.settingsOpen);
        verify(part("settingsButton").visualFocus);
    }

    // ---- places

    function test_places() {
        const check = names => { for (const name in names) compare(place(part(name)), names[name], name); };
        check({ settingsBack: "10 7 28 28", "settingsTab:General": "19 41 94 28", "settingsTab:Volume": "113 41 94 28",
            "settingsTab:Feedback": "207 41 94 28", themePicker: "186 76 118 27", iconPicker: "186 108 118 27",
            showVolumeToggle: "268 143 36 21", launchToggle: "268 175.5 36 21", restoreDefaults: "10 207 108 28",
            githubLink: "248.5 207.5 55.5 28" });
        view.tab = 1;
        check({ stepPicker: "232 76 72 27", startupStepper: "192 107.5 112 28", floorStepper: "192 139.5 112 28",
            ceilingStepper: "192 172 112 28" });
        view.tab = 2;
        check({ chimeToggle: "268 79 36 21", sourcePicker: "184 108 120 27", playButton: "276 172 28 28" });
        const name = part("systemThemeName");
        compare([name.mapToItem(flyout, name.width, 0).x, name.horizontalAlignment], [304, Text.AlignRight]);
        store.write({ chimeSourceMode: "theme" });
        check({ soundThemePicker: "184 140 120 27", playButton: "276 172 28 28" });
        store.write({ chimeSourceMode: "file" });
        check({ fileButton: "160 140 144 27", playButton: "276 172 28 28" });
    }

    function test_menu_places_data() {
        return [
            { tag: "themePicker", tab: 0, place: "160 76 144 152" }, { tag: "iconPicker", tab: 0, place: "160 76 144 152" },
            { tag: "stepPicker", tab: 1, place: "184 106 120 96" }, { tag: "sourcePicker", tab: 2, place: "160 138 144 96" },
            { tag: "soundThemePicker", tab: 2, place: "160 166 144 68" }
        ];
    }
    function test_menu_places(data) {
        store.write({ chimeSourceMode: "theme" });
        view.tab = data.tab;
        const menu = openMenu(data.tag);
        compare(place(menu.background), data.place);
        verify(!findChild(menu.contentItem, "menuScrollBar").visible);
        // The General tab's lists cover the theme picker and end inside the
        // link. They cover their own pickers too, so no click gets there.
        compare(part("themePicker").opacity, data.tab === 0 ? 0 : 1);
        compare(part("githubLink").visible, data.tab !== 0);
        mouseClick(button(data.tag));
        if (data.tab !== 0) tryCompare(menu, "visible", false);
    }

    // The closed picker shows the chosen style's icon too.
    function test_icon_picker_shows_the_chosen_icon() {
        const picker = part("iconPicker");
        for (const style of store.choices.panelIconStyle) {
            store.write({ panelIconStyle: style });
            const glyph = findChild(picker, "pickerPanelIcon");
            compare([glyph.style, glyph.glyphState, glyph.fraction, glyph.width], [style, "normal", 0.5, 15]);
            verify(!findChild(picker, "pickerLabel").truncated);
        }
        compare(findChild(part("themePicker"), "pickerPanelIcon"), null);
        compare(findChild(part("themePicker"), "pickerLabel").x, 11);
    }

    // Each style's own icon beside its name, always at half volume.
    function test_panel_icon_list_shows_the_icons() {
        const menu = openMenu("iconPicker");
        for (const style of store.choices.panelIconStyle) {
            const row = findChild(menu.contentItem, "menuOption:" + style);
            const glyph = findChild(row, "menuPanelIcon");
            compare([glyph.style, glyph.glyphState, glyph.fraction], [style, "normal", 0.5]);
            compare([glyph.mapToItem(row, 0, 0).x, glyph.mapToItem(row, 0, 0).y, glyph.width, glyph.height], [9, 5, 18, 18]);
            verify(Qt.colorEqual(glyph.color, themes.flyoutPalette.ink));
            compare(findChild(row, "menuLabel").x, 36);
        }
        menu.close();
        tryCompare(menu, "visible", false);
        const themeRow = findChild(openMenu("themePicker").contentItem, "menuOption:dark");
        compare(findChild(themeRow, "menuPanelIcon"), null);
        compare(findChild(themeRow, "menuLabel").x, 10);
    }

    function test_many_sound_themes_scroll() {
        store.write({ chimeSourceMode: "theme", chimePinnedTheme: "t5" });
        sounds.themes = [0, 1, 2, 3, 4, 5].map(n => ({ id: "t" + n, name: "A sound theme with a long name " + n, path: "/t" + n }));
        view.tab = 2;
        const picker = part("soundThemePicker");
        compare(picker.width, 120);
        verify(findChild(picker, "pickerLabel").truncated);
        compare(findChild(picker, "pickerChevron").x, 100);
        const menu = openMenu("soundThemePicker");
        compare(place(menu.background), "160 166 144 68");
        verify(findChild(menu.contentItem, "menuScrollBar").visible);
        compare(findChild(menu.contentItem, "menuFlick").contentY, 4 * 28, "the chosen one is in view");
    }

    // ---- tabs

    function test_tabs() {
        for (const [index, name] of view.tabs.entries()) {
            mouseClick(button("settingsTab:" + name));
            compare(view.tab, index);
            compare([part("generalTab").visible, part("volumeTab").visible, part("feedbackTab").visible].indexOf(true), index);
            for (const other of view.tabs) {
                const tab = part("settingsTab:" + other);
                compare(findChild(tab, "tabLabel").font.weight, other === name ? Font.DemiBold : Font.Medium);
                compare(tab.fill.a, 0, "no background, hovered or not");
            }
            compare(place(part("tabUnderline")), [39.5 + 94 * index, 70, 53, 2].join(" "));
            compare(view.shown, index, "at once");
        }
    }

    // Every position of a slide, from the start on.
    function recordSlide() {
        const seen = [];
        view.shownChanged.connect(() => seen.push({ shown: view.shown,
            pages: ["generalTab", "volumeTab", "feedbackTab"].map(name => part(name).visible ? part(name).x : null),
            underline: part("tabUnderline").x,
            still: ["settingsBack", "settingsTab:General", "restoreDefaults", "githubLink"].map(name => place(part(name))).join() }));
        return seen;
    }

    function test_side_scroll_slides_data() {
        return [{ tag: "to the right", from: 0, wheel: -120, to: 1 }, { tag: "to the left", from: 2, wheel: 120, to: 1 }];
    }
    function test_side_scroll_slides(data) {
        view.animate = true;
        view.tab = data.from;
        const seen = recordSlide();
        mouseWheel(view, 280, 90, data.wheel, 0);
        compare(view.tab, data.to);
        // Exactly: tryCompare() takes 0.99999 for 1, a frame early.
        tryVerify(() => view.shown === data.to, 1000);
        const between = seen.filter(step => step.shown !== data.from && step.shown !== data.to);
        verify(between.length > 2, "moved in steps");
        let last = data.from;
        for (const step of between) {
            verify((step.shown - last) * (data.to - data.from) > 0, "one way, without a bounce");
            last = step.shown;
            // Side by side, the new one from the side scrolled to.
            fuzzyCompare(step.pages[data.from], (data.from - step.shown) * 320, 1);
            fuzzyCompare(step.pages[data.to] - step.pages[data.from], (data.to - data.from) * 320, 0.01);
            fuzzyCompare(step.underline, 39.5 + 94 * step.shown, 0.01);
            compare(step.still, seen[0].still);
        }
        compare(["generalTab", "volumeTab", "feedbackTab"].filter(name => part(name).visible), ["volumeTab"]);
        compare(part("volumeTab").x, 0);
        verify(part("settingsTabs").clip);
    }

    function test_no_slide_past_the_ends_or_without_animations() {
        view.animate = true;
        const seen = recordSlide();
        mouseWheel(view, 280, 90, 120, 0);
        wait(100);
        compare(seen.length, 0);
        view.animate = false;
        mouseWheel(view, 280, 90, -120, 0);
        compare(view.shown, 1);
        // Turned off, or the flyout hidden, on the way.
        view.animate = true;
        mouseWheel(view, 280, 90, -120, 0);
        verify(view.shown < 2);
        view.animate = false;
        compare(view.shown, 2);
    }

    function test_a_click_ends_a_slide() {
        view.animate = true;
        mouseWheel(view, 280, 90, -120, 0);
        mouseClick(button("settingsTab:Feedback"));
        compare([view.tab, view.shown], [2, 2]);
        wait(250);
        compare(view.shown, 2);
    }

    function test_moving_rows_take_no_input() {
        view.animate = true;
        part("showVolumeToggle").focusFromKeyboard();
        mouseWheel(view, 280, 90, -120, 0);
        verify(view.shown < 1);
        const before = JSON.stringify(store._valid);
        keyClick(Qt.Key_Space);
        mouseClick(view, 286, 153);
        verify(view.shown < 1, "still on its way");
        compare(JSON.stringify(store._valid), before);
        tryVerify(() => view.shown === 1);
        mouseClick(stepper("floorStepper", "stepUp"));
        compare(store.volumeFloorDb, -49);
    }

    function test_side_scroll_switches_tabs() {
        const scroll = (x, y) => mouseWheel(view, 280, 90, x, y);
        scroll(-120, 0);
        compare(view.tab, 1);
        scroll(-120, 0);
        scroll(-120, 0);
        compare(view.tab, 2, "stops at the last");
        scroll(120, 0);
        scroll(120, 0);
        scroll(120, 0);
        compare(view.tab, 0, "stops at the first");
        const before = JSON.stringify(store._valid);
        scroll(0, 120);
        scroll(0, -120);
        compare(view.tab, 0);
        view.tab = 1;
        const menu = openMenu("stepPicker");
        scroll(-120, 0);
        mouseWheel(menu.contentItem, 20, 20, -120, 0);
        compare(view.tab, 1, "nothing while a list is open");
        compare(JSON.stringify(store._valid), before);
        compare(flyout.sent, []);
    }

    function test_one_tab_per_swipe() {
        const side = createTemporaryObject(sideScrollComponent, tc);
        let steps = [];
        side.step.connect(direction => steps.push(direction));
        const move = (x, y) => side.scroll(Qt.point(x * 12, y * 12), Qt.point(x, y), Qt.ScrollUpdate);
        const swipe = x => {
            side.scroll(Qt.point(0, 0), Qt.point(0, 0), Qt.ScrollBegin);
            for (let i = 0; i < 30; ++i) move(x, x / 4);
            side.scroll(Qt.point(0, 0), Qt.point(0, 0), Qt.ScrollEnd);
        };
        swipe(-10);
        compare(steps, [1]);
        swipe(-10);
        swipe(10);
        compare(steps, [1, 1, -1]);
        swipe(-1);
        compare(steps.length, 3, "too short");
        // Mostly vertical.
        for (let i = 0; i < 30; ++i) move(-10, 20);
        compare(steps.length, 3);
        // A swipe whose end is never reported.
        for (let i = 0; i < 30; ++i) move(-10, 0);
        compare(steps.length, 4);
        wait(350);
        for (let i = 0; i < 30; ++i) move(-10, 0);
        compare(steps.length, 5);
    }

    // ---- the controls

    function test_pickers_write_data() {
        return [
            { tag: "themePicker", tab: 0, key: "theme", values: store.choices.theme },
            { tag: "iconPicker", tab: 0, key: "panelIconStyle", values: store.choices.panelIconStyle },
            { tag: "stepPicker", tab: 1, key: "volumeStepDb", values: store.choices.volumeStepDb },
            { tag: "sourcePicker", tab: 2, key: "chimeSourceMode", values: store.choices.chimeSourceMode },
            { tag: "soundThemePicker", tab: 2, key: "chimePinnedTheme", values: ["ocean", "freedesktop"] }
        ];
    }
    function test_pickers_write(data) {
        store.write({ chimeSourceMode: "theme" });
        view.tab = data.tab;
        const picker = part(data.tag);
        compare(picker.options.map(option => option.value), data.values);
        const label = findChild(picker, "pickerLabel");
        const where = () => [place(picker), label.x, label.y, findChild(picker, "pickerChevron").x].join(" ");
        const before = where();
        for (const value of data.values) {
            // Choosing another source takes the sound theme picker away.
            const menu = openMenu(data.tag);
            mouseClick(findChild(menu.contentItem, "menuOption:" + value));
            tryCompare(menu, "visible", false);
            compare(store[data.key], value);
            compare(label.text, picker.options.find(option => option.value === value).label);
            verify(!label.truncated, label.text);
            compare(where(), before);
        }
    }

    function test_list_by_keyboard() {
        view.tab = 1;
        part("stepPicker").focusFromKeyboard();
        keyClick(Qt.Key_Return);
        const menu = menuOf("stepPicker");
        tryVerify(() => menu.opened);
        verify(menu.cursor.ringed(1));
        keyClick(Qt.Key_Down);
        keyClick(Qt.Key_Return);
        compare(store.volumeStepDb, 2);
        tryVerify(() => part("stepPicker").visualFocus);
    }

    function test_toggle() {
        const toggle = part("showVolumeToggle");
        const knob = findChild(toggle, "knob");
        const at = () => [knob.x, knob.y, knob.width, knob.height].join(" ");
        tryVerify(() => at() === "18 3 15 15");
        const track = String(toggle.fill);
        mouseClick(button("showVolumeToggle"));
        compare(store.panelIconShowVolume, false);
        tryVerify(() => at() === "4.5 4.5 12 12");
        verify(Qt.colorEqual(knob.color, themes.flyoutPalette.switchOff));
        compare(String(toggle.fill), track);
        verify(!button("showVolumeToggle").checked);
        keyClick(Qt.Key_Space);
        compare(store.panelIconShowVolume, true);
    }

    // ---- volume

    function test_limits_stop_where_they_meet() {
        store.write({ volumeFloorDb: -21, hardLimitDb: -20, startupVolumeDb: -21 });
        view.tab = 1;
        const enabled = () => ["startupStepper", "floorStepper", "ceilingStepper"].map(name =>
            [stepper(name, "stepDown").enabled, stepper(name, "stepUp").enabled].join("/")).join(" ");
        compare(enabled(), "false/true true/false false/true");
        fuzzyCompare(findChild(part("floorStepper"), "stepUp").opacity, 0.48, 1e-9);
        store.write({ volumeFloorDb: -96, hardLimitDb: 0, startupVolumeDb: 0 });
        compare(enabled(), "true/false false/true true/false");
        compare(valueText("ceilingStepper"), "0 dB");
    }

    function test_a_limit_takes_the_startup_volume_along() {
        store.write({ volumeFloorDb: -50, hardLimitDb: -39, startupVolumeDb: -40 });
        view.tab = 1;
        mouseClick(stepper("ceilingStepper", "stepDown"));
        compare([store.hardLimitDb, store.startupVolumeDb], [-40, -40]);
        mouseClick(stepper("ceilingStepper", "stepDown"));
        compare([store.hardLimitDb, store.startupVolumeDb], [-41, -41]);
        compare(valueText("startupStepper"), "−41 dB");
        store.write({ volumeFloorDb: -42 });
        mouseClick(stepper("floorStepper", "stepUp"));
        // -41 is the ceiling already.
        compare(store.volumeFloorDb, -42);
        compare(flyout.sent, []);
    }

    // The amp hears of a limit once the stepping has stopped.
    function test_limits_settle_after_the_last_step() {
        wait(900);
        let settled = 0;
        const count = () => settled += 1;
        volume.limitsSettled.connect(count);
        view.tab = 1;
        for (let i = 0; i < 4; ++i) {
            mouseClick(stepper("ceilingStepper", "stepDown"));
            wait(300);
        }
        compare(store.hardLimitDb, -24, "saved at once");
        compare(settled, 0);
        tryVerify(() => settled === 1);
        wait(900);
        compare(settled, 1);
        volume.limitsSettled.disconnect(count);
    }

    // The last digit and the "dB" keep their place.
    function test_stepper_value_is_still() {
        view.tab = 1;
        const label = findChild(part("ceilingStepper"), "stepValue");
        compare(label.horizontalAlignment, Text.AlignRight);
        const right = label.x + label.width;
        store.write({ volumeFloorDb: -96 });
        for (const db of [-95, -40, -11, -10, -9, 0]) {
            store.write({ hardLimitDb: db });
            compare(label.x + label.width, right);
            verify(label.implicitWidth <= label.width, label.text);
        }
    }

    function test_focus_moves_on_at_the_end_of_a_stepper() {
        store.write({ volumeFloorDb: -50, hardLimitDb: -48 });
        view.tab = 1;
        findChild(part("ceilingStepper"), "stepDown").focusFromKeyboard();
        keyClick(Qt.Key_Space);
        compare(store.hardLimitDb, -49);
        verify(findChild(part("ceilingStepper"), "stepUp").visualFocus);
    }

    // ---- feedback

    function test_chime_off_dims_the_rest() {
        view.tab = 2;
        verify(button("playButton").enabled && button("sourcePicker").enabled);
        mouseClick(button("chimeToggle"));
        compare(store.chimeEnabled, false);
        verify(!button("playButton").enabled && !button("sourcePicker").enabled);
        for (const name of ["sourcePicker", "systemThemeName", "soundThemePicker", "fileButton"])
            fuzzyCompare(part(name).opacity, 0.52, 1e-9, name);
        fuzzyCompare(part("playButton").opacity, 0.48, 1e-9);
    }

    function test_sound_row_follows_the_source() {
        view.tab = 2;
        const names = ["systemThemeName", "soundThemePicker", "fileButton"];
        const shown = () => names.filter(name => part(name).visible).join();
        const label = findChild(part("soundThemePicker").parent, "rowLabel");
        compare([label.text, shown(), part("systemThemeName").text], ["Sound theme", "systemThemeName", "FreeDesktop"]);
        store.write({ chimeSourceMode: "theme" });
        compare([label.text, shown()], ["Sound theme", "soundThemePicker"]);
        store.write({ chimeSourceMode: "file" });
        compare([label.text, shown()], ["Audio file", "fileButton"]);
    }

    function test_long_names_are_shortened() {
        view.tab = 2;
        verify(!part("systemThemeName").truncated);
        sounds.themes = [{ id: "freedesktop", name: "A sound theme with a very long name indeed", path: "/t" }];
        verify(part("systemThemeName").truncated);
        store.write({ chimeSourceMode: "file", chimeSoundFile: "/music/chime.oga" });
        verify(!part("fileName").truncated);
        store.write({ chimeSoundFile: "/music/a kitchen chime with a long name.oga" });
        verify(part("fileName").truncated);
        compare(part("fileButton").width, 144);
    }

    function test_only_the_play_button_plays() {
        view.tab = 2;
        mouseClick(view, 50, 186);
        mouseClick(view, 200, 186);
        compare(flyout.played, []);
        mouseClick(button("playButton"));
        compare(flyout.played, ["/sounds/fd.oga"]);
    }

    function test_play_and_choose_a_file() {
        view.tab = 2;
        mouseClick(button("playButton"));
        store.write({ chimeSourceMode: "theme", chimePinnedTheme: "ocean" });
        mouseClick(button("playButton"));
        store.write({ chimeSourceMode: "file" });
        compare(part("fileName").text, "Choose…");
        verify(!button("playButton").enabled);
        fileSpy.target = flyout;
        fileSpy.clear();
        mouseClick(button("fileButton"));
        compare(fileSpy.count, 1);
        store.write({ chimeSoundFile: "/music/a kitchen chime.oga" });
        compare(part("fileName").text, "a kitchen chime.oga");
        mouseClick(button("playButton"));
        compare(flyout.played, ["/sounds/fd.oga", "/sounds/ocean.oga", "/music/a kitchen chime.oga"]);
    }

    // ---- launch at login

    function test_launch_at_login() {
        verify(view.launchOn);
        mouseClick(button("launchToggle"));
        verify(!view.launchOn, "at once");
        tryCompare(view, "launchState", "disabled");
        compare(view.launchProblem, "");
        verify(!view.launchOn);
    }

    function test_launch_at_login_refused() {
        flyout.daemonAutostart.systemctl = "REFUSE=1 " + tc.systemctl;
        mouseClick(button("launchToggle"));
        tryCompare(view, "launchProblem", "Couldn’t disable. Try again.");
        tryVerify(() => view.launchOn, 1000, "back to what systemd says");
        const row = part("launchRow");
        verify(findChild(row, "rowProblem").visible && !findChild(row, "rowProblem").truncated);
        verify(button("launchToggle").enabled);
        flyout.closeSettings();
        flyout.openSettings(false);
        compare(view.launchProblem, "");
    }

    function test_launch_at_login_unavailable_data() {
        return [{ tag: "not-found", text: "The service is not installed." }, { tag: "masked-runtime", text: "Can’t be changed here (masked-runtime)." }];
    }
    function test_launch_at_login_unavailable(data) {
        flyout.daemonAutostart.systemctl = "STATE=" + data.tag + " " + tc.systemctl;
        flyout.daemonAutostart.refresh();
        // No flicker while the question is out.
        verify(button("launchToggle").enabled && view.launchOn);
        tryCompare(view, "launchProblem", data.text);
        verify(!findChild(part("launchRow"), "rowProblem").truncated);
        verify(!button("launchToggle").enabled);
    }

    // ---- restore defaults

    function test_restore_defaults() {
        store.write({ theme: "light", volumeFloorDb: -90, hardLimitDb: -60, startupVolumeDb: -70, chimeEnabled: false });
        mouseClick(button("launchToggle"));
        tryCompare(view, "launchState", "disabled");
        view.tab = 1;
        mouseClick(button("restoreDefaults"));
        verify(view.confirming && !part("settingsTabs").visible);
        verify(part("restoreCancel").visualFocus, "the focus is on Cancel");
        compare(part("restoreCeiling").text, "The volume ceiling will be −20 dB.");
        keyClick(Qt.Key_Return);
        verify(!view.confirming);
        compare(store.hardLimitDb, -60);
        mouseClick(button("restoreDefaults"));
        mouseClick(button("restoreConfirm"));
        for (const key in store.defaults) compare(store[key], store.defaults[key], key);
        verify(!view.confirming);
        compare(view.tab, 1);
        tryCompare(view, "launchState", "enabled");
    }

    // ---- the rest

    function test_powering_on_shows_in_the_header() {
        verify(!part("settingsPoweringOn").visible);
        flyout.ampIp = "192.0.2.1";
        flyout.online = true;
        flyout.powerState = "Booting";
        verify(part("settingsPoweringOn").visible);
        verify(!part("settingsPoweringOn").truncated);
    }

    function test_tab_reaches_every_control_data() {
        return [
            { tag: "General", tab: 0, names: ["themePicker", "iconPicker", "showVolumeToggle", "launchToggle"] },
            { tag: "Volume", tab: 1, names: ["stepPicker", "startupStepper/stepDown", "startupStepper/stepUp", "floorStepper/stepDown",
                "floorStepper/stepUp", "ceilingStepper/stepDown", "ceilingStepper/stepUp"] },
            { tag: "Feedback", tab: 2, names: ["chimeToggle", "sourcePicker", "fileButton", "playButton"] }
        ];
    }
    function test_tab_reaches_every_control(data) {
        store.write({ chimeSourceMode: "file", chimeSoundFile: "/a.oga" });
        view.tab = data.tab;
        view.forceActiveFocus();
        const all = ["settingsBack"].concat(view.tabs.map(name => "settingsTab:" + name), data.names, ["restoreDefaults", "githubLink"]);
        for (const name of all) {
            keyClick(Qt.Key_Tab);
            const item = name.split("/").reduce((parent, child) => findChild(parent, child), flyout);
            verify(item.visualFocus && findChild(item, "focusRing").visible, name);
        }
    }
}
