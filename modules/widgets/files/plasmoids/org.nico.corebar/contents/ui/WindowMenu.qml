import QtQuick
import org.kde.kirigami as Kirigami

// Menú de una ventana (clic derecho en Core Bar). Los elementos vienen de theme.menuItems() en una lista plana,
// para que el teclado los recorra en orden; aquí se reparten según su tipo (kind):
// tool = botón cuadrado de estado, half = media anchura, desk = casilla de escritorio, label/hint = texto, row = fila.
Item {
    id: wm
    required property var theme
    readonly property var t: theme.menuTask
    readonly property var items: theme.menuItems(t)
    readonly property real gap: 6
    // Lo que hace el botón bajo el ratón o el cursor del teclado.
    readonly property string hint: {
        const e = items[theme.menuCursor]
        return e && (e.kind === "tool" || e.kind === "half" || e.kind === "desk") ? e.text : ""
    }
    width: 300
    height: body.implicitHeight + 24

    function trigger(i) {
        const e = items[i]
        if (!e || e.sep || e.on === false)
            return
        e.run()
        if (!e.keep)
            theme.menuTask = null
    }

    component Txt: Text {
        color: wm.theme.ink
        font.family: wm.theme.mono
        font.pixelSize: 11
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        // Trazados en escala de grises: el antialias subpíxel deja bordes de colores sobre el diálogo translúcido.
        renderType: Text.CurveRendering
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    focus: true
    Keys.onEscapePressed: theme.menuTask = null
    Keys.onDownPressed: theme.moveCursor(items, 1)
    Keys.onUpPressed: theme.moveCursor(items, -1)
    Keys.onRightPressed: theme.moveCursor(items, 1)
    Keys.onLeftPressed: theme.moveCursor(items, -1)
    Keys.onReturnPressed: trigger(theme.menuCursor)
    Keys.onEnterPressed: trigger(theme.menuCursor)

    Column {
        id: body
        x: 12; y: 12
        width: wm.width - 24
        spacing: 10

        // Cabecera: icono, aplicación, título y escritorio de la ventana.
        Row {
            width: parent.width
            spacing: 10
            Kirigami.Icon {
                width: 28; height: 28
                anchors.verticalCenter: parent.verticalCenter
                source: wm.t ? wm.t.icon : ""
            }
            Column {
                width: parent.width - 38 - deskTag.width - 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Txt { width: parent.width; text: wm.t ? wm.t.app : ""; font.pixelSize: 12 }
                Txt {
                    width: parent.width
                    text: wm.t ? wm.t.title : ""
                    color: wm.theme.dim
                    font.pixelSize: 10; font.letterSpacing: 0
                    font.capitalization: Font.MixedCase
                }
            }
            Rectangle {
                id: deskTag
                anchors.verticalCenter: parent.verticalCenter
                width: deskText.implicitWidth + 12; height: 20
                color: "transparent"
                border.width: 1; border.color: wm.theme.rule
                Txt { id: deskText; anchors.centerIn: parent; text: wm.t ? wm.t.where : ""; color: wm.theme.dim; font.pixelSize: 10 }
            }
        }

        Flow {
            width: parent.width
            spacing: wm.gap
            Repeater {
                model: wm.items
                delegate: Item {
                    id: e
                    required property var modelData
                    required property int index
                    readonly property string kind: modelData.sep ? "sep" : modelData.kind || "row"
                    readonly property bool usable: !modelData.sep && modelData.on !== false
                    readonly property bool hot: usable && (mouse.containsMouse || wm.theme.menuCursor === index)
                    // En las filas el estado activo es solo un punto; en botones y casillas, relleno.
                    readonly property bool checked: modelData.checked === true && kind !== "row"
                    readonly property color fore: modelData.danger ? wm.theme.alert : wm.theme.ink
                    readonly property real full: parent.width
                    width: kind === "tool" ? (full - 5 * wm.gap) / 6
                         : kind === "half" ? (full - wm.gap) / 2
                         : kind === "desk" ? Math.max(34, deskLabel.implicitWidth + 16)
                         : full
                    height: ({ tool: 40, half: 32, desk: 26, sep: 1, label: 14, hint: 12 })[kind] || 28

                    // Discreto: con el ratón o el teclado encima, un velo tenue; activo, borde de tinta y velo algo mayor.
                    Rectangle {
                        anchors.fill: parent
                        visible: e.kind !== "label" && e.kind !== "hint"
                        opacity: e.usable || e.checked || e.kind === "sep" ? 1 : 0.35
                        color: e.kind === "sep" ? wm.theme.rule
                             : e.hot && e.modelData.danger ? Qt.rgba(wm.theme.alert.r, wm.theme.alert.g, wm.theme.alert.b, 0.12)
                             : e.hot ? wm.theme.shade(e.checked ? 0.2 : 0.09)
                             : e.checked ? wm.theme.shade(0.14) : "transparent"
                        border.width: e.kind === "row" || e.kind === "sep" ? 0 : 1
                        border.color: e.checked ? wm.theme.ink : e.hot ? wm.theme.shade(0.45) : wm.theme.rule
                    }
                    // Las filas marcan el foco con una raya a la izquierda.
                    Rectangle {
                        visible: e.kind === "row" && e.hot
                        width: 2; height: parent.height
                        color: e.fore
                    }
                    PixelIcon {
                        visible: e.kind === "tool" || e.kind === "half"
                        x: e.kind === "tool" ? (parent.width - width) / 2 : 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: e.modelData.icon || ""
                        color: e.fore
                        opacity: e.usable || e.checked ? 1 : 0.35
                    }
                    Txt {
                        id: deskLabel
                        visible: e.kind !== "tool" && e.kind !== "sep"
                        anchors.verticalCenter: parent.verticalCenter
                        x: e.kind === "desk" ? (parent.width - width) / 2 : e.kind === "half" ? 31 : e.kind === "row" ? 8 : 0
                        width: e.kind === "desk" ? implicitWidth : parent.width - x - 8
                        text: e.kind === "hint" ? wm.hint : e.modelData.short || e.modelData.text || ""
                        color: e.kind === "label" || e.kind === "hint" ? wm.theme.dim
                             : !e.usable && !e.checked ? wm.theme.shade(0.35) : e.fore
                        font.pixelSize: e.kind === "label" || e.kind === "hint" ? 9 : 11
                        font.letterSpacing: e.kind === "label" ? 2 : 1
                    }
                    // Marca de activo en las filas (p. ej. «En todos los escritorios»).
                    Rectangle {
                        visible: e.kind === "row" && e.modelData.checked === true
                        anchors.right: parent.right; anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6
                        color: wm.theme.ink
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        enabled: e.usable
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: wm.theme.menuCursor = e.index
                        onExited: if (wm.theme.menuCursor === e.index) wm.theme.menuCursor = -1
                        onClicked: wm.trigger(e.index)
                    }
                }
            }
        }
    }
}
