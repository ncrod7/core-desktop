import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5

Kirigami.ApplicationWindow {
    id: root
    title: "Core Settings"
    width: Kirigami.Units.gridUnit * 38
    height: Kirigami.Units.gridUnit * 26

    readonly property string ctl: Qt.resolvedUrl("../core-ctl").toString().replace("file://", "")
    property var modules: []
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

    function q(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'"; }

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

    Component {
        id: settingsPage
        Kirigami.ScrollablePage {
            id: page
            required property string module
            property var items: []
            title: "Ajustes de " + module

            function load() {
                sh("settings " + module, out => {
                    items = out.trim() ? out.trim().split("\n").map(l => {
                        const f = l.split("\t");
                        const t = f[1].split(":");
                        return { key: f[0], type: t[0], min: +t[1], max: +t[2], step: +t[3], options: (t[1] || "").split(","), label: f[2], value: f[3] || "" };
                    }) : [];
                });
            }
            function save(key, value) {
                sh("set " + module + " " + q(key) + " " + q(value), () => load());
            }
            Component.onCompleted: load()

            Kirigami.FormLayout {
                Kirigami.PlaceholderMessage {
                    visible: page.items.length === 0
                    text: "Este módulo no tiene ajustes"
                }
                Repeater {
                    model: page.items
                    delegate: Loader {
                        id: row
                        required property var modelData
                        Kirigami.FormData.label: modelData.label + ":"
                        enabled: busy === 0
                        sourceComponent: ({ color: colorField, bool: boolField, number: numberField, folder: folderField, font: fontField, choice: choiceField })[modelData.type] || textField

                        Component {
                            id: colorField
                            RowLayout {
                                Rectangle {
                                    implicitWidth: Kirigami.Units.gridUnit * 2
                                    implicitHeight: Kirigami.Units.gridUnit
                                    radius: Kirigami.Units.cornerRadius
                                    color: row.modelData.value || Kirigami.Theme.highlightColor
                                    border.color: Kirigami.Theme.textColor
                                }
                                QQC2.Button {
                                    text: "Elegir…"
                                    onClicked: {
                                        colorDialog.selectedColor = row.modelData.value || Kirigami.Theme.highlightColor;
                                        colorDialog.onPicked = v => page.save(row.modelData.key, v);
                                        colorDialog.open();
                                    }
                                }
                            }
                        }
                        Component {
                            id: boolField
                            QQC2.Switch {
                                checked: row.modelData.value === "true"
                                onToggled: page.save(row.modelData.key, checked)
                            }
                        }
                        Component {
                            id: numberField
                            RowLayout {
                                QQC2.Slider {
                                    id: slider
                                    from: row.modelData.min
                                    to: row.modelData.max
                                    stepSize: row.modelData.step
                                    snapMode: QQC2.Slider.SnapAlways
                                    value: +row.modelData.value
                                    onPressedChanged: if (!pressed) page.save(row.modelData.key, label.text)
                                }
                                QQC2.Label {
                                    id: label
                                    // Tantos decimales como el paso.
                                    text: slider.value.toFixed((String(row.modelData.step).split(".")[1] || "").length)
                                }
                            }
                        }
                        Component {
                            id: folderField
                            RowLayout {
                                QQC2.Label { text: row.modelData.value || "(sin elegir)" }
                                QQC2.Button {
                                    text: "Elegir…"
                                    onClicked: {
                                        folderDialog.onPicked = v => page.save(row.modelData.key, v);
                                        folderDialog.open();
                                    }
                                }
                            }
                        }
                        Component {
                            id: fontField
                            QQC2.ComboBox {
                                model: Qt.fontFamilies()
                                currentIndex: model.indexOf(row.modelData.value)
                                onActivated: page.save(row.modelData.key, currentText)
                            }
                        }
                        Component {
                            id: choiceField
                            QQC2.ComboBox {
                                model: row.modelData.options
                                currentIndex: model.indexOf(row.modelData.value)
                                onActivated: page.save(row.modelData.key, currentText)
                            }
                        }
                        Component {
                            id: textField
                            QQC2.TextField {
                                text: row.modelData.value
                                onAccepted: page.save(row.modelData.key, text)
                            }
                        }
                    }
                }
            }
        }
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
                    delegate: RowLayout {
                        required property var modelData
                        Kirigami.FormData.label: modelData.name + ":"
                        QQC2.Switch {
                            text: modelData.desc
                            checked: modelData.on
                            enabled: busy === 0
                            onToggled: sh((checked ? "enable " : "disable ") + modelData.name, () => reload())
                        }
                        QQC2.ToolButton {
                            icon.name: "configure"
                            text: "Ajustes"
                            display: QQC2.AbstractButton.IconOnly
                            QQC2.ToolTip.text: text
                            QQC2.ToolTip.visible: hovered
                            onClicked: pageStack.push(settingsPage, { module: modelData.name })
                        }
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
