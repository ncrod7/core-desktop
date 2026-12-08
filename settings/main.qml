import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasma5support as P5
import org.kde.kirigami as Kirigami
import "../ui"

// Misma estética que Core Dashboard: negro, mono en mayúsculas, chips grises y reglas finas.
QQC2.ApplicationWindow {
    id: root
    title: "Core Settings"
    width: Math.min(1400, Screen.desktopAvailableWidth - 80)
    height: Math.min(920, Screen.desktopAvailableHeight - 80)
    minimumWidth: 960
    minimumHeight: 620
    visible: true
    color: Theme.bg

    readonly property string mono: Theme.mono
    readonly property color ink: Theme.ink
    readonly property color dim: Theme.dim
    readonly property color rule: Theme.rule
    readonly property color chip: Theme.chip

    readonly property string ctl: Qt.resolvedUrl("../core-ctl").toString().replace("file://", "")
    property var modules: []
    property string current: ""
    property var items: []
    property int busy: 0
    property string lastLog: ""
    property date now: new Date()

    function sh(args, onDone) {
        exec("'" + ctl + "' " + args + " 2>&1", onDone);
    }
    function exec(cmd, onDone) {
        runner.callbacks[cmd] = onDone || function () {};
        busy++;
        runner.connectSource(cmd);
    }

    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'"; }

    function reload() {
        sh("list", out => {
            modules = out.trim().split("\n").map(l => {
                const f = l.split("\t");
                return { name: f[0], on: f[1] === "on", desc: f[2] };
            });
            if (!current && modules.length) open(modules[0].name);
        });
    }

    function open(m) {
        current = m;
        sh("settings " + m, out => {
            items = out.trim() ? out.trim().split("\n").map(l => {
                const f = l.split("\t");
                const t = f[1].split(":");
                return { key: f[0], type: t[0], min: +t[1], max: +t[2], step: +t[3], options: (t[1] || "").split(","), label: f[2], value: f[3] || "" };
            }) : [];
        });
    }

    // Los ajustes «Grupo · Nombre» se juntan por grupo; los interruptores van al final, en dos columnas.
    readonly property var groups: {
        const out = [], byName = {};
        for (const it of items) {
            const p = it.label.split(" · ");
            const g = p.length > 1 ? p[0] : "General";
            if (!byName[g]) out.push(byName[g] = { title: g, rows: [] });
            byName[g].rows.push(Object.assign({}, it, { label: p[p.length - 1] }));
        }
        // sort() de QML no conserva el orden entre iguales.
        out.forEach(g => g.rows = g.rows.filter(r => r.type !== "bool").concat(g.rows.filter(r => r.type === "bool")));
        return out;
    }

    function save(key, value) {
        sh("set " + current + " " + q(key) + " " + q(value), () => open(current));
    }

    P5.DataSource {
        id: runner
        engine: "executable"
        property var callbacks: ({})
        onNewData: (source, data) => {
            const cb = callbacks[source];
            delete callbacks[source];
            disconnectSource(source);
            busy--;
            if (data["exit code"] !== 0) lastLog = data.stdout.trim();
            if (cb) cb(data.stdout);
        }
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    ColorDialog {
        id: colorDialog
        property var onPicked
        onAccepted: onPicked(selectedColor.toString().slice(0, 7))
    }

    FolderDialog {
        id: folderDialog
        property var onPicked
        onAccepted: onPicked(decodeURIComponent(selectedFolder.toString().replace("file://", "")))
    }

    FileDialog {
        id: fileDialog
        property var onPicked
        nameFilters: ["Imágenes (*.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp)"]
        onAccepted: onPicked(decodeURIComponent(selectedFile.toString().replace("file://", "")))
    }

    // Apps instaladas para el ajuste de tipo apps (lo mismo que lista el lanzador de Core Bar).
    property var apps: []
    Component.onCompleted: {
        reload();
        exec("sh " + q(Qt.resolvedUrl("../modules/widgets/files/plasmoids/org.nico.corebar/contents/code/apps.sh").toString().replace("file://", "")), out => {
            apps = out.split("\n").filter(l => l).map(l => {
                const f = l.split("\t");
                return { name: f[0], icon: f[2] || "", url: "applications:" + (f[3] || "").replace(/^.*\//, "") };
            });
        });
    }
    // Nombre e icono de un lanzador de Plasma; los preferred:// son los del sistema.
    function appOf(url) {
        const pref = { "preferred://browser": ["Navegador", "internet-web-browser"], "preferred://filemanager": ["Archivos", "system-file-manager"] }[url];
        if (pref) return { name: pref[0], icon: pref[1], url: url };
        return apps.find(a => a.url === url) || { name: url.replace(/^applications:|\.desktop$/g, ""), icon: "application-x-executable", url: url };
    }

    // Barra como las del Dashboard, arrastrable, con el valor redondeado al paso.
    component Slider: RowLayout {
        id: sl
        property real from: 0
        property real to: 1
        property real step: 0.1
        property real value: 0
        signal moved(string v)
        readonly property int decimals: (String(step).split(".")[1] || "").length
        spacing: 14
        Rectangle {
            id: track
            Layout.preferredWidth: 180
            implicitHeight: 7
            color: "transparent"
            border.color: root.dim
            border.width: 1
            Rectangle {
                width: parent.width * (sl.value - sl.from) / (sl.to - sl.from)
                height: parent.height
                color: root.ink
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                function pick(x) {
                    const r = Math.max(0, Math.min(1, x / track.width));
                    sl.value = Math.round((sl.from + r * (sl.to - sl.from)) / sl.step) * sl.step;
                }
                onPressed: mouse => pick(mouse.x)
                onPositionChanged: mouse => pick(mouse.x)
                onReleased: sl.moved(sl.value.toFixed(sl.decimals))
            }
        }
        Label { text: sl.value.toFixed(sl.decimals); font.pixelSize: 11 }
    }

    // Un ajuste: nombre a la izquierda y su control a la derecha.
    component SettingRow: Rectangle {
        id: row
        required property var modelData
        readonly property bool toggle: modelData.type === "bool"
        Layout.fillWidth: true
        Layout.columnSpan: toggle ? 1 : 2
        Layout.preferredWidth: 100
        implicitHeight: Math.max(44, control.implicitHeight + 20)
        color: Theme.shade(0.04)
        border.color: Theme.shade(0.16)
        radius: 6

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
            spacing: 16
            Label {
                Layout.fillWidth: row.toggle
                Layout.preferredWidth: row.toggle ? 100 : 224
                text: row.modelData.label
                wrapMode: Text.WordWrap
                font.pixelSize: 11
            }
            Loader {
                id: control
                readonly property bool stretches: ["choice", "text", "apps"].includes(row.modelData.type)
                Layout.fillWidth: stretches
                Layout.alignment: Qt.AlignVCenter | Qt.AlignLeft
                enabled: root.busy === 0
                sourceComponent: ({ color: colorField, bool: boolField, number: numberField, folder: folderField, file: folderField, font: fontField, choice: choiceField, apps: appsField })[row.modelData.type] || textField
            }
            Item { visible: !row.toggle && !control.stretches; Layout.fillWidth: true }
        }

            Component {
                id: colorField
                RowLayout {
                    spacing: 10
                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 18
                        color: row.modelData.value || "transparent"
                        border.color: root.dim
                    }
                    Label { text: row.modelData.value || "—"; font.pixelSize: 11 }
                    Chip {
                        text: "Elegir"
                        onClicked: {
                            colorDialog.selectedColor = row.modelData.value || "#ffffff";
                            colorDialog.onPicked = v => root.save(row.modelData.key, v);
                            colorDialog.open();
                        }
                    }
                }
            }
            Component {
                id: boolField
                RowLayout {
                    spacing: 6
                    Chip { text: "On"; active: row.modelData.value === "true"; onClicked: root.save(row.modelData.key, "true") }
                    Chip { text: "Off"; active: row.modelData.value !== "true"; onClicked: root.save(row.modelData.key, "false") }
                }
            }
            Component {
                id: numberField
                Slider {
                    from: row.modelData.min
                    to: row.modelData.max
                    step: row.modelData.step
                    value: +row.modelData.value
                    onMoved: v => root.save(row.modelData.key, v)
                }
            }
            Component {
                id: folderField
                RowLayout {
                    spacing: 10
                    Label { Layout.maximumWidth: 300; text: row.modelData.value || "Sin elegir"; font.capitalization: Font.MixedCase; font.pixelSize: 11 }
                    Chip {
                        text: "Elegir"
                        onClicked: {
                            const d = row.modelData.type === "file" ? fileDialog : folderDialog;
                            d.onPicked = v => root.save(row.modelData.key, v);
                            d.open();
                        }
                    }
                    Chip {
                        visible: row.modelData.type === "file" && row.modelData.value !== ""
                        text: "Quitar"
                        onClicked: root.save(row.modelData.key, "")
                    }
                }
            }
            Component {
                id: choiceField
                Loader {
                    sourceComponent: row.modelData.options.length > 8 ? choiceList : choiceChips
                }
            }
            Component {
                id: choiceList
                Select {
                    model: row.modelData.options
                    value: row.modelData.value
                    onActivated: v => root.save(row.modelData.key, v)
                }
            }
            Component {
                id: choiceChips
                Flow {
                    width: row.width - 270
                    spacing: 6
                    Repeater {
                        model: row.modelData.options
                        delegate: Chip {
                            required property string modelData
                            text: modelData
                            active: modelData === row.modelData.value
                            onClicked: root.save(row.modelData.key, modelData)
                        }
                    }
                }
            }
            // Lista ordenada de apps: cada una se quita con su ×, se adelanta con ‹ y se añaden desde el desplegable.
            Component {
                id: appsField
                Flow {
                    id: appsFlow
                    readonly property var list: row.modelData.value ? row.modelData.value.split(",") : []
                    function store(l) { root.save(row.modelData.key, l.join(",")); }
                    width: row.width - 270
                    spacing: 6
                    Repeater {
                        model: appsFlow.list.length
                        delegate: Rectangle {
                            id: pin
                            required property int index
                            readonly property var app: root.appOf(appsFlow.list[index])
                            implicitWidth: pinRow.implicitWidth + 12
                            implicitHeight: 24
                            color: Theme.chip
                            Row {
                                id: pinRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    visible: pin.index > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "‹"
                                    color: Theme.bg
                                    font.pixelSize: 14
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { const l = appsFlow.list.slice(); l.splice(pin.index - 1, 0, l.splice(pin.index, 1)[0]); appsFlow.store(l); }
                                    }
                                }
                                Kirigami.Icon { anchors.verticalCenter: parent.verticalCenter; source: pin.app.icon; width: 16; height: 16 }
                                Label { anchors.verticalCenter: parent.verticalCenter; text: pin.app.name; color: Theme.bg; font.pixelSize: 10 }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "×"
                                    color: Theme.bg
                                    font.pixelSize: 14
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { const l = appsFlow.list.slice(); l.splice(pin.index, 1); appsFlow.store(l); }
                                    }
                                }
                            }
                        }
                    }
                    Select {
                        implicitWidth: 220
                        implicitHeight: 24
                        model: root.apps.filter(a => appsFlow.list.indexOf(a.url) < 0).map(a => a.name)
                        placeholder: "+ Añadir app"
                        onActivated: v => appsFlow.store(appsFlow.list.concat([root.apps.find(a => a.name === v).url]))
                    }
                }
            }
            Component {
                id: fontField
                RowLayout {
                    spacing: 10
                    Select {
                        model: Qt.fontFamilies()
                        value: row.modelData.value
                        fontPreview: true
                        onActivated: v => root.save(row.modelData.key, v)
                    }
                    Text {
                        text: "Aa 12:34"
                        color: root.ink
                        font.family: row.modelData.value
                        font.weight: row.modelData.value === "Doto" ? Font.Black : Font.Normal
                        font.pixelSize: 16
                    }
                }
            }
            Component {
                id: textField
                Field {
                    text: row.modelData.value
                    onAccepted: root.save(row.modelData.key, text)
                }
            }
    }

    // ---------- layout ----------
    Rectangle {
        anchors.fill: parent
        anchors.margins: 10
        color: Theme.bg
        radius: 16
        border.color: Theme.shade(0.6)
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 32
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "Core settings"
                    font.family: "Doto"
                    font.weight: Font.Black
                    font.pixelSize: 56
                    font.letterSpacing: 2
                    renderType: Text.CurveRendering
                }
                Item { Layout.fillWidth: true }
                Label {
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 8
                    text: Qt.formatTime(root.now, "HH:mm:ss")
                    font.family: "Doto"
                    font.weight: Font.Black
                    font.pixelSize: 28
                    font.letterSpacing: 3
                    renderType: Text.CurveRendering
                }
            }

            Rule {}

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 28

                // ===== MÓDULOS =====
                ColumnLayout {
                    Layout.preferredWidth: 340
                    Layout.maximumWidth: 340
                    Layout.fillHeight: true
                    spacing: 10
                    Tag { text: "Mod // " + modules.length }
                    Repeater {
                        model: modules
                        delegate: Rectangle {
                            id: modRow
                            required property var modelData
                            readonly property bool selected: modelData.name === root.current
                            Layout.fillWidth: true
                            implicitHeight: 66
                            radius: 6
                            color: selected ? Theme.shade(0.09) : "transparent"
                            border.color: selected ? root.dim : "transparent"
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.open(modRow.modelData.name)
                            }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 12
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Label { text: modRow.modelData.name; font.pixelSize: 14 }
                                    Label {
                                        Layout.fillWidth: true
                                        text: modRow.modelData.desc
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        color: root.dim
                                        font.pixelSize: 10
                                    }
                                }
                                Chip {
                                    text: modRow.modelData.on ? "On" : "Off"
                                    active: modRow.modelData.on
                                    enabled: busy === 0
                                    onClicked: sh((modRow.modelData.on ? "disable " : "enable ") + modRow.modelData.name, () => reload())
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: root.rule }

                // ===== AJUSTES =====
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10
                    Tag { text: "Set // " + root.current }

                    Flickable {
                        id: scroller
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: form.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        QQC2.ScrollBar.vertical: Scroll {}

                        ColumnLayout {
                            id: form
                            width: scroller.width - 14
                            spacing: 22

                            Label {
                                visible: root.items.length === 0
                                text: "Este módulo no tiene ajustes"
                                color: root.dim
                            }

                            Repeater {
                                model: root.groups
                                delegate: ColumnLayout {
                                    id: group
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8
                                    RowLayout {
                                        spacing: 10
                                        Label { text: group.modelData.title; font.pixelSize: 13 }
                                        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.rule }
                                    }
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: 8
                                        rowSpacing: 8
                                        Repeater {
                                            model: group.modelData.rows
                                            delegate: SettingRow {}
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rule {}

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Chip { text: "Volver a aplicar"; enabled: busy === 0; onClicked: sh("apply", () => reload()) }
                Chip { text: "Guardar mi escritorio"; enabled: busy === 0; onClicked: sh("capture") }
                Chip {
                    readonly property bool coreOn: root.modules.some(m => m.on)
                    property bool confirm: false
                    text: !coreOn ? "Volver a Core" : confirm ? "¿Seguro? Pulsa otra vez" : "Salir de Core"
                    enabled: busy === 0
                    onClicked: {
                        if (!coreOn) return sh("on", () => reload());
                        if (!confirm) { confirm = true; confirmTimer.restart(); return; }
                        confirm = false;
                        sh("off", () => reload());
                    }
                    Timer { id: confirmTimer; interval: 4000; onTriggered: parent.confirm = false }
                }
                Label {
                    Layout.fillWidth: true
                    text: lastLog
                    color: "#ff6b6b"
                    font.pixelSize: 10
                    font.capitalization: Font.MixedCase
                    MouseArea { anchors.fill: parent; onClicked: lastLog = "" }
                }
                Label { text: busy > 0 ? "Aplicando…" : "Listo"; color: root.dim; font.pixelSize: 10 }
            }
        }
    }
}
