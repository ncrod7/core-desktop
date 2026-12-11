import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.clipboard as Clip
import org.kde.plasma.workspace.keyboardlayout as KB

// Portapapeles, discos, volumen, red, Bluetooth, batería, teclado y reloj con la estética del tema; cada uno abre su desplegable.
RowLayout {
    id: status
    required property var theme // la raíz del widget: colores, fuente, run() y shq()
    spacing: 12

    property var data_: ({})
    property var details: []
    property string section: ""
    property Item anchor: null
    property date now: new Date()
    property int monthOffset: 0
    readonly property var vol: data_.VOL || null
    readonly property var net: data_.NET || null
    readonly property var bt: data_.BT || null
    readonly property var bat: data_.BAT || null
    readonly property int usb: data_.USB ? Number(data_.USB[0]) : 0
    readonly property string script: theme.shq(theme.localScript("status.sh"))

    function parse(out) {
        const head = {}, rest = []
        out.split("\n").filter(l => l).forEach(l => {
            const f = l.split("\t")
            if (["VOL", "NET", "BT", "BAT", "USB"].indexOf(f[0]) >= 0)
                head[f[0]] = f.slice(1)
            else
                rest.push(f)
        })
        return [head, rest]
    }
    property int seq: 0
    property int applied: 0
    property string lastOutput: ""
    property var cache: ({})
    property int pending: -1          // fila pulsada que aún espera respuesta
    property string closed: ""
    property double closedAt: 0
    readonly property bool reads: section !== "" && ["clock", "clip", "kbd"].indexOf(section) < 0 //desplegables con detalle del script
    function refresh() { reader.connectSource("sh " + script + (reads ? " " + section : "") + " # " + (++seq)) }
    // Al terminar la orden se vuelve a leer el estado, sin esperar al sondeo.
    function act(cmd) { actor.connectSource(cmd + " # " + Date.now()) }
    function settings(kcm) { act("kcmshell6 " + kcm); section = "" }
    function toggle(name, item) {
        // Pulsar el indicador abierto ya cierra el desplegable al quitarle el foco: no reabrirlo.
        if (section === name || (closed === name && Date.now() - closedAt < 300)) { section = ""; closed = ""; return }
        details = cache[name] || []; monthOffset = 0; pending = -1; lastOutput = ""; anchor = item; section = name
        if (name === "net")
            act("nmcli device wifi rescan")
        refresh()
    }
    function copy(uuid) { history.moveToTop(uuid); section = "" }
    function setVolume(v) {
        const level = Math.max(0, Math.min(1, v)).toFixed(2)
        data_ = Object.assign({}, data_, { VOL: [level, vol ? vol[1] : "0"] })
        lastOutput = ""
        act("wpctl set-volume @DEFAULT_AUDIO_SINK@ " + level)
    }
    function rows(kind) { return details.filter(f => f[0] === kind) }

    // Filas del desplegable abierto: {text, note, on, bar, run}.
    readonly property var entries: {
        const e = []
        if (section === "vol" && vol) {
            const muted = vol[1] === "1"
            e.push({ bar: Number(vol[0]), set: v => setVolume(v) })
            e.push({ text: "Silenciar", toggle: true, on: muted, run: () => act("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle") })
            e.push({ title: "Salida" })
            rows("SINK").forEach(f => e.push({ text: f[3], on: f[2] === "1", run: () => act("pactl set-default-sink " + theme.shq(f[1])) }))
            const mic = rows("MIC")[0]
            if (mic) {
                e.push({ title: "Micrófono" })
                e.push({ bar: Number(mic[1]), set: v => act("wpctl set-volume @DEFAULT_AUDIO_SOURCE@ " + Math.max(0, Math.min(1, v)).toFixed(2)) })
                e.push({ text: "Silenciar micrófono", toggle: true, on: mic[2] === "1", run: () => act("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle") })
                if (rows("SOURCE").length > 1)
                    rows("SOURCE").forEach(f => e.push({ text: f[3], on: f[2] === "1", run: () => act("pactl set-default-source " + theme.shq(f[1])) }))
            }
            e.push({ sep: true }, { text: "Ajustes de sonido…", run: () => settings("kcm_pulseaudio") })
        } else if (section === "net" && net) {
            const radio = (rows("RADIO")[0] || [])[1] === "enabled"
            e.push({ text: net[0] === "none" ? "Sin conexión" : net[2], note: (rows("IP")[0] || [])[1] || "" })
            if (net[0] === "wifi" || rows("AP").length || !radio)
                e.push({ text: "Wifi", toggle: true, on: radio, run: () => act("nmcli radio wifi " + (radio ? "off" : "on")) })
            if (rows("AP").length)
                e.push({ title: "Redes" })
            // Una red guardada se conecta; una nueva pide contraseña en los ajustes.
            rows("AP").forEach(f => e.push({ text: f[3], note: f[2] + "%", on: f[1] === "1",
                run: () => act("nmcli connection up id " + theme.shq(f[3]) + " || kcmshell6 kcm_networkmanagement") }))
            e.push({ sep: true }, { text: "Ajustes de red…", run: () => settings("kcm_networkmanagement") })
        } else if (section === "bt" && bt) {
            const powered = bt[0] === "1"
            e.push({ text: "Bluetooth", toggle: true, on: powered, run: () => act("bluetoothctl power " + (powered ? "off" : "on")) })
            if (rows("DEV").length)
                e.push({ title: "Dispositivos" })
            rows("DEV").filter(f => /^[0-9A-F:]{17}$/i.test(f[1])).forEach(f => e.push({ text: f[3], note: f[2] === "1" ? "conectado" : "", on: f[2] === "1",
                run: () => act("bluetoothctl " + (f[2] === "1" ? "disconnect " : "connect ") + f[1]) }))
            e.push({ sep: true }, { text: "+ Añadir dispositivo…", run: () => { act("bluedevil-wizard"); section = "" } },
                { text: "Ajustes de Bluetooth…", run: () => settings("kcm_bluetooth") })
        } else if (section === "bat" && bat) {
            e.push({ text: "Estado", note: ({ Charging: "Cargando", Discharging: "En batería", Full: "Llena", "Not charging": "Enchufada" })[bat[1]] || bat[1] })
            const bright = rows("BRIGHT")[0]
            if (bright)
                e.push({ title: "Brillo" }, { bar: Number(bright[1]) / Number(bright[2]), set: v => act("qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.setBrightness " + Math.round(Math.max(0.05, v) * Number(bright[2]))) })
            if (rows("PROFILE").length)
                e.push({ title: "Perfil de energía" })
            rows("PROFILE").forEach(f => e.push({ text: ({ "power-saver": "Ahorro", balanced: "Equilibrado", performance: "Rendimiento" })[f[1]], on: f[2] === "1",
                run: () => act("powerprofilesctl set " + f[1]) }))
            e.push({ sep: true }, { text: "Ajustes de energía…", run: () => settings("kcm_powerdevilprofilesconfig") })
        } else if (section === "disk") {
            const list = rows("DISK")
            const add = (f) => {
                const [, dev, removable, at, size, use, label] = f
                e.push({ text: label, note: at ? (use ? use + " de " + size : size) : "sin montar",
                    run: () => { if (at) { act("xdg-open " + theme.shq(at)); section = "" } else act("udisksctl mount -b " + theme.shq(dev)) } })
                if (removable === "1" && at)
                    e.push({ text: "   ⏏ Expulsar " + label, run: () => act("udisksctl unmount -b " + theme.shq(dev) + " && udisksctl power-off -b " + theme.shq(dev)) })
            }
            const out = list.filter(f => f[2] === "1"), fixed = list.filter(f => f[2] !== "1")
            e.push({ title: "Extraíbles" })
            if (out.length) out.forEach(add)
            else e.push({ text: "Nada conectado" })
            if (fixed.length) {
                e.push({ title: "Internos" })
                fixed.forEach(add)
            }
        } else if (section === "clip") {
            if (!history.count)
                e.push({ text: "Historial vacío" })
            e.push({ sep: true }, { text: "Vaciar historial", run: () => history.clearHistory() })
        } else if (section === "kbd") {
            e.push({ title: "Distribución" })
            kb.layoutsList.forEach((l, i) => e.push({ text: l.longName, note: l.shortName, on: kb.layout === i, run: () => { kb.layout = i; section = "" } }))
            e.push({ sep: true }, { text: "Ajustes de teclado…", run: () => settings("kcm_keyboard") })
        } else if (section === "clock") {
            e.push({ sep: true }, { text: "Fecha y hora…", run: () => settings("kcm_clock") })
        }
        return e
    }

    // Cabecera de cada desplegable: título, dato grande e icono.
    readonly property var header: ({
        vol: ["Sonido", !vol ? "" : vol[1] === "1" ? "MUTE" : Math.round(vol[0] * 100) + "%", volIcon, vol && vol[1] !== "1" ? Number(vol[0]) : 0],
        net: ["Red", !net || net[0] === "none" ? "OFF" : net[0] === "wifi" ? net[1] + "%" : "LAN", netIcon, net && net[0] === "wifi" ? net[1] / 100 : 1],
        bt: ["Bluetooth", !bt || bt[0] !== "1" ? "OFF" : Number(bt[1]) ? bt[1] : "ON", "bluetooth", bt && Number(bt[1]) ? 1 : 0],
        bat: ["Energía", bat ? bat[0] + "%" : "", batIcon, bat ? bat[0] / 100 : 0],
        clock: ["Calendario", Qt.formatTime(now, "HH:mm"), "", 0],
        kbd: ["Teclado", kbdName, "keyboard", 1],
        clip: ["Portapapeles", String(history.count), "clipboard", 1],
        disk: ["Discos y dispositivos", String(usb), "drive", 1]
    })[section] || ["", "", "", 0]
    readonly property string volIcon: vol && vol[1] === "1" ? "muted" : "speaker"
    readonly property string netIcon: !net || net[0] === "none" ? "offline" : net[0] === "wifi" ? "wifi" : "wired"
    readonly property string batIcon: bat && bat[1] === "Charging" ? "charging" : "battery"

    readonly property string kbdName: (kb.layoutsList[kb.layout] || { shortName: "" }).shortName.toUpperCase()

    Clip.HistoryModel { id: history }
    KB.KeyboardLayout { id: kb }

    P5Support.DataSource {
        id: reader
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            const n = Number(source.slice(source.lastIndexOf(" ") + 1))
            if (n < status.applied)
                return // llega tarde: ya hay una lectura más nueva
            const detail = status.section !== "" && source.indexOf(".sh' " + status.section + " ") >= 0
            if (status.reads && !detail)
                return
            status.applied = n
            if (data.stdout === status.lastOutput)
                return
            status.lastOutput = data.stdout
            const p = status.parse(data.stdout)
            status.data_ = p[0]
            if (detail) {
                status.details = p[1]
                status.cache[status.section] = p[1]
            }
        }
    }
    P5Support.DataSource {
        id: actor
        engine: "executable"
        onNewData: source => {
            disconnectSource(source)
            status.pending = -1
            status.lastOutput = ""
            status.refresh()
        }
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: status.refresh() }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: status.now = new Date() }

    component Txt: Text {
        color: status.theme.ink
        font.family: status.theme.mono
        font.pixelSize: 11
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        // Sin antialias subpíxel: deja bordes de colores sobre el diálogo.
        renderType: Text.CurveRendering
        elide: Text.ElideRight
    }
    component Indicator: Rectangle {
        id: ind
        property string key
        property string icon
        property string label
        property real level: 1
        property color tone: status.theme.ink
        signal wheel(int step)
        readonly property bool open: status.section === key
        readonly property color fg: open ? status.theme.bg : tone
        implicitWidth: line.implicitWidth + 14
        implicitHeight: 24
        color: open ? status.theme.accent : area.pressed ? status.theme.shade(0.3) : area.containsMouse ? status.theme.shade(0.12) : "transparent"
        scale: area.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: 70 } }
        border.width: 1
        border.color: open ? status.theme.accent : area.containsMouse ? status.theme.ink : status.theme.rule
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 6
            PixelIcon { name: ind.icon; level: ind.level; color: ind.fg; anchors.verticalCenter: parent.verticalCenter }
            Txt { visible: ind.label !== ""; text: ind.label; color: ind.fg; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: status.toggle(ind.key, ind)
            onWheel: w => ind.wheel(w.angleDelta.y > 0 ? 1 : -1)
        }
    }

    Indicator {
        key: "clip"
        icon: "clipboard"
    }
    Indicator {
        key: "disk"
        icon: "drive"
        label: status.usb > 0 ? String(status.usb) : ""
        tone: status.usb > 0 ? status.theme.ink : status.theme.dim
    }
    Indicator {
        visible: status.vol !== null
        key: "vol"
        icon: status.volIcon
        level: status.vol ? Number(status.vol[0]) : 0
        label: status.vol && status.vol[1] !== "1" ? String(Math.round(status.vol[0] * 100)) : ""
        onWheel: step => status.setVolume(Number(status.vol[0]) + step * 0.05)
    }
    Indicator {
        visible: status.net !== null
        key: "net"
        icon: status.netIcon
        level: status.net && status.net[0] === "wifi" ? status.net[1] / 100 : 1
    }
    Indicator {
        visible: status.bt !== null
        key: "bt"
        icon: "bluetooth"
        level: status.bt && Number(status.bt[1]) > 0 ? 1 : 0
        label: status.bt && Number(status.bt[1]) > 0 ? status.bt[1] : ""
        tone: status.bt && status.bt[0] === "1" ? status.theme.ink : status.theme.dim
    }
    Indicator {
        visible: kb.layoutsList.length > 1
        key: "kbd"
        icon: "keyboard"
        label: status.kbdName
        onWheel: step => step > 0 ? kb.switchToPreviousLayout() : kb.switchToNextLayout()
    }
    Indicator {
        visible: status.bat !== null
        key: "bat"
        icon: status.batIcon
        level: status.bat ? status.bat[0] / 100 : 0
        label: status.bat ? status.bat[0] : ""
        tone: status.theme.colorful && level < 0.2 ? status.theme.alert : status.theme.ink
    }
    Rectangle { implicitWidth: 1; Layout.preferredHeight: 14; color: status.theme.rule }
    // Mismo marco que los indicadores: hora en Doto con los dos puntos latiendo y la fecha en dos líneas.
    Rectangle {
        id: clock
        readonly property bool open: status.section === "clock"
        readonly property color fg: open ? status.theme.bg : status.theme.ink
        implicitWidth: face.implicitWidth + 16
        implicitHeight: 24
        color: open ? status.theme.accent : clockArea.pressed ? status.theme.shade(0.3) : clockArea.containsMouse ? status.theme.shade(0.12) : "transparent"
        border.width: 1
        border.color: open ? status.theme.accent : clockArea.containsMouse ? status.theme.ink : status.theme.rule
        Row {
            id: face
            anchors.centerIn: parent
            spacing: 8
            Row {
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: [Qt.formatTime(status.now, "HH"), ":", Qt.formatTime(status.now, "mm")]
                    Text {
                        required property string modelData
                        required property int index
                        text: modelData
                        color: index === 1 && !clock.open ? status.theme.accent : clock.fg
                        opacity: index === 1 && status.now.getSeconds() % 2 ? 0.3 : 1
                        font.family: "Doto"
                        font.weight: Font.Black
                        font.pixelSize: 20
                        renderType: Text.CurveRendering
                    }
                }
            }
            Rectangle { implicitWidth: 1; implicitHeight: 14; anchors.verticalCenter: parent.verticalCenter; color: clock.open ? clock.fg : status.theme.rule }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: -2
                Txt { text: Qt.locale().toString(status.now, "dddd").replace(".", ""); color: clock.fg; font.pixelSize: 9 }
                Txt { text: Qt.formatDate(status.now, "dd") + " " + Qt.locale().toString(status.now, "MMM").replace(".", ""); color: clock.open ? clock.fg : status.theme.dim; font.pixelSize: 9 }
            }
        }
        MouseArea { id: clockArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: status.toggle("clock", clock) }
    }

    PlasmaCore.Dialog {
        visualParent: status.anchor
        location: Plasmoid.location
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        visible: status.section !== ""
        onVisibleChanged: {
            if (visible) {
                requestActivate()
            } else if (status.section) {
                status.closed = status.section
                status.closedAt = Date.now()
                status.section = ""
            }
        }

        mainItem: Rectangle {
            width: 320
            height: body.implicitHeight + 24
            color: status.theme.bg
            border.color: status.theme.shade(0.6)
            border.width: 1
            focus: true
            Keys.onEscapePressed: status.section = ""

            Column {
                id: body
                x: 12; y: 12
                width: parent.width - 24
                Item {
                    width: parent.width
                    height: 58
                    Column {
                        x: 4
                        Txt { text: status.header[0]; color: status.theme.dim; font.pixelSize: 10 }
                        Text {
                            text: status.header[1]
                            color: status.theme.ink
                            font.family: "Doto"
                            font.weight: Font.Black
                            font.pixelSize: 28
                            renderType: Text.CurveRendering
                        }
                    }
                    PixelIcon {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        y: 8
                        px: 3
                        name: status.header[2]
                        level: status.header[3]
                        color: status.theme.accent
                    }
                }
                Rectangle { width: parent.width; height: 1; color: status.theme.rule }

                // ---------- calendario ----------
                Column {
                    id: calendar
                    visible: status.section === "clock"
                    width: parent.width
                    topPadding: 8
                    spacing: 6
                    readonly property date first: new Date(status.now.getFullYear(), status.now.getMonth() + status.monthOffset, 1)
                    RowLayout {
                        width: parent.width
                        Txt { Layout.fillWidth: true; text: Qt.locale().toString(calendar.first, "MMMM yyyy"); font.pixelSize: 13 }
                        Repeater {
                            model: [["‹", -1], ["hoy", 0], ["›", 1]]
                            Rectangle {
                                id: nav
                                required property var modelData
                                implicitWidth: navText.implicitWidth + 14; implicitHeight: 18
                                color: navArea.containsMouse ? status.theme.ink : status.theme.chip
                                Txt { id: navText; anchors.centerIn: parent; text: nav.modelData[0]; color: status.theme.bg; font.pixelSize: 10 }
                                MouseArea { id: navArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: status.monthOffset = nav.modelData[1] ? status.monthOffset + nav.modelData[1] : 0 }
                            }
                        }
                    }
                    Grid {
                        columns: 7
                        Repeater {
                            model: ["L", "M", "X", "J", "V", "S", "D"]
                            Txt { required property string modelData; width: calendar.width / 7; height: 20; horizontalAlignment: Text.AlignHCenter; text: modelData; color: status.theme.dim }
                        }
                        Repeater {
                            model: 42
                            Rectangle {
                                id: day
                                required property int index
                                readonly property int n: index - (calendar.first.getDay() + 6) % 7 + 1
                                readonly property bool inMonth: n > 0 && n <= new Date(calendar.first.getFullYear(), calendar.first.getMonth() + 1, 0).getDate()
                                readonly property bool today: inMonth && status.monthOffset === 0 && n === status.now.getDate()
                                width: calendar.width / 7; height: 22
                                color: today ? status.theme.accent : "transparent"
                                Txt { anchors.centerIn: parent; text: day.inMonth ? day.n : ""; color: day.today ? status.theme.bg : day.index % 7 > 4 ? status.theme.dim : status.theme.ink }
                            }
                        }
                    }
                }

                Item { width: 1; height: 4 }

                // ---------- portapapeles ----------
                ListView {
                    id: clips
                    visible: status.section === "clip"
                    width: parent.width
                    height: visible ? Math.min(contentHeight, 340) : 0
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    model: visible ? history : null
                    delegate: Rectangle {
                        id: item
                        required property int index
                        required property var model
                        readonly property bool image: model.type === 4
                        width: clips.width - 6
                        height: image ? 76 : 30
                        radius: 4
                        color: itemArea.pressed ? status.theme.shade(0.26) : itemArea.containsMouse ? status.theme.shade(0.12) : "transparent"
                        Rectangle { visible: itemArea.containsMouse; width: 3; height: parent.height - 8; y: 4; color: status.theme.accent }
                        Txt {
                            visible: !item.image
                            anchors { left: parent.left; right: mark.left; leftMargin: 12; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            text: String(item.model.display || "").slice(0, 200).replace(/\s+/g, " ").trim()
                            textFormat: Text.PlainText
                            font.capitalization: Font.MixedCase
                            color: item.index === 0 || itemArea.containsMouse ? status.theme.ink : status.theme.shade(0.75)
                        }
                        Rectangle {
                            visible: item.image
                            x: 12; y: 4; width: 120; height: 68
                            color: status.theme.shade(0.08)
                            border.width: 1; border.color: status.theme.rule
                            Image {
                                anchors.fill: parent; anchors.margins: 2
                                source: item.image ? item.model.decoration : ""
                                sourceSize.height: 128
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                        }
                        Txt {
                            visible: item.image
                            x: 144; anchors.verticalCenter: parent.verticalCenter
                            text: item.image ? "Imagen\n" + item.model.imageSize.width + " × " + item.model.imageSize.height : ""
                            color: status.theme.dim; font.pixelSize: 9; lineHeight: 1.4
                        }
                        // La primera entrada es lo que está copiado ahora.
                        Rectangle {
                            id: mark
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            width: 8; height: 8; radius: 4
                            color: item.index === 0 ? status.theme.accent : "transparent"
                            border.width: 1; border.color: item.index === 0 ? status.theme.accent : status.theme.dim
                        }
                        MouseArea {
                            id: itemArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: status.copy(item.model.uuid)
                        }
                    }
                    Rectangle {
                        visible: clips.visibleArea.heightRatio < 1
                        anchors.right: parent.right
                        y: clips.visibleArea.yPosition * clips.height
                        width: 3; height: clips.visibleArea.heightRatio * clips.height
                        color: status.theme.accent
                    }
                }

                Repeater {
                    model: status.entries.length
                    delegate: Item {
                        id: entry
                        required property int index
                        readonly property var modelData: status.entries[index] || ({})
                        readonly property bool waiting: status.pending === index
                        // Los interruptores y puntos cambian al pulsar, sin esperar al sistema.
                        readonly property bool lit: waiting ? (modelData.toggle ? !modelData.on : true) : !!modelData.on
                        readonly property bool hot: !!modelData.run && entryArea.containsMouse
                        width: body.width
                        height: modelData.sep ? 13 : modelData.title ? 26 : modelData.bar !== undefined ? 32 : 30
                        Rectangle { visible: !!entry.modelData.sep; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: status.theme.rule }
                        RowLayout {
                            visible: !!entry.modelData.title
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 4; leftMargin: 4 }
                            spacing: 8
                            Txt { text: entry.modelData.title || ""; color: status.theme.dim; font.pixelSize: 9 }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: status.theme.rule }
                        }
                        Rectangle {
                            visible: entry.hot
                            anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1
                            color: status.theme.shade(entryArea.pressed ? 0.16 : 0.09)
                            Rectangle { width: 2; height: parent.height; color: status.theme.ink }
                        }
                        RowLayout {
                            visible: entry.modelData.text !== undefined
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 8
                            Txt { Layout.fillWidth: true; text: entry.modelData.text || ""; color: entry.hot || entry.lit ? status.theme.ink : status.theme.shade(0.75); font.capitalization: Font.MixedCase }
                            Txt { text: entry.waiting && !entry.modelData.toggle ? "···" : entry.modelData.note || ""; color: status.theme.dim; font.pixelSize: 9 }
                            // Interruptor para lo que se enciende y apaga.
                            Rectangle {
                                visible: !!entry.modelData.toggle
                                implicitWidth: 28; implicitHeight: 14
                                radius: 7
                                color: entry.lit ? status.theme.accent : "transparent"
                                border.width: 1
                                border.color: entry.lit ? status.theme.accent : status.theme.dim
                                Rectangle {
                                    width: 8; height: 8; radius: 4; y: 3
                                    x: entry.lit ? 17 : 3
                                    Behavior on x { NumberAnimation { duration: 90 } }
                                    color: entry.lit ? status.theme.bg : status.theme.dim
                                }
                            }
                            // Punto para la opción elegida de una lista.
                            Rectangle {
                                visible: !entry.modelData.toggle && entry.modelData.on !== undefined
                                implicitWidth: 8; implicitHeight: 8; radius: 4
                                color: entry.lit ? status.theme.accent : "transparent"
                                border.width: 1
                                border.color: entry.lit ? status.theme.accent : status.theme.dim
                            }
                        }
                        MouseArea {
                            id: entryArea
                            anchors.fill: parent
                            enabled: !!entry.modelData.run
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (entry.modelData.on !== undefined || entry.modelData.note !== undefined)
                                    status.pending = entry.index
                                entry.modelData.run()
                            }
                        }
                        // Deslizador por bloques; sigue al ratón y aplica como mucho una orden cada 90 ms.
                        Item {
                            id: slider
                            visible: entry.modelData.bar !== undefined
                            property real dragged: -1
                            anchors.verticalCenter: parent.verticalCenter
                            x: 4; width: parent.width - 52; height: 14
                            readonly property real shown: dragged >= 0 ? dragged : Math.max(0, Math.min(1, entry.modelData.bar || 0))
                            function apply() { if (dragged >= 0) entry.modelData.set(dragged) }
                            Timer { id: throttle; interval: 90; onTriggered: slider.apply() }
                            // Mantiene el valor soltado hasta que el sistema lo confirma.
                            Timer { id: settle; interval: 1200; onTriggered: slider.dragged = -1 }
                            Row {
                                spacing: 3
                                Repeater {
                                    model: 24
                                    Rectangle {
                                        required property int index
                                        width: (slider.width - 23 * 3) / 24
                                        height: 14
                                        color: index < Math.round(slider.shown * 24) ? status.theme.accent : status.theme.shade(0.16)
                                    }
                                }
                            }
                            Txt { anchors.left: parent.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: Math.round(slider.shown * 100); color: status.theme.dim }
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                function at(m) { return Math.max(0, Math.min(1, (m.x - 6) / slider.width)) }
                                function move(m) { settle.stop(); slider.dragged = at(m); if (!throttle.running) throttle.start() }
                                onPressed: m => move(m)
                                onPositionChanged: m => move(m)
                                onReleased: { throttle.stop(); slider.apply(); settle.restart() }
                                onCanceled: slider.dragged = -1
                            }
                        }
                    }
                }
            }
        }
    }
}
