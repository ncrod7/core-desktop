import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    readonly property string mono: "JetBrainsMono Nerd Font Mono"
    readonly property string pixel: "Doto"
    readonly property color ink: "#e6e6e6"
    readonly property var cfg: Plasmoid.configuration
    readonly property color dim: "#707070"
    readonly property color rule: "#3c3c3c"
    readonly property color chip: "#bdbdbd"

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
                today: calOffset === 0 && n === now.getDate()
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

    // ---------- claude mascot ----------
    readonly property color clay: "#dd775b"
    property var claude: ({ cli: 0, vs: 0, desk: 0, codeBusy: false, deskBusy: false, age: 99999, last: "none",
                            kind: "-", err: false, ctx: 0, mode: "default", lines: 0, id: "", model: "-", detail: "" })
    property var claudeTicks: null
    function parseClaude(out) {
        const c = Object.assign({}, claude)
        out.trim().split("\n").forEach(line => {
            const p = line.trim().split(/\s+/)
            if (p[0] === "CLAUDE") {
                c.cli = Number(p[1]); c.vs = Number(p[2]); c.desk = Number(p[3])
                const code = Number(p[4]), desk = Number(p[5])
                // ticks are 1/100 s over a 2 s poll: 10 ticks = 5 % of a core
                c.codeBusy = claudeTicks !== null && code - claudeTicks.code > 10
                c.deskBusy = claudeTicks !== null && desk - claudeTicks.desk > 10
                claudeTicks = { code: code, desk: desk }
            } else if (p[0] === "SESSION") {
                c.age = Number(p[1]); c.last = p[2] || "none"; c.kind = p[3] || "-"
                c.err = p[4] === "1"; c.ctx = Number(p[5]) || 0; c.mode = p[6] || "default"
                c.lines = Number(p[7]) || 0; c.id = p[8] || ""; c.model = p[9] || "-"; c.detail = p.slice(10).join(" ")
            }
        })
        claude = c
    }
    // shortcut: Haiku 200k, everything else 1M (an Opus 5.5 session went past 214k without compacting); update if the limits change
    readonly property int contextWindow: /haiku/.test(claude.model) ? 200000 : 1000000
    readonly property string mascotState: {
        const c = claude
        if (!c.cli && !c.vs && !c.desk)
            return playing ? "dancing" : "asleep"
        const idle = playing ? "dancing" : c.ctx > contextWindow * 0.8 ? "context-full" : "idle"
        const last = c.last
        if (c.age < 45 && (c.cli || c.vs)) {
            if (last === "compact") return "compacting"
            if (last.endsWith(":end")) return c.age < 8 ? "done" : idle
            if (last === "result" && c.err && c.age < 15) return "error"
            if (last.startsWith("tool:")) {
                const t = last.slice(5)
                const stalled = c.age > 15 && !c.codeBusy
                if (t === "Bash") {
                    switch (c.kind) {
                    case "commit": return "committing"
                    case "deploy": return "deploying"
                    case "test": return "testing"
                    case "server": return "server-running"
                    case "search": return "searching-code"
                    case "install": return "using-tool"
                    }
                    return c.age > 25 && !c.codeBusy ? "buffering" : "running-commands"
                }
                if (t === "Read") return "reading"
                if (/^(Grep|Glob|LS)$/.test(t)) return "searching-code"
                if (/^(Edit|Write|MultiEdit|NotebookEdit)$/.test(t)) return "writing"
                if (/^Web|browser|chrome|playwright|search|fetch/i.test(t)) return "searching-web"
                if (/^(Agent|Task|SendMessage)$/.test(t)) return "directing-helpers"
                if (/^(Todo|TaskCreate|TaskUpdate|TaskList|EnterPlanMode|ExitPlanMode)/.test(t)) return "plan-progress"
                if (t === "AskUserQuestion" || stalled) return "waiting-for-you"
                return "using-tool"
            }
            if (last === "thinking") return "thinking-deep"
            return last === "text" ? "typing" : "thinking"
        }
        if (c.deskBusy) return "typing"
        if (c.codeBusy) return "thinking"
        return idle
    }
    readonly property var mascotPools: ({
        "asleep": ["asleep-nightcap"],
        "idle": ["idle-fluid", "idle"],
        "context-full": ["context-nearly-full-fluid", "context-nearly-full", "gag-tokens"],
        "done": ["done-fluid", "done"],
        "dancing": ["gag-dance"],
        "error": ["error-fluid", "error", "gag-hallucinate"],
        "compacting": ["compacting-fluid", "compacting", "gag-context"],
        "thinking": ["thinking-fluid", "thinking"],
        "thinking-deep": ["thinking-fluid", "thinking"],
        "typing": ["typing-fluid", "typing"],
        "reading": ["reading-fluid", "reading"],
        "searching-code": ["searching-code-fluid", "searching-code"],
        "writing": ["writing-fluid", "writing"],
        "running-commands": ["running-commands-fluid", "running-commands"],
        "buffering": ["gag-buffering"],
        "committing": ["committing-fluid", "committing"],
        "deploying": ["gag-deploy"],
        "testing": ["testing-fluid", "testing"],
        "server-running": ["server-running-fluid", "server-running"],
        "searching-web": ["searching-web-fluid", "searching-web"],
        "directing-helpers": ["directing-helpers-fluid", "directing-helpers"],
        "plan-progress": ["plan-progress-fluid", "plan-progress"],
        "using-tool": ["using-tool-fluid", "using-tool"],
        "waiting-for-you": ["waiting-for-you-fluid", "waiting-for-you", "gag-prompt"]
    })
    readonly property var mascotLabels: ({
        "asleep": "Durmiendo", "idle": "En espera", "context-full": "Contexto casi lleno", "done": "Hecho", "dancing": "Bailando",
        "error": "Algo ha fallado", "compacting": "Compactando", "thinking": "Pensando", "thinking-deep": "Pensando a fondo",
        "typing": "Escribiendo", "reading": "Leyendo", "searching-code": "Buscando", "writing": "Editando",
        "running-commands": "Ejecutando", "buffering": "Esperando al comando", "committing": "Commit", "deploying": "Desplegando",
        "testing": "Probando", "server-running": "Servidor", "searching-web": "En la web", "directing-helpers": "Dirigiendo agentes",
        "plan-progress": "Planificando", "using-tool": "Usando herramienta", "waiting-for-you": "Esperándote",
        "greeting": "Hola", "gag-coffee": "Pausa para el café", "gag-dance": "Bailando", "gag-robot": "Modo robot",
        "gag-hallucinate": "Alucinando", "gag-nap": "Siestecita", "walking": "Paseando"
    })
    readonly property bool mascotBusy: ["asleep", "idle", "context-full", "dancing", "done", "error", "waiting-for-you"].indexOf(mascotState) < 0
    readonly property bool mascotCool: ["auto", "bypassPermissions", "acceptEdits"].indexOf(claude.mode) >= 0

    // current GIF; switches are held at least 2.5 s so quick tool/result flips don't restart animations
    property string mascotGif: "asleep-nightcap"
    property real mascotShownAt: 0
    property string overlayKey: ""
    property string overlayGif: ""
    property real overlayAt: 0
    property string lastSession: ""
    function pick(list) { return list[Math.floor(Math.random() * list.length)] }
    function updateMascotGif() {
        let pool = mascotPools[mascotState] || mascotPools.idle
        if (mascotCool && (mascotState === "writing" || mascotState === "running-commands"))
            pool = pool.concat([mascotState + "-sunglasses"])
        if (pool.indexOf(mascotGif) >= 0)
            return
        const wait = 2500 - (Date.now() - mascotShownAt)
        if (wait > 0) {
            mascotHold.interval = wait
            mascotHold.restart()
            return
        }
        mascotGif = pick(pool)
        mascotShownAt = Date.now()
    }
    function playOverlay(key, gifs) {
        overlayKey = key
        overlayGif = pick(gifs)
        overlayAt = Date.now()
    }
    property string prevMascotState: "asleep"
    onMascotStateChanged: {
        if (prevMascotState === "asleep" && mascotState !== "asleep")
            playOverlay("greeting", ["greeting-fluid", "greeting", "greeting-crown"])
        else if (overlayKey !== "greeting")
            overlayGif = ""
        prevMascotState = mascotState
        updateMascotGif()
    }
    onClaudeChanged: {
        // a brand-new Claude Code session says hello once
        if (claude.id && claude.id !== lastSession) {
            if (lastSession !== "" && claude.lines < 30 && claude.age < 20)
                playOverlay("greeting", ["greeting-fluid", "greeting", "greeting-crown"])
            lastSession = claude.id
        }
    }
    Timer { id: mascotHold; onTriggered: root.updateMascotGif() }
    // idle gags every 1-2.5 min; a long idle (10 min+) can also take a nap
    Timer {
        running: (root.mascotState === "idle" || root.mascotState === "context-full") && root.overlayGif === ""
        interval: 60000 + Math.random() * 90000
        onTriggered: {
            interval = 60000 + Math.random() * 90000
            const gags = ["gag-coffee", "gag-dance", "gag-robot", "gag-hallucinate", "walking-fluid"]
            if (root.claude.age > 600)
                gags.push("gag-nap")
            const g = Math.random() < 0.5 ? "gag-coffee" : root.pick(gags)
            root.playOverlay(g.replace("-fluid", ""), [g])
        }
    }
    // wake it up with a click while asleep and it flips the bird and pulls a gun (peseta.gif lasts 1200 ms)
    property bool peseta: false
    // more than 10 clicks, each within 2 s of the last, and it blows up instead (explode.gif lasts 4600 ms)
    property int pokes: 0
    property real lastPoke: 0
    property bool exploding: false
    function poke() {
        const t = Date.now()
        pokes = t - lastPoke < 2000 ? pokes + 1 : 1
        lastPoke = t
        if (pokes > 10) {
            pokes = 0
            peseta = false
            exploding = true
        } else if (!peseta) {
            peseta = true
        }
    }
    Timer {
        running: root.exploding
        interval: 4600
        onTriggered: root.exploding = false
    }
    Timer {
        running: root.peseta
        interval: 1200
        onTriggered: root.peseta = false
    }
    P5Support.DataSource {
        id: claudeSource
        readonly property string cmd: "sh " + Qt.resolvedUrl("../code/claude.sh").toString().replace(/^file:\/\//, "")
        engine: "executable"
        onNewData: (source, data) => {
            root.parseClaude(data.stdout)
            disconnectSource(source)
        }
    }
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: claudeSource.connectSource(claudeSource.cmd)
    }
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
        color: root.dim
        font.pixelSize: 11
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
        color: chipMouse.containsMouse || active ? "#ffffff" : root.chip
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
    component Bar: RowLayout {
        property string label
        property real value
        property int barWidth: 260
        spacing: 14
        Rectangle {
            Layout.preferredWidth: barWidth
            implicitHeight: 7
            color: "transparent"
            border.color: root.dim
            border.width: 1
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, value))
                height: parent.height
                color: root.ink
                Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
        }
        Label { text: label + " " + Math.round(value * 100) + "%"; font.pixelSize: 11 }
    }
    component Graph: Canvas {
        id: graph
        property var values: []
        onValuesChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = "#2a2a2a"
            ctx.lineWidth = 1
            for (let g = 1; g < 4; g++) {
                const gy = Math.round(height * g / 4) + 0.5
                ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke()
            }
            ctx.strokeStyle = "#5a5a5a"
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
            ctx.fillStyle = "rgba(230,230,230,0.12)"
            ctx.fill()
            ctx.beginPath()
            values.forEach((v, i) => {
                const px = x0 + i * step, py = height - 1 - v * (height - 2)
                i ? ctx.lineTo(px, py) : ctx.moveTo(px, py)
            })
            ctx.strokeStyle = "#e6e6e6"
            ctx.lineWidth = 1.5
            ctx.stroke()
        }
    }
    component Ring: Canvas {
        property real value: 0
        property real lineWidth: 2
        property bool spin: false
        onValueChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const r = Math.min(width, height) / 2 - lineWidth
            ctx.lineWidth = lineWidth
            ctx.strokeStyle = "#333333"
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI); ctx.stroke()
            ctx.strokeStyle = "#e6e6e6"
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + value * 2 * Math.PI); ctx.stroke()
        }
        // A saltos de 30°: una animación continua repinta la pantalla entera en cada fotograma.
        Timer { interval: 100; repeat: true; running: parent.spin; onTriggered: parent.rotation = (parent.rotation + 30) % 360 }
    }

    // ---------- layout ----------
    fullRepresentation: Rectangle {
        id: frame
        // El contenido se maqueta a este tamaño y se escala para caber en el widget,
        // así se ve igual con cualquier resolución o escalado de pantalla.
        readonly property size design: Qt.size(1792, 960)
        readonly property real fit: Math.min(width / design.width, height / design.height)
        Layout.preferredWidth: design.width
        Layout.preferredHeight: design.height
        color: "#000000"
        radius: 16
        border.color: "#8a8a8a"
        border.width: 1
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

            Rule { visible: (cfg.showCalendar || cfg.showSystem || cfg.showWeather) || (cfg.showMedia || cfg.showClaude || cfg.showTop) }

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
                                color: modelData.today ? root.ink : "transparent"
                                border.width: modelData.day && !modelData.today ? 1 : 0
                                border.color: "#1e1e1e"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.day || ""
                                    color: modelData.today ? "#000000" : (modelData.weekend ? root.dim : root.ink)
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
                        Tag { text: "Live" }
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
                            color: root.chip
                            Text {
                                anchors.centerIn: parent
                                text: root.wGlyph
                                color: "#000000"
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
                                Rectangle { anchors.fill: parent; color: "#1e1e1e" }
                                Rectangle {
                                    readonly property real span: Math.max(1, root.fcMax - root.fcMin)
                                    x: parent.width * (modelData.min - root.fcMin) / span
                                    width: Math.max(4, parent.width * (modelData.max - modelData.min) / span)
                                    height: parent.height
                                    color: root.ink
                                }
                            }
                            Label { text: root.pad(modelData.max) + "°"; Layout.preferredWidth: 34 }
                            Label { text: " " + modelData.rain + "%"; color: root.dim; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            Rule { visible: (cfg.showCalendar || cfg.showSystem || cfg.showWeather) && (cfg.showMedia || cfg.showClaude || cfg.showTop) }

            // ===== BOTTOM: music · top =====
            RowLayout {
                visible: (cfg.showMedia || cfg.showClaude || cfg.showTop)
                Layout.fillWidth: true
                Layout.preferredHeight: 200
                Layout.fillHeight: !(cfg.showCalendar || cfg.showSystem || cfg.showWeather)
                spacing: 36

                RowLayout {
                    visible: cfg.showMedia || cfg.showClaude
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 24
                    Tag { visible: cfg.showMedia; text: "Now"; Layout.alignment: Qt.AlignTop }

                    ColumnLayout {
                        visible: cfg.showMedia
                        id: music
                        readonly property bool hasTrack: root.player !== null && root.player.track !== ""
                        readonly property bool hasLength: root.player !== null && root.player.length > 0
                        readonly property bool volumeVisible: root.now - root.volumeShownAt < 1500
                        Layout.preferredWidth: 520
                        Layout.fillWidth: !cfg.showClaude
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
                                color: root.chip
                                Text {
                                    anchors.centerIn: parent
                                    visible: art.status !== Image.Ready
                                    text: ""
                                    color: "#000000"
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
                                    saturation: cardHover.hovered ? 0 : -1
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
                                    color: played ? root.ink : previewed ? root.dim : "#2a2a2a"
                                }
                            }
                            Rectangle {
                                visible: music.hasLength
                                x: Math.round(dots.knobX - width / 2)
                                width: 3
                                height: parent.height
                                color: "#ffffff"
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
                                color: seekMouse.containsMouse ? "#ffffff" : root.ink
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

                    VRule { visible: cfg.showMedia && cfg.showClaude }

                    // Claude mascot: reacts to CLI, VS Code and Desktop activity
                    ColumnLayout {
                        visible: cfg.showClaude
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 2

                        Tag { text: "Claude"; Layout.alignment: Qt.AlignLeft }
                        AnimatedImage {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 156
                            Layout.preferredHeight: 143
                            readonly property bool angry: root.peseta && root.mascotState === "asleep"
                            readonly property bool boom: root.exploding && root.mascotState === "asleep"
                            source: Qt.resolvedUrl("../images/mascot/" + (boom ? "explode" : angry ? "peseta" : root.overlayGif || root.mascotGif) + ".gif")
                            smooth: false
                            playing: true
                            opacity: root.mascotState === "asleep" && !angry && !boom && !root.overlayGif ? 0.75 : 1
                            Behavior on opacity { NumberAnimation { duration: 600 } }
                            // one-shot overlays (greeting, gags) end on their last frame, after at least 3 s for short loops
                            onCurrentFrameChanged: {
                                if (root.overlayGif && !boom && !angry && currentFrame === frameCount - 1 && Date.now() - root.overlayAt > 3000) {
                                    root.overlayGif = ""
                                    root.overlayKey = ""
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.mascotState === "asleep" && !root.exploding
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.poke()
                            }
                        }
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6
                            Text {
                                id: spinner
                                // same ping-pong glyph cycle as Claude Code's spinner
                                readonly property string frames: "·✢✳✶✻✽✻✶✳✢"
                                property int frame: 0
                                visible: root.mascotBusy
                                text: frames.charAt(frame)
                                color: root.clay
                                font.pixelSize: 14
                                Timer {
                                    interval: 120; repeat: true; running: spinner.visible
                                    onTriggered: spinner.frame = (spinner.frame + 1) % spinner.frames.length
                                }
                            }
                            Text {
                                text: (root.mascotLabels[root.overlayKey || root.mascotState] || root.mascotState) + (root.mascotBusy ? "…" : "")
                                color: root.mascotBusy ? root.clay : root.dim
                                font.family: root.mono
                                font.pixelSize: 11
                                font.letterSpacing: 1
                                font.capitalization: Font.AllUppercase
                            }
                            Text {
                                Layout.maximumWidth: 150
                                visible: root.mascotBusy && root.claude.detail !== "" && !root.overlayKey
                                text: "· " + root.claude.detail
                                color: root.dim
                                font.family: root.mono
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 10
                            Repeater {
                                model: [["CLI", root.claude.cli], ["VS Code", root.claude.vs], ["Desktop", root.claude.desk]]
                                delegate: Row {
                                    required property var modelData
                                    spacing: 4
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5; height: 5; radius: 2.5
                                        color: modelData[1] ? root.clay : "#333333"
                                    }
                                    Text {
                                        text: modelData[0]
                                        color: modelData[1] ? root.ink : "#4a4a4a"
                                        font.family: root.mono
                                        font.pixelSize: 9
                                        font.letterSpacing: 1
                                        font.capitalization: Font.AllUppercase
                                    }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                VRule { visible: (cfg.showMedia || cfg.showClaude) && cfg.showTop }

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
                                    Rectangle { anchors.fill: parent; color: "#1e1e1e" }
                                    Rectangle {
                                        width: parent.width * modelData.rss / Math.max(1, root.topProcs[0].rss)
                                        height: parent.height
                                        color: index === 0 ? root.ink : "#9a9a9a"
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
            anchors.fill: parent
            opacity: 0.06
            onPaint: {
                const ctx = getContext("2d")
                ctx.fillStyle = "#ffffff"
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
