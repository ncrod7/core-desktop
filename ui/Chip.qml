import QtQuick

Rectangle {
    id: chipItem
    property alias text: chipLabel.text
    property bool active: false
    signal clicked()
    implicitWidth: chipLabel.implicitWidth + 16
    implicitHeight: 20
    opacity: enabled ? 1 : 0.4
    color: chipMouse.containsMouse || active ? "#ffffff" : Theme.chip
    Label {
        id: chipLabel
        anchors.centerIn: parent
        color: "#000000"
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
