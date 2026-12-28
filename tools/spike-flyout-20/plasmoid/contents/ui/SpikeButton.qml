// Throwaway, see main.qml.
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: button

    required property string text
    required property color ink
    property bool on: false
    signal clicked

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 28
    radius: 8
    color: button.on ? Qt.rgba(0.95, 0.64, 0.34, 0.55) : Qt.rgba(button.ink.r, button.ink.g, button.ink.b, area.containsMouse ? 0.2 : 0.1)

    Text {
        anchors.centerIn: parent
        text: button.text
        color: button.ink
        font.pixelSize: 12
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
