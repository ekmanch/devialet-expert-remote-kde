// The flyout's volume row: minus, slider, plus.
//
// Signal-up only: no D-Bus or exec calls here. FlyoutContent runs
// devialet-ctl and calls pendingAmpState.notifyVolume() in response to
// stepRequested and sliderReleased.
//
// "volumeDb" is PendingAmpState's shared pending-or-confirmed value, not a
// local mirror, so no drag/step debounce is needed here: notifyVolume()
// writes the value in the same tick before its D-Bus call, and the daemon
// resolves confirmed-vs-expired (docs/DESIGN.md §3).

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

Item {
    id: volumeBlock
    objectName: "volumeBlock"

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    // undefined | number - see header comment.
    required property var volumeDb
    // Shared, root-anchored volume-range config (floor/hard-limit/step dB)
    // - see VolumeSettings.qml.
    required property VolumeSettings volumeSettings
    // Power gate (known-gotchas #10): every volume input needs an amp that
    // answers and is On. The amp drops commands while Off or Booting, and the
    // daemon's 400 ms pending mask would then snap the value back, so the
    // control is not offered.
    required property bool interactive
    // False when there is no volume to show (no amp, or not responding): the
    // track stays, without a fill or a thumb.
    required property bool hasReading

    // The slider's live value, so the readout follows a drag; undefined
    // without a reading.
    readonly property var liveVolumeDb: volumeBlock.volumeDb === undefined ? undefined : volumeSlider.value

    // -1 / +1, one per button click/autoRepeat tick, wheel notch or arrow key.
    signal stepRequested(int direction)
    // Final value on slider release - FlyoutContent sends it and calls
    // pendingAmpState.notifyVolume().
    signal sliderReleased(real value)

    width: 288
    height: 42
    opacity: volumeBlock.interactive ? 1.0 : 0.46
    // Dimmed as one picture: each part on its own would let the track and the
    // fill show through the thumb.
    layer.enabled: !volumeBlock.interactive

    component StepButton: FlyoutButton {
        id: stepButton
        required property string glyph
        required property int direction

        theme: volumeBlock.theme
        colors: volumeBlock.colors
        y: 3
        width: 36
        height: 36
        radius: 18
        available: volumeBlock.interactive
        opacity: volumeBlock.interactive ? 1.0 : 0.55
        autoRepeat: true
        // The slider's arrow keys take the same steps.
        tabStop: false
        fill: stepButton.down ? volumeBlock.colors.stepPress
            : stepButton.hovered ? volumeBlock.colors.controlHover : "transparent"
        onClicked: volumeBlock.stepRequested(stepButton.direction)

        LucideIcon {
            x: 8
            y: 8
            glyph: stepButton.glyph
            size: 20
            color: volumeBlock.colors.ink
        }
    }

    StepButton {
        objectName: "volumeDownButton"
        x: 0
        glyph: "minus"
        direction: -1
        text: "Volume down"
    }

    T.Slider {
        id: volumeSlider
        objectName: "volumeSlider"
        // Half a thumb wider than the track on each side, so the thumb's
        // centre travels the whole track.
        x: 42
        width: 204
        height: volumeBlock.height
        padding: 0
        from: volumeBlock.volumeSettings.floorDb
        to: volumeBlock.volumeSettings.hardLimitDb
        stepSize: volumeBlock.volumeSettings.stepDb
        snapMode: T.Slider.SnapOnRelease
        enabled: volumeBlock.interactive
        Accessible.name: "Volume"

        // The daemon-resolved pending-or-confirmed value drives "value"
        // except while dragging - see the header comment for why no other
        // holdout is needed.
        Binding {
            target: volumeSlider
            property: "value"
            value: volumeBlock.volumeDb !== undefined ? volumeBlock.volumeDb : volumeBlock.volumeSettings.floorDb
            when: !volumeSlider.pressed
        }

        onPressedChanged: {
            if (!volumeSlider.pressed) {
                volumeBlock.sliderReleased(volumeSlider.value);
            }
        }

        // The arrow keys are volume steps like any other, at the wheel's
        // pace when held. The Slider's own handling would move the thumb
        // without sending anything.
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Right || event.key === Qt.Key_Up) volumePacer.notch(1);
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Down) volumePacer.notch(-1);
            else return;
            event.accepted = true;
        }

        background: Rectangle {
            objectName: "volumeTrack"
            // Centred on the thumb, at 21, in either thickness.
            x: 7
            y: 21 - height / 2
            width: 190
            height: volumeBlock.colors.isLight ? 3 : 4
            radius: 2
            color: volumeBlock.colors.sliderTrack

            Rectangle {
                objectName: "volumeFill"
                visible: volumeBlock.hasReading
                width: volumeSlider.visualPosition * parent.width
                height: parent.height
                radius: 2
                color: volumeBlock.colors.sliderFill
            }
        }

        // The handle keeps the slider's geometry at 14; the disc painted in
        // it grows on hover in Light, where it has no shadow to lift it.
        handle: Item {
            objectName: "volumeThumb"
            x: volumeSlider.visualPosition * (volumeSlider.width - width)
            y: 14
            width: 14
            height: 14
            visible: volumeBlock.hasReading

            Kirigami.ShadowedRectangle {
                anchors.centerIn: parent
                width: volumeBlock.colors.isLight && (volumeSlider.hovered || volumeSlider.pressed) ? 16 : 14
                height: width
                radius: width / 2
                color: volumeBlock.colors.sliderThumb
                shadow.size: volumeBlock.colors.isLight ? 0 : 4
                shadow.yOffset: 1
                shadow.color: volumeBlock.colors.isLight ? "transparent" : "#77000000"
            }

            FocusRing {
                objectName: "focusRing"
                colors: volumeBlock.colors
                controlRadius: 7
                visible: volumeSlider.visualFocus
            }
        }

        // Spaces notches into evenly timed steps - see WheelStepPacer.qml
        // and VolumeSettings.wheelStepMinIntervalMs.
        WheelStepPacer {
            id: volumePacer
            intervalMs: volumeBlock.volumeSettings.wheelStepMinIntervalMs
            onStep: direction => volumeBlock.stepRequested(direction)
        }

        // Scroll to adjust volume. acceptedButtons: Qt.NoButton lets
        // press/drag pass through to the Slider underneath (the same
        // technique as org.kde.desktop's own style).
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton

            // Accumulates sub-notch wheel deltas into whole 120-unit
            // "notches" before stepping - one stepRequested() call per
            // physical notch, matching org.kde.desktop's own Slider.qml
            // convention.
            property int wheelDelta: 0

            onWheel: (wheel) => {
                // Blocked while actively dragging - the Slider's "value"
                // binding above is suppressed until release, and release
                // unconditionally sends the drag position.
                if (volumeSlider.pressed) return;

                const delta = (wheel.angleDelta.y || -wheel.angleDelta.x) * (wheel.inverted ? -1 : 1);
                wheelDelta += delta;
                while (wheelDelta >= 120) {
                    wheelDelta -= 120;
                    volumePacer.notch(1);
                }
                while (wheelDelta <= -120) {
                    wheelDelta += 120;
                    volumePacer.notch(-1);
                }
            }
        }
    }

    StepButton {
        objectName: "volumeUpButton"
        x: 252
        glyph: "plus"
        direction: 1
        text: "Volume up"
    }
}
