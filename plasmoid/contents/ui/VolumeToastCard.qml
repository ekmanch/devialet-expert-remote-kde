// What the volume OSD shows (design, "Volume OSD › …" frames): speaker icon,
// level bar and volume. VolumeToast.qml is its window.
//
// Muting changes the icon and dims the bar; the volume stays. Every part has a
// fixed place, and the number is right-aligned with equally wide digits, so
// nothing moves when the volume or mute changes.

pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: card

    required property Theme theme
    required property FlyoutPalette colors
    // undefined | number
    required property var volumeDb
    // 0..1 between the floor and the ceiling.
    required property real fraction
    required property bool muted

    implicitWidth: 320
    implicitHeight: 56

    FlyoutSurface {
        anchors.fill: parent
        colors: card.colors
        radius: card.theme.radiusOsd
        degrees: 180
    }

    LucideIcon {
        objectName: "osdIcon"
        x: 17.5
        y: 16.5
        size: 23
        // No wave at the floor, one up to half of the range, two above it.
        glyph: card.muted ? "volume-x-osd"
            : card.fraction <= 0 ? "volume"
            : card.fraction <= 0.5 ? "volume-1" : "volume-2"
        color: card.muted ? card.colors.muteOn : card.colors.ink
    }

    Item {
        objectName: "osdLevel"
        x: 56
        y: 26
        width: 153
        height: 4
        opacity: card.muted ? card.theme.unavailableOpacity : 1
        // Dimmed as one picture, or the track would show through the fill.
        layer.enabled: card.muted

        Rectangle {
            objectName: "osdTrack"
            // As thick as the flyout's slider.
            y: (parent.height - height) / 2
            width: parent.width
            height: card.colors.isLight ? 3 : 4
            radius: height / 2
            color: card.colors.sliderTrack

            Rectangle {
                objectName: "osdFill"
                width: parent.width * card.fraction
                height: parent.height
                radius: parent.radius
                color: card.colors.sliderFill
            }
        }
    }

    FlyoutLabel {
        objectName: "osdVolume"
        theme: card.theme
        x: 215
        width: 64.41
        boxY: 13.45
        boxHeight: 28
        fontLine: 1.366   // Manrope's
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideNone
        // One decimal, with a real minus sign.
        text: card.volumeDb === undefined ? "—" : Number(card.volumeDb).toFixed(1).replace("-", "−")
        font.family: card.theme.fontVolume
        font.weight: Font.Normal
        font.pixelSize: 24
        font.letterSpacing: -1.08
        font.kerning: false
        font.features: card.theme.tabularDigits
        color: card.colors.ink
    }

    FlyoutLabel {
        objectName: "osdUnit"
        theme: card.theme
        x: 285.49
        boxY: 23.59
        boxHeight: 17
        text: "dB"
        font.pixelSize: 13
        color: card.colors.secondary
    }
}
