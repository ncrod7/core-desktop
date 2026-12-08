import QtQuick
import QtQuick.Controls as QQC2

// Desplegable con la estética de Field: lista oscura con buscador y una muestra de cada opción en su fuente.
Rectangle {
    id: select
    property var model: []
    property string value
    // Muestra cada opción escrita en su propia fuente (para listas de fuentes).
    property bool fontPreview: false
    property string placeholder: "Sin elegir"
    signal activated(string value)
    implicitHeight: 26
    implicitWidth: 280
    color: "transparent"
    border.color: popup.visible || mouse.containsMouse ? Theme.ink : Theme.dim
    border.width: 1

    Text {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 26
        verticalAlignment: Text.AlignVCenter
        text: select.value || select.placeholder
        color: select.value ? Theme.ink : Theme.dim
        font.family: Theme.mono
        font.pixelSize: 12
        elide: Text.ElideRight
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        text: popup.visible ? "▴" : "▾"
        color: Theme.dim
        font.pixelSize: 11
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.visible ? popup.close() : popup.open()
    }

    QQC2.Popup {
        id: popup
        y: select.height + 2
        width: select.width
        height: Math.min(300, 40 + list.count * 24)
        padding: 1
        onOpened: { filter.text = ""; filter.forceActiveFocus(); list.positionViewAtIndex(Math.max(0, list.model.indexOf(select.value)), ListView.Center) }
        background: Rectangle { color: Theme.bg; border.color: Theme.ink; border.width: 1 }
        contentItem: Column {
            Field {
                id: filter
                width: parent.width
                border.width: 0
                onAccepted: if (list.count) { select.activated(list.model[0]); popup.close() }
                Text {
                    visible: !filter.text
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8
                    text: "Buscar…"
                    color: Theme.dim
                    font.family: Theme.mono
                    font.pixelSize: 11
                }
            }
            Rectangle { width: parent.width; height: 1; color: Theme.rule }
            ListView {
                id: list
                width: parent.width
                height: popup.height - filter.height - 3
                clip: true
                model: select.model.filter(o => o.toLowerCase().includes(filter.text.toLowerCase()))
                boundsBehavior: Flickable.StopAtBounds
                QQC2.ScrollBar.vertical: Scroll {}
                delegate: Rectangle {
                    id: item
                    required property string modelData
                    readonly property bool current: modelData === select.value
                    width: list.width
                    height: 24
                    color: itemMouse.containsMouse ? Theme.ink : current ? Theme.shade(0.15) : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: sample.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: (item.current ? "› " : "") + item.modelData
                        color: itemMouse.containsMouse ? Theme.bg : Theme.ink
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    Text {
                        id: sample
                        visible: select.fontPreview
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "12:34"
                        color: itemMouse.containsMouse ? Theme.bg : Theme.dim
                        font.family: item.modelData
                        font.weight: item.modelData === "Doto" ? Font.Black : Font.Normal
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { select.activated(item.modelData); popup.close() }
                    }
                }
            }
        }
    }
}
