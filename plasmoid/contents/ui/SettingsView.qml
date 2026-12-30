// The settings, in the flyout in place of the main view and of the same size:
// a header with a back arrow, three tabs of four rows, and a footer. "Restore
// defaults" swaps the tabs for a confirmation (SettingsConfirm.qml).
//
// Every change is applied and saved at once, through SettingsStore.write().
// Launch at login is the exception: its storage is systemd's own enablement
// (DaemonAutostart.qml).
//
// Every position is the design's own, in flyout coordinates.

pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: view
    objectName: "settingsView"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    required property SettingsStore settingsStore
    required property SoundThemes soundThemes
    required property DaemonAutostart autostart
    // FlyoutContent.ampState.
    required property string ampState
    // The widget's version, "" while unknown.
    required property string version
    // False while the flyout is hidden or Plasma's animations are off.
    required property bool animate

    signal closeRequested()
    // Choose the chime's sound file. The dialog is a window of its own, so
    // the flyout's window opens it.
    signal fileRequested()
    signal playRequested(string path)

    readonly property var tabs: ["General", "Volume", "Feedback"]
    property int tab: 0
    // Where the rows and the underline are, in tabs: between two of them
    // during a slide, otherwise the same as tab.
    property real shown: 0
    property bool confirming: false

    // At once, for a click and the keyboard; also ends a slide on its way.
    onTabChanged: {
        slide.stop();
        view.shown = view.tab;
    }
    // Side-scrolling: slides from wherever the rows are now.
    function slideBy(direction) {
        const from = view.shown;
        const to = Math.max(0, Math.min(view.tabs.length - 1, view.tab + direction));
        if (to === view.tab) return;
        view.tab = to;
        if (!view.animate) return;
        slide.from = from;
        slide.to = to;
        slide.start();
    }
    // Not scaled by Plasma's animation speed, like the switches: at its
    // faster settings nothing would be left to see.
    NumberAnimation {
        id: slide
        target: view
        property: "shown"
        duration: 200
        easing.type: Easing.OutCubic
    }
    onAnimateChanged: if (!view.animate) slide.complete()

    readonly property bool listOpen: themePicker.listOpen || iconPicker.listOpen || stepPicker.listOpen
        || sourcePicker.listOpen || soundThemePicker.listOpen
    // One of the General tab's two lists of five, both in the same place.
    readonly property bool tallListOpen: themePicker.listOpen || iconPicker.listOpen

    // Called each time the view opens.
    function reset() {
        view.tab = 0;
        view.confirming = false;
        view.refresh();
    }

    // What can have changed outside the widget.
    function refresh() {
        view.soundThemes.scan();
        view.soundThemes.refreshDesktopTheme();
        if (view.autostart.writing) return;
        view.autostart.lastWriteFailed = false;
        view.autostart.refresh();
    }

    // The back arrow and Escape.
    function back() {
        if (view.confirming) view.endConfirmation();
        else view.closeRequested();
    }

    function focusBack() { backButton.focusFromKeyboard(); }

    function set(key, value) { view.settingsStore.write({ [key]: value }); }

    // ---- launch at login ----
    // systemd's last answer, kept while the next one is on its way, so that
    // the row does not flicker on every query.
    property string launchState: "unknown"
    // What the switch shows: that answer, or a click systemd has not
    // confirmed yet.
    property bool launchOn: false
    // What the last click asked for.
    property bool launchAsked: false
    readonly property bool launchAvailable: view.launchState === "enabled" || view.launchState === "disabled"

    readonly property string launchProblem: {
        switch (view.launchState) {
        case "not-found": return "The service is not installed.";
        case "unsupported": return "Can’t be changed here (" + view.autostart.token + ").";
        case "error": return "Couldn’t ask systemd.";
        }
        if (!view.autostart.lastWriteFailed) return "";
        return view.launchAsked ? "Couldn’t enable. Try again." : "Couldn’t disable. Try again.";
    }

    function takeLaunchState() {
        const state = view.autostart.state;
        if (state === "querying" || state === "unknown") return;
        view.launchState = state;
        view.launchOn = state === "enabled";
    }
    Connections {
        target: view.autostart
        function onStateChanged() { view.takeLaunchState(); }
    }

    function setLaunch(on) {
        if (!view.autostart.toggleable || view.autostart.writing) return;
        view.launchAsked = on;
        view.launchOn = on;
        view.autostart.apply(on);
    }

    // ---- the chime's sound ----
    readonly property bool chimeOn: view.settingsStore.chimeEnabled
    readonly property string chimeSource: view.settingsStore.chimeSourceMode
    readonly property string chimeFile: view.settingsStore.chimeSoundFile
    // What the play button plays: the sound itself at its own level. "" =
    // there is none.
    readonly property string chimePath: view.chimeSource === "follow" ? view.soundThemes.resolveFollow()?.path ?? ""
        : view.chimeSource === "theme" ? view.soundThemes.pathFor(view.settingsStore.chimePinnedTheme)
        : view.chimeFile

    // ---- restore defaults ----
    function endConfirmation() {
        view.confirming = false;
        restoreDefaults.focusFromKeyboard();
    }
    function restore() {
        view.settingsStore.write(view.settingsStore.defaults);
        // install.sh enables the service, so that is its default.
        if (view.launchState === "disabled") view.setLaunch(true);
        view.endConfirmation();
    }

    // ---- header ----
    FlyoutButton {
        id: backButton
        objectName: "settingsBack"
        theme: view.theme
        colors: view.colors
        x: 10
        y: 7
        width: 28
        height: 28
        text: "Back"
        fill: backButton.hovered ? view.colors.menuHover : "transparent"
        onClicked: view.back()

        LucideIcon {
            x: 5.5
            y: 5.5
            glyph: "arrow-left"
            size: 17
            color: view.colors.ink
        }
    }

    FlyoutLabel {
        theme: view.theme
        x: 44
        boxY: 12
        boxHeight: 18
        text: "Remote settings"
        font.weight: Font.DemiBold
        font.pixelSize: 14
        color: view.colors.ink
    }

    FlyoutLabel {
        objectName: "settingsPoweringOn"
        visible: view.ampState === "booting"
        theme: view.theme
        x: 204
        boxY: 13
        boxHeight: 16
        width: 100
        horizontalAlignment: Text.AlignRight
        text: "Powering on…"
        font.pixelSize: 12
        color: view.colors.starting
    }

    // ---- building blocks of the tabs ----
    component Divider: Rectangle {
        x: 16
        width: 288
        height: 1
        color: view.colors.divider
    }

    // One of the four rows of a tab.
    component Row: Item {
        id: row
        required property int position
        property string label: ""
        // A second line; the label moves up for it.
        property string problem: ""

        y: 74 + 32 * row.position
        width: view.width
        height: 32

        FlyoutLabel {
            objectName: "rowLabel"
            theme: view.theme
            x: 16
            boxY: row.problem !== "" ? 1.5 : 7.5
            boxHeight: row.problem !== "" ? 15 : 17
            text: row.label
            font.pixelSize: 13
            color: view.colors.ink
        }
        FlyoutLabel {
            visible: row.problem !== ""
            theme: view.theme
            x: 16
            boxY: 16.5
            boxHeight: 14
            text: "!"
            font.weight: Font.DemiBold
            font.pixelSize: 12
            color: view.colors.powerOff
        }
        FlyoutLabel {
            objectName: "rowProblem"
            visible: row.problem !== ""
            theme: view.theme
            x: 24.5
            boxY: 16.5
            boxHeight: 14
            width: 236
            text: row.problem
            font.pixelSize: 12
            color: view.colors.ink
        }
        // The last row has the footer's line instead.
        Divider {
            visible: row.position < 3
            y: 31
        }
    }

    component Tab: Item {
        id: page
        required property int position
        readonly property bool chosen: view.tab === page.position
        // On whole device pixels, so that text and lines stay sharp.
        x: Math.round((page.position - view.shown) * view.width * Screen.devicePixelRatio) / Screen.devicePixelRatio
        visible: Math.abs(page.position - view.shown) < 1
        width: view.width
        height: view.height

        // Keys must not reach a control that is sliding out.
        onChosenChanged: {
            if (page.chosen) return;
            for (let item = view.Window.activeFocusItem; item; item = item.parent)
                if (item === page) view.forceActiveFocus();
        }
    }

    component Picker: SettingsPicker {
        theme: view.theme
        colors: view.colors
        x: 304 - width
        y: 2
    }

    component Toggle: SettingsToggle {
        theme: view.theme
        colors: view.colors
        animate: view.animate
        x: 268
        y: 5
    }

    component LimitStepper: SettingsStepper {
        theme: view.theme
        colors: view.colors
        x: 192
        y: 1.5
    }

    Item {
        id: main
        objectName: "settingsTabs"
        anchors.fill: parent
        visible: !view.confirming
        // The rows end at the flyout's edges while they slide.
        clip: true

        // ---- tabs ----
        Repeater {
            model: view.tabs

            delegate: FlyoutButton {
                id: tabButton
                required property string modelData
                required property int index
                readonly property bool chosen: view.tab === tabButton.index
                objectName: "settingsTab:" + tabButton.modelData

                theme: view.theme
                colors: view.colors
                x: 19 + 94 * tabButton.index
                y: 41
                width: 94
                height: 28
                text: tabButton.modelData
                checkable: true
                checked: tabButton.chosen
                onClicked: view.tab = tabButton.index

                FlyoutLabel {
                    objectName: "tabLabel"
                    theme: view.theme
                    boxY: 5.5
                    boxHeight: 17
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: tabButton.modelData
                    font.pixelSize: 13
                    font.weight: tabButton.chosen ? Font.DemiBold : Font.Medium
                    color: tabButton.chosen || tabButton.hovered ? view.colors.ink : view.colors.secondary
                }
            }
        }

        Rectangle {
            objectName: "tabUnderline"
            x: 39.5 + 94 * view.shown
            y: 70
            width: 53
            height: 2
            radius: 1
            color: view.colors.tabUnderline
        }

        // ---- General ----
        Tab {
            objectName: "generalTab"
            position: 0

            Row {
                position: 0
                label: "Theme"

                // Its own list and the panel icons' cover it; hidden meanwhile,
                // or its corners would show outside the list's rounder ones.
                Picker {
                    id: themePicker
                    objectName: "themePicker"
                    width: 118
                    menuY: 0
                    opacity: view.tallListOpen ? 0 : 1
                    name: "Theme"
                    options: [{ value: "system", label: "Follow system" }, { value: "light", label: "Light" },
                        { value: "dark", label: "Dark" }, { value: "glass", label: "Glass" }, { value: "frosted", label: "Frosted" }]
                    value: view.settingsStore.theme
                    onChosen: value => view.set("theme", value)
                }
            }
            Row {
                position: 1
                label: "Panel icon"

                Picker {
                    id: iconPicker
                    objectName: "iconPicker"
                    // As wide as the theme picker above it.
                    width: 118
                    // Where the theme list is.
                    menuY: -32
                    name: "Panel icon"
                    options: [{ value: "dial", label: "Dial", panelIcon: "dial" }, { value: "level", label: "Level", panelIcon: "level" },
                        { value: "needle", label: "Needle", panelIcon: "needle" }, { value: "knob", label: "Knob", panelIcon: "knob" },
                        { value: "speaker", label: "Speaker", panelIcon: "speaker" }]
                    value: view.settingsStore.panelIconStyle
                    onChosen: value => view.set("panelIconStyle", value)
                }
            }
            Row {
                position: 2
                label: "Show volume in panel"

                Toggle {
                    objectName: "showVolumeToggle"
                    text: "Show volume in panel"
                    checked: view.settingsStore.panelIconShowVolume
                    onClicked: view.set("panelIconShowVolume", !view.settingsStore.panelIconShowVolume)
                }
            }
            Row {
                objectName: "launchRow"
                position: 3
                label: "Launch at login"
                problem: view.launchProblem

                Toggle {
                    objectName: "launchToggle"
                    y: 5.5
                    text: "Launch at login"
                    description: view.launchProblem
                    available: view.launchAvailable
                    checked: view.launchOn
                    onClicked: view.setLaunch(!view.launchOn)
                }
            }
        }

        // ---- Volume ----
        // The floor stays below the ceiling, and the startup volume between
        // the two; SettingsStore moves it along with a limit that passes it.
        Tab {
            objectName: "volumeTab"
            position: 1

            Row {
                position: 0
                label: "Volume step"

                Picker {
                    id: stepPicker
                    objectName: "stepPicker"
                    width: 72
                    menuWidth: 120
                    name: "Volume step"
                    options: view.settingsStore.choices.volumeStepDb.map(db => ({ value: db, label: db + " dB" }))
                    value: view.settingsStore.volumeStepDb
                    onChosen: value => view.set("volumeStepDb", value)
                }
            }
            Row {
                position: 1
                label: "Startup & source switch"

                LimitStepper {
                    objectName: "startupStepper"
                    name: "startup volume"
                    value: view.settingsStore.startupVolumeDb
                    from: view.settingsStore.volumeFloorDb
                    to: view.settingsStore.hardLimitDb
                    onStepped: value => view.set("startupVolumeDb", value)
                }
            }
            Row {
                position: 2
                label: "Volume floor"

                LimitStepper {
                    objectName: "floorStepper"
                    name: "volume floor"
                    value: view.settingsStore.volumeFloorDb
                    from: view.settingsStore.minDb
                    to: view.settingsStore.hardLimitDb - 1
                    onStepped: value => view.set("volumeFloorDb", value)
                }
            }
            Row {
                position: 3
                label: "Volume ceiling"

                LimitStepper {
                    objectName: "ceilingStepper"
                    y: 2
                    name: "volume ceiling"
                    value: view.settingsStore.hardLimitDb
                    from: view.settingsStore.volumeFloorDb + 1
                    to: view.settingsStore.maxDb
                    onStepped: value => view.set("hardLimitDb", value)
                }
            }
        }

        // ---- Feedback ----
        Tab {
            objectName: "feedbackTab"
            position: 2

            Row {
                position: 0
                label: "Volume feedback chime"

                Toggle {
                    objectName: "chimeToggle"
                    text: "Volume feedback chime"
                    checked: view.chimeOn
                    onClicked: view.set("chimeEnabled", !view.chimeOn)
                }
            }
            Row {
                position: 1
                label: "Chime sound"

                Picker {
                    id: sourcePicker
                    objectName: "sourcePicker"
                    width: 120
                    available: view.chimeOn
                    opacity: view.chimeOn ? 1.0 : 0.52
                    name: "Chime sound"
                    options: [{ value: "follow", label: "System theme" }, { value: "theme", label: "Choose theme" },
                        { value: "file", label: "Custom file" }]
                    value: view.chimeSource
                    onChosen: value => view.set("chimeSourceMode", value)
                }
            }
            Row {
                position: 2
                label: view.chimeSource === "file" ? "Audio file" : "Sound theme"

                FlyoutLabel {
                    objectName: "systemThemeName"
                    visible: view.chimeSource === "follow"
                    theme: view.theme
                    x: 112
                    boxY: 7
                    boxHeight: 17
                    width: 192
                    horizontalAlignment: Text.AlignRight
                    opacity: view.chimeOn ? 1.0 : 0.52
                    text: view.soundThemes.followDisplayName()
                    font.pixelSize: 13
                    color: view.colors.secondary
                }

                // The room below it is two rows high.
                Picker {
                    id: soundThemePicker
                    objectName: "soundThemePicker"
                    visible: view.chimeSource === "theme"
                    width: 120
                    menuY: 26
                    visibleRows: Math.min(2, soundThemePicker.options.length)
                    available: view.chimeOn && soundThemePicker.options.length > 0
                    opacity: view.chimeOn ? 1.0 : 0.52
                    name: "Sound theme"
                    options: view.soundThemes.themes.map(theme => ({ value: theme.id, label: theme.name }))
                    value: view.settingsStore.chimePinnedTheme
                    fallbackLabel: view.settingsStore.chimePinnedTheme
                    onChosen: value => view.set("chimePinnedTheme", value)
                }

                FlyoutButton {
                    id: fileButton
                    objectName: "fileButton"
                    visible: view.chimeSource === "file"
                    theme: view.theme
                    colors: view.colors
                    x: 160
                    y: 2
                    width: 144
                    height: 27
                    radius: view.theme.radiusSm
                    available: view.chimeOn
                    opacity: view.chimeOn ? 1.0 : 0.52
                    text: "Choose audio file"
                    description: view.chimeFile
                    fill: fileButton.hovered ? Qt.tint(view.colors.menuHover, view.colors.controlHover) : view.colors.menuHover
                    onClicked: view.fileRequested()

                    FlyoutLabel {
                        objectName: "fileName"
                        theme: view.theme
                        x: 11
                        boxY: 5
                        boxHeight: 17
                        width: 122
                        text: view.chimeFile !== "" ? view.chimeFile.substring(view.chimeFile.lastIndexOf("/") + 1) : "Choose…"
                        font.pixelSize: 13
                        color: view.colors.ink
                    }
                }
            }
            Row {
                position: 3
                label: "Preview chime"

                FlyoutButton {
                    id: playButton
                    objectName: "playButton"
                    theme: view.theme
                    colors: view.colors
                    x: 276
                    y: 2
                    width: 28
                    height: 28
                    available: view.chimeOn && view.chimePath !== ""
                    opacity: playButton.available ? 1.0 : view.theme.unavailableOpacity
                    text: "Preview chime"
                    fill: playButton.down ? view.colors.stepPress
                        : playButton.hovered ? view.colors.controlHover : "transparent"
                    onClicked: view.playRequested(view.chimePath)

                    LucideIcon {
                        x: 6
                        y: 6
                        glyph: "play"
                        size: 16
                        color: view.colors.settingsAccent
                    }
                }
            }
        }

        // No hover and no clicks on rows that are moving.
        MouseArea {
            visible: slide.running
            y: 74
            width: parent.width
            height: 131
            hoverEnabled: true
        }

        // ---- footer ----
        Divider { y: 205 }

        FlyoutButton {
            id: restoreDefaults
            objectName: "restoreDefaults"
            theme: view.theme
            colors: view.colors
            x: 10
            y: 207
            width: 108
            height: 28
            text: "Restore defaults"
            fill: restoreDefaults.hovered ? view.colors.menuHover : "transparent"
            onClicked: {
                view.confirming = true;
                confirmation.focusCancel();
            }

            FlyoutLabel {
                theme: view.theme
                x: 6
                boxY: 5.5
                boxHeight: 17
                text: restoreDefaults.text
                font.pixelSize: 13
                color: view.colors.ink
            }
        }

        FlyoutLabel {
            objectName: "settingsVersion"
            visible: view.version !== ""
            theme: view.theme
            x: 130
            boxY: 213.5
            boxHeight: 16
            width: 108.5
            horizontalAlignment: Text.AlignRight
            text: "v" + view.version
            font.pixelSize: 12
            color: view.colors.secondary
        }

        // The two tall lists end in the middle of it, so it goes meanwhile.
        FlyoutButton {
            id: githubLink
            objectName: "githubLink"
            visible: !view.tallListOpen
            theme: view.theme
            colors: view.colors
            x: 248.5
            y: 207.5
            width: 55.5
            height: 28
            radius: 5
            text: "GitHub"
            description: "Opens the project page in the browser"
            onClicked: Qt.openUrlExternally("https://github.com/ekmanch/devialet-expert-remote-kde")

            FlyoutLabel {
                theme: view.theme
                boxY: 6
                boxHeight: 16
                text: githubLink.text
                font.pixelSize: 12
                font.underline: githubLink.hovered
                color: view.colors.ink
            }
            LucideIcon {
                x: 40
                y: 5.5
                glyph: "arrow-up-right"
                size: 18
                color: view.colors.ink
            }
        }
    }

    SettingsConfirm {
        id: confirmation
        objectName: "settingsConfirm"
        anchors.fill: parent
        visible: view.confirming
        theme: view.theme
        colors: view.colors
        defaultCeilingDb: view.settingsStore.defaults.hardLimitDb
        onCancelled: view.endConfirmation()
        onConfirmed: view.restore()
    }

    // ---- side-scrolling between the tabs ----
    SideScroll {
        id: sideScroll
        onStep: direction => view.slideBy(direction)
    }
    // Above everything, for the wheel alone. Takes the vertical one too, so
    // nothing below it reacts to that.
    MouseArea {
        objectName: "settingsWheel"
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            if (!view.listOpen && !view.confirming) sideScroll.scroll(wheel.angleDelta, wheel.pixelDelta, wheel.phase);
        }
    }
}
