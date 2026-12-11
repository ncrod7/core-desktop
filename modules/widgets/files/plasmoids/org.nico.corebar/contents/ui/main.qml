import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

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
    // Modo del tema: core e instrument llevan separadores y medidores; dots y pixel, solo lo esencial.
    readonly property string mode: Plasmoid.configuration.mode
    readonly property bool round: mode === "dots" || mode === "pixel"
    // Ajuste «Barra · Solo iconos»: las ventanas como iconos a color; con «Fijados», las apps fijadas esperan su turno.
    readonly property bool icons: Plasmoid.configuration.showIcons
    readonly property bool pinnedOn: icons && Plasmoid.configuration.showPinned

    property real cpu: 0
    property real mem: 0
    property var lastCpu: null

    property bool launcherOpen: false
    property var apps: []
    property string appQuery: ""
    readonly property var appMatches: {
        const q = appQuery.trim().toLowerCase()
        // Sin búsqueda: arriba las más abiertas y debajo la lista alfabética completa.
        if (!q)
            return frequent.concat(apps)
        const starts = [], contains = []
        apps.forEach(a => {
            const n = a.name.toLowerCase()
            if (n.startsWith(q))
                starts.push(a)
            else if (n.includes(q) || a.generic.toLowerCase().includes(q) || a.file.toLowerCase().includes(q))
                contains.push(a)
        })
        return starts.concat(contains)
    }

    Layout.fillWidth: true
    Layout.minimumWidth: 400
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    function run(cmd) { runner.connectSource(cmd) }
    function shq(t) { return "'" + t.replace(/'/g, "'\\''") + "'" }
    function pad(n) { return (n < 10 ? "0" : "") + n }
    readonly property var launches: { try { return JSON.parse(Plasmoid.configuration.launches) } catch (e) { return {} } }
    // Las 6 más abiertas desde el lanzador; a igual número, por nombre.
    readonly property var frequent: apps.filter(a => launches[a.file]).sort((a, b) => launches[b.file] - launches[a.file] || a.name.localeCompare(b.name)).slice(0, 6)
    readonly property int freqCount: appQuery.trim() ? 0 : frequent.length
    function launch(app) {
        run("kioclient exec " + shq(app.path))
        Plasmoid.configuration.launches = JSON.stringify(Object.assign({}, launches, { [app.file]: (launches[app.file] || 0) + 1 }))
        launcherOpen = false
    }
    function localScript(name) { return Qt.resolvedUrl("../code/" + name).toString().replace(/^file:\/\//, "") }

    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }
    function power(key, cmd, confirm) {
        if (confirm && armed !== key) {
            armed = key
            disarm.restart()
            return
        }
        launcherOpen = false
        run(cmd)
    }

    // Menú de una ventana: foto de su estado al abrirlo; el índice persistente aguanta que otras se cierren.
    property var menuTask: null
    property Item menuAnchor: null
    // Elemento del menú elegido con el teclado (-1: ninguno).
    property int menuCursor: -1
    // row es la fila del modelo: makePersistentModelIndex espera un número (con un QModelIndex actuaba sobre la fila 0).
    function openMenu(anchor, row, m) {
        menuAnchor = anchor
        menuCursor = -1
        armed = ""
        const same = []
        for (let r = 0; r < tasks.count; r++)
            if (m.AppId && tasks.data(tasks.makeModelIndex(r), TaskManager.AbstractTasksModel.AppId) === m.AppId)
                same.push(tasks.makePersistentModelIndex(r))
        menuTask = { at: tasks.makePersistentModelIndex(row), app: m.AppName || m.display || "", title: m.display || "",
            minimized: m.IsMinimized === true, maximized: m.IsMaximized === true, above: m.IsKeepAbove === true,
            below: m.IsKeepBelow === true, full: m.IsFullScreen === true, noBorder: m.HasNoBorder === true,
            closable: m.IsClosable !== false, minimizable: m.IsMinimizable !== false, maximizable: m.IsMaximizable !== false,
            movable: m.IsMovable !== false, resizable: m.IsResizable !== false, fullable: m.IsFullScreenable !== false,
            canNoBorder: m.CanSetNoBorder === true, desktopsChangeable: m.IsVirtualDesktopsChangeable !== false,
            newInstance: m.CanLaunchNewInstance === true, allDesktops: m.IsOnAllVirtualDesktops === true,
            pid: m.AppPid || 0, same: same, browser: false, actions: [], icon: m.decoration || "", desktops: m.VirtualDesktops || [],
            where: m.IsOnAllVirtualDesktops === true ? "todos" : (m.VirtualDesktops || []).map(d => pad(desktops.desktopIds.indexOf(d) + 1)).join(" ") }
        loadActions(String(m.LauncherUrlWithoutIcon || ""))
    }
    // Acciones del .desktop (en navegadores, pestaña, ventana, incógnito y enlace copiado): llegan después de abrir el menú.
    // La marca del final identifica la petición: una respuesta de un menú anterior se descarta.
    property string actionsKey: ""
    // El diálogo no se redimensiona bien si el contenido crece estando abierto: se muestra cuando llegan las
    // acciones o, si tardan, a los 400 ms sin ellas.
    property bool menuReady: false
    Timer { id: menuWait; interval: 400; onTriggered: root.menuReady = true }
    function loadActions(url) {
        actionsKey = " #" + Date.now()
        menuReady = false
        if (!url) {
            menuReady = true
            return
        }
        menuWait.restart()
        actionsSource.connectSource("sh " + shq(localScript("actions.sh")) + " " + shq(url) + actionsKey)
    }
    function menuItems(t) {
        if (!t)
            return []
        const items = [
            { kind: "label", on: false, text: "ventana" },
            { kind: "tool", icon: "min", text: t.minimized ? "Restaurar" : "Minimizar", on: t.minimizable, checked: t.minimized, run: () => tasks.requestToggleMinimized(t.at) },
            { kind: "tool", icon: "max", text: t.maximized ? "Desmaximizar" : "Maximizar", on: t.maximizable, checked: t.maximized, run: () => tasks.requestToggleMaximized(t.at) },
            { kind: "tool", icon: "full", text: "Pantalla completa", on: t.fullable, checked: t.full, run: () => tasks.requestToggleFullScreen(t.at) },
            { kind: "tool", icon: "above", text: "Mantener encima", checked: t.above, run: () => tasks.requestToggleKeepAbove(t.at) },
            { kind: "tool", icon: "below", text: "Mantener debajo", checked: t.below, run: () => tasks.requestToggleKeepBelow(t.at) },
            { kind: "tool", icon: "noborder", text: "Sin bordes", on: t.canNoBorder, checked: t.noBorder, run: () => tasks.requestToggleNoBorder(t.at) },
            { kind: "hint", on: false },
            { kind: "half", icon: "move", text: "Mover", on: t.movable, run: () => tasks.requestMove(t.at) },
            { kind: "half", icon: "resize", short: "tamaño", text: "Redimensionar", on: t.resizable, run: () => tasks.requestResize(t.at) },
            { sep: true },
            { kind: "label", on: false, text: "escritorio" }]
        desktops.desktopIds.forEach((id, i) => {
            const here = t.desktops.indexOf(id) >= 0 && !t.allDesktops
            items.push({ kind: "desk", short: pad(i + 1), text: here ? "Está en el " + pad(i + 1) : "Enviar al " + pad(i + 1),
                on: t.desktopsChangeable && !here, checked: here, run: () => tasks.requestVirtualDesktops(t.at, [id]) })
        })
        items.push({ kind: "desk", short: "+", text: "Enviar a un escritorio nuevo", on: t.desktopsChangeable, run: () => tasks.requestNewVirtualDesktop(t.at) })
        items.push({ kind: "desk", short: "todos", text: t.allDesktops ? "Solo en este escritorio" : "En todos los escritorios",
            on: t.desktopsChangeable, checked: t.allDesktops,
            run: () => tasks.requestVirtualDesktops(t.at, t.allDesktops ? [desktops.currentDesktop] : []) })
        items.push({ sep: true })
        if (t.actions.length) {
            items.push({ kind: "label", on: false, text: t.browser ? "navegador" : "aplicación" })
            // Nueva pestaña de verdad: activa esa ventana y pulsa Ctrl+T (29 = Ctrl izquierdo, 20 = T).
            t.actions.forEach(a => items.push({ text: a.name, run: a.keys
                ? () => { tasks.requestActivate(t.at); root.run("sleep 0.3; ydotool key 29:1 20:1 20:0 29:0") }
                : () => root.run(a.cmd) }))
            items.push({ sep: true })
        } else if (t.newInstance)
            items.push({ text: "Abrir otra ventana", run: () => tasks.requestNewInstance(t.at) })
        if (t.same.length > 1)
            items.push({ text: "Cerrar las " + t.same.length + " ventanas", danger: true, run: () => t.same.forEach(i => tasks.requestClose(i)) })
        items.push({ text: "Cerrar", on: t.closable, danger: true, run: () => tasks.requestClose(t.at) })
        // Para una aplicación colgada: mata el proceso, con un segundo clic de confirmación.
        if (t.pid > 0)
            items.push({ text: armed === "kill" ? "¿Seguro? Forzar cierre" : "Forzar cierre", danger: true, keep: armed !== "kill",
                run: () => { if (armed !== "kill") { armed = "kill"; disarm.restart() } else root.run("kill -KILL " + t.pid) } })
        return items
    }
    // Mueve el cursor del teclado al siguiente elemento usable (dir = 1 o -1).
    function moveCursor(list, dir) {
        for (let k = 1; k <= list.length; k++) {
            const i = ((menuCursor < 0 && dir < 0 ? 0 : menuCursor) + dir * k + list.length) % list.length
            if (!list[i].sep && list[i].on !== false) {
                menuCursor = i
                return
            }
        }
    }

    Connections {
        target: Plasmoid
        function onActivated() { root.launcherOpen = !root.launcherOpen }
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    P5Support.DataSource {
        id: actionsSource
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            if (!root.menuTask || !source.endsWith(root.actionsKey) || root.menuReady)
                return
            const acts = []
            let browser = false
            data.stdout.split("\n").forEach(l => {
                const p = l.split("\t")
                if (p[0] === "KIND browser")
                    browser = true
                else if (p[0] === "NEWTAB")
                    acts.push({ name: "Nueva pestaña", keys: true })
                else if (p[0] === "ACT" && p.length === 3)
                    acts.push({ name: p[1], cmd: p[2] })
            })
            root.menuTask = Object.assign({}, root.menuTask, { browser: browser, actions: acts })
            menuWait.stop()
            root.menuReady = true
        }
    }
    P5Support.DataSource {
        id: appsSource
        readonly property string cmd: "sh " + root.shq(root.localScript("apps.sh"))
        engine: "executable"
        onNewData: (source, data) => {
            root.apps = data.stdout.split("\n").filter(l => l.length > 0).map(l => {
                const f = l.split("\t")
                return { name: f[0], generic: f[1] || "", icon: f[2] || "", path: f[3] || "", file: (f[3] || "").replace(/^.*\//, "") }
            })
            disconnectSource(source)
        }
    }
    Component.onCompleted: appsSource.connectSource(appsSource.cmd)
    onLauncherOpenChanged: if (launcherOpen) appsSource.connectSource(appsSource.cmd)

    P5Support.DataSource {
        id: sys
        readonly property string cmd: "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; sed -n '/^\\[Colors:Window\\]/,/^\\[/s/^DecorationFocus=/ACCENT /p' ${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals"
        engine: "executable"
        onNewData: (source, data) => {
            root.readAccent(data.stdout)
            const l = data.stdout.trim().split("\n")
            if (l.length >= 3) {
                const v = l[0].trim().split(/\s+/).slice(1).map(Number)
                const idle = v[3] + v[4]
                const total = v.reduce((a, b) => a + b, 0)
                if (root.lastCpu && total > root.lastCpu.total)
                    root.cpu = 1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total)
                root.lastCpu = { idle: idle, total: total }
                root.mem = 1 - Number(l[2].split(/\s+/)[1]) / Number(l[1].split(/\s+/)[1])
            }
            disconnectSource(source)
        }
    }
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: sys.connectSource(sys.cmd)
    }

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        // Fijados como en icontasks: la ventana de una app fijada ocupa el sitio de su lanzador.
        sortMode: root.pinnedOn ? TaskManager.TasksModel.SortManual : TaskManager.TasksModel.SortDisabled
        launcherList: root.pinnedOn ? Plasmoid.configuration.pinned.split(",").filter(l => l) : []
        separateLaunchers: false
        launchInPlace: true
        filterByScreen: true
        screenGeometry: Plasmoid.containment.screenGeometry
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
        filterByActivity: true
        activity: activities.currentActivity
    }

    component Label: Text {
        color: root.ink
        font.family: root.mono
        font.pixelSize: 11
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    component Sep: Rectangle {
        visible: !root.round
        implicitWidth: 1
        Layout.preferredHeight: 14
        color: root.rule
    }

    component Cell: Rectangle {
        id: cell
        property alias text: cellLabel.text
        // Icono de PixelIcon delante del texto (vacío: sin icono).
        property string icon
        property color iconColor: cellLabel.color
        property string family: root.mono
        property int size: 11
        property int weight: Font.Normal
        readonly property bool hovered: cellMouse.containsMouse
        property bool active: false
        property bool muted: false
        property bool alert: false
        // Celda de ventana: lleva raya inferior mientras no esté minimizada.
        property bool window: false
        property string tip
        signal clicked()
        signal middleClicked()
        signal rightClicked()
        implicitWidth: cellLabel.implicitWidth + (icon ? cellIcon.width + 6 : 0) + 18
        implicitHeight: 20
        radius: root.mode === "dots" ? height / 2 : 0
        color: active ? root.accent : "transparent"
        border.width: root.mode === "instrument" || root.mode === "pixel" ? 0 : 1
        border.color: active ? root.accent : cellMouse.containsMouse ? root.ink : (alert ? root.ink : root.rule)
        Row {
            id: cellRow
            anchors.centerIn: parent
            spacing: 6
            PixelIcon { id: cellIcon; visible: cell.icon !== ""; name: cell.icon; color: cell.iconColor; anchors.verticalCenter: parent.verticalCenter }
            Label {
                id: cellLabel
                font.family: cell.family
                font.pixelSize: cell.size
                font.weight: cell.weight
                width: Math.min(implicitWidth, cell.width - 18 - (cell.icon ? cellIcon.width + 6 : 0))
                color: cell.active ? root.bg : (cell.muted ? root.dim : root.ink)
            }
        }
        // Raya inferior: la ventana minimizada la pierde.
        Rectangle {
            visible: cell.window && !cell.active && !cell.muted && !root.round
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
            height: 2
            color: root.shade(0.39)
        }
        SequentialAnimation on opacity {
            running: cell.alert
            loops: Animation.Infinite
            NumberAnimation { to: 0.3; duration: 500 }
            NumberAnimation { to: 1; duration: 500 }
            onStopped: cell.opacity = 1
        }
        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            active: cell.tip !== "" && root.menuTask === null
            // Texto secundario: la ficha sale pequeña y discreta.
            subText: cell.tip
            MouseArea {
                id: cellMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => mouse.button === Qt.MiddleButton ? cell.middleClicked()
                    : mouse.button === Qt.RightButton ? cell.rightClicked() : cell.clicked()
            }
        }
    }

    // Porcentaje con una línea de carga debajo; al pulsar abre el monitor del sistema.
    component Meter: Item {
        id: meter
        property string name
        property real value
        implicitWidth: meterLabel.implicitWidth
        implicitHeight: 20
        Label {
            id: meterLabel
            y: 1
            text: meter.name + " " + root.pad(Math.round(meter.value * 100)) + "%"
            color: meterMouse.containsMouse ? root.ink : root.shade(0.67)
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width; height: 2
            color: root.shade(0.18)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, meter.value))
                height: parent.height
                color: root.level(meter.value)
            }
        }
        MouseArea {
            id: meterMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.run("kioclient exec /usr/share/applications/org.kde.plasma-systemmonitor.desktop")
        }
    }

    // Botón del pie del lanzador: icono sobre texto, todos del mismo ancho.
    component Tile: Rectangle {
        id: tile
        property string glyph
        property string text
        property bool warn: false
        property bool featured: false
        readonly property bool hot: tileMouse.containsMouse || activeFocus
        readonly property color tone: warn ? root.alert : featured ? root.accent : root.ink
        readonly property color fg: warn ? root.bg : featured ? root.accent : root.ink
        signal clicked()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 46
        color: warn ? tone : hot ? root.shade(0.09) : "transparent"
        border.width: 1
        border.color: warn || featured ? tone : hot ? root.shade(0.45) : root.rule
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: clicked()
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Keys.onEscapePressed: root.launcherOpen = false
        Column {
            anchors.centerIn: parent
            spacing: 3
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: tile.glyph; color: tile.fg; font.family: root.mono; font.pixelSize: 15 }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: tile.text; color: tile.fg; font.pixelSize: 10 }
        }
        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.clicked()
        }
    }

    fullRepresentation: RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Cell {
            id: coreCell
            // Firma de cada modo, como en el dashboard: esquinas de HUD en core, marcas de corte y retícula en instrument,
            // punto rojo y letras Ndot en dots, y pestaña de ventana clásica (esquinas en escalera y sombra tramada) en pixel.
            readonly property bool pixel: root.mode === "pixel"
            readonly property color edge: active ? root.accent : hovered ? root.ink : root.dim
            icon: "logo_" + (["instrument", "dots", "pixel"].indexOf(root.mode) < 0 ? "core" : root.mode)
            iconColor: root.mode === "dots" ? (root.colorful ? root.accent : "#d71921") : active ? root.bg : root.ink
            text: "Core"
            family: root.mode !== "dots" ? root.mono : Qt.fontFamilies().indexOf("Ndot 57") >= 0 ? "Ndot 57" : "Doto"
            size: root.mode === "dots" ? 16 : 11
            weight: root.mode === "dots" ? Font.Black : Font.Normal
            border.width: 0
            color: active && !pixel ? root.accent : "transparent"
            active: root.launcherOpen
            onClicked: root.launcherOpen = !root.launcherOpen
            // core: esquinas en L; instrument: cruces de corte centradas en las esquinas.
            Repeater {
                model: root.mode === "core" || root.mode === "instrument" ? 4 : 0
                delegate: Item {
                    required property int index
                    readonly property bool cross: root.mode === "instrument"
                    readonly property int arm: cross ? 7 : 5
                    x: index % 2 ? coreCell.width - (cross ? (arm + 1) / 2 : arm) : (cross ? -(arm - 1) / 2 : 0)
                    y: index > 1 ? coreCell.height - (cross ? (arm + 1) / 2 : arm) : (cross ? -(arm - 1) / 2 : 0)
                    width: arm; height: arm
                    Rectangle { width: parent.width; height: 1; y: parent.cross ? (parent.arm - 1) / 2 : parent.index > 1 ? parent.height - 1 : 0; color: coreCell.edge }
                    Rectangle { height: parent.height; width: 1; x: parent.cross ? (parent.arm - 1) / 2 : parent.index % 2 ? parent.width - 1 : 0; color: coreCell.edge }
                }
            }
            Canvas {
                visible: coreCell.pixel
                z: -1
                anchors.fill: parent
                anchors.rightMargin: -2; anchors.bottomMargin: -2
                property color fill: coreCell.active ? root.accent : root.bg
                property color line: coreCell.active ? root.accent : coreCell.hovered ? root.ink : root.rule
                onFillChanged: requestPaint()
                onLineChanged: requestPaint()
                onWidthChanged: requestPaint()
                onVisibleChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d"), w = width - 2, h = height - 2
                    ctx.clearRect(0, 0, width, height)
                    ctx.fillStyle = "rgba(0,0,0,0.6)"
                    for (let y = 2; y < h + 2; y++)
                        for (let x = 2 + (y % 2); x < w + 2; x += 2)
                            if (x >= w || y >= h) ctx.fillRect(x, y, 1, 1)
                    ctx.fillStyle = line
                    ctx.fillRect(2, 0, w - 4, h); ctx.fillRect(1, 1, w - 2, h - 2); ctx.fillRect(0, 2, w, h - 4)
                    ctx.fillStyle = fill
                    ctx.fillRect(2, 1, w - 4, h - 2); ctx.fillRect(1, 2, w - 2, h - 4)
                }
            }
        }

        Sep {}

        Repeater {
            model: desktops.desktopIds
            delegate: Cell {
                required property var modelData
                required property int index
                text: root.pad(index + 1)
                active: desktops.currentDesktop === modelData
                muted: !active
                onClicked: root.run("qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Switch to Desktop " + (index + 1) + "'")
            }
        }

        Sep {}

        ListView {
            Layout.fillWidth: true
            // Con iconos, todo el alto del panel (40 con esta opción, ver bar_thickness): el icono y su raya debajo.
            Layout.fillHeight: root.icons
            Layout.preferredHeight: 20
            orientation: ListView.Horizontal
            spacing: root.icons ? 10 : 8
            clip: true
            interactive: contentWidth > width
            model: tasks
            delegate: root.icons ? iconTask : textTask
        }

        Component {
            id: textTask
            Cell {
                required property var model
                required property int index
                readonly property string name: model.AppName || model.display || ""
                id: task
                width: Math.min(implicitWidth, 200)
                window: true
                text: name.replace(/ (Web )?Browser$/, "")
                tip: model.display && model.display !== name ? model.display : ""
                onRightClicked: root.openMenu(task, index, model)
                active: model.IsActive === true
                muted: model.IsMinimized === true
                alert: model.IsDemandingAttention === true
                onClicked: model.IsActive ? tasks.requestToggleMinimized(tasks.makeModelIndex(index)) : tasks.requestActivate(tasks.makeModelIndex(index))
                onMiddleClicked: tasks.requestClose(tasks.makeModelIndex(index))
            }
        }

        // Ventana como icono a color con una mira de HUD, como las esquinas del botón Core: la activa queda encuadrada
        // por cuatro esquinas del acento sobre una placa tenue; al pasar el ratón la mira se acerca a medias.
        // Abierta y sin foco, un punto debajo (hueco si está minimizada). Un fijado sin ventana, tenue y sin marca.
        Component {
            id: iconTask
            Item {
                id: iconItem
                required property var model
                required property int index
                readonly property bool launcher: model.IsLauncher === true
                readonly property bool active: model.IsActive === true
                readonly property bool minimized: model.IsMinimized === true
                readonly property bool hot: iconMouse.containsMouse
                readonly property string name: model.AppName || model.display || ""
                readonly property bool smooth_: root.mode !== "pixel"
                height: ListView.view.height
                width: height + 6
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: root.mode === "dots" ? width / 2 : root.mode === "pixel" ? 0 : 3
                    color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                    opacity: iconItem.active ? 1 : 0
                    Behavior on opacity { enabled: iconItem.smooth_; NumberAnimation { duration: 180 } }
                }
                Kirigami.Icon {
                    id: iconImg
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    source: iconItem.model.decoration
                    width: iconItem.height - 6; height: width
                    // Sin esto Kirigami lo baja al tamaño estándar anterior (16).
                    roundToIconSize: false
                    opacity: iconItem.launcher && !iconItem.hot ? 0.45 : iconItem.minimized && !iconItem.hot ? 0.55 : 1
                    scale: iconItem.hot && !iconItem.active ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    SequentialAnimation on opacity {
                        running: iconItem.model.IsDemandingAttention === true
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 500 }
                        NumberAnimation { to: 1; duration: 500 }
                        onStopped: iconImg.opacity = Qt.binding(() => iconItem.launcher && !iconItem.hot ? 0.45 : iconItem.minimized && !iconItem.hot ? 0.55 : 1)
                    }
                }
                // La mira: se cierra (escala 1) sobre la activa; con el ratón encima, a medio camino y atenuada.
                Item {
                    anchors.fill: parent
                    visible: root.mode !== "dots"
                    opacity: iconItem.active ? 1 : iconItem.hot ? 0.5 : 0
                    scale: iconItem.active ? 1 : iconItem.hot ? 1.08 : 1.22
                    Behavior on opacity { enabled: iconItem.smooth_; NumberAnimation { duration: 160 } }
                    Behavior on scale { enabled: iconItem.smooth_; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Repeater {
                        model: 4
                        delegate: Item {
                            required property int index
                            readonly property int arm: 6
                            x: index % 2 ? iconItem.width - arm : 0
                            y: index > 1 ? iconItem.height - arm : 0
                            width: arm; height: arm
                            Rectangle { width: parent.arm; height: 1; y: parent.index > 1 ? parent.arm - 1 : 0; color: iconItem.active ? root.accent : root.ink }
                            Rectangle { width: 1; height: parent.arm; x: parent.index % 2 ? parent.arm - 1 : 0; color: iconItem.active ? root.accent : root.ink }
                        }
                    }
                }
                // En dots, un anillo del acento alrededor de la activa en lugar de la mira.
                Rectangle {
                    visible: root.mode === "dots" && (iconItem.active || iconItem.hot)
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: iconItem.active ? root.accent : root.dim
                }
                // Punto de ventana abierta sin foco; hueco si está minimizada.
                Rectangle {
                    visible: !iconItem.launcher && !iconItem.active
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    width: 3; height: 3
                    radius: root.mode === "pixel" ? 0 : 1.5
                    color: iconItem.minimized ? "transparent" : root.shade(0.6)
                    border.width: iconItem.minimized ? 1 : 0
                    border.color: root.shade(0.6)
                }
                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    active: root.menuTask === null
                    mainText: iconItem.name
                    subText: iconItem.launcher ? "Fijada · clic para abrir" : iconItem.model.display !== iconItem.name ? iconItem.model.display || "" : ""
                    MouseArea {
                        id: iconMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            const i = tasks.makeModelIndex(iconItem.index)
                            if (mouse.button === Qt.RightButton)
                                iconItem.launcher || root.openMenu(iconItem, iconItem.index, iconItem.model)
                            else if (mouse.button === Qt.MiddleButton)
                                iconItem.launcher ? tasks.requestNewInstance(i) : tasks.requestClose(i)
                            else if (iconItem.active)
                                tasks.requestToggleMinimized(i)
                            else
                                tasks.requestActivate(i)
                        }
                    }
                }
            }
        }

        Meter { name: "Cpu"; value: root.cpu; visible: !root.round }
        Meter { name: "Ram"; value: root.mem; visible: !root.round }

        Sep {}

        Status { theme: root }

        Sep {}

        // ---------- menú de ventana (clic derecho) ----------
        PlasmaCore.Dialog {
            visualParent: root.menuAnchor
            location: Plasmoid.location
            type: PlasmaCore.Dialog.PopupMenu
            flags: Qt.WindowStaysOnTopHint
            hideOnWindowDeactivate: true
            visible: root.menuTask !== null && root.menuReady
            // Oculto mientras se cargan las acciones de otro menú (menuReady falso) no es cerrarlo.
            onVisibleChanged: if (visible) requestActivate(); else if (root.menuReady) root.menuTask = null

            mainItem: WindowMenu { theme: root }
        }

        // ---------- launcher ----------
        PlasmaCore.Dialog {
            id: launcher
            visualParent: coreCell
            location: Plasmoid.location
            type: PlasmaCore.Dialog.PopupMenu
            flags: Qt.WindowStaysOnTopHint
            hideOnWindowDeactivate: true
            visible: root.launcherOpen
            onVisibleChanged: {
                if (visible) {
                    search.text = ""
                    list.currentIndex = 0
                    launcher.requestActivate()
                    search.forceActiveFocus()
                } else {
                    root.launcherOpen = false
                    root.armed = ""
                }
            }

            mainItem: Rectangle {
                width: 600
                height: launcherColumn.implicitHeight + 32
                color: root.bg
                border.color: root.shade(0.6)
                border.width: 1

                ColumnLayout {
                    id: launcherColumn
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "CORE"
                            color: root.ink
                            font.family: "Doto"
                            font.weight: Font.Black
                            font.pixelSize: 34
                        }
                        Label { text: "  // launch"; color: root.dim; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 6 }
                        Item { Layout.fillWidth: true }
                        Label {
                            text: (root.appQuery.trim() ? root.appMatches.length + " / " : "") + root.apps.length + " apps"
                            color: root.dim
                            font.pixelSize: 10
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 6
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        color: "transparent"
                        border.width: 1
                        border.color: root.ink
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10
                            Text { text: ""; color: root.dim; font.family: root.mono; font.pixelSize: 13 }
                            TextInput {
                                id: search
                                Layout.fillWidth: true
                                color: root.ink
                                font.family: root.mono
                                font.pixelSize: 14
                                selectionColor: root.ink
                                selectedTextColor: root.bg
                                clip: true
                                onTextChanged: {
                                    root.appQuery = text
                                    list.currentIndex = 0
                                }
                                Keys.onDownPressed: list.incrementCurrentIndex()
                                Keys.onUpPressed: list.decrementCurrentIndex()
                                Keys.onEscapePressed: root.launcherOpen = false
                                Keys.onReturnPressed: accept()
                                Keys.onEnterPressed: accept()
                                function accept() {
                                    if (root.appMatches.length > 0)
                                        root.launch(root.appMatches[Math.max(0, list.currentIndex)])
                                    else if (text.trim()) {
                                        root.run("qdbus6 org.kde.krunner /App org.kde.krunner.App.query " + root.shq(text.trim()))
                                        root.launcherOpen = false
                                    }
                                }
                                cursorDelegate: Rectangle {
                                    id: caret
                                    width: 8
                                    color: root.ink
                                    Timer { interval: 530; repeat: true; running: search.activeFocus; onRunningChanged: caret.opacity = 1; onTriggered: caret.opacity = 1 - caret.opacity }
                                }
                                Label {
                                    anchors.fill: parent
                                    text: "Escribe una aplicación…"
                                    color: root.dim
                                    visible: search.text.length === 0
                                }
                            }
                            Label { text: "↑↓ enter esc"; color: root.dim; font.pixelSize: 10 }
                        }
                    }

                    ListView {
                        id: list
                        Layout.fillWidth: true
                        // Un número exacto de filas (de 30): así ninguna queda cortada.
                        Layout.preferredHeight: 12 * 30
                        clip: true
                        model: root.appMatches
                        highlightMoveDuration: 0
                        boundsBehavior: Flickable.StopAtBounds
                        // Filas enteras al desplazar: sin una fila cortada abajo.
                        snapMode: ListView.SnapToItem
                        readonly property bool scrolls: visibleArea.heightRatio < 1
                        delegate: Item {
                            id: appRow
                            required property var modelData
                            required property int index
                            readonly property bool current: ListView.isCurrentItem
                            readonly property bool fav: index < root.freqCount
                            // Rótulo encima de la primera frecuente y de la primera de la lista completa.
                            readonly property string head: !root.freqCount ? "" : index === 0 ? "Frecuentes" : index === root.freqCount ? "Todas" : ""
                            width: ListView.view.width - (list.scrolls ? 10 : 0)
                            height: 30 + (head ? 24 : 0)
                            RowLayout {
                                visible: appRow.head !== ""
                                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: appRow.index ? 8 : 2; leftMargin: 8 }
                                spacing: 8
                                Label { text: appRow.head.toUpperCase(); color: root.dim; font.pixelSize: 9; font.letterSpacing: 2 }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.rule }
                            }
                            // Discreto, como el menú de ventana: velo tenue y raya a la izquierda.
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width; height: 30
                                color: appRow.current ? root.shade(0.09) : "transparent"
                                Rectangle { visible: appRow.current; width: 2; height: parent.height; color: root.ink }
                            }
                            RowLayout {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 30
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 12
                                Label {
                                    text: appRow.fav ? "·" : root.pad(appRow.index - root.freqCount + 1)
                                    color: appRow.current ? root.ink : root.dim
                                    font.pixelSize: 10
                                    Layout.preferredWidth: 26
                                }
                                Kirigami.Icon {
                                    source: appRow.modelData.icon
                                    implicitWidth: 18
                                    implicitHeight: 18
                                    layer.enabled: true
                                    layer.effect: MultiEffect { saturation: root.colorful ? 0 : -1 }
                                }
                                Text {
                                    text: appRow.modelData.name
                                    color: root.ink
                                    font.family: root.mono
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 300
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: appRow.modelData.generic
                                    color: root.dim
                                    font.family: root.mono
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                                Label {
                                    visible: appRow.current
                                    text: "↵ abrir"
                                    color: root.shade(0.22)
                                    font.pixelSize: 10
                                }
                            }
                            MouseArea {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 30
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: list.currentIndex = appRow.index
                                onClicked: root.launch(appRow.modelData)
                            }
                        }
                        // Posición en la lista: guía y barra finas en su propio margen, solo si no cabe entera.
                        Rectangle {
                            visible: list.scrolls
                            anchors.right: parent.right
                            width: 2; height: list.height
                            color: root.rule
                            Rectangle {
                                width: parent.width
                                y: Math.min(list.visibleArea.yPosition, 1 - list.visibleArea.heightRatio) * list.height
                                height: Math.max(16, list.visibleArea.heightRatio * list.height)
                                color: root.dim
                            }
                        }
                        Label {
                            anchors.centerIn: parent
                            visible: root.appMatches.length === 0
                            text: "Sin apps · enter busca en krunner"
                            color: root.dim
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.rule }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Tile { glyph: "\uf023"; text: "Lock"; onClicked: root.power("lock", "loginctl lock-session", false) }
                        Tile { glyph: "\uf186"; text: "Sleep"; onClicked: root.power("sleep", "systemctl suspend", false) }
                        Tile {
                            glyph: "\uf2f5"
                            text: root.armed === "logout" ? "¿Seguro?" : "Logout"
                            warn: root.armed === "logout"
                            onClicked: root.power("logout", "qdbus6 org.kde.Shutdown /Shutdown logout", true)
                        }
                        Tile {
                            glyph: "\uf021"
                            text: root.armed === "reboot" ? "¿Seguro?" : "Reboot"
                            warn: root.armed === "reboot"
                            onClicked: root.power("reboot", "qdbus6 org.kde.Shutdown /Shutdown logoutAndReboot", true)
                        }
                        // Solo si eac-setup creó su entrada. Sin confirmación propia: la contraseña de pkexec permite cancelar.
                        Tile {
                            visible: Plasmoid.configuration.showEac && root.apps.some(a => a.file === "cachyos-eac-boot.desktop")
                            glyph: "\uf132"
                            text: "Reboot EAC"
                            featured: true
                            onClicked: root.power("eac", "pkexec /usr/bin/eac-setup boot", false)
                        }
                        Tile {
                            glyph: "\uf011"
                            text: root.armed === "power" ? "¿Seguro?" : "Power"
                            warn: root.armed === "power"
                            onClicked: root.power("power", "qdbus6 org.kde.Shutdown /Shutdown logoutAndShutdown", true)
                        }
                    }
                }
            }
        }
    }
}
