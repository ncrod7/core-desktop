import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.plasma.plasma5support as P5
import "../ui"

// Misma estética que Core Dashboard: negro, mono en mayúsculas, chips grises y reglas finas.
QQC2.ApplicationWindow {
    id: root
    title: "Core Settings"
    width: 1040
    height: 680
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
        const cmd = "'" + ctl + "' " + args + " 2>&1";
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

    Component.onCompleted: reload()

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
                spacing: 40

                // ===== MÓDULOS =====
                ColumnLayout {
                    Layout.preferredWidth: 400
                    Layout.maximumWidth: 400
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
                            implicitHeight: 52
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
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: form.implicitHeight
                        clip: true
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

                        GridLayout {
                            id: form
                            width: parent.width
                            columns: 2
                            columnSpacing: 20
                            rowSpacing: 14

                            Label {
                                visible: root.items.length === 0
                                text: "Este módulo no tiene ajustes"
                                color: root.dim
                            }

                            Repeater {
                                model: root.items
                                delegate: Label {
                                    required property var modelData
                                    required property int index
                                    Layout.row: index
                                    Layout.column: 0
                                    Layout.preferredWidth: 200
                                    Layout.alignment: Qt.AlignTop
                                    text: modelData.label
                                    color: root.dim
                                    font.pixelSize: 11
                                }
                            }
                            Repeater {
                                model: root.items
                                delegate: Loader {
                                    id: row
                                    required property var modelData
                                    required property int index
                                    Layout.row: index
                                    Layout.column: 1
                                    Layout.fillWidth: ["choice", "text"].includes(modelData.type)
                                    Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                    enabled: busy === 0
                                    sourceComponent: ({ color: colorField, bool: boolField, number: numberField, folder: folderField, font: fontField, choice: choiceField })[modelData.type] || textField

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
                                                    folderDialog.onPicked = v => root.save(row.modelData.key, v);
                                                    folderDialog.open();
                                                }
                                            }
                                        }
                                    }
                                    Component {
                                        id: choiceField
                                        Flow {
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
