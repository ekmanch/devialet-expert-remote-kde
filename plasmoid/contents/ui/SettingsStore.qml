// The one owner of every setting: keys, defaults, validation and the file
// they are stored in, ~/.config/devialet-expert-remote.conf. Root-anchored
// in main.qml and forwarded (docs/DESIGN.md §3, §4).
//
// Read the properties below; change settings only with write(). They are
// always valid, whatever the file says. Launch at login is not here: its
// storage is systemd's own unit enablement (DaemonAutostart.qml).
//
// QtCore.Settings does not notice a changed file, so a hand edit counts
// from the next Plasma start.

import QtCore
import QtQuick

QtObject {
    id: store

    readonly property var defaults: ({
        theme: "system",
        panelIconStyle: "dial",
        panelIconShowVolume: true,
        volumeStepDb: 1,
        volumeFloorDb: -50,
        hardLimitDb: -10,
        startupVolumeDb: -40,
        chimeEnabled: true,
        chimeSourceMode: "follow",
        chimePinnedTheme: "ocean",
        chimeSoundFile: ""
    })
    // The keys that take one of a few values.
    readonly property var choices: ({
        theme: ["system", "light", "dark", "glass", "frosted"],
        panelIconStyle: ["dial", "level", "needle", "knob", "speaker"],
        volumeStepDb: [0.5, 1, 2],
        chimeSourceMode: ["follow", "theme", "file"]
    })
    // The Expert Pro's volume range.
    readonly property real minDb: -96
    readonly property real maxDb: 0

    // The new settings while write() puts them into the file one by one, so
    // that readers see a write as one change. Otherwise null.
    property var _writing: null
    readonly property var _valid: store._writing ?? store.validated(store._stored())
    readonly property string theme: store._valid.theme
    readonly property string panelIconStyle: store._valid.panelIconStyle
    readonly property bool panelIconShowVolume: store._valid.panelIconShowVolume
    readonly property real volumeStepDb: store._valid.volumeStepDb
    // UI-only, trims the slider's low end; never reaches the wire.
    readonly property real volumeFloorDb: store._valid.volumeFloorDb
    // Feeds the protocol crate's clamp.
    readonly property real hardLimitDb: store._valid.hardLimitDb
    readonly property real startupVolumeDb: store._valid.startupVolumeDb
    readonly property bool chimeEnabled: store._valid.chimeEnabled
    readonly property string chimeSourceMode: store._valid.chimeSourceMode
    // The sound theme's directory id, not its display name.
    readonly property string chimePinnedTheme: store._valid.chimePinnedTheme
    // An absolute path; "" while nothing is picked.
    readonly property string chimeSoundFile: store._valid.chimeSoundFile

    // The user's own accent colours, "#rgb" or "#rrggbb", for the themes that
    // have a usable one in the file. Hidden: set by hand only (README), as
    // accentLight, accentDark, accentGlass and accentFrosted. Read once by
    // start(). Not in `defaults`, so nothing here writes, repairs or resets
    // them, and Settings leaves keys it does not know in the file.
    property var accents: ({})
    readonly property var accentNames: ({
        "steel-blue": "#688aa8",
        "periwinkle": "#7688c8",
        "dusty-rose": "#c9708c"
    })
    function _readAccents() {
        const found = {};
        for (const theme of ["light", "dark", "glass", "frosted"]) {
            const key = "accent" + theme[0].toUpperCase() + theme.slice(1);
            const raw = store._file.value(key);
            if (raw === undefined) continue;
            const text = String(raw).trim().toLowerCase();
            const color = store.accentNames[text] ?? text;
            if (/^#([0-9a-f]{3}|[0-9a-f]{6})$/.test(color)) found[theme] = color;
            else console.warn("[SettingsStore] " + key + " is neither a color code nor a known name:", raw);
        }
        store.accents = found;
    }

    // The OSD's own theme, or "" to follow the flyout's. Hidden and kept in
    // the file like the accents: `osdTheme`, one of the four themes.
    property string osdTheme: ""
    function _readOsdTheme() {
        const raw = store._file.value("osdTheme");
        const text = String(raw ?? "").trim().toLowerCase();
        const known = ["light", "dark", "glass", "frosted"].includes(text);
        if (raw !== undefined && !known) console.warn("[SettingsStore] osdTheme is not light, dark, glass or frosted:", raw);
        store.osdTheme = known ? text : "";
    }

    // The tests point this at a file of their own.
    property url location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/devialet-expert-remote.conf"

    // Typed, because an untyped property comes back from the file as text
    // ("false" is truthy). Text that is no number leaves the default.
    readonly property Settings _file: Settings {
        location: store.location
        property string theme: store.defaults.theme
        property string panelIconStyle: store.defaults.panelIconStyle
        property bool panelIconShowVolume: store.defaults.panelIconShowVolume
        property real volumeStepDb: store.defaults.volumeStepDb
        property real volumeFloorDb: store.defaults.volumeFloorDb
        property real hardLimitDb: store.defaults.hardLimitDb
        property real startupVolumeDb: store.defaults.startupVolumeDb
        property bool chimeEnabled: store.defaults.chimeEnabled
        property string chimeSourceMode: store.defaults.chimeSourceMode
        property string chimePinnedTheme: store.defaults.chimePinnedTheme
        property string chimeSoundFile: store.defaults.chimeSoundFile
    }

    function _stored() {
        const values = {};
        for (const key in store.defaults) values[key] = store._file[key];
        return values;
    }

    // A full set of settings with every bad value replaced by its default.
    // The ceiling is the safety limit, so the floor and the startup volume
    // give way to it, never the other way round.
    function validated(values) {
        const v = Object.assign({}, values);
        for (const key in store.choices)
            if (!store.choices[key].includes(v[key])) v[key] = store.defaults[key];
        for (const key of ["volumeFloorDb", "hardLimitDb", "startupVolumeDb"])
            if (!(v[key] >= store.minDb && v[key] <= store.maxDb)) v[key] = store.defaults[key];
        // No room for a floor below it.
        if (v.hardLimitDb === store.minDb) v.hardLimitDb = store.defaults.hardLimitDb;
        if (v.volumeFloorDb >= v.hardLimitDb)
            v.volumeFloorDb = store.defaults.volumeFloorDb < v.hardLimitDb
                ? store.defaults.volumeFloorDb : Math.max(store.minDb, v.hardLimitDb - 1);
        v.startupVolumeDb = Math.min(v.hardLimitDb, Math.max(v.volumeFloorDb, v.startupVolumeDb));
        if (v.chimePinnedTheme === "") v.chimePinnedTheme = store.defaults.chimePinnedTheme;
        if (!v.chimeSoundFile.startsWith("/")) v.chimeSoundFile = store.defaults.chimeSoundFile;
        return v;
    }

    // Apply and save. Pass settings that depend on each other in one call:
    // the result is validated as a whole. Unknown keys are ignored.
    function write(changes) {
        const next = Object.assign({}, store._valid);
        for (const key in store.defaults)
            if (changes[key] !== undefined) next[key] = changes[key];
        const valid = store.validated(next);
        store._writing = valid;
        for (const key in valid) store._file[key] = valid[key];
        store._writing = null;
    }

    // Call once at startup, with the widget's old Plasma storage. Also
    // puts the validated values into the file, so that a bad one is gone
    // from it.
    function start(old) {
        store._readAccents();
        store._readOsdTheme();
        const keys = Object.keys(store.defaults);
        // Before Settings writes its defaults, about half a second from
        // now. A file with none of our keys, such as one that cannot be
        // parsed, counts as no file.
        if (keys.every(key => store._file.value(key) === undefined)) {
            console.log("[SettingsStore] no settings file yet, copying the settings from Plasma's storage");
            store.write(old);
            store._oldOpacity = old.transparencyEnabled ? old.transparencyPercent : 100;
            store._convertOldTheme();
            return;
        }
        // Any other text would read as true, an empty one as false.
        for (const key of keys) {
            const raw = store._file.value(key);
            if (typeof store.defaults[key] === "boolean" && raw !== undefined && !/^(true|false|0|1)$/i.test(String(raw)))
                store._file[key] = store.defaults[key];
        }
        store.write({});
    }

    // ---- The old opacity slider, turned into a theme on the first run ----
    // Bound to SystemScheme in main.qml. Its answer arrives after start().
    property bool systemSchemeKnown: false
    property bool systemDark: true
    onSystemSchemeKnownChanged: store._convertOldTheme()

    // -1: nothing (left) to convert.
    property int _oldOpacity: -1
    function _convertOldTheme() {
        if (store._oldOpacity < 0) return;
        if (store._oldOpacity < 80) {
            if (store.theme === "system" && !store.systemSchemeKnown) return;
            if (store.theme === "dark" || (store.theme === "system" && store.systemDark))
                store.write({ theme: store._oldOpacity < 45 ? "glass" : "frosted" });
        }
        store._oldOpacity = -1;
    }
}
