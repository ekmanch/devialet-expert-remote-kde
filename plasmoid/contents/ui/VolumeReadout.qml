// The large line under the header: the volume, or in words why there is none
// ("Standby", "Powering on…", "Not responding", "Not connected").
//
// Every state is its own set of items at fixed positions; only one set is
// visible. The digits are equally wide, so the "dB" after them moves only when
// the number gets a digit more or less.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: readout
    objectName: "volumeReadout"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    // FlyoutContent.ampState: none | offline | booting | standby | on.
    required property string ampState
    // undefined | number - the slider's live value, so a drag is followed.
    required property var volumeDb
    // "" | "on" | "off" - what was sent to an amp that does not respond.
    required property string powerRequest
    // False while the flyout is hidden or Plasma's animations are off.
    required property bool animate

    // One decimal, with a real minus sign.
    readonly property string volumeText: readout.volumeDb === undefined ? "—"
        : Number(readout.volumeDb).toFixed(1).replace("-", "−")

    width: 212
    height: 60

    // Positions are the design's flyout coordinates; this item starts at
    // 0, 63 in the flyout.
    readonly property real originY: 63

    Item {
        objectName: "volumeNumber"
        visible: readout.ampState === "on"

        FlyoutLabel {
            id: dbValueLabel
            objectName: "dbValueLabel"
            theme: readout.theme
            x: 19
            boxY: 64.36 - readout.originY
            boxHeight: 49.28
            fontLine: 1.366   // Manrope's
            text: readout.volumeText
            elide: Text.ElideNone
            font.family: readout.theme.fontVolume
            font.weight: Font.Normal
            font.pixelSize: 44
            font.letterSpacing: -2
            font.kerning: false
            font.features: readout.theme.tabularDigits
            color: readout.colors.ink
        }

        FlyoutLabel {
            objectName: "dbUnitLabel"
            theme: readout.theme
            x: dbValueLabel.x + dbValueLabel.implicitWidth + 7
            boxY: 91 - readout.originY
            boxHeight: 20
            text: "dB"
            font.pixelSize: 15
            color: readout.colors.secondary
        }
    }

    FlyoutLabel {
        objectName: "standbyLabel"
        visible: readout.ampState === "standby"
        theme: readout.theme
        x: 19
        boxY: 74 - readout.originY
        boxHeight: 30
        text: "Standby"
        font.pixelSize: 23
        font.letterSpacing: -0.6
        color: readout.colors.ink
    }

    Item {
        objectName: "poweringOn"
        visible: readout.ampState === "booting"

        // A dim ring with its brighter half on top, one turn in 1.05 s.
        Item {
            id: progressRing
            objectName: "progressRing"
            x: 19
            y: 80 - readout.originY
            width: 18
            height: 18

            readonly property real stroke: readout.colors.isLight ? 2.5 : 2

            Rectangle {
                anchors.fill: parent
                radius: 9
                color: "transparent"
                border.width: progressRing.stroke
                border.color: readout.colors.spinnerTrack
            }

            Shape {
                id: arc
                objectName: "progressArc"
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                RotationAnimation on rotation {
                    running: readout.animate && readout.ampState === "booting"
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: 1050
                }
                ShapePath {
                    strokeWidth: progressRing.stroke
                    strokeColor: readout.colors.starting
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap
                    PathAngleArc {
                        centerX: 9
                        centerY: 9
                        radiusX: 9 - progressRing.stroke / 2
                        radiusY: 9 - progressRing.stroke / 2
                        startAngle: -135
                        sweepAngle: 180
                    }
                }
            }
        }

        FlyoutLabel {
            objectName: "poweringOnLabel"
            theme: readout.theme
            x: readout.colors.isLight ? 45 : 47
            boxY: 76 - readout.originY
            boxHeight: 26
            text: "Powering on…"
            font.weight: Font.Normal
            font.pixelSize: 20
            font.letterSpacing: readout.colors.isLight ? -0.35 : -0.6
            color: readout.colors.starting
        }
    }

    Item {
        objectName: "notResponding"
        visible: readout.ampState === "offline"

        LucideIcon {
            objectName: "notRespondingIcon"
            x: 19
            y: 80 - readout.originY
            glyph: "circle-alert"
            size: 16
            color: readout.colors.powerOff
        }

        FlyoutLabel {
            objectName: "notRespondingLabel"
            theme: readout.theme
            x: 45
            boxY: 76 - readout.originY
            boxHeight: 26
            text: "Not responding"
            font.pixelSize: 20
            font.letterSpacing: -0.4
            color: readout.colors.ink
        }

        FlyoutLabel {
            objectName: "powerRequestLabel"
            visible: readout.powerRequest !== ""
            theme: readout.theme
            x: 45
            boxY: 103 - readout.originY
            boxHeight: 15
            text: readout.powerRequest === "off" ? "Power off requested" : "Power on requested"
            font.pixelSize: 12
            color: readout.colors.secondary
        }
    }

    FlyoutLabel {
        objectName: "notConnectedLabel"
        visible: readout.ampState === "none"
        theme: readout.theme
        x: 19
        boxY: 76 - readout.originY
        boxHeight: 26
        text: "Not connected"
        font.pixelSize: 20
        font.letterSpacing: -0.4
        color: readout.colors.ink
    }
}
