// Throwaway, see main.qml. The same window setup as the widget's
// FlyoutPopup.qml (PlasmaCore.Dialog, NoBackground, AppletPopup, anchored to
// the panel's full thickness), with the design's sizes, fills and shadow
// (Foundations > Measurements, Colors).

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore

PlasmaCore.Dialog {
    id: flyout

    required property Item anchorItem
    required property int panelLocation
    required property bool holdOpen
    required property string pickerMode
    required property bool configureDelayed
    required property string storeText
    property string pickedFile: "-"

    signal logged(text: string)
    signal pickerModeChosen(mode: string)
    signal pickerRequested
    signal configureDelayToggled
    signal saveRequested

    property string themeName: "Glass"
    property bool shadowOn: false
    property int cornerRadius: 16
    property bool settingsOpen: false
    property int settingsWidth: 342
    property bool autoSwitch: false

    readonly property bool isLight: flyout.themeName === "Light"
    readonly property color ink: flyout.isLight ? "#191C20" : "#FAF9F5"
    readonly property color menuFill: flyout.isLight ? "#FFFFFF" : "#282B31"
    readonly property var fills: ({
        "Light": ["#FFFFFF", "#FFFFFF"],
        "Dark": ["#2C3037", "#202227"],
        "Glass": ["#4D0D1017", "#4D0D1017"],
        "Frosted": ["#990D1017", "#990D1017"]
    })

    readonly property int cardWidth: flyout.settingsOpen ? flyout.settingsWidth : 320
    readonly property int cardHeight: flyout.settingsOpen ? 316 : 243

    // Room for the shadow (0 12 25 and 0 2 6), none on the panel's side so
    // that the card still touches the panel.
    readonly property int marginLeft: flyout.shadowOn && flyout.panelLocation !== PlasmaCore.Types.LeftEdge ? 28 : 0
    readonly property int marginRight: flyout.shadowOn && flyout.panelLocation !== PlasmaCore.Types.RightEdge ? 28 : 0
    readonly property int marginTop: flyout.shadowOn && flyout.panelLocation !== PlasmaCore.Types.TopEdge ? 16 : 0
    readonly property int marginBottom: flyout.shadowOn && flyout.panelLocation !== PlasmaCore.Types.BottomEdge ? 40 : 0
    readonly property int windowWidth: flyout.cardWidth + flyout.marginLeft + flyout.marginRight
    readonly property int windowHeight: flyout.cardHeight + flyout.marginTop + flyout.marginBottom

    // Growing raises the maximum first and shrinking lowers the minimum
    // first, so that minimum > maximum never exists, not even between two
    // assignments: KWin answers that with a fatal protocol error.
    function applySize() {
        const w = flyout.windowWidth, h = flyout.windowHeight;
        if (w >= content.Layout.minimumWidth) {
            content.Layout.maximumWidth = w;
            content.Layout.minimumWidth = w;
        } else {
            content.Layout.minimumWidth = w;
            content.Layout.maximumWidth = w;
        }
        if (h >= content.Layout.minimumHeight) {
            content.Layout.maximumHeight = h;
            content.Layout.minimumHeight = h;
        } else {
            content.Layout.minimumHeight = h;
            content.Layout.maximumHeight = h;
        }
    }
    onWindowWidthChanged: Qt.callLater(flyout.applySize)
    onWindowHeightChanged: Qt.callLater(flyout.applySize)

    function openSettings() {
        flyout.settingsOpen = true;
        flyout.visible = true;
        flyout.requestActivate();
    }

    visible: false
    type: PlasmaCore.Dialog.AppletPopup
    backgroundHints: PlasmaCore.Dialog.NoBackground
    location: flyout.panelLocation
    hideOnWindowDeactivate: !flyout.holdOpen
    visualParent: flyout.panelSpan

    onVisibleChanged: {
        flyout.logged("flyout: visible=" + flyout.visible + " view=" + (flyout.settingsOpen ? "settings" : "main"));
        if (flyout.visible) {
            flyout.requestActivate();
        } else {
            flyout.autoSwitch = false;
            flyout.settingsOpen = false;
        }
    }
    function logGeometry() {
        if (flyout.visible) flyout.logged("geometry: " + flyout.x + "," + flyout.y + " " + flyout.width + "x" + flyout.height + " edge=" + flyout.panelLocation);
    }
    onXChanged: flyout.logGeometry()
    onYChanged: flyout.logGeometry()
    onWidthChanged: flyout.logGeometry()
    onHeightChanged: flyout.logGeometry()

    // Copied from FlyoutPopup.qml: covers the panel's full thickness.
    readonly property Item panelSpan: Item {
        id: span
        parent: flyout.anchorItem
        visible: false
        enabled: false
        readonly property bool alongX: flyout.panelLocation !== PlasmaCore.Types.LeftEdge
                                    && flyout.panelLocation !== PlasmaCore.Types.RightEdge
        readonly property point iconOrigin: {
            let x = 0, y = 0;
            for (let i = flyout.anchorItem; i; i = i.parent) {
                x += i.x;
                y += i.y;
            }
            return Qt.point(x, y);
        }
        x: span.alongX ? 0 : -span.iconOrigin.x
        y: span.alongX ? -span.iconOrigin.y : 0
        width: span.alongX ? (span.parent ? span.parent.width : 0) : span.Window.width + 1
        height: span.alongX ? span.Window.height + 1 : (span.parent ? span.parent.height : 0)
    }

    mainItem: Item {
        id: content
        focus: true
        implicitWidth: flyout.windowWidth
        implicitHeight: flyout.windowHeight
        Layout.minimumWidth: 320
        Layout.maximumWidth: 320
        Layout.minimumHeight: 243
        Layout.maximumHeight: 243

        Keys.onEscapePressed: {
            if (flyout.settingsOpen) {
                flyout.settingsOpen = false;
            } else {
                flyout.visible = false;
            }
        }

        Timer {
            interval: 1500
            repeat: true
            running: flyout.autoSwitch && flyout.visible
            onTriggered: flyout.settingsOpen = !flyout.settingsOpen
        }

        // The two shadows with the card's own shape cut out of them, so a
        // translucent card does not show its shadow through itself.
        Loader {
            anchors.fill: parent
            active: flyout.shadowOn
            sourceComponent: Item {
                Item {
                    id: shadows
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    RectangularShadow {
                        x: card.x
                        y: card.y
                        width: card.width
                        height: card.height
                        radius: card.radius
                        offset.y: 12
                        blur: 25
                        color: flyout.isLight ? "#30070914" : "#4A070914"
                    }
                    RectangularShadow {
                        x: card.x
                        y: card.y
                        width: card.width
                        height: card.height
                        radius: card.radius
                        offset.y: 2
                        blur: 6
                        color: flyout.isLight ? "#22000000" : "#29000000"
                    }
                }
                Item {
                    id: hole
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    Rectangle {
                        x: card.x
                        y: card.y
                        width: card.width
                        height: card.height
                        radius: card.radius
                        color: "black"
                    }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: shadows
                    autoPaddingEnabled: false
                    maskEnabled: true
                    maskInverted: true
                    maskSource: hole
                }
            }
        }

        Rectangle {
            id: card
            x: flyout.marginLeft
            y: flyout.marginTop
            width: parent.width - flyout.marginLeft - flyout.marginRight
            height: parent.height - flyout.marginTop - flyout.marginBottom
            radius: flyout.cornerRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: flyout.settingsOpen ? flyout.menuFill : flyout.fills[flyout.themeName][0] }
                GradientStop { position: 0.87; color: flyout.settingsOpen ? flyout.menuFill : flyout.fills[flyout.themeName][1] }
            }

            ColumnLayout {
                visible: !flyout.settingsOpen
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 7

                Text {
                    text: "Devialet Expert 140 Pro"
                    color: flyout.ink
                    font.pixelSize: 15
                }
                Text {
                    text: "−40.0 dB"
                    color: flyout.ink
                    font.pixelSize: 28
                }
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: ["Light", "Dark", "Glass", "Frosted"]
                        SpikeButton {
                            required property string modelData
                            text: modelData
                            ink: flyout.ink
                            on: flyout.themeName === modelData
                            onClicked: flyout.themeName = modelData
                        }
                    }
                }
                RowLayout {
                    spacing: 6
                    SpikeButton {
                        text: "Shadow: " + (flyout.shadowOn ? "on" : "off")
                        ink: flyout.ink
                        on: flyout.shadowOn
                        onClicked: flyout.shadowOn = !flyout.shadowOn
                    }
                    SpikeButton {
                        text: "Corner radius: " + flyout.cornerRadius
                        ink: flyout.ink
                        onClicked: flyout.cornerRadius = flyout.cornerRadius === 17 ? 16 : 17
                    }
                }
                RowLayout {
                    spacing: 6
                    SpikeButton {
                        text: "Settings width: " + flyout.settingsWidth
                        ink: flyout.ink
                        onClicked: flyout.settingsWidth = flyout.settingsWidth === 342 ? 320 : 342
                    }
                    SpikeButton {
                        text: "Auto-switch: " + (flyout.autoSwitch ? "on" : "off")
                        ink: flyout.ink
                        on: flyout.autoSwitch
                        onClicked: flyout.autoSwitch = !flyout.autoSwitch
                    }
                }
                SpikeButton {
                    text: "Open settings view"
                    ink: flyout.ink
                    onClicked: flyout.settingsOpen = true
                }
            }

            ColumnLayout {
                visible: flyout.settingsOpen
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 7

                RowLayout {
                    spacing: 6
                    SpikeButton {
                        text: "← Back"
                        ink: flyout.ink
                        onClicked: flyout.settingsOpen = false
                    }
                    SpikeButton {
                        text: "Auto-switch: " + (flyout.autoSwitch ? "on" : "off")
                        ink: flyout.ink
                        on: flyout.autoSwitch
                        onClicked: flyout.autoSwitch = !flyout.autoSwitch
                    }
                }
                Text {
                    text: "SETTINGS VIEW: file picker"
                    color: flyout.ink
                    font.pixelSize: 12
                }
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: ["plain", "hold", "reopen"]
                        SpikeButton {
                            required property string modelData
                            text: modelData
                            ink: flyout.ink
                            on: flyout.pickerMode === modelData
                            onClicked: flyout.pickerModeChosen(modelData)
                        }
                    }
                }
                SpikeButton {
                    text: "Choose file… (last: " + flyout.pickedFile.slice(0, 20) + ")"
                    ink: flyout.ink
                    onClicked: flyout.pickerRequested()
                }
                SpikeButton {
                    text: "Configure… opens: " + (flyout.configureDelayed ? "after 200 ms" : "at once")
                    ink: flyout.ink
                    onClicked: flyout.configureDelayToggled()
                }
                SpikeButton {
                    text: "Save test values"
                    ink: flyout.ink
                    onClicked: flyout.saveRequested()
                }
                Text {
                    Layout.fillWidth: true
                    text: flyout.storeText
                    color: flyout.ink
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
