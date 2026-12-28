// Throwaway test applet for TODO.md 20.0.0. Not part of the widget.
// Everything it observes goes to the journal with the prefix "[spike20]".

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Dialogs as QtDialogs
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    // "plain": the picker belongs to the flyout, nothing special is done.
    // "hold": the same, but the flyout ignores losing focus meanwhile.
    // "reopen": the flyout closes and comes back on the settings view.
    property string pickerMode: "plain"
    property bool configureDelayed: false
    property string loadedSummary: ""

    function log(text: string) {
        console.log("[spike20]", Date.now() % 1000000, text);
    }

    function describeStore(): string {
        return "flag=" + store.flag + " (" + typeof store.flag + "), level=" + store.level
            + " (" + typeof store.level + "), theme=" + store.theme + ", saves=" + store.saves
            + " (" + typeof store.saves + ")";
    }

    function saveTestValues() {
        store.flag = false;
        store.level = -22.5;
        store.theme = "glass";
        store.saves += 1;
        root.log("store: saved " + root.describeStore());
    }

    // The real key set is typed the same way: typed properties come back as
    // booleans and numbers, a "var" or value() would come back as text.
    Settings {
        id: store
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/devialet-expert-remote-spike.conf"
        property bool flag: true
        property real level: -40.0
        property string theme: "system"
        property int saves: 0
    }

    PlasmaCore.Action {
        id: configureAction
        text: "Configure Phase 20 spike…"
        icon.name: "configure"
        onTriggered: {
            root.log("configure: triggered, delayed=" + root.configureDelayed);
            if (root.configureDelayed) {
                configureDelay.restart();
            } else {
                flyout.openSettings();
            }
        }
    }

    Timer {
        id: configureDelay
        interval: 200
        onTriggered: flyout.openSettings()
    }

    Component.onCompleted: {
        Plasmoid.setInternalAction("configure", configureAction);
        root.loadedSummary = root.describeStore();
        root.log("store: loaded " + root.loadedSummary);
    }

    Loader {
        id: pickerLoader
        active: false
        sourceComponent: QtDialogs.FileDialog {
            title: "Phase 20 spike: choose any file, or cancel"
            parentWindow: root.pickerMode === "reopen" ? null : flyout
            Component.onCompleted: {
                root.log("picker: open, mode=" + root.pickerMode);
                open();
            }
            onAccepted: root.pickerDone(String(selectedFile).split("/").pop())
            onRejected: root.pickerDone("cancelled")
        }
    }

    function startPicker() {
        if (root.pickerMode === "reopen") flyout.visible = false;
        pickerLoader.active = true;
    }

    function pickerDone(result: string) {
        root.log("picker: done (" + result + "), mode=" + root.pickerMode + ", flyout visible=" + flyout.visible);
        flyout.pickedFile = result;
        pickerLoader.active = false;
        if (root.pickerMode === "reopen") {
            flyout.openSettings();
        } else if (flyout.visible) {
            flyout.requestActivate();
        }
    }

    SpikeFlyout {
        id: flyout
        anchorItem: root.compactRepresentationItem
        panelLocation: Plasmoid.location
        holdOpen: pickerLoader.active && root.pickerMode === "hold"
        pickerMode: root.pickerMode
        configureDelayed: root.configureDelayed
        storeText: "Loaded at start: " + root.loadedSummary
        onLogged: text => root.log(text)
        onPickerModeChosen: mode => root.pickerMode = mode
        onPickerRequested: root.startPicker()
        onConfigureDelayToggled: root.configureDelayed = !root.configureDelayed
        onSaveRequested: root.saveTestValues()
    }

    preferredRepresentation: compactRepresentation
    compactRepresentation: MouseArea {
        Layout.minimumWidth: label.implicitWidth + 12
        Layout.minimumHeight: label.implicitHeight + 8
        onClicked: flyout.visible = !flyout.visible

        Text {
            id: label
            anchors.centerIn: parent
            text: "S20"
            color: "#F1CD9E"
            font.bold: true
        }
    }
    fullRepresentation: Item {}
    toolTipMainText: ""
    toolTipSubText: ""
}
