// The one owner of every setting: keys, defaults, validation and the file
// they are stored in, ~/.config/devialet-expert-remote.conf. Root-anchored
// in main.qml and forwarded (docs/DESIGN.md §3, §4).
//
// Read the properties below; change settings only with write(). They are
// always valid, whatever the file says. Launch at login is not here: its
// storage is systemd's own unit enablement (DaemonAutostart.qml).
//
// The file is read once, by start(), so a hand edit counts from the next
// Plasma start. It is written by `devialet-ctl settings`, which keeps the
// user's comments: QtCore.Settings would delete them (docs/DESIGN.md §4).

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import org.kde.plasma.plasma5support as P5Support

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

    // The settings in use. Only ever replaced as a whole, so that readers see
    // a write as one change.
    property var _valid: store.defaults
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
    // them. `devialet-ctl settings` puts their explanation into the file.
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

    // Whether the flyout and the OSD ask KWin for blur. Hidden and kept in the
    // file like the accents: `requestBlur`, false for people whose blur comes
    // from another effect.
    property bool requestBlur: true
    function _readRequestBlur() {
        const raw = store._file.value("requestBlur");
        const text = String(raw ?? "true").trim().toLowerCase();
        const off = ["false", "0", "off"].includes(text);
        if (!off && !["true", "1", "on"].includes(text)) console.warn("[SettingsStore] requestBlur is neither true nor false:", raw);
        store.requestBlur = !off;
    }

    // The tests point this at a file of their own.
    property url location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/devialet-expert-remote.conf"

    // Only for reading with value(): a property in here, or setValue(), would
    // make Settings write the file.
    readonly property Settings _file: Settings { location: store.location }

    // A setting from the file, or undefined if it is not there or not usable.
    // It comes as text, or as a list if it has a comma and no quotes.
    function _read(key) {
        const raw = store._file.value(key);
        if (raw === undefined) return undefined;
        const text = String(raw).trim();
        switch (typeof store.defaults[key]) {
        case "boolean": return /^(true|1)$/i.test(text) ? true : /^(false|0)$/i.test(text) ? false : undefined;
        case "number": return text !== "" && isFinite(Number(text)) ? Number(text) : undefined;
        default: return typeof raw === "string" ? raw : undefined;
        }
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
        const old = store._valid;
        store._valid = store.validated(next);
        // Also what the validation changed.
        const keys = Object.keys(store.defaults).filter(key =>
            changes[key] !== undefined || store._valid[key] !== old[key]);
        for (const key of keys) delete store._ifMissing[key];
        store._save(keys);
    }

    // ---- Saving ----
    property string settingsCommand: "devialet-ctl settings"
    // Settings still to be saved. One command runs at a time, because each
    // one reads the file and replaces it; what changes meanwhile goes into the
    // next one, with its latest value.
    property var _unsaved: ({})
    // Those of them that start() did not find. Qt reads a missing quote, even
    // in a # comment, as going on to the next one, and does not see what is in
    // between. The command closes the quote and leaves the settings that turn
    // up alone; then the file is read again.
    property var _ifMissing: ({})
    // The settings the running command saves, or null.
    property var _saving: null
    // A failed save is not repeated by itself, but with the next change.
    property bool _failed: false
    readonly property bool saved: store._saving === null && !store._failed

    function _save(keys) {
        for (const key of keys) store._unsaved[key] = store._valid[key];
        if (store._saving === null) store._startSaving();
    }
    // The command strings stay few (docs/DESIGN.md §5): a change is one
    // setting with one of its values, and Restore defaults is always the same.
    function _startSaving() {
        const quoted = text => "'" + String(text).replace(/'/g, "'\\''") + "'";
        const path = decodeURIComponent(String(store.location).replace(/^file:\/\//, ""));
        const values = Object.keys(store._unsaved).sort().map(key =>
            " " + quoted(key + (store._ifMissing[key] ? "?=" : "=") + store._unsaved[key]));
        store._saving = store._unsaved;
        store._unsaved = {};
        store._watchdog.restart();
        store._exec.connectSource(store.settingsCommand + " " + quoted(path) + values.join(""));
    }
    function _finishSaving(error) {
        store._watchdog.stop();
        const more = Object.keys(store._unsaved).length > 0;
        store._failed = error !== "";
        if (store._failed) {
            console.warn("[SettingsStore] the settings were not saved:", error);
            store._unsaved = Object.assign({}, store._saving, store._unsaved);
        }
        store._saving = null;
        if (more) store._startSaving();
        else if (!store._failed && Object.keys(store._ifMissing).length > 0) {
            store._ifMissing = {};
            store._file.sync();
            store._load();
        }
    }
    readonly property P5Support.DataSource _exec: P5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            const code = data["exit code"];
            store._finishSaving(code === 0 ? "" : "exit code " + code + " " + String(data["stderr"]).trim());
        }
    }
    // A command that never answers must not block every later save.
    readonly property Timer _watchdog: Timer {
        interval: 10000
        onTriggered: {
            for (const source of Array.from(store._exec.connectedSources)) store._exec.disconnectSource(source);
            store._finishSaving("no answer");
        }
    }

    // Everything from the file, with what is in use for a missing setting.
    function _load() {
        store._readAccents();
        store._readOsdTheme();
        store._readRequestBlur();
        const values = {};
        for (const key in store.defaults) values[key] = store._read(key) ?? store._valid[key];
        store._valid = store.validated(values);
    }

    // Call once at startup, with the widget's old Plasma storage. Also
    // puts missing settings and, in place of bad ones, the validated values
    // into the file.
    function start(old) {
        store._load();
        const keys = Object.keys(store.defaults);
        const missing = keys.filter(key => store._file.value(key) === undefined);
        for (const key of missing) store._ifMissing[key] = true;
        // A file with none of our keys, such as one that cannot be parsed,
        // counts as no file.
        if (missing.length === keys.length) {
            console.log("[SettingsStore] no settings file yet, copying the settings from Plasma's storage");
            const first = {};
            for (const key of keys) first[key] = old[key] ?? store.defaults[key];
            store._valid = store.validated(first);
            store._save(keys);
            store._oldOpacity = old.transparencyEnabled ? old.transparencyPercent : 100;
            store._convertOldTheme();
            return;
        }
        // With nothing to repair too: the explanation of the hidden settings
        // may be missing.
        store._save(keys.filter(key => store._read(key) !== store._valid[key]));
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
