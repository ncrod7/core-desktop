import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasma5support as P5Support

// Mascota de un agente de código (Claude Code, opencode…): lee su actividad con un script
// cada 2 s y la convierte en una animación. El script imprime dos líneas:
//   <HEADER> [instalado] <cli> <vscode> <desktop> <codeTicks> <desktopTicks>
//   SESSION <age s> <last event> <bash kind> <error 0/1> <context tokens> <mode> <lines> <session id> <model> <detail...>
ColumnLayout {
    id: m
    property string title
    property string header: "CLAUDE"
    property url script
    // Carpeta de images/ con los GIF; fluid = hay variantes "-fluid" de cada animación.
    property string dir: "mascot"
    property bool fluid: true
    // Si falta un GIF de dir (los de Claude no se distribuyen), se pasa a esta carpeta, sin variantes "-fluid".
    property string fallbackDir: ""
    property size imageSize: Qt.size(156, 143)
    property color accent: "#dd775b"
    property color ink: "#e6e6e6"
    property color dim: "#707070"
    property color bg: "#000000"
    function shade(t) { return Qt.tint(bg, Qt.rgba(ink.r, ink.g, ink.b, t)) }
    property string mono: "JetBrainsMono Nerd Font Mono"
    property string spinnerFrames: "·✢✳✶✻✽✻✶✳✢"
    // Música sonando: baila en vez de esperar.
    property bool music: false
    property var contextWindow: model => /haiku/.test(model) ? 200000 : 1000000
    // Sin el programa instalado no se muestra y se sondea cada minuto por si se instala.
    property bool installed: header === "CLAUDE"

    spacing: 2
    Layout.minimumWidth: Math.max(imageSize.width, 190)

    property var info: ({ cli: 0, vs: 0, desk: 0, codeBusy: false, deskBusy: false, age: 99999, last: "none",
                          kind: "-", err: false, ctx: 0, mode: "default", lines: 0, id: "", model: "-", detail: "",
                          five: -1, fiveAt: 0, week: -1, weekAt: 0 })
    property var ticks: null
    function parse(out) {
        const c = Object.assign({}, info)
        out.trim().split("\n").forEach(line => {
            const p = line.trim().split(/\s+/)
            if (p[0] === header) {
                const o = header === "CLAUDE" ? 0 : 1
                if (o) installed = p[1] === "1"
                c.cli = Number(p[1 + o]); c.vs = Number(p[2 + o]); c.desk = Number(p[3 + o])
                const code = Number(p[4 + o]), desk = Number(p[5 + o])
                // ticks are 1/100 s over a 2 s poll: 10 ticks = 5 % of a core
                c.codeBusy = ticks !== null && code - ticks.code > 10
                c.deskBusy = ticks !== null && desk - ticks.desk > 10
                ticks = { code: code, desk: desk }
            } else if (p[0] === "LIMITS") {
                c.five = Number(p[1]); c.fiveAt = Number(p[2]); c.week = Number(p[3]); c.weekAt = Number(p[4])
            } else if (p[0] === "SESSION") {
                c.age = Number(p[1]); c.last = p[2] || "none"; c.kind = p[3] || "-"
                c.err = p[4] === "1"; c.ctx = Number(p[5]) || 0; c.mode = p[6] || "default"
                c.lines = Number(p[7]) || 0; c.id = p[8] || ""; c.model = p[9] || "-"; c.detail = p.slice(10).join(" ")
            }
        })
        info = c
    }
    readonly property string mood: {
        const c = info
        if (!c.cli && !c.vs && !c.desk)
            return music ? "dancing" : "asleep"
        const idle = music ? "dancing" : c.ctx > contextWindow(c.model) * 0.8 ? "context-full" : "idle"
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
    readonly property var pools: ({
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
    readonly property var labels: ({
        "asleep": "Durmiendo", "idle": "En espera", "context-full": "Contexto casi lleno", "done": "Hecho", "dancing": "Bailando",
        "error": "Algo ha fallado", "compacting": "Compactando", "thinking": "Pensando", "thinking-deep": "Pensando a fondo",
        "typing": "Escribiendo", "reading": "Leyendo", "searching-code": "Buscando", "writing": "Editando",
        "running-commands": "Ejecutando", "buffering": "Esperando al comando", "committing": "Commit", "deploying": "Desplegando",
        "testing": "Probando", "server-running": "Servidor", "searching-web": "En la web", "directing-helpers": "Dirigiendo agentes",
        "plan-progress": "Planificando", "using-tool": "Usando herramienta", "waiting-for-you": "Esperándote",
        "greeting": "Hola", "gag-coffee": "Pausa para el café", "gag-dance": "Bailando", "gag-robot": "Modo robot",
        "gag-hallucinate": "Alucinando", "gag-nap": "Siestecita", "walking": "Paseando"
    })
    readonly property bool busy: ["asleep", "idle", "context-full", "dancing", "done", "error", "waiting-for-you"].indexOf(mood) < 0
    readonly property bool cool: ["auto", "bypassPermissions", "acceptEdits"].indexOf(info.mode) >= 0

    // current GIF; switches are held at least 2.5 s so quick tool/result flips don't restart animations
    property string gif: "asleep-nightcap"
    property real shownAt: 0
    property string overlayKey: ""
    property string overlayGif: ""
    property real overlayAt: 0
    property string lastSession: ""
    // Sin variantes "-fluid", cada animación usa su nombre base.
    function pick(list) {
        const g = list[Math.floor(Math.random() * list.length)]
        return fluid ? g : g.replace("-fluid", "")
    }
    function updateGif() {
        let pool = pools[mood] || pools.idle
        if (cool && (mood === "writing" || mood === "running-commands"))
            pool = pool.concat([mood + "-sunglasses"])
        if (pool.indexOf(gif) >= 0 || pool.indexOf(gif + "-fluid") >= 0)
            return
        const wait = 2500 - (Date.now() - shownAt)
        if (wait > 0) {
            hold.interval = wait
            hold.restart()
            return
        }
        gif = pick(pool)
        shownAt = Date.now()
    }
    function playOverlay(key, gifs) {
        overlayKey = key
        overlayGif = pick(gifs)
        overlayAt = Date.now()
    }
    property string prevState: "asleep"
    onMoodChanged: {
        if (prevState === "asleep" && mood !== "asleep")
            playOverlay("greeting", ["greeting-fluid", "greeting", "greeting-crown"])
        else if (overlayKey !== "greeting")
            overlayGif = ""
        prevState = mood
        updateGif()
    }
    onInfoChanged: {
        // a brand-new session says hello once
        if (info.id && info.id !== lastSession) {
            if (lastSession !== "" && info.lines < 30 && info.age < 20)
                playOverlay("greeting", ["greeting-fluid", "greeting", "greeting-crown"])
            lastSession = info.id
        }
    }
    Timer { id: hold; onTriggered: m.updateGif() }
    // idle gags every 1-2.5 min; a long idle (10 min+) can also take a nap
    Timer {
        running: m.visible && (m.mood === "idle" || m.mood === "context-full") && m.overlayGif === ""
        interval: 60000 + Math.random() * 90000
        onTriggered: {
            interval = 60000 + Math.random() * 90000
            const gags = ["gag-coffee", "gag-dance", "gag-robot", "gag-hallucinate", "walking-fluid"]
            if (m.info.age > 600)
                gags.push("gag-nap")
            const g = Math.random() < 0.5 ? "gag-coffee" : gags[Math.floor(Math.random() * gags.length)]
            m.playOverlay(g.replace("-fluid", ""), [g])
        }
    }
    // a click while asleep makes it angry (1200 ms); more than 10 quick clicks and it blows up (4600 ms)
    property bool angry: false
    property int pokes: 0
    property real lastPoke: 0
    property bool exploding: false
    function poke() {
        const t = Date.now()
        pokes = t - lastPoke < 2000 ? pokes + 1 : 1
        lastPoke = t
        if (pokes > 10) {
            pokes = 0
            angry = false
            exploding = true
        } else if (!angry) {
            angry = true
        }
    }
    Timer { running: m.exploding; interval: 4600; onTriggered: m.exploding = false }
    Timer { running: m.angry; interval: 1200; onTriggered: m.angry = false }

    P5Support.DataSource {
        id: source
        readonly property string cmd: "sh '" + m.script.toString().replace(/^file:\/\//, "") + "'"
        engine: "executable"
        onNewData: (src, data) => {
            m.parse(data.stdout)
            disconnectSource(src)
        }
    }
    // Oculta no sondea; sin el programa instalado, una vez por minuto.
    Timer {
        interval: m.installed ? 2000 : 60000
        running: m.visible || !m.installed
        repeat: true; triggeredOnStart: true
        onTriggered: source.connectSource(source.cmd)
    }

    Text {
        text: m.title
        color: m.dim
        font.family: m.mono
        font.pixelSize: 11
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        Layout.alignment: Qt.AlignLeft
        leftPadding: 10
        Rectangle { width: 4; height: 4; color: m.accent; anchors.verticalCenter: parent.verticalCenter }
    }
    AnimatedImage {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: m.imageSize.width
        Layout.preferredHeight: m.imageSize.height
        readonly property bool mad: m.angry && m.mood === "asleep"
        readonly property bool boom: m.exploding && m.mood === "asleep"
        readonly property string name: boom ? "explode" : mad ? "peseta" : m.overlayGif || m.gif
        source: Qt.resolvedUrl("../images/" + m.dir + "/" + (m.fluid ? name : name.replace("-fluid", "")) + ".gif")
        onStatusChanged: if (status === AnimatedImage.Error && m.fallbackDir && m.dir !== m.fallbackDir) { m.fluid = false; m.dir = m.fallbackDir }
        smooth: false
        // Sin caché: no guarda en RAM todos los fotogramas ya decodificados de cada GIF.
        cache: false
        playing: m.visible
        opacity: m.mood === "asleep" && !mad && !boom && !m.overlayGif ? 0.75 : 1
        Behavior on opacity { NumberAnimation { duration: 600 } }
        // one-shot overlays (greeting, gags) end on their last frame, after at least 3 s for short loops
        onCurrentFrameChanged: {
            if (m.overlayGif && !boom && !mad && currentFrame === frameCount - 1 && Date.now() - m.overlayAt > 3000) {
                m.overlayGif = ""
                m.overlayKey = ""
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: m.mood === "asleep" && !m.exploding
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: m.poke()
        }
    }
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 6
        Text {
            id: spinner
            property int frame: 0
            visible: m.busy
            text: m.spinnerFrames.charAt(frame)
            color: m.accent
            font.pixelSize: 14
            Timer {
                interval: 120; repeat: true; running: spinner.visible && m.visible
                onTriggered: spinner.frame = (spinner.frame + 1) % m.spinnerFrames.length
            }
        }
        Text {
            text: (m.labels[m.overlayKey || m.mood] || m.mood) + (m.busy ? "…" : "")
            color: m.busy ? m.accent : m.dim
            font.family: m.mono
            font.pixelSize: 11
            font.letterSpacing: 1
            font.capitalization: Font.AllUppercase
        }
        Text {
            Layout.maximumWidth: 150
            visible: m.busy && m.info.detail !== "" && !m.overlayKey
            text: "· " + m.info.detail
            color: m.dim
            font.family: m.mono
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }
    Row {
        Layout.alignment: Qt.AlignHCenter
        spacing: 10
        Repeater {
            model: [["CLI", m.info.cli], ["VS Code", m.info.vs], ["Desktop", m.info.desk]]
            delegate: Row {
                required property var modelData
                spacing: 4
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5; height: 5; radius: 2.5
                    color: modelData[1] ? m.accent : m.shade(0.22)
                }
                Text {
                    text: modelData[0]
                    color: modelData[1] ? m.ink : m.shade(0.32)
                    font.family: m.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1
                    font.capitalization: Font.AllUppercase
                }
            }
        }
    }
    Item { Layout.fillHeight: true }
}
