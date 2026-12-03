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
    // Modo del tema: core e instrument son rectos y con medidores; dots y glass, redondos y sin ellos.
    readonly property string mode: Plasmoid.configuration.mode
    readonly property bool round: mode === "dots" || mode === "glass"

    property real cpu: 0
    property real mem: 0
    property var lastCpu: null

    property bool launcherOpen: false
    property var apps: []
    property string appQuery: ""
    readonly property var appMatches: {
        const q = appQuery.trim().toLowerCase()
        if (!q)
            return apps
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
    function launch(app) {
        run("kioclient exec " + shq(app.path))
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
    function openMenu(anchor, i, m) {
        menuAnchor = anchor
        menuTask = { at: tasks.makePersistentModelIndex(i), app: m.AppName || m.display || "", title: m.display || "",
            minimized: m.IsMinimized === true, maximized: m.IsMaximized === true, above: m.IsKeepAbove === true,
            full: m.IsFullScreen === true, closable: m.IsClosable !== false, minimizable: m.IsMinimizable !== false,
            maximizable: m.IsMaximizable !== false, newInstance: m.CanLaunchNewInstance === true,
            allDesktops: m.IsOnAllVirtualDesktops === true }
    }
    function menuItems(t) {
        if (!t)
            return []
        const items = [
            { text: t.minimized ? "Restaurar" : "Minimizar", on: t.minimizable, run: () => tasks.requestToggleMinimized(t.at) },
            { text: t.maximized ? "Desmaximizar" : "Maximizar", on: t.maximizable, run: () => tasks.requestToggleMaximized(t.at) },
            { text: "Pantalla completa", checked: t.full, run: () => tasks.requestToggleFullScreen(t.at) },
            { text: "Mantener encima", checked: t.above, run: () => tasks.requestToggleKeepAbove(t.at) },
            { text: "Mover", run: () => tasks.requestMove(t.at) },
            { text: "Redimensionar", run: () => tasks.requestResize(t.at) },
            { sep: true }]
        desktops.desktopIds.forEach((id, i) => {
            if (id !== desktops.currentDesktop)
                items.push({ text: "Enviar al escritorio " + pad(i + 1), run: () => tasks.requestVirtualDesktops(t.at, [id]) })
        })
        items.push({ text: "En todos los escritorios", checked: t.allDesktops,
            run: () => tasks.requestVirtualDesktops(t.at, t.allDesktops ? [desktops.currentDesktop] : []) })
        items.push({ sep: true })
        if (t.newInstance)
            items.push({ text: "Abrir otra ventana", run: () => tasks.requestNewInstance(t.at) })
        items.push({ text: "Cerrar", on: t.closable, danger: true, run: () => tasks.requestClose(t.at) })
        return items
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
        sortMode: TaskManager.TasksModel.SortDisabled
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
        property bool active: false
        property bool muted: false
        property bool alert: false
        // Celda de ventana: lleva raya inferior mientras no esté minimizada.
        property bool window: false
        property string tip
        signal clicked()
        signal middleClicked()
        signal rightClicked()
        implicitWidth: cellLabel.implicitWidth + 18
        implicitHeight: 20
        radius: root.mode === "dots" ? height / 2 : root.mode === "glass" ? 6 : 0
        color: active ? root.accent : root.mode === "glass" ? Qt.rgba(root.ink.r, root.ink.g, root.ink.b, cellMouse.containsMouse ? 0.14 : 0.06) : "transparent"
        border.width: root.mode === "instrument" || root.mode === "glass" ? 0 : 1
        border.color: active ? root.accent : cellMouse.containsMouse ? root.ink : (alert ? root.ink : root.rule)
        Label {
            id: cellLabel
            anchors.centerIn: parent
            width: Math.min(implicitWidth, cell.width - 18)
            color: cell.active ? root.bg : (cell.muted ? root.dim : root.ink)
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
            mainText: cell.tip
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
        readonly property color fg: warn || hot ? root.bg : featured ? root.accent : root.ink
        signal clicked()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 46
        color: warn || hot ? tone : "transparent"
        border.width: 1
        border.color: warn || hot || featured ? tone : root.rule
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
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: tile.text; color: tile.fg; font.pixelSize: 9 }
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
            text: " Core"
            active: root.launcherOpen
            onClicked: root.launcherOpen = !root.launcherOpen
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
            Layout.preferredHeight: 20
            orientation: ListView.Horizontal
            spacing: 8
            clip: true
            interactive: contentWidth > width
            model: tasks
            delegate: Cell {
                required property var model
                required property int index
                readonly property string name: model.AppName || model.display || ""
                id: task
                width: Math.min(implicitWidth, 200)
                window: true
                text: name.replace(/ (Web )?Browser$/, "")
                tip: model.display && model.display !== name ? model.display + "\n" + name : name
                onRightClicked: root.openMenu(task, tasks.makeModelIndex(index), model)
                active: model.IsActive === true
                muted: model.IsMinimized === true
                alert: model.IsDemandingAttention === true
                onClicked: model.IsActive ? tasks.requestToggleMinimized(tasks.makeModelIndex(index)) : tasks.requestActivate(tasks.makeModelIndex(index))
                onMiddleClicked: tasks.requestClose(tasks.makeModelIndex(index))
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
            visible: root.menuTask !== null
            onVisibleChanged: visible ? requestActivate() : root.menuTask = null

            mainItem: Rectangle {
                width: 280
                height: menuColumn.implicitHeight + 12
                color: root.bg
                border.color: root.shade(0.6)
                border.width: 1
                focus: true
                Keys.onEscapePressed: root.menuTask = null

                Column {
                    id: menuColumn
                    x: 6; y: 6
                    width: parent.width - 12
                    Column {
                        width: parent.width
                        leftPadding: 8; topPadding: 4; bottomPadding: 8
                        spacing: 3
                        Label { width: parent.width - 16; text: root.menuTask ? root.menuTask.app : "" }
                        Label {
                            width: parent.width - 16
                            text: root.menuTask ? root.menuTask.title : ""
                            color: root.dim
                            font.pixelSize: 10
                            font.capitalization: Font.MixedCase
                            font.letterSpacing: 0
                        }
                    }
                    Rectangle { width: parent.width; height: 1; color: root.rule }
                    Repeater {
                        model: root.menuItems(root.menuTask)
                        delegate: Item {
                            id: entry
                            required property var modelData
                            readonly property bool usable: modelData.on !== false
                            readonly property bool hot: usable && !modelData.sep && entryMouse.containsMouse
                            width: menuColumn.width
                            height: modelData.sep ? 9 : 26
                            Rectangle { visible: entry.modelData.sep === true; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: root.rule }
                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: 1; anchors.bottomMargin: 1
                                visible: entry.hot
                                color: entry.modelData.danger ? root.alert : root.accent
                            }
                            Label {
                                visible: !entry.modelData.sep
                                anchors.verticalCenter: parent.verticalCenter
                                x: 8
                                text: entry.modelData.text || ""
                                color: entry.hot ? root.bg : !entry.usable ? root.dim : entry.modelData.danger ? root.alert : root.ink
                            }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                text: entry.modelData.checked ? "●" : ""
                                color: entry.hot ? root.bg : root.accent
                            }
                            MouseArea {
                                id: entryMouse
                                anchors.fill: parent
                                enabled: entry.usable && !entry.modelData.sep
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { entry.modelData.run(); root.menuTask = null }
                            }
                        }
                    }
                }
            }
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
                height: 560
                color: root.bg
                border.color: root.shade(0.6)
                border.width: 1

                ColumnLayout {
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
                            text: root.appMatches.length + " / " + root.apps.length + " apps"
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
                                    text: "Escribe una aplicación..."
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
                        Layout.fillHeight: true
                        clip: true
                        model: root.appMatches
                        highlightMoveDuration: 0
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Rectangle {
                            id: appRow
                            required property var modelData
                            required property int index
                            readonly property bool current: ListView.isCurrentItem
                            width: ListView.view.width
                            height: 30
                            color: current ? root.accent : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 12
                                Label {
                                    text: root.pad(appRow.index + 1)
                                    color: appRow.current ? root.bg : root.dim
                                    font.pixelSize: 10
                                    Layout.preferredWidth: 26
                                }
                                Kirigami.Icon {
                                    source: appRow.modelData.icon
                                    implicitWidth: 18
                                    implicitHeight: 18
                                    layer.enabled: true
                                    layer.effect: MultiEffect { saturation: root.colorful ? 0 : -1; brightness: appRow.current ? -0.6 : 0 }
                                }
                                Text {
                                    text: appRow.modelData.name
                                    color: appRow.current ? root.bg : root.ink
                                    font.family: root.mono
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 300
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: appRow.modelData.generic
                                    color: appRow.current ? root.shade(0.22) : root.dim
                                    font.family: root.mono
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: list.currentIndex = appRow.index
                                onClicked: root.launch(appRow.modelData)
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
