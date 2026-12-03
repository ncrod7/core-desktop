import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

// HUD en los modos minimalistas: sistema, música y previsión. Mismas reglas que el Zen del Dashboard:
// nada en bucle, solo transiciones cortas al cambiar un dato.
Item {
    id: zen
    required property var r
    required property string mode

    readonly property real u: Math.max(0.4, Math.min(width / 1920, height / 1080))
    readonly property string sans: ["Inter", "Noto Sans"].find(f => Qt.fontFamilies().indexOf(f) >= 0) || Kirigami.Theme.defaultFont.family
    readonly property string ndot: Qt.fontFamilies().indexOf("Ndot 57") >= 0 ? "Ndot 57" : "Doto"
    readonly property var p: r.player
    readonly property string track: p ? (p.track || p.identity || "") : ""
    readonly property string artist: p ? (p.artist || "") : ""
    readonly property string times: p && p.length > 0 ? r.mmss(r.livePos) + " / " + r.mmss(p.length) : ""
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    component Mono: Text {
        color: zen.r.ink
        font.family: zen.r.mono
        font.pixelSize: 15 * zen.u
        font.letterSpacing: 3 * zen.u
        font.capitalization: Font.AllUppercase
        elide: Text.ElideRight
    }
    component Big: Text {
        color: zen.r.ink
        renderType: Text.CurveRendering
        font.family: "Doto"; font.weight: Font.Black
        font.pixelSize: 150 * zen.u
    }
    // Botón de texto o glifo; transport() decide qué orden manda.
    component Press: Text {
        id: press
        signal clicked()
        color: pressMouse.containsMouse ? zen.r.accent : zen.r.ink
        font.family: zen.r.mono
        font.pixelSize: 26 * zen.u
        MouseArea {
            id: pressMouse
            anchors.fill: parent
            anchors.margins: -10 * zen.u
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: press.clicked()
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
    component Segments: Row {
        id: seg
        property real value
        property int count: 30
        spacing: 3 * zen.u
        Repeater {
            model: seg.count
            delegate: Rectangle {
                required property int index
                width: 8 * zen.u; height: 16 * zen.u
                color: index < Math.round(seg.value * seg.count) ? zen.r.level(seg.value) : zen.r.rule
            }
        }
    }
    component Module: Column {
        property string code
        property string title
        spacing: 22 * zen.u
        Mono { text: parent.code + "  /  " + parent.title; color: zen.r.dim; font.pixelSize: 13 * zen.u }
    }
    Component {
        id: instrument
        Item {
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

            Row {
                id: cols
                anchors.centerIn: parent
                readonly property real colW: 470 * zen.u
                spacing: 70 * zen.u

                Module {
                    code: "01"; title: "sys"
                    width: cols.colW
                    Row {
                        spacing: 12 * zen.u
                        Big { text: zen.r.pad(Math.round(zen.r.cpu * 100)) }
                        Mono { text: "% cpu"; color: zen.r.dim; anchors.baseline: parent.children[0].baseline }
                    }
                    Segments { value: zen.r.cpu }
                    Item { width: 1; height: 10 * zen.u }
                    Row {
                        spacing: 12 * zen.u
                        Big { text: zen.r.pad(Math.round(zen.r.mem * 100)) }
                        Mono { text: "% ram  " + zen.r.memText; color: zen.r.dim; anchors.baseline: parent.children[0].baseline }
                    }
                    Segments { value: zen.r.mem }
                    Item { width: 1; height: 10 * zen.u }
                    Repeater {
                        model: [["temp", zen.r.temp], ["up", zen.r.uptimeText], ["bat", zen.r.battery]]
                        delegate: Row {
                            id: kv
                            required property var modelData
                            spacing: 0
                            Mono { width: 90 * zen.u; text: kv.modelData[0]; color: zen.r.dim }
                            Mono { text: kv.modelData[1] }
                        }
                    }
                }

                Rectangle { width: 1; height: cols.height; color: zen.r.rule }

                Module {
                    code: "02"; title: "audio"
                    width: cols.colW
                    Mono {
                        width: parent.width
                        text: zen.track || "sin reproducción"
                        color: zen.track ? zen.r.ink : zen.r.dim
                        font.pixelSize: 34 * zen.u; font.letterSpacing: 2 * zen.u
                        wrapMode: Text.Wrap; maximumLineCount: 3
                    }
                    Mono { width: parent.width; text: zen.artist; color: zen.r.dim; visible: text !== "" }
                    Item {
                        width: parent.width; height: 3 * zen.u
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: zen.r.rule }
                        Rectangle { width: parent.width * zen.r.trackProgress; height: parent.height; color: zen.r.accent }
                    }
                    Mono { text: zen.times; color: zen.r.dim; font.pixelSize: 13 * zen.u }
                    Row {
                        spacing: 44 * zen.u
                        visible: zen.p !== null
                        Press { text: ""; onClicked: zen.p.Previous() }
                        Press { text: zen.r.playing ? "" : ""; onClicked: zen.p.PlayPause() }
                        Press { text: ""; onClicked: zen.p.Next() }
                    }
                }

                Rectangle { width: 1; height: cols.height; color: zen.r.rule }

                Module {
                    code: "03"; title: "wx  " + zen.r.cfg.city
                    width: cols.colW
                    Row {
                        spacing: 18 * zen.u
                        Big { text: zen.r.wNow }
                        Mono { text: zen.r.wCond; color: zen.r.dim; anchors.baseline: parent.children[0].baseline }
                    }
                    Repeater {
                        model: zen.r.forecast
                        // Rango del día dentro del de toda la semana.
                        delegate: Row {
                            id: fc
                            required property var modelData
                            readonly property real span: Math.max(1, zen.r.fcMax - zen.r.fcMin)
                            spacing: 18 * zen.u
                            Mono { width: 60 * zen.u; text: fc.modelData.name; color: zen.r.dim; anchors.verticalCenter: parent.verticalCenter }
                            Item {
                                width: 220 * zen.u; height: 6 * zen.u
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle { width: parent.width; height: 1; anchors.verticalCenter: parent.verticalCenter; color: zen.r.rule }
                                Rectangle {
                                    x: parent.width * (fc.modelData.min - zen.r.fcMin) / fc.span
                                    width: Math.max(4 * zen.u, parent.width * (fc.modelData.max - fc.modelData.min) / fc.span)
                                    height: parent.height
                                    color: zen.r.ink
                                }
                            }
                            Mono { text: fc.modelData.min + "/" + fc.modelData.max + "°"; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }
    }

    // ================= dots =================
    component Tile: Rectangle {
        radius: 44 * zen.u
        color: zen.alpha(zen.r.ink, 0.04)
        border.width: 1
        border.color: zen.alpha(zen.r.ink, 0.08)
    }
    // Anillo de puntos: los encendidos marcan el valor (0-1).
    component Ring: Item {
        id: ring
        property real value
        property string label
        readonly property int n: 36
        width: 280 * zen.u; height: width
        Repeater {
            model: ring.n
            delegate: Rectangle {
                required property int index
                readonly property real a: index / ring.n * 2 * Math.PI - Math.PI / 2
                width: 10 * zen.u; height: width; radius: width / 2
                x: ring.width / 2 + Math.cos(a) * (ring.width / 2 - width) - width / 2
                y: ring.height / 2 + Math.sin(a) * (ring.height / 2 - width) - height / 2
                color: index < Math.round(ring.value * ring.n) ? zen.r.ink : zen.alpha(zen.r.ink, 0.12)
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
        Column {
            anchors.centerIn: parent
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(ring.value * 100); color: zen.r.ink; font.family: zen.ndot; font.pixelSize: 84 * zen.u }
            Mono { anchors.horizontalCenter: parent.horizontalCenter; text: ring.label; color: zen.r.dim; font.pixelSize: 13 * zen.u }
        }
    }
    Component {
        id: dots
        Item {
            id: dotsView
            readonly property color red: zen.r.colorful ? zen.r.accent : "#d71921"
            readonly property real tile: 380 * zen.u
            readonly property real gap: 24 * zen.u
            Column {
                anchors.centerIn: parent
                spacing: dotsView.gap
                Row {
                    spacing: dotsView.gap
                    Tile { width: dotsView.tile; height: width; Ring { anchors.centerIn: parent; value: zen.r.cpu; label: "cpu" } }
                    Tile { width: dotsView.tile; height: width; Ring { anchors.centerIn: parent; value: zen.r.mem; label: "ram" } }
                    Tile {
                        width: dotsView.tile; height: width
                        Column {
                            anchors.centerIn: parent
                            spacing: 10 * zen.u
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: zen.r.wNow; color: zen.r.ink; font.family: zen.ndot; font.pixelSize: 110 * zen.u }
                            Mono { anchors.horizontalCenter: parent.horizontalCenter; text: zen.r.cfg.city; color: zen.r.dim; font.pixelSize: 13 * zen.u }
                            Mono { anchors.horizontalCenter: parent.horizontalCenter; text: zen.r.wCond; font.pixelSize: 13 * zen.u }
                        }
                    }
                }
                Tile {
                    width: dotsView.tile * 3 + dotsView.gap * 2; height: 260 * zen.u
                    Rectangle {
                        x: 44 * zen.u; y: 44 * zen.u
                        width: 14 * zen.u; height: width; radius: width / 2
                        color: zen.r.playing ? dotsView.red : zen.alpha(zen.r.ink, 0.2)
                    }
                    Column {
                        x: 90 * zen.u; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 330 * zen.u
                        spacing: 16 * zen.u
                        Text {
                            width: parent.width
                            text: zen.track || "Sin música"
                            color: zen.r.ink
                            font.family: zen.ndot; font.pixelSize: 52 * zen.u
                            elide: Text.ElideRight
                        }
                        Mono { width: parent.width; text: zen.artist + (zen.times ? "   " + zen.times : ""); color: zen.r.dim }
                        // Progreso en 48 puntos.
                        Row {
                            spacing: (parent.width - 48 * 8 * zen.u) / 47
                            Repeater {
                                model: 48
                                delegate: Rectangle {
                                    required property int index
                                    width: 8 * zen.u; height: width; radius: width / 2
                                    color: index < Math.round(zen.r.trackProgress * 48) ? zen.r.ink : zen.alpha(zen.r.ink, 0.14)
                                }
                            }
                        }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 60 * zen.u
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 34 * zen.u
                        visible: zen.p !== null
                        Press { text: ""; anchors.verticalCenter: parent.verticalCenter; onClicked: zen.p.Previous() }
                        Rectangle {
                            width: 84 * zen.u; height: width; radius: width / 2
                            color: playMouse.containsMouse ? zen.r.ink : zen.alpha(zen.r.ink, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: zen.r.playing ? "" : ""
                                color: playMouse.containsMouse ? zen.r.bg : zen.r.ink
                                font.family: zen.r.mono; font.pixelSize: 28 * zen.u
                            }
                            MouseArea { id: playMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: zen.p.PlayPause() }
                        }
                        Press { text: ""; anchors.verticalCenter: parent.verticalCenter; onClicked: zen.p.Next() }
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
        elide: Text.ElideRight
    }
    component Pill: Item {
        id: pill
        property real value
        width: parent.width; height: 8 * zen.u
        Rectangle { anchors.fill: parent; radius: height / 2; color: zen.alpha(zen.r.ink, 0.1) }
        Rectangle {
            width: Math.max(height, parent.width * pill.value); height: parent.height; radius: height / 2
            color: zen.r.colorful ? zen.r.level(pill.value) : zen.r.ink
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }
    }
    component Round: Rectangle {
        id: btn
        property string glyph
        property bool primary: false
        signal clicked()
        width: (primary ? 72 : 56) * zen.u; height: width; radius: width / 2
        color: primary ? zen.r.ink : zen.alpha(zen.r.ink, btnMouse.containsMouse ? 0.16 : 0.06)
        Behavior on color { ColorAnimation { duration: 160 } }
        Text { anchors.centerIn: parent; text: btn.glyph; color: btn.primary ? zen.r.bg : zen.r.ink; font.family: zen.r.mono; font.pixelSize: (btn.primary ? 26 : 20) * zen.u }
        MouseArea { id: btnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }
    Component {
        id: glass
        Item {
            Column {
                anchors.centerIn: parent
                spacing: 20 * zen.u
                Row {
                    spacing: 20 * zen.u
                    Card {
                        width: 800 * zen.u; height: 320 * zen.u
                        Rectangle {
                            id: art
                            x: 40 * zen.u; anchors.verticalCenter: parent.verticalCenter
                            width: 240 * zen.u; height: width; radius: 20 * zen.u
                            color: zen.alpha(zen.r.ink, 0.06)
                            clip: true
                            Text { anchors.centerIn: parent; text: ""; color: zen.r.dim; font.family: zen.r.mono; font.pixelSize: 64 * zen.u; visible: cover.status !== Image.Ready }
                            Image {
                                id: cover
                                anchors.fill: parent
                                source: zen.p && zen.p.artUrl ? zen.p.artUrl : ""
                                sourceSize: Qt.size(width, height)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }
                        Column {
                            anchors.left: art.right; anchors.leftMargin: 36 * zen.u
                            anchors.right: parent.right; anchors.rightMargin: 40 * zen.u
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10 * zen.u
                            Soft { width: parent.width; text: zen.track || "Nada sonando"; font.pixelSize: 30 * zen.u; font.weight: Font.Medium }
                            Soft { width: parent.width; text: zen.artist; color: zen.r.dim; visible: text !== "" }
                            Item { width: 1; height: 14 * zen.u }
                            Pill { value: zen.r.trackProgress }
                            Soft { text: zen.times; color: zen.r.dim; font.pixelSize: 14 * zen.u }
                            Row {
                                spacing: 16 * zen.u
                                visible: zen.p !== null
                                Round { glyph: ""; anchors.verticalCenter: parent.verticalCenter; onClicked: zen.p.Previous() }
                                Round { glyph: zen.r.playing ? "" : ""; primary: true; onClicked: zen.p.PlayPause() }
                                Round { glyph: ""; anchors.verticalCenter: parent.verticalCenter; onClicked: zen.p.Next() }
                            }
                        }
                    }
                    Card {
                        width: 380 * zen.u; height: 320 * zen.u
                        Column {
                            anchors.fill: parent; anchors.margins: 40 * zen.u
                            spacing: 12 * zen.u
                            Soft { text: "Sistema"; color: zen.r.dim; font.pixelSize: 22 * zen.u }
                            Item { width: 1; height: 6 * zen.u }
                            Soft { text: "CPU  " + Math.round(zen.r.cpu * 100) + " %"; font.pixelSize: 18 * zen.u }
                            Pill { value: zen.r.cpu }
                            Soft { text: "Memoria  " + zen.r.memText; font.pixelSize: 18 * zen.u }
                            Pill { value: zen.r.mem }
                            Soft { text: zen.r.temp + "   ·   " + zen.r.uptimeText.toLowerCase(); color: zen.r.dim; font.pixelSize: 16 * zen.u }
                        }
                    }
                }
                Card {
                    width: 1200 * zen.u; height: 220 * zen.u
                    Column {
                        x: 40 * zen.u; anchors.verticalCenter: parent.verticalCenter
                        Soft { text: zen.r.cfg.city; color: zen.r.dim; font.pixelSize: 20 * zen.u }
                        Soft { text: zen.r.wNow; font.pixelSize: 84 * zen.u; font.weight: Font.Light }
                        Soft { text: zen.r.wCond.charAt(0) + zen.r.wCond.slice(1).toLowerCase(); color: zen.r.dim; font.pixelSize: 18 * zen.u }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 40 * zen.u
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 22 * zen.u
                        Repeater {
                            model: zen.r.forecast
                            delegate: Column {
                                id: day
                                required property var modelData
                                width: 110 * zen.u
                                spacing: 8 * zen.u
                                Soft { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.name.charAt(0) + day.modelData.name.slice(1).toLowerCase(); color: zen.r.dim; font.pixelSize: 16 * zen.u }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.glyph; color: zen.r.ink; font.family: zen.r.mono; font.pixelSize: 34 * zen.u }
                                Soft { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.max + "°"; font.pixelSize: 18 * zen.u }
                                Soft { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.min + "°"; color: zen.r.dim; font.pixelSize: 16 * zen.u }
                            }
                        }
                    }
                }
            }
        }
    }
}
