import QtQuick

// Dashboard en los modos minimalistas. Sin animaciones en bucle: solo transiciones cortas al cambiar un dato.
//   instrument  aparato de laboratorio: retícula de puntos, marcas de corte, cifras en Doto, un solo acento
//   dots        matriz de puntos: reloj Ndot centrado, medidores de puntos, un punto rojo de firma
//   pixel       pixel art con aire: hora centrada, paneles de ventana clásica e iconos de píxel
Item {
    id: zen
    required property var r
    required property string mode

    readonly property real u: Math.max(0.4, Math.min(width / 1920, height / 1080))
    readonly property string ndot: Qt.fontFamilies().indexOf("Ndot 57") >= 0 ? "Ndot 57" : "Doto"
    readonly property string hhmm: zen.pad(r.now.getHours()) + ":" + zen.pad(r.now.getMinutes())
    readonly property var links: r.parsePairs(r.cfg.priLinks)
    function pad(n) { return (n < 10 ? "0" : "") + n }
    function day(fmt) { return Qt.locale().toString(r.now, fmt) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    component Mono: Text {
        color: zen.r.ink
        // En pixel, sombra dura de un píxel: se lee sobre cielos claros y es la de los juegos de 8 bits.
        style: zen.mode === "pixel" ? Text.Raised : Text.Normal
        styleColor: Qt.rgba(0, 0, 0, 0.6)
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
        sourceComponent: zen.mode === "dots" ? dots : zen.mode === "pixel" ? pixel : instrument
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
                    model: ["cpu", "ram", "dsk"]
                    delegate: Row {
                        id: meterRow
                        required property string modelData
                        required property int index
                        readonly property real v: [zen.r.cpu, zen.r.mem, zen.r.disk][index]
                        anchors.right: parent.right
                        spacing: 16 * zen.u
                        Mono { text: meterRow.modelData + (meterRow.index === 1 ? "  " + zen.r.memText : ""); color: zen.r.dim; font.pixelSize: 13 * zen.u; anchors.verticalCenter: parent.verticalCenter }
                        // Barra de 20 segmentos, como los píxeles de Doto.
                        Row {
                            spacing: 3 * zen.u
                            anchors.verticalCenter: parent.verticalCenter
                            Repeater {
                                model: 20
                                delegate: Rectangle {
                                    required property int index
                                    width: 6 * zen.u; height: 12 * zen.u
                                    color: index < Math.round(meterRow.v * 20) ? zen.r.level(meterRow.v) : zen.r.rule
                                }
                            }
                        }
                        Mono { text: zen.pad(Math.round(meterRow.v * 100)); font.pixelSize: 13 * zen.u; width: 30 * zen.u; anchors.verticalCenter: parent.verticalCenter }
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
        property string extra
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
        Mono { text: dm.label + "  " + Math.round(dm.value * 100) + "%" + (dm.extra ? "  " + dm.extra : ""); color: zen.r.dim; font.pixelSize: 13 * zen.u }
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
                    DotMeter { label: "ram"; value: zen.r.mem; extra: zen.r.memText; anchors.bottom: parent.bottom }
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

    // ================= pixel =================
    // Pixel art con aire, como los iconos de Susan Kare: casi nada en pantalla, todo alineado a la rejilla de píxel
    // (px) y paneles de ventana clásica (esquinas escalonadas y sombra tramada). El paisaje lo pone el fondo.
    readonly property int px: Math.max(2, Math.round(4 * u))
    // Texto secundario: el gris del esquema se pierde sobre los paisajes; tinta translúcida sí se lee.
    readonly property color soft: alpha(r.ink, 0.72)
    // Canvas no respeta el alfa de un color de QML: se le pasa como cadena rgba().
    function css(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    readonly property var icons: ({
        sun: [".....#.....", ".#...#...#.", "..#.....#..", "....###....", "...#####...", "##.#####.##",
              "...#####...", "....###....", "..#.....#..", ".#...#...#.", ".....#....."],
        moon: ["...####....", "..##.......", ".##........", ".##........", "##.........", "##.........",
               "##.........", ".##......#.", ".###....##.", "..#######..", "...#####..."],
        partly: ["......#.#..", ".......#...", "....#.###.#", "...####.#..", "..######...", ".#########.",
                 "###########", "###########", ".#########.", "...........", "..........."],
        cloud: ["...........", "...........", "....###....", "..#######..", ".#########.", "###########",
                "###########", "###########", ".#########.", "...........", "..........."],
        fog: ["...........", "....###....", "..#######..", ".#########.", "...........", "##########.",
              "...........", ".##########", "...........", "#########..", "..........."],
        rain: ["....###....", "..#######..", ".#########.", "###########", "###########", ".#########.",
               "...........", ".#..#..#...", "#..#..#....", "...........", "..#..#..#.."],
        snow: ["....###....", "..#######..", ".#########.", "###########", ".#########.", "...........",
               ".#...#...#.", "...#...#...", ".#...#...#.", "...........", "..........."],
        storm: ["....###....", "..#######..", ".#########.", "###########", ".#########.", ".....##....",
                "....##.....", "...######..", ".....##....", "....##.....", "...#......."],
        prev: ["#.....#", "#....##", "#...###", "#..####", "#...###", "#....##", "#.....#"],
        next: ["#.....#", "##....#", "###...#", "####..#", "###...#", "##....#", "#.....#"],
        play: ["#......", "###....", "#####..", "#######", "#####..", "###....", "#......"],
        pause: ["##...##", "##...##", "##...##", "##...##", "##...##", "##...##", "##...##"]
    })
    // Icono del tiempo a partir del glifo que da weatherInfo() del widget.
    function weatherIcon(glyph) {
        const kinds = [[0, true, "sun"], [0, false, "moon"], [2, true, "partly"], [2, false, "moon"], [3, true, "cloud"],
                       [45, true, "fog"], [51, true, "rain"], [61, true, "rain"], [71, true, "snow"], [95, true, "storm"]]
        const k = kinds.find(k => r.weatherInfo(k[0], k[1])[0] === glyph)
        return icons[k ? k[2] : "cloud"]
    }
    component PixelIcon: Canvas {
        id: icon
        property var rows: []
        property color tint: zen.r.ink
        property int unit: zen.px
        width: (rows.length ? rows[0].length : 0) * unit
        height: rows.length * unit
        onRowsChanged: requestPaint()
        onTintChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = String(tint)
            rows.forEach((row, y) => { for (let x = 0; x < row.length; x++) if (row[x] === "#") ctx.fillRect(x * unit, y * unit, unit, unit) })
        }
    }
    component PixelButton: PixelIcon {
        id: pb
        signal clicked()
        tint: pbMouse.containsMouse ? zen.r.accent : zen.r.ink
        MouseArea { id: pbMouse; anchors.fill: parent; anchors.margins: -2 * zen.px; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pb.clicked() }
    }
    // Panel de ventana: esquinas recortadas un píxel, borde fino y sombra tramada desplazada. Se pinta al cambiar de tamaño.
    component Pane: Item {
        id: pane
        property real padding: 8 * zen.px
        default property alias content: inner.data
        implicitWidth: inner.childrenRect.width + 2 * padding
        implicitHeight: inner.childrenRect.height + 2 * padding
        Canvas {
            anchors.fill: parent
            anchors.rightMargin: -zen.px; anchors.bottomMargin: -zen.px
            property color ink: zen.r.ink
            property color bg: zen.r.bg
            onInkChanged: requestPaint()
            onBgChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d"), p = zen.px, w = width - p, h = height - p
                ctx.clearRect(0, 0, width, height)
                ctx.fillStyle = "rgba(0,0,0,0.35)"
                for (let y = p; y < h + p; y += p)
                    for (let x = p + ((y / p) % 2) * p; x < w + p; x += 2 * p)
                        if (x >= w || y >= h) ctx.fillRect(x, y, p, p)
                ctx.fillStyle = zen.css(bg, 0.62)
                ctx.fillRect(p, 0, w - 2 * p, h)
                ctx.fillRect(0, p, w, h - 2 * p)
                ctx.fillStyle = zen.css(ink, 0.28)
                const t = Math.max(1, Math.round(p / 2))
                ctx.fillRect(p, 0, w - 2 * p, t); ctx.fillRect(p, h - t, w - 2 * p, t)
                ctx.fillRect(0, p, t, h - 2 * p); ctx.fillRect(w - t, p, t, h - 2 * p)
                ctx.fillRect(p - t, p - t, t, t); ctx.fillRect(w - p, p - t, t, t)
                ctx.fillRect(p - t, h - p, t, t); ctx.fillRect(w - p, h - p, t, t)
            }
        }
        Item { id: inner; x: pane.padding; y: pane.padding; width: pane.width - 2 * pane.padding; height: pane.height - 2 * pane.padding }
    }
    // Rejilla de módulos: lado s, separación g y margen del marco m, todo en píxeles de la rejilla (px).
    // Cada panel lleva la etiqueta arriba a la izquierda y el dato principal abajo a la izquierda.
    readonly property real gs: 48 * px
    readonly property real gg: 4 * px
    readonly property real gm: 32 * px
    component Cell: Pane {
        property alias label: tileLabel.text
        width: zen.gs; height: zen.gs
        padding: 6 * zen.px
        Mono { id: tileLabel; color: zen.soft; font.pixelSize: 11 * zen.u }
    }
    // Barra de bloques de 2x2 píxeles que llena el ancho disponible.
    component Blocks: Row {
        id: blocks
        property real value
        readonly property int n: Math.max(1, Math.floor((width + zen.px) / (3 * zen.px)))
        spacing: zen.px
        Repeater {
            model: blocks.n
            delegate: Rectangle {
                required property int index
                width: 2 * zen.px; height: width
                color: index < Math.round(blocks.value * blocks.n) ? zen.r.ink : zen.alpha(zen.r.ink, 0.18)
            }
        }
    }
    // Sombra de pixel art: la misma forma desplazada en diagonal, azul noche translúcido para que despegue
    // sobre un cielo claro sin manchar uno oscuro.
    readonly property color lift: Qt.rgba(0.02, 0.05, 0.16, 0.42)
    // Cifras de 5x7 propias, pintadas a la rejilla: nítidas a cualquier tamaño, sin fuentes. Solo lo que enseñan
    // los paneles (dígitos, %, °, : y -); otro carácter se salta.
    readonly property var digits: ({
        "0": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
        "%": ["##...", "##..#", "...#.", "..#..", ".#...", "#..##", "...##"],
        "°": [".#.", "#.#", ".#.", "...", "...", "...", "..."],
        ":": [".", "#", ".", ".", ".", "#", "."],
        "-": ["...", "...", "...", "###", "...", "...", "..."]
    })
    component Hero: Canvas {
        id: hero
        property string text
        property int unit: Math.round(1.5 * zen.px)
        property color color: zen.r.ink
        readonly property var glyphs: text.split("").map(c => zen.digits[c]).filter(g => g)
        readonly property int shadow: Math.max(1, Math.round(unit / 4))
        // Columnas vacías a la izquierda del primer glifo (el 1): se recortan para alinear con el texto de encima.
        readonly property int lead: glyphs.length ? Math.min.apply(null, glyphs[0].map(row => row.indexOf("#")).filter(i => i >= 0)) : 0
        width: Math.max(0, glyphs.reduce((n, g) => n + g[0].length + 1, -1) - lead) * unit + shadow
        height: 7 * unit + shadow
        onTextChanged: requestPaint()
        onColorChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d"), u = unit
            ctx.clearRect(0, 0, width, height)
            const draw = (dx, fill) => {
                ctx.fillStyle = fill
                let x0 = dx - lead * u
                glyphs.forEach(g => {
                    g.forEach((row, y) => { for (let x = 0; x < row.length; x++) if (row[x] === "#") ctx.fillRect(x0 + x * u, dx + y * u, u, u) })
                    x0 += (g[0].length + 1) * u
                })
            }
            draw(shadow, zen.css(zen.lift, zen.lift.a))
            draw(0, String(color))
        }
    }
    Component {
        id: pixel
        Item {
            // Eje central: fecha y hora arriba, fila de módulos abajo, el paisaje en medio.
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: zen.gm
                spacing: 2 * zen.px
                // La fecha es fina: una placa translúcida calma la trama del cielo detrás sin taparlo.
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: date.implicitWidth + 14 * zen.px; height: date.implicitHeight + 6 * zen.px
                    color: zen.alpha(zen.lift, 0.3)
                    Mono {
                        id: date
                        anchors.centerIn: parent
                        // El espaciado también queda tras la última letra: se compensa para centrar.
                        anchors.horizontalCenterOffset: 3 * zen.u
                        text: zen.day("dddd d MMMM")
                        color: zen.r.ink
                        styleColor: zen.lift
                        font.pixelSize: 13 * zen.u; font.letterSpacing: 6 * zen.u
                    }
                }
                Hero {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: zen.hhmm
                    unit: 5 * zen.px
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: zen.gm
                spacing: zen.gg

                Cell {
                    label: "tiempo"
                    PixelIcon { anchors.right: parent.right; rows: zen.weatherIcon(zen.r.wGlyph) }
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        spacing: zen.px
                        Hero { text: zen.r.wTemp.replace("C", "") }
                        Mono { width: parent.width; text: zen.r.cfg.city; color: zen.soft; font.pixelSize: 11 * zen.u }
                    }
                }

                Cell {
                    label: "sistema"
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        spacing: 3 * zen.px
                        Repeater {
                            model: ["cpu", "ram", "dsk"]
                            delegate: Column {
                                id: sy
                                required property string modelData
                                required property int index
                                readonly property real v: [zen.r.cpu, zen.r.mem, zen.r.disk][index]
                                width: parent.width
                                spacing: zen.px
                                Item {
                                    width: parent.width; height: syName.height
                                    Mono { id: syName; text: sy.modelData; color: zen.soft; font.pixelSize: 11 * zen.u }
                                    Mono { anchors.right: parent.right; text: (sy.index === 1 ? zen.r.memText + "  " : "") + Math.round(sy.v * 100) + "%"; font.pixelSize: 11 * zen.u; font.letterSpacing: 1 * zen.u }
                                }
                                Blocks { width: parent.width; value: sy.v }
                            }
                        }
                    }
                }

                Cell {
                    label: "enlaces"
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        spacing: 2 * zen.px
                        Repeater {
                            model: zen.links.slice(0, 5)
                            delegate: Item {
                                id: lk
                                required property var modelData
                                width: parent.width; height: lkText.height
                                Link {
                                    id: lkText
                                    modelData: lk.modelData
                                    index: 0
                                    text: lk.modelData.a
                                    color: hot ? zen.r.ink : zen.soft
                                    font.pixelSize: 12 * zen.u; font.letterSpacing: 2 * zen.u
                                }
                                PixelIcon {
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    rows: ["#..", ".#.", "..#", ".#.", "#.."]
                                    unit: Math.max(1, zen.px / 2)
                                    tint: lkText.hot ? zen.r.accent : zen.soft
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
