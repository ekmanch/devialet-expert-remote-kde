// QtTest for the settings store: first run, the copy from Plasma's old
// storage, bad values and the volume limits. Run by scripts/test-qml.sh,
// which gives the files a temporary directory of their own.

import QtCore
import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

TestCase {
    id: tc
    name: "SettingsStore"

    readonly property url folder: StandardPaths.writableLocation(StandardPaths.TempLocation)
    property int files: 0
    property url location

    // What Plasma's storage holds when nothing was ever changed.
    readonly property var oldDefaults: ({
        theme: "system", transparencyEnabled: true, transparencyPercent: 90,
        panelIconStyle: "dial", panelIconShowVolume: true,
        volumeStepDb: 1, volumeFloorDb: -50, hardLimitDb: -10, startupVolumeDb: -40,
        chimeEnabled: true, chimeSourceMode: "follow", chimePinnedTheme: "ocean", chimeSoundFile: ""
    })
    // Different from the default in every key.
    readonly property var changed: ({
        theme: "light", panelIconStyle: "level", panelIconShowVolume: false,
        volumeStepDb: 0.5, volumeFloorDb: -60, hardLimitDb: -20, startupVolumeDb: -35,
        chimeEnabled: false, chimeSourceMode: "file", chimePinnedTheme: "freedesktop", chimeSoundFile: "/tmp/a b.oga"
    })

    Component { id: storeComponent; SettingsStore { location: tc.location } }
    Component { id: fileComponent; Settings { location: tc.location } }

    function init() {
        tc.files += 1;
        tc.location = tc.folder + "/settings-" + tc.files + ".conf";
    }

    function writeFile(values) {
        const file = fileComponent.createObject(tc);
        for (const key in values) file.setValue(key, values[key]);
        file.sync();
        file.destroy();
        wait(0);
    }
    function writeText(text) {
        const request = new XMLHttpRequest();
        request.open("PUT", tc.location);
        request.send(text);
        tryCompare(request, "readyState", XMLHttpRequest.DONE);
        // Without QML_XHR_ALLOW_FILE_WRITE=1 nothing is written.
        const check = new XMLHttpRequest();
        check.open("GET", tc.location);
        check.send();
        tryCompare(check, "readyState", XMLHttpRequest.DONE);
        compare(check.responseText, text);
    }
    // What is on the disk, which Settings may not have caught up with.
    function readText() {
        const request = new XMLHttpRequest();
        request.open("GET", tc.location);
        request.send();
        tryCompare(request, "readyState", XMLHttpRequest.DONE);
        return request.responseText;
    }
    function readFile(key) {
        const file = createTemporaryObject(fileComponent, tc);
        return file.value(key);
    }
    function started(old) {
        const store = createTemporaryObject(storeComponent, tc);
        store.start(Object.assign({}, tc.oldDefaults, old));
        return store;
    }
    function checkValues(store, expected) {
        for (const key in expected) compare(store[key], expected[key], key);
    }

    function test_first_run_with_old_defaults() {
        const store = started({});
        checkValues(store, store.defaults);
    }

    function test_first_run_copies_every_setting() {
        const store = started(tc.changed);
        compare(Object.keys(tc.changed).sort(), Object.keys(store.defaults).sort());
        checkValues(store, tc.changed);
    }

    function test_settings_survive_a_restart_and_are_copied_once() {
        const first = storeComponent.createObject(tc);
        first.start(Object.assign({}, tc.oldDefaults, tc.changed));
        tryVerify(() => first.saved);
        first.destroy();
        wait(0);
        const store = started({ theme: "dark", transparencyPercent: 30, hardLimitDb: -5 });
        checkValues(store, tc.changed);
    }

    function test_old_opacity_data() {
        return [
            { tag: "dark 100", theme: "dark", percent: 100, expected: "dark" },
            { tag: "dark 80", theme: "dark", percent: 80, expected: "dark" },
            { tag: "dark 79", theme: "dark", percent: 79, expected: "frosted" },
            { tag: "dark 45", theme: "dark", percent: 45, expected: "frosted" },
            { tag: "dark 44", theme: "dark", percent: 44, expected: "glass" },
            { tag: "dark 0", theme: "dark", percent: 0, expected: "glass" },
            { tag: "dark, transparency off", theme: "dark", enabled: false, percent: 30, expected: "dark" },
            { tag: "light", theme: "light", percent: 30, expected: "light" },
            { tag: "glass stays", theme: "glass", percent: 60, expected: "glass" },
            { tag: "system, dark desktop, 60", theme: "system", percent: 60, dark: true, expected: "frosted" },
            { tag: "system, dark desktop, 30", theme: "system", percent: 30, dark: true, expected: "glass" },
            { tag: "system, dark desktop, 90", theme: "system", percent: 90, dark: true, expected: "system" },
            { tag: "system, light desktop", theme: "system", percent: 30, dark: false, expected: "system" }
        ];
    }
    function test_old_opacity(data) {
        const store = started({ theme: data.theme, transparencyEnabled: data.enabled !== false, transparencyPercent: data.percent });
        // The desktop's answer comes later; nothing is decided without it.
        if (data.theme === "system") compare(store.theme, "system");
        store.systemDark = data.dark === true;
        store.systemSchemeKnown = true;
        compare(store.theme, data.expected);
        // Only once.
        store.write({ theme: "dark" });
        store.systemSchemeKnown = false;
        store.systemSchemeKnown = true;
        compare(store.theme, "dark");
    }

    // The file is there: the old storage no longer counts.
    function test_missing_key_reads_as_default() {
        writeFile({ hardLimitDb: "-20" });
        const store = started({ theme: "light", hardLimitDb: -5 });
        checkValues(store, Object.assign({}, store.defaults, { hardLimitDb: -20 }));
    }

    // Counts as no file: the settings come from the old storage once more,
    // and the file is a proper one afterwards.
    function test_file_without_our_settings_data() {
        return [
            { tag: "empty", text: "" },
            { tag: "not a settings file", text: "}{ hello\n[General\ntheme\n" },
            { tag: "a setting we do not know", text: "[General]\ncolour=red\n" },
            { tag: "our setting in another group", text: "[Old]\ntheme=glass\n" }
        ];
    }
    function test_file_without_our_settings(data) {
        writeText(data.text);
        const first = storeComponent.createObject(tc);
        first.start(Object.assign({}, tc.oldDefaults, tc.changed));
        checkValues(first, tc.changed);
        tryVerify(() => first.saved);
        first.destroy();
        wait(0);
        checkValues(started({}), tc.changed);
    }

    // The settings that can still be read are kept.
    function test_broken_line_keeps_the_other_settings() {
        writeText("[General]\nhardLimitDb=-20\n}{ hello\ntheme=glass\n");
        const store = started(tc.changed);
        checkValues(store, Object.assign({}, store.defaults, { hardLimitDb: -20, theme: "glass" }));
    }

    function test_bad_value_data() {
        return [
            { tag: "unknown theme", key: "theme", value: "copper" },
            { tag: "empty theme", key: "theme", value: "" },
            { tag: "unknown icon style", key: "panelIconStyle", value: "dot" },
            { tag: "word for a switch", key: "chimeEnabled", value: "banana" },
            { tag: "empty switch", key: "panelIconShowVolume", value: "" },
            { tag: "step not offered", key: "volumeStepDb", value: "3" },
            { tag: "word for a number", key: "hardLimitDb", value: "loud" },
            { tag: "nan", key: "hardLimitDb", value: "nan" },
            { tag: "limit above the range", key: "hardLimitDb", value: "5" },
            { tag: "limit without room for a floor", key: "hardLimitDb", value: "-96" },
            { tag: "floor below the range", key: "volumeFloorDb", value: "-200" },
            { tag: "startup above the range", key: "startupVolumeDb", value: "inf" },
            { tag: "unknown chime source", key: "chimeSourceMode", value: "radio" },
            { tag: "empty sound theme", key: "chimePinnedTheme", value: "" },
            { tag: "relative sound file", key: "chimeSoundFile", value: "a.oga" }
        ];
    }
    function test_bad_value(data) {
        writeFile({ [data.key]: data.value });
        const store = started({});
        checkValues(store, store.defaults);
        // The file is repaired too.
        tryVerify(() => String(readFile(data.key)) === String(store.defaults[data.key]));
    }

    function test_limits_data() {
        return [
            { tag: "valid", floor: -60, limit: -20, startup: -30, expected: [-60, -20, -30] },
            { tag: "floor above the limit", floor: -15, limit: -20, startup: -30, expected: [-50, -20, -30] },
            { tag: "floor equal to the limit", floor: -20, limit: -20, startup: -30, expected: [-50, -20, -30] },
            { tag: "limit below the default floor", floor: -20, limit: -70, startup: -70, expected: [-71, -70, -70] },
            { tag: "limit at the bottom", floor: -20, limit: -95.5, startup: -95.5, expected: [-96, -95.5, -95.5] },
            { tag: "startup above the limit", floor: -60, limit: -45, startup: -30, expected: [-60, -45, -45] },
            { tag: "startup below the floor", floor: -35, limit: -20, startup: -40, expected: [-35, -20, -35] }
        ];
    }
    function test_limits(data) {
        writeFile({ volumeFloorDb: data.floor, hardLimitDb: data.limit, startupVolumeDb: data.startup });
        const loaded = started({});
        compare([loaded.volumeFloorDb, loaded.hardLimitDb, loaded.startupVolumeDb], data.expected);
        loaded.write(loaded.defaults);
        checkValues(loaded, loaded.defaults);
        loaded.write({ volumeFloorDb: data.floor, hardLimitDb: data.limit, startupVolumeDb: data.startup });
        compare([loaded.volumeFloorDb, loaded.hardLimitDb, loaded.startupVolumeDb], data.expected);
    }

    // The bindings see every step of a write, and each one must be valid.
    function test_limits_are_valid_during_a_write() {
        const store = started({ volumeFloorDb: -90, hardLimitDb: -89, startupVolumeDb: -89 });
        let bad = 0;
        store._validChanged.connect(() => {
            const v = store._valid;
            if (!(v.volumeFloorDb < v.hardLimitDb && v.startupVolumeDb >= v.volumeFloorDb
                    && v.startupVolumeDb <= v.hardLimitDb)) bad += 1;
        });
        store.write({ volumeFloorDb: -5, hardLimitDb: 0, startupVolumeDb: -2 });
        checkValues(store, { volumeFloorDb: -5, hardLimitDb: 0, startupVolumeDb: -2 });
        store.write(store.defaults);
        checkValues(store, store.defaults);
        compare(bad, 0);
    }

    // Readers go from the old values to the new ones, with nothing between.
    function test_a_write_is_one_change() {
        const store = started({ volumeFloorDb: -90, hardLimitDb: -60, startupVolumeDb: -70 });
        const seen = [];
        store.volumeFloorDbChanged.connect(() => seen.push(store.volumeFloorDb));
        store.write(store.defaults);
        compare(seen, [-50]);
        checkValues(store, store.defaults);
    }

    function test_unknown_keys_are_not_stored() {
        const store = started({});
        store.write({ transparencyPercent: 30, theme: "glass" });
        compare(store.theme, "glass");
        compare(readFile("transparencyPercent"), undefined);
    }

    // ---- The hidden accent colours ----
    function test_accent_data() {
        return [
            { tag: "color code", text: "#688AA8", expected: "#688aa8" },
            { tag: "quoted", text: '"#688AA8"', expected: "#688aa8" },
            { tag: "short code", text: "#abc", expected: "#abc" },
            { tag: "steel-blue", text: "steel-blue", expected: "#688aa8" },
            { tag: "periwinkle", text: "periwinkle", expected: "#7688c8" },
            { tag: "dusty-rose", text: "Dusty-Rose ", expected: "#c9708c" },
            { tag: "unknown name", text: "copper" },
            { tag: "a name only Qt knows", text: "red" },
            { tag: "name of a JavaScript property", text: "constructor" },
            { tag: "no hash", text: "688AA8" },
            { tag: "with opacity", text: "#80688AA8" },
            { tag: "bad digit", text: "#68ZAA8" },
            { tag: "list", text: "#688AA8, #7688C8" },
            { tag: "empty", text: "" }
        ];
    }
    function test_accent(data) {
        writeText("[General]\ntheme=glass\naccentGlass=" + data.text + "\n");
        const store = started({});
        compare(store.theme, "glass");
        compare(store.accents, data.expected ? { glass: data.expected } : {});
    }

    function test_no_accent() {
        const store = started({});
        compare(store.accents, {});
        store.write({ theme: "light" });
        tryVerify(() => readFile("theme") === "light");
        compare(readFile("accentLight"), undefined);
    }

    function test_an_accent_for_each_theme() {
        writeText("[General]\naccentLight=#111111\naccentDark=#222222\naccentGlass=#333333\naccentFrosted=#444444\n");
        // None of our settings yet: they are still copied from Plasma's storage.
        const store = started(tc.changed);
        checkValues(store, tc.changed);
        compare(store.accents, { light: "#111111", dark: "#222222", glass: "#333333", frosted: "#444444" });
    }

    // Also a value that is no use, so that a typo can be corrected.
    function test_accents_survive_saving_and_restoring_defaults() {
        writeText("[General]\naccentDark=periwinkle\naccentGlass=#C9708C\naccentLight=stel-blue\n");
        const store = storeComponent.createObject(tc);
        store.start(tc.oldDefaults);
        store.write({ theme: "glass", hardLimitDb: -20 });
        store.write(store.defaults);
        tryVerify(() => store.saved);
        store.destroy();
        wait(0);
        const next = started({});
        compare(next.accents, { dark: "#7688c8", glass: "#c9708c" });
        compare(readFile("accentLight"), "stel-blue");
    }

    // Plasma is running while the file is edited, and the widget saves
    // something before the next start.
    function test_an_accent_added_by_hand_survives_the_next_save() {
        const store = started({});
        // Saved with a delay.
        tryVerify(() => readText().includes("theme=system"));
        writeText(readText() + "accentDark=dusty-rose\n");
        store.write({ theme: "dark" });
        tryVerify(() => readText().includes("theme=dark"));
        verify(readText().includes("accentDark=dusty-rose"), readText());
    }

    // ---- The OSD's hidden theme ----
    function test_osd_theme_data() {
        return [
            { tag: "light", text: "light", expected: "light" },
            { tag: "dark", text: "dark", expected: "dark" },
            { tag: "glass", text: "glass", expected: "glass" },
            { tag: "frosted, capital and space", text: "Frosted ", expected: "frosted" },
            { tag: "system", text: "system", expected: "" },
            { tag: "unknown", text: "copper", expected: "" },
            { tag: "list", text: "glass, dark", expected: "" },
            { tag: "empty", text: "", expected: "" }
        ];
    }
    function test_osd_theme(data) {
        writeText("[General]\ntheme=light\nosdTheme=" + data.text + "\n");
        const store = started({});
        compare(store.theme, "light");
        compare(store.osdTheme, data.expected);
    }

    function test_no_osd_theme() {
        const store = started({});
        compare(store.osdTheme, "");
        store.write({ theme: "light" });
        tryVerify(() => readFile("theme") === "light");
        compare(readFile("osdTheme"), undefined);
    }

    // Also a value that is no use, so that a typo can be corrected.
    function test_osd_theme_survives_saving_and_restoring_defaults_data() {
        return [{ tag: "glass", expected: "glass" }, { tag: "glas", expected: "" }];
    }
    function test_osd_theme_survives_saving_and_restoring_defaults(data) {
        writeText("[General]\nosdTheme=" + data.tag + "\n");
        const store = storeComponent.createObject(tc);
        store.start(tc.oldDefaults);
        store.write({ theme: "dark", hardLimitDb: -20 });
        store.write(store.defaults);
        compare(store.osdTheme, data.expected);
        tryVerify(() => store.saved);
        store.destroy();
        wait(0);
        compare(started({}).osdTheme, data.expected);
        compare(readFile("osdTheme"), data.tag);
    }

    // ---- The hidden switch for the blur ----
    function test_request_blur_data() {
        return [
            { tag: "false", expected: false },
            { tag: "False ", expected: false },
            { tag: "0", expected: false },
            { tag: "off", expected: false },
            { tag: "true", expected: true },
            { tag: "fals", expected: true },
            { tag: "", expected: true }
        ];
    }
    // Also a value that is no use, so that a typo can be corrected.
    function test_request_blur(data) {
        writeText("[General]\nrequestBlur=" + data.tag + "\n");
        const store = storeComponent.createObject(tc);
        store.start(tc.oldDefaults);
        compare(store.requestBlur, data.expected);
        store.write({ theme: "dark", hardLimitDb: -20 });
        store.write(store.defaults);
        compare(store.requestBlur, data.expected);
        tryVerify(() => store.saved);
        store.destroy();
        wait(0);
        compare(started({}).requestBlur, data.expected);
        verify(readText().includes("\nrequestBlur=" + data.tag + "\n"), readText());
    }

    function test_no_request_blur() {
        const store = started({});
        compare(store.requestBlur, true);
        store.write({ theme: "light" });
        tryVerify(() => readFile("theme") === "light");
        compare(readFile("requestBlur"), undefined);
    }

    // ---- Saving with `devialet-ctl settings` ----
    function test_comments_survive_saving() {
        const mine = "; my notes\n[General]\n# the look\ntheme = dark ; for now\n\n; quiet at night\nhardLimitDb=-20\n";
        writeText(mine);
        const store = started({});
        compare(store.hardLimitDb, -20);
        store.write({ theme: "glass" });
        tryVerify(() => store.saved);
        verify(readText().startsWith(mine.replace("dark", "glass")), readText());
        store.write(store.defaults);
        tryVerify(() => store.saved);
        for (const comment of ["; my notes", "# the look", "theme = system ; for now", "; quiet at night"])
            verify(readText().includes(comment), readText());
    }

    // To Qt the quote goes on to the end of the file.
    function test_a_lone_quote_in_a_comment_loses_nothing_data() {
        return [
            { tag: "above everything", before: "", hidden: "theme=glass\nhardLimitDb=-20\nosdTheme=dark\n" },
            { tag: "in the middle", before: "theme=glass\n", hidden: "hardLimitDb=-20\nosdTheme=dark\n" }
        ];
    }
    function test_a_lone_quote_in_a_comment_loses_nothing(data) {
        writeText("[General]\n" + data.before + "# my 5\" speaker\n" + data.hidden);
        const store = started({ theme: "light", hardLimitDb: -5 });
        tryVerify(() => store.saved);
        compare([store.theme, store.hardLimitDb, store.osdTheme], ["glass", -20, "dark"]);
        verify(readText().includes("# my 5\" speaker\"\n" + data.hidden), readText());
        const next = started({});
        compare([next.theme, next.hardLimitDb, next.osdTheme], ["glass", -20, "dark"]);
    }

    // Also with nothing to save.
    function test_the_file_explains_the_hidden_settings() {
        writeFile(tc.changed);
        const store = started({});
        tryVerify(() => store.saved);
        const text = readText();
        for (const line of ["#osdTheme=glass", "#accentLight=#688AA8", "#accentDark=#F1CD9E", "#requestBlur=false"])
            verify(text.includes("\n" + line + "\n"), text);
        compare(store.osdTheme, "");
        compare(store.accents, {});
        compare(store.requestBlur, true);
        checkValues(store, tc.changed);

        // Used by removing the # as the text says.
        writeText(text.replace("#osdTheme=", "osdTheme=").replace("#accentDark=", "accentDark=").replace("#requestBlur=", "requestBlur="));
        const next = started({});
        compare(next.osdTheme, "glass");
        compare(next.accents, { dark: "#f1cd9e" });
        compare(next.requestBlur, false);
        checkValues(next, tc.changed);
    }

    function test_quick_changes_all_arrive() {
        const store = started({});
        for (let db = -11; db >= -40; --db) store.write({ hardLimitDb: db });
        store.write({ theme: "light" });
        store.write({ chimeEnabled: false });
        tryVerify(() => store.saved);
        const next = started({});
        checkValues(next, { hardLimitDb: -40, theme: "light", chimeEnabled: false, volumeFloorDb: -50 });
    }

    function test_any_file_name_survives_data() {
        return ["/a b.oga", "/å, b;c=d.oga", "/it's \"loud\".oga", "/back\\slash $HOME `id`.oga", "/100%25 #1.oga", "/line\nbreak.oga"]
            .map(path => ({ tag: path }));
    }
    function test_any_file_name_survives(data) {
        const store = started({});
        store.write({ chimeSoundFile: data.tag });
        tryVerify(() => store.saved);
        compare(started({}).chimeSoundFile, data.tag);
    }

    // The setting counts anyway, and is saved with the next one.
    function test_a_failed_save_is_repeated_with_the_next_change_data() {
        return [
            { tag: "error", command: "false" },
            { tag: "not installed", command: "/nonexistent/devialet-ctl settings" },
            { tag: "no answer", command: "sleep 30 #" }
        ];
    }
    function test_a_failed_save_is_repeated_with_the_next_change(data) {
        const store = started({});
        tryVerify(() => store.saved);
        const command = store.settingsCommand;
        store.settingsCommand = data.command;
        store._watchdog.interval = 300;
        store.write({ theme: "glass" });
        compare(store.theme, "glass");
        tryVerify(() => store._failed);
        compare(readFile("theme"), "system");
        store._watchdog.interval = 10000;
        store.settingsCommand = command;
        store.write({ chimeEnabled: false });
        tryVerify(() => store.saved);
        compare(readFile("theme"), "glass");
        compare(readFile("chimeEnabled"), "false");
    }
}
