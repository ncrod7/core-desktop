import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

// Dashboard en los modos minimalistas. Sin animaciones en bucle: solo transiciones cortas al cambiar un dato.
//   instrument  aparato de laboratorio: retícula de puntos, marcas de corte, cifras en Doto, un solo acento
//   dots        matriz de puntos: reloj Ndot centrado, medidores de puntos, un punto rojo de firma
//   glass       cristal: tarjetas translúcidas redondeadas, letra del sistema fina, buscador en píldora
Item {
    id: zen
    required property var r
    required property string mode

    readonly property real u: Math.max(0.4, Math.min(width / 1920, height / 1080))
    // Inter si está; si no, Noto Sans (viene con Plasma). La fuente del sistema puede ser mono (look la pone así).
    readonly property string sans: ["Inter", "Noto Sans"].find(f => Qt.fontFamilies().indexOf(f) >= 0) || Kirigami.Theme.defaultFont.family
    readonly property string ndot: Qt.fontFamilies().indexOf("Ndot 57") >= 0 ? "Ndot 57" : "Doto"
    readonly property string hhmm: zen.pad(r.now.getHours()) + ":" + zen.pad(r.now.getMinutes())
    readonly property var links: r.parsePairs(r.cfg.priLinks)
    function pad(n) { return (n < 10 ? "0" : "") + n }
    function day(fmt) { return Qt.locale().toString(r.now, fmt) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    component Mono: Text {
        color: zen.r.ink
        font.family: zen.r.mono
        font.pixelSize: 16 * zen.u
        font.letterSpacing: 3 * zen.u
        font.capitalization: Font.AllUppercase
    }
    component Link: Mono {
        id: link
        required property var modelData
        required property int index
        property bool hot: linkMouse.containsMouse
        MouseArea {
            id: linkMouse
            anchors.fill: parent
            anchors.margins: -6 * zen.u
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Qt.openUrlExternally(link.modelData.b)
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: zen.mode === "dots" ? dots : zen.mode === "glass" ? glass : instrument
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    }

    // ================= instrument =================
    Component {
        id: instrument
        Item {
            // Retícula de puntos: se pinta una vez (y al cambiar de tamaño o de esquema).
            Canvas {
                anchors.fill: parent
                opacity: 0.35
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                property color c: zen.r.rule
                onCChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d"), s = 48 * zen.u
                    ctx.clearRect(0, 0, width, height)
                    ctx.fillStyle = String(c)
                    for (let x = s; x < width; x += s)
                        for (let y = s; y < height; y += s)
                            ctx.fillRect(Math.round(x), Math.round(y), 2, 2)
                }
            }
            // Marcas de corte en las esquinas.
            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    readonly property real m: 56 * zen.u
                    x: index % 2 ? parent.width - m - width / 2 : m - width / 2
                    y: index > 1 ? parent.height - m - height / 2 : m - height / 2
                    width: 24 * zen.u; height: width
                    Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: zen.r.dim }
                    Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: zen.r.dim }
                }
            }

            Column {
                x: 120 * zen.u; y: 110 * zen.u
                spacing: 18 * zen.u
                Mono { text: "core / instrument"; color: zen.r.dim; font.pixelSize: 13 * zen.u }
                Text {
                    id: clock
                    text: zen.hhmm
                    color: zen.r.ink
                    renderType: Text.CurveRendering
                    font.family: "Doto"; font.weight: Font.Black
                    font.pixelSize: 300 * zen.u
                    lineHeight: 0.8
                }
                Rectangle { width: clock.width; height: 1; color: zen.r.rule }
                Row {
                    spacing: 28 * zen.u
                    Mono { text: zen.day("ddd dd MMM").replace(/\./g, ""); font.pixelSize: 22 * zen.u }
                    Mono { text: "S" + zen.r.isoWeek; color: zen.r.dim; font.pixelSize: 22 * zen.u }
                    Mono { text: Math.round(zen.r.yearProgress * 100) + "% año"; color: zen.r.dim; font.pixelSize: 22 * zen.u }
                }
            }

            Column {
                anchors.right: parent.right; anchors.rightMargin: 120 * zen.u
                y: 110 * zen.u
                spacing: 10 * zen.u
                Text {
                    anchors.right: parent.right
                    text: zen.r.wTemp.replace("C", "")
                    color: zen.r.ink
                    renderType: Text.CurveRendering
                    font.family: "Doto"; font.weight: Font.Black
                    font.pixelSize: 120 * zen.u
                }
                Mono { anchors.right: parent.right; text: zen.r.cfg.city + "  —  " + zen.r.wCond; color: zen.r.dim; font.pixelSize: 14 * zen.u }
                Item { width: 1; height: 30 * zen.u }
                Repeater {
                    model: [["cpu", zen.r.cpu], ["ram", zen.r.mem], ["dsk", zen.r.disk]]
                    delegate: Row {
                        id: meterRow
                        required property var modelData
                        anchors.right: parent.right
                        spacing: 16 * zen.u
                        Mono { text: modelData[0]; color: zen.r.dim; font.pixelSize: 13 * zen.u; anchors.verticalCenter: parent.verticalCenter }
                        // Barra de 20 segmentos, como los píxeles de Doto.
                        Row {
                            spacing: 3 * zen.u
                            anchors.verticalCenter: parent.verticalCenter
                            Repeater {
                                model: 20
                                delegate: Rectangle {
                                    required property int index
                                    width: 6 * zen.u; height: 12 * zen.u
                                    color: index < Math.round(meterRow.modelData[1] * 20) ? zen.r.level(meterRow.modelData[1]) : zen.r.rule
                                }
                            }
                        }
                        Mono { text: zen.pad(Math.round(modelData[1] * 100)); font.pixelSize: 13 * zen.u; width: 30 * zen.u; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }

            // Buscador de una línea y enlaces numerados.
            Column {
                x: 120 * zen.u
                anchors.bottom: parent.bottom; anchors.bottomMargin: 120 * zen.u
                spacing: 26 * zen.u
                Row {
                    spacing: 14 * zen.u
                    Mono { text: ">"; color: zen.r.accent; font.pixelSize: 22 * zen.u }
                    TextInput {
                        id: q
                        width: 560 * zen.u
                        color: zen.r.ink
                        font.family: zen.r.mono; font.pixelSize: 22 * zen.u
                        selectionColor: zen.r.ink; selectedTextColor: zen.r.bg
                        clip: true
                        onAccepted: { zen.r.openTarget(text); text = "" }
                        Mono { text: "buscar o abrir"; color: zen.r.rule; font.pixelSize: 22 * zen.u; visible: !q.text && !q.activeFocus }
                    }
                }
                Row {
                    spacing: 40 * zen.u
                    Repeater {
                        model: zen.links
                        delegate: Link {
                            text: zen.pad(index + 1) + "  " + modelData.a
                            color: hot ? zen.r.accent : zen.r.ink
                            font.pixelSize: 14 * zen.u
                        }
                    }
                }
            }

            // Regla de 24 horas: pasadas en tinta, la actual en acento.
            Column {
                anchors.right: parent.right; anchors.rightMargin: 120 * zen.u
                anchors.bottom: parent.bottom; anchors.bottomMargin: 120 * zen.u
                spacing: 10 * zen.u
                Row {
                    spacing: 9 * zen.u
                    Repeater {
                        model: 24
                        delegate: Rectangle {
                            required property int index
                            readonly property int h: zen.r.now.getHours()
                            anchors.bottom: parent.bottom
                            width: 3 * zen.u
                            height: (index % 6 ? 18 : 34) * zen.u
                            color: index === h ? zen.r.accent : index < h ? zen.r.ink : zen.r.rule
                            Mono {
                                visible: index % 6 === 0
                                anchors.top: parent.bottom; anchors.topMargin: 10 * zen.u
                                text: zen.pad(index)
                                color: zen.r.dim
                                font.pixelSize: 11 * zen.u
                            }
                        }
                    }
                }
            }
        }
    }

    // ================= dots =================
    component DotMeter: Column {
        id: dm
        property string label
        property real value
        spacing: 14 * zen.u
        Row {
            spacing: 7 * zen.u
            Repeater {
                model: 10
                delegate: Rectangle {
                    required property int index
                    width: 12 * zen.u; height: width; radius: width / 2
                    color: index < Math.round(dm.value * 10) ? zen.r.ink : zen.alpha(zen.r.ink, 0.14)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
            }
        }
        Mono { text: dm.label + "  " + Math.round(dm.value * 100) + "%"; color: zen.r.dim; font.pixelSize: 13 * zen.u }
    }
    Component {
        id: dots
        Item {
            id: dotsView
            readonly property color red: zen.r.colorful ? zen.r.accent : "#d71921"
            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -40 * zen.u
                spacing: 26 * zen.u
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: big.width; height: big.height
                    Text {
                        id: big
                        text: zen.hhmm
                        color: zen.r.ink
                        font.family: zen.ndot
                        font.pixelSize: 330 * zen.u
                        font.letterSpacing: 10 * zen.u
                        renderType: Text.CurveRendering
                    }
                    Rectangle {
                        x: big.width + 8 * zen.u; y: big.height * 0.2
                        width: 22 * zen.u; height: width; radius: width / 2
                        color: dotsView.red
                    }
                }
                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: zen.day("dddd  ·  d MMMM")
                    color: zen.r.dim
                    font.pixelSize: 20 * zen.u
                    font.letterSpacing: 10 * zen.u
                }
                Item { width: 1; height: 60 * zen.u }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 90 * zen.u
                    Column {
                        spacing: 6 * zen.u
                        Text { text: zen.r.wTemp.replace("C", ""); color: zen.r.ink; font.family: zen.ndot; font.pixelSize: 54 * zen.u }
                        Mono { text: zen.r.wCond; color: zen.r.dim; font.pixelSize: 13 * zen.u }
                    }
                    DotMeter { label: "cpu"; value: zen.r.cpu; anchors.bottom: parent.bottom }
                    DotMeter { label: "ram"; value: zen.r.mem; anchors.bottom: parent.bottom }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 90 * zen.u
                spacing: 36 * zen.u
                Repeater {
                    model: zen.links
                    delegate: Link {
                        text: modelData.a
                        color: hot ? zen.r.ink : zen.r.dim
                        font.pixelSize: 13 * zen.u
                        font.letterSpacing: 6 * zen.u
                    }
                }
            }
        }
    }

    // ================= glass =================
    // Cristal esmerilado: cada tarjeta pinta, desenfocado, el trozo de fondo que tiene detrás (en coordenadas de la
    // pantalla) y lo recorta con sus esquinas. Es estático: el desenfoque solo se recalcula si la tarjeta se mueve.
    // El fondo se amplía con un margen para que el desenfoque no aclare los bordes.
    readonly property string wall: r.cfg.glassWall ? "file://" + r.cfg.glassWall : ""
    component Card: Item {
        id: card
        property real radius: 28 * zen.u
        property color color: zen.alpha(zen.r.bg, zen.wall ? 0.28 : 0.42)
        readonly property real pad: 48
        property point at
        function place() { at = card.mapToItem(null, 0, 0) }
        Component.onCompleted: Qt.callLater(place)
        onXChanged: Qt.callLater(place)
        onYChanged: Qt.callLater(place)
        Item {
            id: behind
            anchors.fill: parent
            anchors.margins: -card.pad
            visible: false
            clip: true
            Image {
                x: card.pad - card.at.x; y: card.pad - card.at.y
                width: card.Window.width; height: card.Window.height
                source: zen.wall
                // Se va a desenfocar: a un tercio de resolución no se nota y pesa nueve veces menos.
                sourceSize: Qt.size(width / 3, height / 3)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Item {
            id: shape
            anchors.fill: behind
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; anchors.margins: card.pad; radius: card.radius }
        }
        MultiEffect {
            anchors.fill: behind
            visible: zen.wall !== ""
            source: behind
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 0.6
            saturation: 0.35
            maskEnabled: true; maskSource: shape
        }
        Rectangle {
            anchors.fill: parent
            radius: card.radius
            color: card.color
            border.width: 1
            border.color: zen.alpha(zen.r.ink, 0.14)
        }
        // Brillo de arriba abajo, como luz sobre el cristal.
        Rectangle {
            anchors.fill: parent
            radius: card.radius
            gradient: Gradient {
                GradientStop { position: 0; color: zen.alpha(zen.r.ink, 0.08) }
                GradientStop { position: 0.45; color: "transparent" }
            }
        }
    }
    component Soft: Text {
        color: zen.r.ink
        font.family: zen.sans
        font.pixelSize: 20 * zen.u
    }
    Component {
        id: glass
        Item {
            Row {
                id: top
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.18
                spacing: 20 * zen.u
                Card {
                    width: 640 * zen.u; height: 340 * zen.u
                    Column {
                        anchors.fill: parent; anchors.margins: 40 * zen.u
                        spacing: 6 * zen.u
                        Soft {
                            readonly property int h: zen.r.now.getHours()
                            text: h < 6 ? "Buenas noches" : h < 14 ? "Buenos días" : h < 21 ? "Buenas tardes" : "Buenas noches"
                            color: zen.r.dim; font.pixelSize: 26 * zen.u
                        }
                        Soft { text: zen.hhmm; font.pixelSize: 150 * zen.u; font.weight: Font.Thin; lineHeight: 0.9 }
                        Soft { text: zen.day("dddd, d 'de' MMMM"); color: zen.r.dim; font.pixelSize: 24 * zen.u }
                    }
                }
                Card {
                    width: 340 * zen.u; height: 340 * zen.u
                    Column {
                        anchors.fill: parent; anchors.margins: 40 * zen.u
                        spacing: 4 * zen.u
                        Soft { text: zen.r.cfg.city; color: zen.r.dim; font.pixelSize: 22 * zen.u }
                        Text { text: zen.r.wGlyph; color: zen.r.ink; font.family: zen.r.mono; font.pixelSize: 80 * zen.u }
                        Soft { text: zen.r.wTemp.replace("C", ""); font.pixelSize: 72 * zen.u; font.weight: Font.Light }
                        Soft { text: zen.r.wCond.charAt(0) + zen.r.wCond.slice(1).toLowerCase(); color: zen.r.dim }
                    }
                }
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: top.bottom; anchors.topMargin: 90 * zen.u
                spacing: 26 * zen.u
                Card {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 720 * zen.u; height: 68 * zen.u
                    radius: height / 2
                    color: zen.alpha(zen.r.bg, g.activeFocus ? 0.7 : 0.42)
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Text {
                        x: 30 * zen.u; anchors.verticalCenter: parent.verticalCenter
                        text: ""; color: zen.r.dim; font.family: zen.r.mono; font.pixelSize: 22 * zen.u
                    }
                    TextInput {
                        id: g
                        anchors.fill: parent; anchors.leftMargin: 72 * zen.u; anchors.rightMargin: 30 * zen.u
                        verticalAlignment: TextInput.AlignVCenter
                        color: zen.r.ink
                        font.family: zen.sans; font.pixelSize: 22 * zen.u
                        selectionColor: zen.r.ink; selectedTextColor: zen.r.bg
                        clip: true
                        onAccepted: { zen.r.openTarget(text); text = "" }
                        Soft { anchors.verticalCenter: parent.verticalCenter; text: "Buscar o escribir una dirección"; color: zen.r.dim; font.pixelSize: 22 * zen.u; visible: !g.text }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14 * zen.u
                    Repeater {
                        model: zen.links
                        delegate: Card {
                            id: pill
                            required property var modelData
                            width: pillText.implicitWidth + 44 * zen.u; height: 46 * zen.u
                            radius: height / 2
                            color: zen.alpha(pillMouse.containsMouse ? zen.r.ink : zen.r.bg, pillMouse.containsMouse ? 0.16 : 0.42)
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Soft { id: pillText; anchors.centerIn: parent; text: pill.modelData.a; font.pixelSize: 18 * zen.u }
                            MouseArea {
                                id: pillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.openUrlExternally(pill.modelData.b)
                            }
                        }
                    }
                }
            }
        }
    }
}
