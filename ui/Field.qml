import QtQuick

Rectangle {
    id: fieldItem
    property alias text: fieldInput.text
    signal accepted()
    implicitHeight: 26
    implicitWidth: 280
    color: "transparent"
    border.color: fieldInput.activeFocus ? Theme.ink : Theme.dim
    border.width: 1
    TextInput {
        id: fieldInput
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.ink
        selectionColor: Theme.ink
        selectedTextColor: "#000000"
        font.family: Theme.mono
        font.pixelSize: 12
        clip: true
        onAccepted: fieldItem.accepted()
    }
}
