import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import QtQuick.Effects
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    // Colores del esquema de color de KDE: con el esquema Core salen los grises de siempre.
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false
    readonly property color bg: Kirigami.Theme.backgroundColor
    readonly property color ink: Kirigami.Theme.textColor
    readonly property color dim: shade(0.49)
    readonly property color rule: shade(0.26)
    readonly property color chip: shade(0.82)
    readonly property color alert: Kirigami.Theme.negativeTextColor
    // Mezcla del texto sobre el fondo: 0 = fondo, 1 = texto.
    function shade(t) { return Qt.tint(bg, Qt.rgba(ink.r, ink.g, ink.b, t)) }
    // Ajuste «Widgets en color»: acento y colores de estado del esquema. Apagado, todo monocromo.
    readonly property bool colorful: Plasmoid.configuration.colorful
    // El acento elegido está tal cual en el color de foco del esquema (la selección es una versión más oscura).
    // Se lee de kdeglobals en cada sondeo porque Plasma no avisa a los widgets cuando solo cambia el acento.
    // Si no se distingue del fondo (Core sin acento lo tiene negro), el de selección o el verde de estado.
    property color schemeAccent: Kirigami.Theme.focusColor
    function readAccent(out) {
        const m = out.match(/^ACCENT (\d+),(\d+),(\d+)/m)
        if (m)
            schemeAccent = Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, 1)
    }
    readonly property color accent: !colorful ? ink
        : visible_(schemeAccent) ? schemeAccent
        : visible_(Kirigami.Theme.highlightColor) ? Kirigami.Theme.highlightColor
        : Kirigami.Theme.positiveTextColor
    // Por canal y no por brillo: un rojo puro tiene poco brillo pero se ve perfectamente sobre negro.
    function visible_(c) { return Math.max(Math.abs(c.r - bg.r), Math.abs(c.g - bg.g), Math.abs(c.b - bg.b)) > 0.3 }
    // Color según la carga (0-1): acento, aviso o alerta.
    function level(f) { return !colorful ? ink : f > 0.85 ? Kirigami.Theme.negativeTextColor : f > 0.6 ? Kirigami.Theme.neutralTextColor : accent }
    readonly property string mono: "JetBrainsMono Nerd Font Mono"
    readonly property string pixel: "Doto"
    readonly property var cfg: Plasmoid.configuration

    property date now: new Date()
    readonly property real dayProgress: (now.getHours() * 3600 + now.getMinutes() * 60 + now.getSeconds()) / 86400
    readonly property int daysInMonth: new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
    readonly property real monthProgress: (now.getDate() - 1 + dayProgress) / daysInMonth
    readonly property int dayOfYear: Math.floor((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(now.getFullYear(), 0, 1)) / 86400000)
    readonly property int daysInYear: new Date(now.getFullYear(), 1, 29).getMonth() === 1 ? 366 : 365
    readonly property real yearProgress: (dayOfYear + dayProgress) / daysInYear
    readonly property int isoWeek: {
        const d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()))
        d.setUTCDate(d.getUTCDate() + 4 - (d.getUTCDay() || 7))
        return Math.ceil(((d - Date.UTC(d.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7)
    }

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    function pad(n) { return (n < 10 ? "0" : "") + n }
    function human(bytes) {
        const u = ["B", "KB", "MB", "GB"]
        let i = 0
        while (bytes >= 1024 && i < u.length - 1) { bytes /= 1024; i++ }
        return (i ? bytes.toFixed(1) : Math.round(bytes)) + " " + u[i]
    }

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: root.now = new Date()
    }

    // ---------- calendar ----------
    property int calOffset: 0
    readonly property date calMonth: new Date(now.getFullYear(), now.getMonth() + calOffset, 1)
    readonly property var calCells: {
        const y = calMonth.getFullYear(), m = calMonth.getMonth()
        const lead = (new Date(y, m, 1).getDay() + 6) % 7
        const days = new Date(y, m + 1, 0).getDate()
        const cells = []
        for (let i = 0; i < 42; i++) {
            const n = i - lead + 1
            cells.push({
                day: n >= 1 && n <= days ? n : 0,
                weekend: i % 7 >= 5,
                today: calOffset === 0 && n === now.getDate(),
                past: calOffset < 0 || (calOffset === 0 && n < now.getDate())
            })
        }
        return cells
    }

    // ---------- system ----------
    property var cpuHist: []
    property var memHist: []
    property real cpu: 0
    property real mem: 0
    property string memText: "--"
    property real rxRate: 0
    property real txRate: 0
    property string battery: "--"
    property string temp: "--"
    property string uptimeText: "--"
    property var topProcs: []
    property var last: null

    function pushHist(list, v) {
        const out = list.concat([v])
        return out.length > 90 ? out.slice(out.length - 90) : out
    }
    function parseStats(out) {
        const rows = {}
        const top = []
        out.trim().split("\n").forEach(line => {
            const parts = line.trim().split(/\s+/)
            if (parts[0] === "TOP")
                top.push({ name: parts[1], rss: Number(parts[2]) * 1024 })
            else
                rows[parts[0]] = parts.slice(1)
        })
        const t = Date.now()
        const v = (rows.CPU || []).map(Number)
        const idle = v[3] + v[4]
        const total = v.reduce((a, b) => a + b, 0)
        const rx = Number((rows.NET || [])[0]), tx = Number((rows.NET || [])[1])
        if (last && total > last.total) {
            cpu = 1 - (idle - last.idle) / (total - last.total)
            const dt = (t - last.t) / 1000
            rxRate = Math.max(0, (rx - last.rx) / dt)
            txRate = Math.max(0, (tx - last.tx) / dt)
            cpuHist = pushHist(cpuHist, cpu)
        }
        last = { idle: idle, total: total, rx: rx, tx: tx, t: t }

        const m = (rows.MEM || []).map(Number)
        if (m.length === 2) {
            mem = 1 - m[1] / m[0]
            memText = ((m[0] - m[1]) / 1048576).toFixed(1) + "/" + (m[0] / 1048576).toFixed(0) + " GB"
            memHist = pushHist(memHist, mem)
        }
        const b = rows.BAT || []
        battery = b.length ? b[0] + "% " + b.slice(1).join(" ") : "AC"
        const tmp = Number((rows.TMP || [])[0])
        temp = tmp ? Math.round(tmp / 1000) + "°C" : "--"
        const up = Math.floor(Number((rows.UP || [0])[0]))
        uptimeText = Math.floor(up / 86400) + "D " + Math.floor(up % 86400 / 3600) + "H " + Math.floor(up % 3600 / 60) + "M"
        topProcs = top
    }
    P5Support.DataSource {
        id: stats
        readonly property string cmd: "sh " + Qt.resolvedUrl("../code/stats.sh").toString().replace(/^file:\/\//, "")
        engine: "executable"
        onNewData: (source, data) => {
            root.parseStats(data.stdout)
            root.readAccent(data.stdout)
            disconnectSource(source)
        }
    }
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: stats.connectSource(stats.cmd)
    }

    // ---------- weather ----------
    property string wNow: "--"
    property string wGlyph: ""
    property string wCond: "SIN DATOS"
    property var forecast: []

    function weatherInfo(code, isDay) {
        if (code === 0) return [isDay ? "" : "", "DESPEJADO"]
        if (code <= 2) return [isDay ? "" : "", "POCO NUBOSO"]
        if (code === 3) return ["", "NUBLADO"]
        if (code <= 48) return ["", "NIEBLA"]
        if (code <= 57) return ["", "LLOVIZNA"]
        if (code <= 67 || (code >= 80 && code <= 82)) return ["", "LLUVIA"]
        if (code <= 86) return ["", "NIEVE"]
        return ["", "TORMENTA"]
    }
    function fetchWeather() {
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200)
                return
            try {
                const r = JSON.parse(xhr.responseText)
                const info = weatherInfo(r.current.weather_code, r.current.is_day === 1)
                wGlyph = info[0]
                wCond = info[1]
                wNow = Math.round(r.current.temperature_2m) + "°"
                const days = []
                for (let i = 0; i < r.daily.time.length; i++) {
                    const d = new Date(r.daily.time[i] + "T12:00")
                    days.push({
                        name: i === 0 ? "HOY" : Qt.locale().dayName(d.getDay(), Locale.ShortFormat).toUpperCase().replace(".", ""),
                        glyph: weatherInfo(r.daily.weather_code[i], true)[0],
                        max: Math.round(r.daily.temperature_2m_max[i]),
                        min: Math.round(r.daily.temperature_2m_min[i]),
                        rain: r.daily.precipitation_probability_max[i]
                    })
                }
                forecast = days
            } catch (e) {
                wCond = "ERROR"
            }
        }
        xhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + Plasmoid.configuration.latitude + "&longitude=" + Plasmoid.configuration.longitude
                 + "&current=temperature_2m,weather_code,is_day"
                 + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
                 + "&forecast_days=6&timezone=auto")
        xhr.send()
    }
    Timer {
        interval: 30 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.fetchWeather()
    }
    readonly property int fcMin: forecast.length ? Math.min.apply(null, forecast.map(d => d.min)) : 0
    readonly property int fcMax: forecast.length ? Math.max.apply(null, forecast.map(d => d.max)) : 1

    // ---------- media ----------
    Mpris.Mpris2Model { id: mpris }
    readonly property var player: mpris.currentPlayer
    readonly property bool playing: player !== null && player.playbackStatus === Mpris.PlaybackStatus.Playing
    // MPRIS only reports position on polls/seeks; extrapolate between them so the knob moves every frame
    property real livePos: 0
    property real syncPos: 0
    property real syncAt: 0
    function syncPosition() {
        syncPos = player ? player.position : 0
        syncAt = Date.now()
        livePos = syncPos
    }
    onPlayerChanged: syncPosition()
    onPlayingChanged: syncPosition()
    Connections {
        target: root.player
        function onPositionChanged() { root.syncPosition() }
        function onTrackChanged() { root.syncPosition() }
    }
    // 10 veces por segundo basta para la barra y evita repintar en cada fotograma.
    Timer {
        interval: 100; repeat: true
        running: root.playing
        onTriggered: root.livePos = Math.min(root.player.length, root.syncPos + (Date.now() - root.syncAt) * 1000 * root.player.rate)
    }
    readonly property real trackProgress: player && player.length > 0 ? Math.min(1, livePos / player.length) : 0
    property real volumeShownAt: 0
    property bool showRemaining: false

    readonly property color clay: "#dd775b"
    // Las mascotas viven dentro de fullRepresentation: avisan aquí de si opencode y Codex están instalados.
    property bool ghostInstalled: false
    property bool codexInstalled: false
    readonly property bool showGhost: cfg.showOpencode && ghostInstalled
    readonly property bool showCodex: cfg.showCodex && codexInstalled
    readonly property bool showAgents: cfg.showClaude || showGhost || showCodex

    function mmss(us) {
        const s = Math.max(0, Math.floor(us / 1000000))
        return Math.floor(s / 60) + ":" + pad(s % 60)
    }
    // MPRIS doesn't push position changes; poll like the stock media controller does
    Timer {
        interval: 1000; repeat: true; running: root.playing
        onTriggered: root.player.updatePosition()
    }

    // ---------- components ----------
    component Label: Text {
        color: root.ink
        font.family: root.mono
        font.pixelSize: 12
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        elide: Text.ElideRight
    }
    component Pixel: Text {
        renderType: Text.CurveRendering
        color: root.ink
        font.family: root.pixel
        font.weight: Font.Black
        font.capitalization: Font.AllUppercase
    }
    component Tag: Label {
        property bool marker: true
        color: root.dim
        font.pixelSize: 11
        leftPadding: marker ? 10 : 0
        Rectangle { visible: parent.marker; width: 4; height: 4; color: root.accent; anchors.verticalCenter: parent.verticalCenter }
    }
    component Rule: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: root.rule
    }
    component VRule: Rectangle {
        Layout.fillHeight: true
        implicitWidth: 1
        color: root.rule
    }
    component Chip: Rectangle {
        id: chipItem
        property alias text: chipLabel.text
        property bool active: false
        signal clicked()
        implicitWidth: chipLabel.implicitWidth + 16
        implicitHeight: 20
        readonly property bool filled: active || chipMouse.containsMouse
        color: active ? root.accent : chipMouse.containsMouse ? root.ink : "transparent"
        border.color: root.dim
        border.width: filled ? 0 : 1
        Label {
            id: chipLabel
            anchors.centerIn: parent
            color: chipItem.filled ? root.bg : root.ink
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
    // Barra en segmentos cuadrados, como los píxeles de Doto.
    component Bar: RowLayout {
        id: barItem
        property string label
        property real value
        property int barWidth: 260
        readonly property int segments: Math.floor((barWidth + 2) / 6)
        readonly property int lit: Math.round(Math.max(0, Math.min(1, value)) * segments)
        spacing: 14
        Row {
            Layout.preferredWidth: barItem.barWidth
            spacing: 2
            Repeater {
                model: barItem.segments
                delegate: Rectangle {
                    required property int index
                    width: 4
                    height: 7
                    color: index < barItem.lit ? root.accent : root.shade(0.16)
                }
            }
        }
        Label { text: label + " " + Math.round(value * 100) + "%"; font.pixelSize: 11 }
    }
    component Graph: Canvas {
        // Repinta si cambia el esquema de color.
        readonly property string scheme: "" + root.ink + root.bg + root.accent
        onSchemeChanged: requestPaint()
        id: graph
        property var values: []
        readonly property color tint: root.level(values.length ? values[values.length - 1] : 0)
        onTintChanged: requestPaint()
        onValuesChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = String(root.shade(0.18))
            ctx.lineWidth = 1
            for (let g = 1; g < 4; g++) {
                const gy = Math.round(height * g / 4) + 0.5
                ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke()
            }
            ctx.strokeStyle = String(root.shade(0.39))
            ctx.strokeRect(0.5, 0.5, width - 1, height - 1)
            if (values.length < 2)
                return
            const step = width / 89
            const x0 = width - (values.length - 1) * step
            ctx.beginPath()
            ctx.moveTo(x0, height)
            values.forEach((v, i) => ctx.lineTo(x0 + i * step, height - 1 - v * (height - 2)))
            ctx.lineTo(width, height)
            ctx.closePath()
            ctx.fillStyle = "rgba(" + [tint.r, tint.g, tint.b].map(v => Math.round(v * 255)) + ",0.12)"
            ctx.fill()
            ctx.beginPath()
            values.forEach((v, i) => {
                const px = x0 + i * step, py = height - 1 - v * (height - 2)
                i ? ctx.lineTo(px, py) : ctx.moveTo(px, py)
            })
            ctx.strokeStyle = String(tint)
            ctx.lineWidth = 1.5
            ctx.stroke()
        }
    }
    component Ring: Canvas {
        // Repinta si cambia el esquema de color.
        readonly property string scheme: "" + root.ink + root.bg + root.accent
        onSchemeChanged: requestPaint()
        property real value: 0
        property real lineWidth: 2
        property bool spin: false
        onValueChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const r = Math.min(width, height) / 2 - lineWidth
            ctx.lineWidth = lineWidth
            ctx.strokeStyle = String(root.shade(0.22))
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI); ctx.stroke()
            ctx.strokeStyle = String(root.accent)
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + value * 2 * Math.PI); ctx.stroke()
        }
        // A saltos de 30°: una animación continua repinta la pantalla entera en cada fotograma.
        Timer { interval: 100; repeat: true; running: parent.spin; onTriggered: parent.rotation = (parent.rotation + 30) % 360 }
    }

    // ---------- layout ----------
    // «core» es la vista de siempre; los otros modos pintan Zen.qml y la vista core se destruye (sin timers ni GIF).
    readonly property string mode: ["instrument", "dots", "pixel"].indexOf(cfg.mode) < 0 ? "core" : cfg.mode
    fullRepresentation: Loader {
        Layout.preferredWidth: 1792
        Layout.preferredHeight: 960
        sourceComponent: root.mode === "core" ? coreView : zenView
    }
    Component {
        id: zenView
        Zen { r: root; mode: root.mode }
    }
    Component {
        id: coreView
        Rectangle {
            id: frame
            // El contenido se maqueta a este tamaño y se escala para caber en el widget,
            // así se ve igual con cualquier resolución o escalado de pantalla.
            readonly property size design: Qt.size(1792, 960)
            readonly property real fit: Math.min(width / design.width, height / design.height)
            Layout.preferredWidth: design.width
            Layout.preferredHeight: design.height
            // «Sin bordes»: ni marco ni fondo propio, el contenido queda sobre el fondo de pantalla.
            color: Plasmoid.configuration.borderless ? "transparent" : root.bg
            radius: 16
            border.color: root.shade(0.6)
            border.width: Plasmoid.configuration.borderless ? 0 : 1
            clip: true

            ColumnLayout {
                id: content
                width: frame.design.width - 80
                height: frame.design.height - 80
                transformOrigin: Item.TopLeft
                scale: frame.fit
                x: (frame.width - frame.design.width * frame.fit) / 2 + 40 * frame.fit
                y: (frame.height - frame.design.height * frame.fit) / 2 + 40 * frame.fit
                spacing: 22
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

                // ===== TOP: clock + date =====
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 48

                    RowLayout {
                        Layout.alignment: Qt.AlignBottom
                        spacing: 0
                        Pixel { text: root.pad(root.now.getHours()); font.pixelSize: 200 }
                        Pixel {
                            text: ":"
                            font.pixelSize: 200
                            opacity: root.now.getSeconds() % 2 ? 0.15 : 1
                        }
                        Pixel { text: root.pad(root.now.getMinutes()); font.pixelSize: 200 }
                        Pixel {
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 36
                            Layout.leftMargin: 18
                            text: root.pad(root.now.getSeconds())
                            font.pixelSize: 64
                            color: root.dim
                        }
                    }

                    Item { Layout.fillWidth: true }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: 30
                        spacing: 10
                        Pixel { text: root.now.toLocaleDateString(Qt.locale(), "dddd"); font.pixelSize: 72 }
                        Label {
                            text: root.now.toLocaleDateString(Qt.locale(), "d 'de' MMMM yyyy") + "  ·  semana " + root.isoWeek + "  ·  día " + (root.dayOfYear + 1) + "/" + root.daysInYear
                            color: root.dim
                            font.pixelSize: 11
                        }
                        Bar { label: "Día"; value: root.dayProgress }
                        Bar { label: "Mes"; value: root.monthProgress }
                        Bar { label: "Año"; value: root.yearProgress }
                    }
                }

                Rule { visible: (cfg.showCalendar || cfg.showSystem || cfg.showWeather) || (cfg.showMedia || root.showAgents || cfg.showTop) }

                // ===== MIDDLE: calendar · system · weather =====
                RowLayout {
                    visible: (cfg.showCalendar || cfg.showSystem || cfg.showWeather)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 36

                    // CAL
                    ColumnLayout {
                        visible: cfg.showCalendar
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        spacing: 12
                        RowLayout {
                            Layout.fillWidth: true
                            Tag { text: "Cal" }
                            Item { Layout.fillWidth: true }
                            Chip { text: "‹"; onClicked: root.calOffset-- }
                            Chip { text: "Hoy"; active: root.calOffset === 0; onClicked: root.calOffset = 0 }
                            Chip { text: "›"; onClicked: root.calOffset++ }
                        }
                        Pixel {
                            text: root.calMonth.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                            font.pixelSize: 34
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 7
                            rowSpacing: 4
                            columnSpacing: 4
                            Repeater {
                                model: ["L", "M", "X", "J", "V", "S", "D"]
                                delegate: Label {
                                    required property string modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    color: index >= 5 ? root.dim : root.ink
                                    font.pixelSize: 11
                                }
                            }
                            Repeater {
                                model: root.calCells
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    color: modelData.today ? root.accent : modelData.day ? root.shade(0.07) : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.day || ""
                                        color: modelData.today ? root.bg : modelData.past ? root.shade(0.3) : modelData.weekend ? root.dim : root.ink
                                        font.family: root.mono
                                        font.pixelSize: 13
                                    }
                                }
                            }
                        }
                    }

                    VRule { visible: cfg.showCalendar && (cfg.showSystem || cfg.showWeather) }

                    // SYS
                    ColumnLayout {
                        visible: cfg.showSystem
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Tag { text: "Sys" }
                            Item { Layout.fillWidth: true }
                            Ring { implicitWidth: 14; implicitHeight: 14; value: 0.28; lineWidth: 1.5; spin: true }
                            Tag { text: "Live"; marker: false }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Cpu" }
                            Item { Layout.fillWidth: true }
                            Pixel { text: Math.round(root.cpu * 100) + "%"; font.pixelSize: 30 }
                        }
                        Graph { Layout.fillWidth: true; Layout.fillHeight: true; values: root.cpuHist }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Ram  " + root.memText }
                            Item { Layout.fillWidth: true }
                            Pixel { text: Math.round(root.mem * 100) + "%"; font.pixelSize: 30 }
                        }
                        Graph { Layout.fillWidth: true; Layout.fillHeight: true; values: root.memHist }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 20
                            Label { text: " " + root.human(root.rxRate) + "/s" }
                            Label { text: " " + root.human(root.txRate) + "/s" }
                            Label { text: "Bat " + root.battery }
                            Label { text: "Temp " + root.temp }
                        }
                    }

                    VRule { visible: cfg.showSystem && cfg.showWeather }

                    // WX
                    ColumnLayout {
                        visible: cfg.showWeather
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        spacing: 12
                        Tag { text: "Wx // " + Plasmoid.configuration.city }
                        RowLayout {
                            spacing: 18
                            Rectangle {
                                implicitWidth: 72
                                implicitHeight: 72
                                color: "transparent"
                                border.color: root.dim
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: root.wGlyph
                                    color: root.ink
                                    font.family: root.mono
                                    font.pixelSize: 40
                                }
                            }
                            ColumnLayout {
                                spacing: 0
                                Pixel { text: root.wNow; font.pixelSize: 56 }
                                Label { text: root.wCond; color: root.dim; font.pixelSize: 11 }
                            }
                        }
                        Item { Layout.preferredHeight: 4 }
                        Repeater {
                            model: root.forecast
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 12
                                Label { text: modelData.name; Layout.preferredWidth: 40 }
                                Text {
                                    text: modelData.glyph
                                    color: root.ink
                                    font.family: root.mono
                                    font.pixelSize: 16
                                    Layout.preferredWidth: 22
                                }
                                Label { text: root.pad(modelData.min) + "°"; color: root.dim; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 6
                                    Rectangle { anchors.fill: parent; color: root.shade(0.13) }
                                    Rectangle {
                                        readonly property real span: Math.max(1, root.fcMax - root.fcMin)
                                        x: parent.width * (modelData.min - root.fcMin) / span
                                        width: Math.max(4, parent.width * (modelData.max - modelData.min) / span)
                                        height: parent.height
                                        color: root.accent
                                    }
                                }
                                Label { text: root.pad(modelData.max) + "°"; Layout.preferredWidth: 34 }
                                Label { text: " " + modelData.rain + "%"; color: root.dim; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                Rule { visible: (cfg.showCalendar || cfg.showSystem || cfg.showWeather) && (cfg.showMedia || root.showAgents || cfg.showTop) }

                // ===== BOTTOM: music · top =====
                RowLayout {
                    visible: (cfg.showMedia || root.showAgents || cfg.showTop)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 200
                    Layout.fillHeight: !(cfg.showCalendar || cfg.showSystem || cfg.showWeather)
                    spacing: 36

                    RowLayout {
                        visible: cfg.showMedia || root.showAgents
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        // Con las dos mascotas no cabe en la mitad: la lista de procesos encoge sus barras.
                        Layout.minimumWidth: implicitWidth
                        spacing: 24
                        Tag { visible: cfg.showMedia; text: "Now"; Layout.alignment: Qt.AlignTop }

                        ColumnLayout {
                            visible: cfg.showMedia
                            id: music
                            readonly property bool hasTrack: root.player !== null && root.player.track !== ""
                            readonly property bool hasLength: root.player !== null && root.player.length > 0
                            readonly property bool volumeVisible: root.now - root.volumeShownAt < 1500
                            Layout.preferredWidth: 520
                            Layout.fillWidth: !root.showAgents
                            Layout.fillHeight: true
                            spacing: 10

                            HoverHandler { id: cardHover }
                            WheelHandler {
                                enabled: root.player !== null
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: event => {
                                    root.player.changeVolume(event.angleDelta.y > 0 ? 0.05 : -0.05, false)
                                    root.volumeShownAt = Date.now()
                                    root.now = new Date()
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 18

                                // cover: greyscale like the rest of the HUD, full colour on hover
                                Rectangle {
                                    implicitWidth: 76
                                    implicitHeight: 76
                                    color: "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        visible: art.status !== Image.Ready
                                        text: ""
                                        color: root.dim
                                        font.family: root.mono
                                        font.pixelSize: 34
                                    }
                                    Image {
                                        id: art
                                        anchors.fill: parent
                                        source: root.player ? root.player.artUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: false
                                    }
                                    MultiEffect {
                                        anchors.fill: parent
                                        source: art
                                        visible: art.status === Image.Ready
                                        saturation: cardHover.hovered || root.colorful ? 0 : -1
                                        contrast: cardHover.hovered ? 0 : 0.15
                                        Behavior on saturation { NumberAnimation { duration: 300 } }
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        color: "transparent"
                                        border.color: root.dim
                                        border.width: 1
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Pixel {
                                        id: title
                                        Layout.fillWidth: true
                                        text: music.hasTrack ? root.player.track : "Sin reproducción"
                                        color: music.hasTrack ? root.ink : root.dim
                                        font.pixelSize: 34
                                        elide: Text.ElideRight
                                        onTextChanged: titleIn.restart()
                                        NumberAnimation { id: titleIn; target: title; property: "opacity"; from: 0; to: 1; duration: 450 }
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: root.player ? (root.player.artist || root.player.identity) + (root.player.album ? "  //  " + root.player.album : "") : "—"
                                        color: root.dim
                                        font.pixelSize: 11
                                    }
                                    RowLayout {
                                        spacing: 8
                                        // equalizer bars, square like the HUD pixels
                                        Row {
                                            spacing: 2
                                            Layout.preferredHeight: 10
                                            Repeater {
                                                model: 4
                                                delegate: Rectangle {
                                                    id: bar
                                                    required property int index
                                                    width: 3
                                                    height: 3
                                                    anchors.bottom: parent.bottom
                                                    color: root.playing ? root.ink : root.dim
                                                    // Ecualizador a saltos con un Timer en vez de una animación continua.
                                                    property bool up: false
                                                    Timer {
                                                        interval: 280 + bar.index * 60; repeat: true
                                                        running: root.playing
                                                        onRunningChanged: if (!running) bar.height = 3
                                                        onTriggered: { bar.up = !bar.up; bar.height = bar.up ? 10 - bar.index * 2 : 2 + bar.index }
                                                    }
                                                }
                                            }
                                        }
                                        Tag {
                                            marker: false
                                            text: (root.player ? root.player.identity : "Sin reproductor")
                                                  + (root.player ? (root.playing ? "  ·  Play" : "  ·  Pausa") : "")
                                                  + (music.volumeVisible ? "  ·  Vol " + Math.round(root.player.volume * 100) + "%" : "")
                                            font.pixelSize: 10
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: root.player !== null && root.player.canRaise
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.player.Raise()
                                            }
                                        }
                                    }
                                }
                            }

                            // square-dot progress bar; click to seek, hover to preview
                            Item {
                                id: dots
                                readonly property real step: 8
                                readonly property int count: Math.max(2, Math.floor((width - 4) / step) + 1)
                                readonly property real knobX: 2 + root.trackProgress * (count - 1) * step
                                readonly property real hoverX: seekMouse.containsMouse ? seekMouse.mouseX : -1
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                implicitHeight: 14
                                Repeater {
                                    model: dots.count
                                    delegate: Rectangle {
                                        required property int index
                                        readonly property bool played: x + 2 <= dots.knobX
                                        readonly property bool previewed: !played && x + 2 <= dots.hoverX
                                        x: index * dots.step
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 4; height: 4
                                        color: played ? root.accent : previewed ? root.dim : root.shade(0.18)
                                    }
                                }
                                Rectangle {
                                    visible: music.hasLength
                                    x: Math.round(dots.knobX - width / 2)
                                    width: 3
                                    height: parent.height
                                    color: root.ink
                                }
                                MouseArea {
                                    id: seekMouse
                                    anchors.fill: parent
                                    enabled: music.hasLength && root.player.canSeek
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        const target = Math.max(0, Math.min(1, mouse.x / width)) * root.player.length
                                        root.player.Seek(target - root.player.position)
                                        root.player.updatePosition()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Pixel {
                                    text: !music.hasLength ? "-:--"
                                          : seekMouse.containsMouse ? root.mmss(Math.max(0, Math.min(1, seekMouse.mouseX / dots.width)) * root.player.length)
                                          : root.showRemaining ? "-" + root.mmss(root.player.length - root.livePos)
                                          : root.mmss(root.livePos)
                                    color: seekMouse.containsMouse ? root.ink : root.ink
                                    font.pixelSize: 26
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showRemaining = !root.showRemaining
                                    }
                                }
                                Label {
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.bottomMargin: 3
                                    text: "/ " + (music.hasLength ? root.mmss(root.player.length) : "-:--")
                                    color: root.dim
                                    font.pixelSize: 11
                                }
                                Item { Layout.fillWidth: true }
                                Chip {
                                    text: ""
                                    active: root.player !== null && root.player.shuffle === Mpris.ShuffleStatus.On
                                    enabled: root.player !== null && root.player.canControl && root.player.shuffle !== Mpris.ShuffleStatus.Unknown
                                    opacity: enabled ? 1 : 0.3
                                    onClicked: root.player.shuffle = active ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
                                }
                                Chip {
                                    readonly property int loop: root.player ? root.player.loopStatus : Mpris.LoopStatus.Unknown
                                    text: loop === Mpris.LoopStatus.Track ? " 1" : ""
                                    active: loop === Mpris.LoopStatus.Playlist || loop === Mpris.LoopStatus.Track
                                    enabled: root.player !== null && root.player.canControl && loop !== Mpris.LoopStatus.Unknown
                                    opacity: enabled ? 1 : 0.3
                                    onClicked: root.player.loopStatus = loop === Mpris.LoopStatus.None ? Mpris.LoopStatus.Playlist
                                                                      : loop === Mpris.LoopStatus.Playlist ? Mpris.LoopStatus.Track : Mpris.LoopStatus.None
                                }
                                Item { implicitWidth: 10 }
                                Chip {
                                    text: ""
                                    enabled: root.player !== null && root.player.canGoPrevious
                                    opacity: enabled ? 1 : 0.3
                                    onClicked: root.player.Previous()
                                }
                                Chip {
                                    text: root.playing ? "  Pause" : "  Play"
                                    active: root.playing
                                    enabled: root.player !== null
                                    opacity: enabled ? 1 : 0.3
                                    onClicked: root.player.PlayPause()
                                }
                                Chip {
                                    text: ""
                                    enabled: root.player !== null && root.player.canGoNext
                                    opacity: enabled ? 1 : 0.3
                                    onClicked: root.player.Next()
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }

                        VRule { visible: cfg.showMedia && (root.showAgents) }

                        // Mascotas de los agentes de código: reaccionan a su actividad en CLI, VS Code y Desktop
                        Mascot {
                            visible: cfg.showClaude
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            title: "Claude"
                            script: Qt.resolvedUrl("../code/claude.sh")
                            fallbackDir: "clay"
                            accent: root.clay
                            music: root.playing
                            ink: root.ink
                            dim: root.dim
                            bg: root.bg
                        }

                        VRule { visible: cfg.showClaude && root.showGhost }

                        Mascot {
                            visible: root.showGhost
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            title: "OpenCode"
                            header: "OPENCODE"
                            script: Qt.resolvedUrl("../code/opencode.sh")
                            dir: "ghost"
                            fluid: false
                            imageSize: Qt.size(144, 132)
                            accent: "#5ec8e5"
                            spinnerFrames: "◜◠◝◞◡◟"
                            contextWindow: model => 200000
                            music: root.playing
                            ink: root.ink
                            dim: root.dim
                            bg: root.bg
                            onInstalledChanged: root.ghostInstalled = installed
                        }

                        VRule { visible: (cfg.showClaude || root.showGhost) && root.showCodex }

                        Mascot {
                            visible: root.showCodex
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            title: "Codex"
                            header: "CODEX"
                            script: Qt.resolvedUrl("../code/codex.sh")
                            dir: "codex"
                            fluid: false
                            imageSize: Qt.size(144, 132)
                            accent: "#9d8cff"
                            spinnerFrames: "▖▘▝▗"
                            music: root.playing
                            ink: root.ink
                            dim: root.dim
                            bg: root.bg
                            onInstalledChanged: root.codexInstalled = installed
                        }
                    }

                    VRule { visible: (cfg.showMedia || root.showAgents) && cfg.showTop }

                    RowLayout {
                        visible: cfg.showTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        spacing: 24
                        Tag { text: "Top // ram"; Layout.alignment: Qt.AlignTop }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: 7
                            Repeater {
                                model: root.topProcs
                                delegate: RowLayout {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    spacing: 12
                                    Label { text: root.pad(index + 1); color: root.dim; font.pixelSize: 11 }
                                    Label { text: modelData.name; Layout.preferredWidth: 160; font.capitalization: Font.MixedCase }
                                    Item {
                                        Layout.fillWidth: true
                                        implicitHeight: 5
                                        Rectangle { anchors.fill: parent; color: root.shade(0.13) }
                                        Rectangle {
                                            width: parent.width * modelData.rss / Math.max(1, root.topProcs[0].rss)
                                            height: parent.height
                                            color: index === 0 ? root.accent : root.shade(0.67)
                                        }
                                    }
                                    Label { text: root.human(modelData.rss); color: root.dim; font.pixelSize: 11; Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight }
                                }
                            }
                            Label { text: "Uptime " + root.uptimeText; color: root.dim; font.pixelSize: 10; Layout.topMargin: 4 }
                        }
                    }
                }
            }

            Canvas {
                // Repinta si cambia el esquema de color.
                readonly property string scheme: "" + root.ink + root.bg + root.accent
                onSchemeChanged: requestPaint()
                anchors.fill: parent
                opacity: 0.06
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.fillStyle = String(root.ink)
                    for (let y = 0; y < height; y += 3)
                        ctx.fillRect(0, y, width, 1)
                }
            }

            Rectangle {
                id: sweep
                width: parent.width
                height: 2
                color: root.ink
                opacity: 0
                SequentialAnimation {
                    running: true
                    PropertyAction { target: sweep; property: "opacity"; value: 0.5 }
                    NumberAnimation { target: sweep; property: "y"; from: 0; to: frame.height; duration: 1100; easing.type: Easing.InOutQuad }
                    PropertyAction { target: sweep; property: "opacity"; value: 0 }
                }
            }
        }
    }
}
