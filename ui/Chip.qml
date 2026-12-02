import QtQuick

Rectangle {
    id: chipItem
    property alias text: chipLabel.text
    property bool active: false
    signal clicked()
    implicitWidth: chipLabel.implicitWidth + 16
    implicitHeight: 20
    opacity: enabled ? 1 : 0.4
    color: chipMouse.containsMouse || active ? Theme.ink : Theme.chip
    Label {
        id: chipLabel
        anchors.centerIn: parent
        color: Theme.bg
        font.pixelSize: 10
    }
    MouseArea {
        id: chipMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chipItem.clicked()
    }
}
