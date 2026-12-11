import QtQuick
import org.kde.plasma.plasma5support as P5Support

// HUD en los modos minimalistas: sistema, música y previsión. Mismas reglas que el Zen del Dashboard:
// nada en bucle, solo transiciones cortas al cambiar un dato.
Item {
    id: zen
    required property var r
    required property string mode

    readonly property real u: Math.max(0.4, Math.min(width / 1920, height / 1080))
    readonly property string ndot: Qt.fontFamilies().indexOf("Ndot 57") >= 0 ? "Ndot 57" : "Doto"
    readonly property var p: r.player
    readonly property string track: p ? (p.track || p.identity || "") : ""
    readonly property string artist: p ? (p.artist || "") : ""
    readonly property string times: p && p.length > 0 ? r.mmss(r.livePos) + " / " + r.mmss(p.length) : ""
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    component Mono: Text {
        color: zen.r.ink
        // En pixel, sombra dura de un píxel: se lee sobre cielos claros y es la de los juegos de 8 bits.
        style: zen.mode === "pixel" ? Text.Raised : Text.Normal
        styleColor: Qt.rgba(0, 0, 0, 0.6)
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

    // ================= hueco extra (ajuste corehud.extra) =================
    // Un widget del HUD core redibujado con las formas del modo: punto en dots, cuadrado en el resto.
    readonly property string extra: ["agentes", "calendario", "procesos", "tareas"].indexOf(r.cfg.extra) >= 0 ? r.cfg.extra : ""
    readonly property string extraTitle: extra
    component Mark: Rectangle {
        property bool on
        property real size: 9 * zen.u
        width: size; height: size
        radius: zen.mode === "dots" ? width / 2 : 0
        color: on ? zen.r.ink : zen.alpha(zen.r.ink, 0.16)
    }
    component Extra: Loader {
        sourceComponent: ({ agentes: agentsView, calendario: calendarView, procesos: topView, tareas: todosView })[zen.extra] || null
    }

    // Las tareas y la nota son del Dashboard: se leen y escriben en su config a través de plasmashell.
    property var dash: ({ note: "", todos: [] })
    function dashRun(body) {
        const js = "desktops().forEach(function (c) { c.widgets().forEach(function (w) { if (w.type !== 'org.nico.core') return; "
            + "w.currentConfigGroup = ['General']; " + body
            + " print(JSON.stringify({ note: w.readConfig('note', ''), todos: [].concat(w.readConfig('todos', [])) })) }) })"
        dashIo.connectSource("qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '" + js.replace(/'/g, "'\\''") + "'")
    }
    function toggleTodo(i) {
        dashRun("var t = [].concat(w.readConfig('todos', [])); t[" + i + "] = (t[" + i + "][0] === '1' ? '0' : '1') + t[" + i + "].slice(1); "
            + "w.writeConfig('todos', t); w.reloadConfig();")
    }
    function addTodo(text) {
        dashRun("w.writeConfig('todos', [].concat(w.readConfig('todos', [])).concat(['0|' + " + JSON.stringify(text) + "])); w.reloadConfig();")
    }
    P5Support.DataSource {
        id: dashIo
        engine: "executable"
        onNewData: (src, data) => {
            const last = data.stdout.trim().split("\n").pop()
            try { if (last) zen.dash = JSON.parse(last) } catch (e) {}
            disconnectSource(src)
        }
    }
    Timer { interval: 5000; repeat: true; triggeredOnStart: true; running: zen.extra === "tareas"; onTriggered: zen.dashRun("") }

    Component {
        id: calendarView
        Column {
            id: cal
            property date today: new Date()
            readonly property date first: new Date(today.getFullYear(), today.getMonth(), 1)
            readonly property int lead: (first.getDay() + 6) % 7
            readonly property int days: new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate()
            readonly property real cell: width / 7
            spacing: 8 * zen.u
            Timer { interval: 60000; repeat: true; running: true; onTriggered: cal.today = new Date() }
            Mono { text: cal.today.toLocaleDateString(Qt.locale(), "MMMM yyyy"); font.pixelSize: 13 * zen.u }
            Grid {
                columns: 7
                Repeater {
                    model: 7 + cal.lead + cal.days
                    delegate: Item {
                        id: day
                        required property int index
                        readonly property int n: index - 7 - cal.lead + 1
                        readonly property bool isToday: n === cal.today.getDate()
                        width: cal.cell; height: cal.cell * 0.8
                        Rectangle {
                            anchors.centerIn: parent
                            visible: day.isToday
                            width: Math.min(parent.width, parent.height) * 0.9; height: width
                            radius: zen.mode === "dots" ? width / 2 : 0
                            color: zen.r.colorful ? zen.r.accent : zen.r.ink
                        }
                        Mono {
                            anchors.centerIn: parent
                            text: day.index < 7 ? "LMXJVSD"[day.index] : day.n > 0 ? day.n : ""
                            color: day.isToday ? zen.r.bg : day.index < 7 || day.index % 7 > 4 ? zen.soft : zen.r.ink
                            style: Text.Normal
                            font.pixelSize: 12 * zen.u; font.letterSpacing: 0
                        }
                    }
                }
            }
        }
    }
    Component {
        id: topView
        Column {
            id: tv
            spacing: 10 * zen.u
            Repeater {
                model: zen.r.topProcs.slice(0, 6)
                delegate: Column {
                    id: pr
                    required property var modelData
                    readonly property real v: modelData.rss / Math.max(1, zen.r.topProcs[0].rss)
                    width: tv.width
                    spacing: 4 * zen.u
                    Item {
                        width: parent.width; height: prName.height
                        Mono { id: prName; width: parent.width * 0.7; text: pr.modelData.name; font.pixelSize: 12 * zen.u; font.letterSpacing: 1 * zen.u }
                        Mono { anchors.right: parent.right; text: (pr.modelData.rss / 1073741824).toFixed(1) + " GB"; color: zen.soft; font.pixelSize: 12 * zen.u; font.letterSpacing: 1 * zen.u }
                    }
                    Row {
                        spacing: 4 * zen.u
                        Repeater {
                            model: Math.floor((tv.width + 4 * zen.u) / (13 * zen.u))
                            delegate: Mark {
                                required property int index
                                on: index < Math.max(1, Math.round(pr.v * Math.floor((tv.width + 4 * zen.u) / (13 * zen.u))))
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: todosView
        Column {
            id: td
            spacing: 10 * zen.u
            Repeater {
                model: zen.dash.todos
                delegate: Row {
                    id: todo
                    required property string modelData
                    required property int index
                    readonly property bool done: modelData[0] === "1"
                    spacing: 12 * zen.u
                    Mark { on: todo.done; anchors.verticalCenter: parent.verticalCenter }
                    Mono {
                        width: td.width - 30 * zen.u
                        text: todo.modelData.slice(2)
                        color: todo.done ? zen.soft : zen.r.ink
                        font.strikeout: todo.done
                        font.pixelSize: 12 * zen.u; font.letterSpacing: 1 * zen.u
                        MouseArea { anchors.fill: parent; anchors.leftMargin: -30 * zen.u; cursorShape: Qt.PointingHandCursor; onClicked: zen.toggleTodo(todo.index) }
                    }
                }
            }
            TextInput {
                id: newTodo
                width: td.width
                color: zen.r.ink
                font.family: zen.r.mono; font.pixelSize: 12 * zen.u; font.letterSpacing: 1 * zen.u
                onAccepted: if (text.trim()) { zen.addTodo(text.trim()); text = "" }
                Mono { visible: !newTodo.text && !newTodo.activeFocus; text: "+ nueva tarea"; color: zen.soft; font.pixelSize: 12 * zen.u; font.letterSpacing: 1 * zen.u }
            }
            Mono {
                width: td.width
                visible: text !== ""
                text: zen.dash.note
                color: zen.soft
                font.pixelSize: 12 * zen.u; font.letterSpacing: 1 * zen.u
                font.capitalization: Font.MixedCase
                wrapMode: Text.Wrap; maximumLineCount: 4
            }
        }
    }
    // Barra de marcas con etiqueta y valor: contexto y límites de uso de los agentes.
    component Meter: Column {
        id: meter
        property string label
        property string value
        property real level
        readonly property real cell: 12 * zen.u
        readonly property int n: Math.max(1, Math.floor((width + 4 * zen.u) / (cell + 4 * zen.u)))
        spacing: 6 * zen.u
        Item {
            width: parent.width; height: meterLabel.height
            Mono { id: meterLabel; text: meter.label; color: zen.soft; font.pixelSize: 13 * zen.u; font.letterSpacing: 2 * zen.u }
            Mono { anchors.right: parent.right; text: meter.value; font.pixelSize: 13 * zen.u; font.letterSpacing: 1 * zen.u }
        }
        Row {
            spacing: 4 * zen.u
            Repeater {
                model: meter.n
                delegate: Mark {
                    required property int index
                    size: meter.cell
                    on: index < Math.round(Math.max(0, Math.min(1, meter.level)) * meter.n)
                    color: on ? (zen.r.colorful ? zen.r.level(meter.level) : zen.r.ink) : zen.alpha(zen.r.ink, 0.22)
                }
            }
        }
    }
    function tokens(n) { return n >= 1e6 ? (n / 1e6).toFixed(1) + "M" : Math.round(n / 1000) + "k" }
    // Tiempo hasta el reinicio de un límite (epoch en segundos).
    function resetIn(at) {
        const s = Math.max(0, at - Date.now() / 1000), d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600)
        return d ? d + "d " + h + "h" : h + "h " + Math.floor(s % 3600 / 60) + "m"
    }
    // Un agente: su mascota arriba y, debajo y a todo el ancho, modelo, contexto y (Claude) límites de 5 h y 7 días.
    component Agent: Column {
        id: agent
        property alias mascot: pet
        property bool wanted: true
        readonly property var i: pet.info
        readonly property real ctxWindow: pet.contextWindow(i.model)
        // Un límite cuyo reinicio ya pasó está a cero hasta que la línea de estado traiga el nuevo.
        readonly property bool fiveOk: i.five >= 0 && i.fiveAt > Date.now() / 1000
        readonly property bool weekOk: i.week >= 0 && i.weekAt > Date.now() / 1000
        visible: wanted && pet.installed
        spacing: 12 * zen.u
        Item {
            width: parent.width; height: 190 * zen.u
            Mascot {
                id: pet
                anchors.centerIn: parent
                scale: Math.min(parent.width / Math.max(1, implicitWidth), parent.height / Math.max(1, implicitHeight))
                music: zen.r.playing; ink: zen.r.ink; dim: zen.r.dim; bg: zen.r.bg
            }
        }
        Mono {
            width: parent.width
            text: (agent.i.model !== "-" ? agent.i.model.replace(/^claude-/, "") : pet.title) + (agent.i.mode !== "default" ? "  · " + agent.i.mode : "")
            font.pixelSize: 14 * zen.u; font.letterSpacing: 2 * zen.u
        }
        Meter {
            width: parent.width
            label: "contexto"
            level: agent.i.ctx / agent.ctxWindow
            value: agent.i.ctx ? zen.tokens(agent.i.ctx) + "/" + zen.tokens(agent.ctxWindow) : "--"
        }
        Meter {
            visible: agent.i.five >= 0
            width: parent.width
            label: "5 h" + (agent.fiveOk ? "  " + zen.resetIn(agent.i.fiveAt) : "")
            level: agent.fiveOk ? agent.i.five / 100 : 0
            value: agent.fiveOk ? Math.round(agent.i.five) + "%" : "0%"
        }
        Meter {
            visible: agent.i.week >= 0
            width: parent.width
            label: "7 d" + (agent.weekOk ? "  " + zen.resetIn(agent.i.weekAt) : "")
            level: agent.weekOk ? agent.i.week / 100 : 0
            value: agent.weekOk ? Math.round(agent.i.week) + "%" : "0%"
        }
    }
    Component {
        id: agentsView
        // Si no caben, se reducen todos por igual.
        Item {
            id: ag
            Column {
                anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                width: ag.width
                spacing: 28 * zen.u
                transformOrigin: Item.Top
                scale: Math.min(1, ag.height / Math.max(1, implicitHeight))
                Agent {
                    width: parent.width
                    wanted: zen.r.cfg.showClaude
                    mascot.title: "Claude"
                    mascot.script: Qt.resolvedUrl("../code/claude.sh")
                    mascot.fallbackDir: "clay"
                    mascot.accent: zen.r.colorful ? zen.r.clay : zen.r.ink
                }
                Agent {
                    width: parent.width
                    wanted: zen.r.cfg.showOpencode
                    mascot.title: "OpenCode"; mascot.header: "OPENCODE"
                    mascot.script: Qt.resolvedUrl("../code/opencode.sh")
                    mascot.dir: "ghost"; mascot.fluid: false; mascot.imageSize: Qt.size(144, 132)
                    mascot.accent: zen.r.colorful ? "#5ec8e5" : zen.r.ink
                    mascot.spinnerFrames: "◜◠◝◞◡◟"
                    mascot.contextWindow: model => 200000
                }
                Agent {
                    width: parent.width
                    wanted: zen.r.cfg.showCodex
                    mascot.title: "Codex"; mascot.header: "CODEX"
                    mascot.script: Qt.resolvedUrl("../code/codex.sh")
                    mascot.dir: "codex"; mascot.fluid: false; mascot.imageSize: Qt.size(144, 132)
                    mascot.accent: zen.r.colorful ? "#9d8cff" : zen.r.ink
                    mascot.spinnerFrames: "▖▘▝▗"
                }
            }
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
                // Con el hueco extra son 4 columnas y 3 reglas: más estrechas para que quepan en 1920.
                readonly property real colW: (zen.extra ? 380 : 470) * zen.u
                spacing: (zen.extra ? 50 : 70) * zen.u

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
                        model: ["temp", "up", "bat"]
                        delegate: Row {
                            id: kv
                            required property string modelData
                            required property int index
                            spacing: 0
                            Mono { width: 90 * zen.u; text: kv.modelData; color: zen.r.dim }
                            Mono { text: [zen.r.temp, zen.r.uptimeText, zen.r.battery][kv.index] }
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

                Rectangle { visible: zen.extra !== ""; width: 1; height: cols.height; color: zen.r.rule }

                Module {
                    visible: zen.extra !== ""
                    code: "04"; title: zen.extraTitle
                    width: cols.colW
                    Extra { width: parent.width; height: 420 * zen.u }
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
                    id: tiles
                    spacing: dotsView.gap
                    Tile { width: dotsView.tile; height: width; Ring { anchors.centerIn: parent; value: zen.r.cpu; label: "cpu" } }
                    Tile { width: dotsView.tile; height: width; Ring { anchors.centerIn: parent; value: zen.r.mem; label: "ram  " + zen.r.memText } }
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
                    Tile {
                        visible: zen.extra !== ""
                        width: dotsView.tile; height: width
                        Extra { anchors.fill: parent; anchors.margins: 44 * zen.u }
                    }
                }
                Tile {
                    width: tiles.width; height: 260 * zen.u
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
        note: ["....#######", "....#######", "....#.....#", "....#.....#", "....#.....#", "....#.....#",
               "..###...###", ".####..####", ".####..####", "..##....##.", "..........."],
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
          Row {
            anchors.centerIn: parent
            spacing: zen.gg
            // Columna de módulos sobre la misma rejilla que el Dashboard: anchos de 1 o 3 módulos, bordes alineados.
            Column {
                spacing: zen.gg

                Cell {
                    width: 3 * zen.gs + 2 * zen.gg
                    label: zen.p ? "ahora suena" : "música"
                    Mono { anchors.right: parent.right; text: zen.times; color: zen.soft; font.pixelSize: 11 * zen.u; font.letterSpacing: 1 * zen.u }
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -2 * zen.px
                        spacing: 2 * zen.px
                        Mono { width: parent.width; text: zen.track; visible: text !== ""; font.pixelSize: 24 * zen.u; font.letterSpacing: 2 * zen.u }
                        Mono { width: parent.width; text: zen.artist; visible: text !== ""; color: zen.soft; font.pixelSize: 12 * zen.u }
                    }
                    Row {
                        visible: !zen.p
                        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2 * zen.px
                        spacing: 4 * zen.px
                        PixelIcon { rows: zen.icons.note; tint: zen.soft; anchors.verticalCenter: parent.verticalCenter }
                        Mono { text: "en silencio"; color: zen.soft; font.pixelSize: 24 * zen.u; font.letterSpacing: 2 * zen.u; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Item {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        height: 7 * zen.px
                        visible: zen.p !== null
                        Blocks {
                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - controls.width - 8 * zen.px
                            value: zen.r.trackProgress
                        }
                        Row {
                            id: controls
                            anchors.right: parent.right
                            spacing: 6 * zen.px
                            visible: zen.p !== null
                            PixelButton { rows: zen.icons.prev; onClicked: zen.p.Previous() }
                            PixelButton { rows: zen.r.playing ? zen.icons.pause : zen.icons.play; onClicked: zen.p.PlayPause() }
                            PixelButton { rows: zen.icons.next; onClicked: zen.p.Next() }
                        }
                    }
                }

                Row {
                    spacing: zen.gg
                    Repeater {
                        // Modelo fijo: si llevara los valores, el Repeater recrearía los paneles en cada lectura y parpadearían.
                        model: ["cpu", "ram", "temp"]
                        delegate: Cell {
                            id: st
                            required property string modelData
                            required property int index
                            readonly property real v: [zen.r.cpu, zen.r.mem, Math.min(1, (parseInt(zen.r.temp) || 0) / 100)][index]
                            label: index === 1 ? "ram  " + zen.r.memText : modelData
                            Column {
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                spacing: 3 * zen.px
                                Hero { text: st.index < 2 ? Math.round(st.v * 100) + "%" : zen.r.temp.replace("C", "") }
                                Blocks { width: parent.width; value: st.v }
                            }
                        }
                    }
                }

                Cell {
                    width: 3 * zen.gs + 2 * zen.gg
                    label: "previsión"
                    Mono { anchors.right: parent.right; text: zen.r.cfg.city; color: zen.soft; font.pixelSize: 11 * zen.u }
                    // Seis columnas iguales: cada día centrado en la suya.
                    Row {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        Repeater {
                            model: zen.r.forecast
                            delegate: Column {
                                id: fd
                                required property var modelData
                                width: parent.width / Math.max(1, zen.r.forecast.length)
                                spacing: 3 * zen.px
                                Mono { anchors.horizontalCenter: parent.horizontalCenter; text: fd.modelData.name; color: zen.soft; font.pixelSize: 11 * zen.u }
                                PixelIcon { anchors.horizontalCenter: parent.horizontalCenter; rows: zen.weatherIcon(fd.modelData.glyph) }
                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: zen.px
                                    Mono { id: hi; text: fd.modelData.max + "°"; font.pixelSize: 13 * zen.u; font.letterSpacing: 1 * zen.u }
                                    Mono { anchors.baseline: hi.baseline; text: fd.modelData.min + "°"; color: zen.soft; font.pixelSize: 11 * zen.u; font.letterSpacing: 1 * zen.u }
                                }
                            }
                        }
                    }
                }
            }
            Cell {
                visible: zen.extra !== ""
                width: 2 * zen.gs + zen.gg; height: 3 * zen.gs + 2 * zen.gg
                label: zen.extraTitle
                Extra { anchors.fill: parent; anchors.topMargin: 8 * zen.px }
            }
          }
        }
    }
}
