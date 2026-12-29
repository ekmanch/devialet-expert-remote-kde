// Minus, a whole number of dB, plus. Steps of 1 dB between "from" and "to";
// the button that would leave them is dimmed.
//
// Shows "value" and only asks for a change, through stepped(). The number is
// right-aligned and its digits are equally wide, so its last digit and "dB"
// stay in place at every value.

pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: stepper

    required property Theme theme
    // Colour tokens (FlyoutPalette.qml), forwarded by the owner.
    required property FlyoutPalette colors
    // What is stepped, for screen readers.
    required property string name
    required property real value
    required property real from
    required property real to

    signal stepped(real value)

    width: 112
    height: 28

    // With a real minus sign, and never "−0".
    readonly property string valueText: {
        const whole = Math.round(stepper.value);
        return (whole < 0 ? "−" + -whole : "0") + " dB";
    }

    component StepButton: FlyoutButton {
        id: stepButton
        required property string glyph
        required property int direction
        // Takes over the keyboard focus when this one reaches the end.
        required property FlyoutButton opposite

        theme: stepper.theme
        colors: stepper.colors
        width: 28
        height: 28
        description: stepper.valueText
        available: stepButton.direction < 0 ? stepper.value > stepper.from : stepper.value < stepper.to
        opacity: stepButton.available ? 1.0 : stepper.theme.unavailableOpacity
        autoRepeat: true
        fill: stepButton.down ? stepper.colors.stepPress
            : stepButton.hovered ? stepper.colors.controlHover : "transparent"
        onClicked: {
            const keyboard = stepButton.visualFocus;
            stepper.stepped(Math.max(stepper.from, Math.min(stepper.to, stepper.value + stepButton.direction)));
            if (keyboard && !stepButton.available) stepButton.opposite.focusFromKeyboard();
        }

        LucideIcon {
            x: 8
            y: 8
            glyph: stepButton.glyph
            size: 12
            color: stepper.colors.ink
        }
    }

    StepButton {
        id: downButton
        objectName: "stepDown"
        glyph: "minus-bold"
        direction: -1
        opposite: upButton
        text: "Lower " + stepper.name
    }

    FlyoutLabel {
        objectName: "stepValue"
        theme: stepper.theme
        x: 30
        boxY: 5.5
        boxHeight: 17
        width: 48
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideNone
        text: stepper.valueText
        font.pixelSize: 13
        font.features: stepper.theme.tabularDigits
        color: stepper.colors.stepperValue
    }

    StepButton {
        id: upButton
        objectName: "stepUp"
        x: 84
        glyph: "plus-bold"
        direction: 1
        opposite: downButton
        text: "Raise " + stepper.name
    }
}
