import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import QtQuick.Controls as QQC2
import QtCore
import Qt.labs.folderlistmodel
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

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

    property bool editLinks: false
    property bool addingLink: false
    property bool addToPri: false

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: root.now = new Date()
    }

    // ---------- links / todos ----------
    function parsePairs(list) {
        return (list || []).map(s => {
            const i = s.indexOf("|")
            return { a: s.slice(0, i), b: s.slice(i + 1) }
        })
    }
    function removeAt(key, index) {
        cfg[key] = cfg[key].filter((_, j) => j !== index)
    }
    function openTarget(text) {
        const t = text.trim()
        if (!t)
            return
        if (/^[a-z]+:\/\//i.test(t))
            Qt.openUrlExternally(t)
        else if (/^[\w-]+(\.[\w-]+)+(\/\S*)?$/.test(t))
            Qt.openUrlExternally("https://" + t)
        else
            Qt.openUrlExternally(cfg.searchUrl + encodeURIComponent(t))
    }
    function addTodo(text) {
        const t = text.trim().replace(/\|/g, "/")
        if (t)
            cfg.todos = cfg.todos.concat(["0|" + t])
    }
    function toggleTodo(index) {
        cfg.todos = cfg.todos.map((s, j) => j === index ? (s[0] === "1" ? "0" : "1") + s.slice(1) : s)
    }
    function addLink(name, url) {
        const n = name.trim().replace(/[|,]/g, " ")
        let u = url.trim()
        if (!n || !u)
            return false
        if (!/^[a-z]+:\/\//i.test(u))
            u = "https://" + u
        const key = addToPri ? "priLinks" : "secLinks"
        cfg[key] = cfg[key].concat([n + "|" + u])
        return true
    }

    // ---------- weather (Open-Meteo, no API key) ----------
    property string wTemp: "--"
    property string wFeels: "--"
    property string wCond: "SIN DATOS"
    property string wGlyph: ""
    property string wWind: "--"
    property string wHum: "--"
    property string wUpdated: "--:--"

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
                const c = JSON.parse(xhr.responseText).current
                const info = weatherInfo(c.weather_code, c.is_day === 1)
                wGlyph = info[0]
                wCond = info[1]
                wTemp = Math.round(c.temperature_2m) + "°C"
                wFeels = Math.round(c.apparent_temperature) + "°C"
                wWind = Math.round(c.wind_speed_10m) + " KM/H"
                wHum = c.relative_humidity_2m + "%"
                wUpdated = Qt.formatTime(new Date(), "HH:mm")
            } catch (e) {
                wCond = "ERROR"
            }
        }
        xhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + cfg.latitude + "&longitude=" + cfg.longitude
                 + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day&timezone=auto")
        xhr.send()
    }
    Timer {
        interval: 15 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.fetchWeather()
    }

    // ---------- system ----------
    property real cpu: 0
    property real mem: 0
    property real disk: 0
    property string memText: "--"
    property string diskText: "--"
    property string uptimeText: "--"
    property string kernel: ""
    property string hostname: ""
    property var lastCpu: null

    function parseSys(out) {
        const l = out.trim().split("\n")
        if (l.length < 6)
            return
        const v = l[0].trim().split(/\s+/).slice(1).map(Number)
        const idle = v[3] + v[4]
        const total = v.reduce((a, b) => a + b, 0)
        if (lastCpu && total > lastCpu.total)
            cpu = 1 - (idle - lastCpu.idle) / (total - lastCpu.total)
        lastCpu = { idle: idle, total: total }

        const memTotal = Number(l[1].split(/\s+/)[1])
        const memAvail = Number(l[2].split(/\s+/)[1])
        mem = 1 - memAvail / memTotal
        memText = ((memTotal - memAvail) / 1048576).toFixed(1) + "/" + (memTotal / 1048576).toFixed(0) + " GB"

        const df = l[3].trim().split(/\s+/)
        disk = Number(df[2]) / Number(df[1])
        diskText = (Number(df[2]) / 1048576).toFixed(0) + "/" + (Number(df[1]) / 1048576).toFixed(0) + " GB"

        const up = Math.floor(Number(l[4]))
        uptimeText = Math.floor(up / 86400) + "D " + Math.floor(up % 86400 / 3600) + "H " + Math.floor(up % 3600 / 60) + "M"
        kernel = l[5].trim()
        hostname = (l[6] || "").trim()
    }
    P5Support.DataSource {
        id: sys
        readonly property string cmd: "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; df -Pk / | tail -1; cut -d' ' -f1 /proc/uptime; uname -r; uname -n; sed -n '/^\\[Colors:Window\\]/,/^\\[/s/^DecorationFocus=/ACCENT /p' ${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals"
        engine: "executable"
        onNewData: (source, data) => {
            root.parseSys(data.stdout)
            root.readAccent(data.stdout)
            disconnectSource(source)
        }
    }
    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: sys.connectSource(sys.cmd)
    }

    // ---------- files ----------
    readonly property url homeUrl: StandardPaths.writableLocation(StandardPaths.HomeLocation)
    property url filesFolder: homeUrl
    property string fileQuery: ""
    property var fileResults: []
    property string lastFind: ""

    function shq(t) { return "'" + t.replace(/'/g, "'\\''") + "'" }
    function localPath(u) { return decodeURIComponent(u.toString().replace(/^file:\/\//, "")) }
    function toUrl(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }
    function prettyPath(u) {
        const p = localPath(u), h = localPath(homeUrl)
        return p === h ? "~" : p.startsWith(h + "/") ? "~" + p.slice(h.length) : p
    }
    function human(n) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return (i ? n.toFixed(1) : n) + " " + u[i]
    }
    function searchFiles(q) {
        fileQuery = q.trim()
        if (fileQuery.length < 2) {
            fileResults = []
            return
        }
        lastFind = "fd -i -F --max-results 80 --base-directory " + shq(localPath(filesFolder)) + " -- " + shq(fileQuery)
        finder.connectSource(lastFind)
    }
    function openEntry(path, isDir) {
        if (isDir) {
            filesFolder = toUrl(path)
            fileSearch.input.text = ""
        } else {
            Qt.openUrlExternally(toUrl(path))
        }
    }
    P5Support.DataSource {
        id: finder
        engine: "executable"
        onNewData: (source, data) => {
            if (source === root.lastFind) {
                const base = root.localPath(root.filesFolder)
                root.fileResults = data.stdout.split("\n").filter(l => l.length > 0).map(l => {
                    const isDir = l.endsWith("/")
                    const rel = isDir ? l.slice(0, -1) : l
                    const cut = rel.lastIndexOf("/")
                    return { name: rel.slice(cut + 1), dir: cut < 0 ? "" : rel.slice(0, cut), isDir: isDir, path: base + "/" + rel }
                })
            }
            disconnectSource(source)
        }
    }
    FolderListModel {
        id: folderModel
        folder: root.filesFolder
        showDirsFirst: true
        showDotAndDotDot: false
        sortCaseSensitive: false
    }

    // ---------- obsidian graph ----------
    property var graph: ({ nodes: [], edges: [] })
    property bool graphColor: false
    property real mapAspect: 2.9
    onMapAspectChanged: graphSource.connectSource(graphSource.cmd)
    P5Support.DataSource {
        id: graphSource
        readonly property string cmd: "python3 -I " + root.shq(Qt.resolvedUrl("../code/vaultgraph.py").toString().replace(/^file:\/\//, "")) + " " + root.shq(root.cfg.vaultPath) + " " + root.mapAspect.toFixed(2)
        engine: "executable"
        onNewData: (source, data) => {
            try {
                const g = JSON.parse(data.stdout)
                const nb = g.nodes.map(() => [])
                g.edges.forEach(e => { nb[e[0]].push(e[1]); nb[e[1]].push(e[0]) })
                g.neighbors = nb
                g.phase = g.nodes.map((_, i) => i * 2.399)
                root.graph = g
            } catch (e) {
                console.warn("core: vault graph failed", data.stderr)
            }
            disconnectSource(source)
        }
    }
    Timer {
        interval: 10 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: graphSource.connectSource(graphSource.cmd)
    }
    function openNote(path) {
        Qt.openUrlExternally("obsidian://open?vault=" + encodeURIComponent(cfg.vaultName) + "&file=" + encodeURIComponent(path))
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

    // Barra de desplazamiento fina del color del acento (blanca si «Widgets en color» está apagado).
    component Scroll: QQC2.ScrollBar {
        id: bar
        implicitWidth: 6
    padding: 0
    leftPadding: 0
    rightPadding: 0
    topPadding: 0
    bottomPadding: 0
    // Siempre visible si hay algo que desplazar (Qt la oculta hasta que haces scroll).
    policy: QQC2.ScrollBar.AlwaysOn
    visible: size < 1
        contentItem: Rectangle { implicitWidth: 4; color: root.accent; opacity: bar.pressed || bar.hovered ? 1 : 0.75 }
        background: Rectangle { color: root.shade(0.13) }
    }
    component Tag: Label {
        color: root.dim
        font.pixelSize: 11
        Layout.preferredWidth: 56
        Layout.alignment: Qt.AlignTop
    }

    component Rule: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: root.rule
    }

    component Chip: Rectangle {
        id: chipItem
        property alias text: chipLabel.text
        property bool active: false
        signal clicked()
        implicitWidth: chipLabel.implicitWidth + 16
        implicitHeight: 20
        color: active ? root.accent : chipMouse.containsMouse ? root.ink : root.chip
        Label {
            id: chipLabel
            anchors.centerIn: parent
            color: root.bg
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
        property string extra: ""
        property int barWidth: 260
        property color fill: root.accent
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
                color: fill
                Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
        }
        Label {
            text: label + " " + Math.round(value * 100) + "%" + (extra ? "  " + extra : "")
            font.pixelSize: 11
        }
    }

    component Field: Rectangle {
        id: fieldItem
        property alias input: fieldInput
        property string placeholder
        signal accepted()
        implicitHeight: 34
        color: "transparent"
        border.color: fieldInput.activeFocus ? root.ink : root.dim
        border.width: 1
        TextInput {
            id: fieldInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: root.ink
            selectionColor: root.ink
            selectedTextColor: root.bg
            font.family: root.mono
            font.pixelSize: 12
            clip: true
            onAccepted: fieldItem.accepted()
            cursorDelegate: Rectangle {
                id: caret
                width: 7
                color: root.ink
                visible: fieldInput.activeFocus
                Timer { interval: 530; repeat: true; running: fieldInput.activeFocus; onRunningChanged: caret.opacity = 1; onTriggered: caret.opacity = 1 - caret.opacity }
            }
        }
        Label {
            anchors.fill: fieldInput
            verticalAlignment: Text.AlignVCenter
            text: fieldItem.placeholder
            color: root.dim
            font.pixelSize: 11
            visible: fieldInput.text.length === 0 && !fieldInput.activeFocus
        }
    }

    component FileRow: Rectangle {
        id: fileRow
        property string name
        property bool isDir
        property string meta
        signal activated()
        width: ListView.view ? ListView.view.width : 0
        height: 22
        color: fileMouse.containsMouse ? root.ink : "transparent"
        readonly property color fg: fileMouse.containsMouse ? root.bg : root.ink
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 10
            Text {
                text: fileRow.isDir ? "\uf07b" : "\uf15b"
                color: fileMouse.containsMouse ? root.bg : (fileRow.isDir ? root.ink : root.dim)
                font.family: root.mono
                font.pixelSize: 12
            }
            Text {
                Layout.fillWidth: true
                text: fileRow.name + (fileRow.isDir ? "/" : "")
                color: fileRow.fg
                font.family: root.mono
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                Layout.maximumWidth: fileRow.width * 0.45
                text: fileRow.meta
                color: fileMouse.containsMouse ? root.bg : root.dim
                font.family: root.mono
                font.pixelSize: 11
                elide: Text.ElideLeft
            }
        }
        MouseArea {
            id: fileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fileRow.activated()
        }
    }

    component Ring: Canvas {
        // Repinta si cambia el esquema de color.
        readonly property string scheme: "" + root.ink + root.bg + root.accent
        onSchemeChanged: requestPaint()
        property real arc: 0.28
        implicitWidth: 16
        implicitHeight: 16
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const r = width / 2 - 1.5
            ctx.lineWidth = 1.5
            ctx.strokeStyle = String(root.shade(0.3))
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI); ctx.stroke()
            ctx.strokeStyle = String(root.accent)
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, arc * 2 * Math.PI); ctx.stroke()
        }
        // A saltos de 30°: una animación continua repinta la pantalla entera en cada fotograma.
        Timer { interval: 100; repeat: true; running: true; onTriggered: parent.rotation = (parent.rotation + 30) % 360 }
    }

    // ---------- layout ----------
    fullRepresentation: Rectangle {
        id: frame
        // El contenido se maqueta a este tamaño y se escala para caber en el widget,
        // así se ve igual con cualquier resolución o escalado de pantalla.
        readonly property size design: Qt.size(1920, 1024)
        readonly property real fit: Math.min(width / design.width, height / design.height)
        Layout.preferredWidth: design.width
        Layout.preferredHeight: design.height
        // «Sin bordes»: ni marco ni fondo propio, el contenido queda sobre el fondo de pantalla.
        color: Plasmoid.configuration.borderless ? "transparent" : root.bg
        radius: 16
        border.color: root.shade(0.6)
        border.width: Plasmoid.configuration.borderless ? 0 : 1
        clip: true

        RowLayout {
            id: content
            width: frame.design.width - 80
            height: frame.design.height - 80
            transformOrigin: Item.TopLeft
            scale: frame.fit
            x: (frame.width - frame.design.width * frame.fit) / 2 + 40 * frame.fit
            y: (frame.height - frame.design.height * frame.fit) / 2 + 40 * frame.fit
            spacing: 56
            opacity: 0
            Component.onCompleted: opacity = 1
            Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

            // ===== LEFT =====
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 12

                Label {
                    text: Qt.formatDate(root.now, "dd. MM. yy")
                    font.pixelSize: 90
                    font.family: "Doto"
                    renderType: Text.CurveRendering
                    font.weight: Font.Black
                                        font.letterSpacing: 2
                }
                Bar { label: "Día"; value: root.dayProgress }
                Bar { label: "Mes"; value: root.monthProgress }
                Bar { label: "Año"; value: root.yearProgress }
                Label {
                    text: "Semana " + root.isoWeek + "  ·  día " + (root.dayOfYear + 1) + "/" + root.daysInYear
                          + "  ·  quedan " + (root.daysInYear - root.dayOfYear - 1) + " días"
                    color: root.dim
                    font.pixelSize: 11
                    Layout.topMargin: 4
                }

                Field {
                    id: search
                    Layout.fillWidth: true
                    Layout.topMargin: 20
                    implicitHeight: 40
                    placeholder: "Escribe para buscar y pulsa enter..."
                    onAccepted: {
                        root.openTarget(input.text)
                        input.text = ""
                    }
                }

                Rule { Layout.topMargin: 20 }

                RowLayout {
                    visible: root.cfg.showNotes
                    Layout.fillWidth: true
                    Layout.preferredHeight: 130
                    Layout.maximumHeight: root.cfg.showFiles ? 130 : Infinity
                    Layout.fillHeight: !root.cfg.showFiles
                    Layout.topMargin: 8
                    spacing: 40

                    // NOTE
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        spacing: 8
                        Tag { text: "Note" }
                        QQC2.ScrollView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            QQC2.TextArea {
                                id: noteArea
                                text: root.cfg.note
                                color: root.ink
                                font.family: root.mono
                                font.pixelSize: 12
                                wrapMode: TextEdit.Wrap
                                selectionColor: root.ink
                                selectedTextColor: root.bg
                                placeholderText: "Escribe una nota. Se guarda sola."
                                placeholderTextColor: root.dim
                                background: null
                                padding: 0
                                onTextChanged: saveNote.restart()
                                Timer {
                                    id: saveNote
                                    interval: 800
                                    onTriggered: if (root.cfg.note !== noteArea.text) root.cfg.note = noteArea.text
                                }
                            }
                        }
                    }

                    // TODO
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        spacing: 8
                        Tag { text: "Todo" }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Field {
                                    id: todoField
                                    Layout.fillWidth: true
                                    implicitHeight: 24
                                    border.width: 0
                                    placeholder: "Nueva tarea"
                                    onAccepted: { root.addTodo(input.text); input.text = "" }
                                }
                                Chip {
                                    text: "Add"
                                    onClicked: { root.addTodo(todoField.input.text); todoField.input.text = "" }
                                }
                            }
                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 8
                                model: root.parsePairs(root.cfg.todos)
                                delegate: RowLayout {
                                    required property var modelData
                                    required property int index
                                    width: ListView.view.width
                                    spacing: 10
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.b
                                        color: modelData.a === "1" ? root.dim : root.ink
                                        font.family: root.mono
                                        font.pixelSize: 12
                                        font.strikeout: modelData.a === "1"
                                        elide: Text.ElideRight
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleTodo(index)
                                        }
                                    }
                                    Chip { text: "Delete"; onClicked: root.removeAt("todos", index) }
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true; visible: !root.cfg.showFiles && !root.cfg.showNotes }

                Rule { visible: root.cfg.showFiles }

                // FILES
                RowLayout {
                    visible: root.cfg.showFiles
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    Tag { text: "Files" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Chip { text: "Home"; onClicked: { root.filesFolder = root.homeUrl; fileSearch.input.text = "" } }
                            Chip {
                                text: "\uf062 Up"
                                onClicked: {
                                    if (root.localPath(root.filesFolder) !== "/") {
                                        root.filesFolder = folderModel.parentFolder
                                        fileSearch.input.text = ""
                                    }
                                }
                            }
                            Label {
                                Layout.fillWidth: true
                                text: root.prettyPath(root.filesFolder)
                                font.capitalization: Font.MixedCase
                                elide: Text.ElideLeft
                            }
                            Label {
                                text: root.fileQuery.length >= 2 ? root.fileResults.length + " resultados" : folderModel.count + " elementos"
                                color: root.dim
                                font.pixelSize: 10
                            }
                            Chip { text: "Dolphin"; onClicked: Qt.openUrlExternally(root.filesFolder) }
                        }
                        Field {
                            id: fileSearch
                            Layout.fillWidth: true
                            implicitHeight: 28
                            placeholder: "Buscar en esta carpeta y subcarpetas..."
                            onAccepted: {
                                if (root.fileResults.length > 0)
                                    root.openEntry(root.fileResults[0].path, root.fileResults[0].isDir)
                            }
                            Timer {
                                id: findDebounce
                                interval: 250
                                onTriggered: root.searchFiles(fileSearch.input.text)
                            }
                            Connections {
                                target: fileSearch.input
                                function onTextChanged() { findDebounce.restart() }
                            }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            visible: root.fileQuery.length < 2
                            model: folderModel
                            QQC2.ScrollBar.vertical: Scroll {}
                            delegate: FileRow {
                                required property string fileName
                                required property string filePath
                                required property bool fileIsDir
                                required property var fileSize
                                required property date fileModified
                                name: fileName
                                isDir: fileIsDir
                                meta: (fileIsDir ? "dir" : root.human(fileSize)) + "   " + Qt.formatDate(fileModified, "dd.MM.yy")
                                onActivated: root.openEntry(filePath, fileIsDir)
                            }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            visible: root.fileQuery.length >= 2
                            model: root.fileResults
                            QQC2.ScrollBar.vertical: Scroll {}
                            delegate: FileRow {
                                required property var modelData
                                name: modelData.name
                                isDir: modelData.isDir
                                meta: modelData.dir
                                onActivated: root.openEntry(modelData.path, modelData.isDir)
                            }
                        }
                    }
                }

                Rule {}
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Chip {
                        text: "Settings"
                        onClicked: runner.connectSource("systemsettings")
                    }
                    Label {
                        Layout.fillWidth: true
                        text: "Core // " + root.hostname + " · linux " + root.kernel
                        color: root.dim
                        font.pixelSize: 10
                    }
                }
            }

            // ===== RIGHT =====
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: root.now.toLocaleDateString(Qt.locale(), "dddd")
                        font.pixelSize: 90
                        font.family: "Doto"
                        renderType: Text.CurveRendering
                        font.weight: Font.Black
                                                font.letterSpacing: 2
                    }
                    Item { Layout.fillWidth: true }
                    Label {
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: 12
                        text: Qt.formatTime(root.now, "HH:mm:ss")
                        font.pixelSize: 36
                        font.family: "Doto"
                        renderType: Text.CurveRendering
                        font.weight: Font.Black
                                                font.letterSpacing: 3
                    }
                }

                RowLayout {
                    visible: root.cfg.showWeather
                    spacing: 16
                    Rectangle {
                        implicitWidth: 58
                        implicitHeight: 58
                        color: root.chip
                        Text {
                            anchors.centerIn: parent
                            text: root.wGlyph
                            color: root.bg
                            font.family: root.mono
                            font.pixelSize: 34
                        }
                    }
                    ColumnLayout {
                        spacing: 2
                        Label { text: "Ciudad: " + root.cfg.city; font.pixelSize: 11 }
                        Label { text: "Temperatura: " + root.wTemp + "  (sensación " + root.wFeels + ")"; font.pixelSize: 11 }
                        Label { text: "Condición: " + root.wCond; font.pixelSize: 11 }
                        Label { text: "Viento " + root.wWind + "  ·  humedad " + root.wHum + "  ·  act. " + root.wUpdated; font.pixelSize: 11; color: root.dim }
                    }
                }

                // PRI
                RowLayout {
                    visible: root.cfg.showLinks
                    Layout.fillWidth: true
                    Layout.topMargin: 36
                    spacing: 8
                    Tag { text: "Pri"; Layout.alignment: Qt.AlignVCenter }
                    Flow {
                        id: priFlow
                        Layout.fillWidth: true
                        spacing: 12
                        Repeater {
                            model: root.parsePairs(root.cfg.priLinks)
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: Math.max(96, (priFlow.width - 5 * priFlow.spacing) / 6)
                                height: 36
                                color: priMouse.containsMouse ? root.ink : "transparent"
                                border.color: root.editLinks ? root.alert : root.ink
                                border.width: 1
                                Label {
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (root.editLinks ? "× " : "") + modelData.a
                                    color: priMouse.containsMouse ? root.bg : root.ink
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: priMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.editLinks ? root.removeAt("priLinks", index) : Qt.openUrlExternally(modelData.b)
                                }
                            }
                        }
                    }
                }

                // SEC
                RowLayout {
                    visible: root.cfg.showLinks
                    Layout.fillWidth: true
                    Layout.topMargin: 24
                    spacing: 8
                    Tag { text: "Sec" }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 6
                        rowSpacing: 10
                        columnSpacing: 12
                        Repeater {
                            model: root.parsePairs(root.cfg.secLinks)
                            delegate: Text {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                text: (root.editLinks ? "× " : "") + modelData.a
                                color: root.editLinks ? root.alert : root.ink
                                font.family: root.mono
                                font.pixelSize: 12
                                font.underline: secMouse.containsMouse
                                elide: Text.ElideRight
                                MouseArea {
                                    id: secMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.editLinks ? root.removeAt("secLinks", index) : Qt.openUrlExternally(modelData.b)
                                }
                            }
                        }
                    }
                }

                // SYS
                RowLayout {
                    visible: root.cfg.showSys
                    Layout.fillWidth: true
                    Layout.topMargin: 24
                    spacing: 8
                    Tag { text: "Sys" }
                    GridLayout {
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 40
                        Bar { label: "Cpu"; value: root.cpu; fill: root.level(root.cpu); barWidth: 180 }
                        Bar { label: "Ram"; value: root.mem; fill: root.level(root.mem); extra: root.memText; barWidth: 180 }
                        Bar { label: "Disk"; value: root.disk; fill: root.level(root.disk); extra: root.diskText; barWidth: 180 }
                        Label { text: "Uptime " + root.uptimeText; font.pixelSize: 11 }
                    }
                }

                // MAP (Obsidian graph)
                RowLayout {
                    visible: root.cfg.showMap
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 16
                    spacing: 8
                    ColumnLayout {
                        Layout.preferredWidth: 56
                        Layout.fillHeight: true
                        spacing: 6
                        Tag { text: "Map" }
                        Item { Layout.fillHeight: true }
                    }
                    Item {
                        id: mapBox
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        property int hovered: -1
                        property real t: 0
                        readonly property int padX: 20
                        readonly property int padTop: 40
                        readonly property int padBottom: 14

                        onWidthChanged: aspectDebounce.restart()
                        onHeightChanged: aspectDebounce.restart()
                        Timer {
                            id: aspectDebounce
                            interval: 400
                            onTriggered: {
                                const h = mapBox.height - mapBox.padTop - mapBox.padBottom
                                if (h > 40)
                                    root.mapAspect = Math.round((mapBox.width - 2 * mapBox.padX) / h * 10) / 10
                            }
                        }

                        function pointOf(i) {
                            const n = root.graph.nodes[i]
                            const drift = 1.4
                            return {
                                x: padX + n.x * (width - 2 * padX) + Math.sin(t + root.graph.phase[i]) * drift,
                                y: padTop + n.y * (height - padTop - padBottom) + Math.cos(t * 0.8 + root.graph.phase[i]) * drift
                            }
                        }
                        function radiusOf(i) { return 1.8 + Math.sqrt(root.graph.nodes[i].deg) * 1.3 }

                        Timer {
                            interval: 50; repeat: true
                            running: mapBox.visible && root.graph.nodes.length > 0
                            onTriggered: { mapBox.t += 0.03; mapCanvas.requestPaint() }
                        }

                        Canvas {
                            // Repinta si cambia el esquema de color.
                            readonly property string scheme: "" + root.ink + root.bg + root.accent
                            onSchemeChanged: requestPaint()
                            id: mapCanvas
                            anchors.fill: parent
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                const g = root.graph
                                if (!g.nodes.length)
                                    return
                                const h = mapBox.hovered
                                const near = h >= 0 ? new Set(g.neighbors[h].concat([h])) : null
                                const pts = g.nodes.map((_, i) => mapBox.pointOf(i))

                                ctx.lineWidth = 1
                                g.edges.forEach(e => {
                                    const lit = near && (e[0] === h || e[1] === h)
                                    ctx.strokeStyle = lit ? "rgba(230,230,230,0.9)" : (near ? "rgba(120,120,120,0.12)" : "rgba(150,150,150,0.28)")
                                    ctx.beginPath()
                                    ctx.moveTo(pts[e[0]].x, pts[e[0]].y)
                                    ctx.lineTo(pts[e[1]].x, pts[e[1]].y)
                                    ctx.stroke()
                                })
                                g.nodes.forEach((n, i) => {
                                    const r = mapBox.radiusOf(i) + (i === h ? 2 : 0)
                                    let c = root.graphColor && n.color ? n.color : (n.deg >= 8 ? String(root.ink) : (n.deg ? String(root.chip) : String(root.shade(0.39))))
                                    ctx.globalAlpha = near && !near.has(i) ? 0.18 : 1
                                    ctx.fillStyle = c
                                    ctx.beginPath()
                                    ctx.arc(pts[i].x, pts[i].y, r, 0, 2 * Math.PI)
                                    ctx.fill()
                                    if (i === h) {
                                        ctx.strokeStyle = String(root.ink)
                                        ctx.beginPath()
                                        ctx.arc(pts[i].x, pts[i].y, r + 4, 0, 2 * Math.PI)
                                        ctx.stroke()
                                    }
                                })
                                ctx.globalAlpha = 1
                                ctx.font = "11px '" + root.mono + "'"
                                ctx.textBaseline = "middle"
                                const orphanCount = g.nodes.filter(n => !n.deg).length
                                if (orphanCount) {
                                    ctx.fillStyle = String(root.shade(0.39))
                                    ctx.fillText("SIN ENLACES (" + orphanCount + ")", mapBox.padX + 0.25 * (width - 2 * mapBox.padX) + 14, height - mapBox.padBottom)
                                }
                                const labelled = h >= 0 ? [h] : g.nodes.map((n, i) => i).filter(i => g.nodes[i].deg >= 8)
                                labelled.forEach(i => {
                                    const label = g.nodes[i].name.toUpperCase()
                                    const w = ctx.measureText(label).width
                                    let lx = pts[i].x + 10
                                    if (lx + w + 8 > width)
                                        lx = pts[i].x - 10 - w
                                    ctx.fillStyle = i === h ? String(root.ink) : "rgba(" + [root.bg.r, root.bg.g, root.bg.b].map(v => Math.round(v * 255)) + ",0.75)"
                                    ctx.fillRect(lx - 4, pts[i].y - 9, w + 8, 18)
                                    ctx.fillStyle = i === h ? String(root.bg) : String(root.shade(0.67))
                                    ctx.fillText(label, lx, pts[i].y)
                                })
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: mapBox.hovered >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPositionChanged: mouse => {
                                let best = -1, bestD = 14 * 14
                                for (let i = 0; i < root.graph.nodes.length; i++) {
                                    const p = mapBox.pointOf(i)
                                    const d = (p.x - mouse.x) ** 2 + (p.y - mouse.y) ** 2
                                    if (d < bestD) { bestD = d; best = i }
                                }
                                mapBox.hovered = best
                            }
                            onExited: mapBox.hovered = -1
                            onClicked: if (mapBox.hovered >= 0) root.openNote(root.graph.nodes[mapBox.hovered].path)
                        }

                        RowLayout {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            spacing: 8
                            Label {
                                text: root.graph.nodes.length + " notas · " + root.graph.edges.length + " enlaces"
                                color: root.dim
                                font.pixelSize: 10
                            }
                            Chip { text: "Color"; active: root.graphColor; onClicked: root.graphColor = !root.graphColor }
                            Chip { text: "Obsidian"; onClicked: Qt.openUrlExternally("obsidian://open?vault=" + encodeURIComponent(root.cfg.vaultName)) }
                        }
                    }
                }

                Item { Layout.fillHeight: true; visible: !root.cfg.showMap }

                // add-link form
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.addingLink
                    spacing: 10
                    Field { id: linkName; Layout.preferredWidth: 160; implicitHeight: 24; placeholder: "Nombre" }
                    Field {
                        id: linkUrl
                        Layout.fillWidth: true
                        implicitHeight: 24
                        placeholder: "URL"
                        onAccepted: saveLink.clicked()
                    }
                    Chip { text: "Pri"; active: root.addToPri; onClicked: root.addToPri = true }
                    Chip { text: "Sec"; active: !root.addToPri; onClicked: root.addToPri = false }
                    Chip {
                        id: saveLink
                        text: "Save"
                        onClicked: {
                            if (root.addLink(linkName.input.text, linkUrl.input.text)) {
                                linkName.input.text = ""
                                linkUrl.input.text = ""
                                root.addingLink = false
                            }
                        }
                    }
                }

                Rule {}
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Chip { visible: root.cfg.showLinks; text: "Add link"; active: root.addingLink; onClicked: { root.addingLink = !root.addingLink; root.editLinks = false } }
                    Chip { visible: root.cfg.showLinks; text: root.editLinks ? "Done" : "Edit links"; active: root.editLinks; onClicked: { root.editLinks = !root.editLinks; root.addingLink = false } }
                    Item { Layout.fillWidth: true }
                    Ring {}
                    Label { text: "Sys online"; color: root.dim; font.pixelSize: 10 }
                }
            }
        }

        // CRT scanlines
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

        // boot sweep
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
