import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5

Kirigami.ApplicationWindow {
    id: root
    title: "Core Settings"
    width: Kirigami.Units.gridUnit * 30
    height: Kirigami.Units.gridUnit * 26

    readonly property string ctl: Qt.resolvedUrl("../core-ctl").toString().replace("file://", "")
    property var modules: []
    property string accent: ""
    property int busy: 0
    property string lastLog: ""

    function sh(args, onDone) {
        const cmd = "'" + ctl + "' " + args + " 2>&1";
        runner.callbacks[cmd] = onDone || function () {};
        busy++;
        runner.connectSource(cmd);
    }

    function reload() {
        sh("list", out => {
            modules = out.trim().split("\n").map(l => {
                const f = l.split("\t");
                return { name: f[0], on: f[1] === "on", desc: f[2] };
            });
        });
        sh("accent", out => accent = out.trim());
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
            if (data["exit code"] !== 0) lastLog = data.stdout;
            if (cb) cb(data.stdout);
        }
    }

    ColorDialog {
        id: colorDialog
        selectedColor: accent || Kirigami.Theme.highlightColor
        onAccepted: sh("accent '" + selectedColor.toString().slice(0, 7) + "'", () => reload())
    }

    Component.onCompleted: reload()

    pageStack.initialPage: Kirigami.ScrollablePage {
        title: "Core Desktop"
        actions: [
            Kirigami.Action {
                text: "Volver a aplicar"
                icon.name: "view-refresh"
                enabled: busy === 0
                onTriggered: sh("apply", () => reload())
            },
            Kirigami.Action {
                text: "Guardar mi escritorio"
                icon.name: "document-save"
                tooltip: "Copia tu configuración actual al tema (core-ctl capture)"
                enabled: busy === 0
                onTriggered: sh("capture", out => root.showPassiveNotification("Escritorio guardado en el tema"))
            }
        ]

        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: lastLog !== ""
                type: Kirigami.MessageType.Error
                text: lastLog
                showCloseButton: true
                onVisibleChanged: if (!visible) lastLog = ""
            }

            Kirigami.FormLayout {
                Layout.fillWidth: true

                Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Módulos" }

                Repeater {
                    model: modules
                    delegate: QQC2.Switch {
                        required property var modelData
                        Kirigami.FormData.label: modelData.name + ":"
                        text: modelData.desc
                        checked: modelData.on
                        enabled: busy === 0
                        onToggled: sh((checked ? "enable " : "disable ") + modelData.name, () => reload())
                    }
                }

                Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Color" }

                RowLayout {
                    Kirigami.FormData.label: "Acento:"
                    Rectangle {
                        implicitWidth: Kirigami.Units.gridUnit * 2
                        implicitHeight: Kirigami.Units.gridUnit
                        radius: Kirigami.Units.cornerRadius
                        color: accent || Kirigami.Theme.highlightColor
                        border.color: Kirigami.Theme.textColor
                    }
                    QQC2.Button {
                        text: "Elegir…"
                        enabled: busy === 0
                        onClicked: colorDialog.open()
                    }
                }
            }

            QQC2.BusyIndicator {
                Layout.alignment: Qt.AlignHCenter
                running: busy > 0
                visible: running
            }
        }
    }
}
