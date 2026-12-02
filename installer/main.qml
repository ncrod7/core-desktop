import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import "../ui"

// Asistente de instalación con la estética de Core Settings. No instala nada: devuelve la
// elección a install.sh por la salida ("CORE:..."), y este instala en la terminal, donde
// pacman puede pedir la contraseña.
QQC2.ApplicationWindow {
    id: root
    title: "Core Desktop"
    width: 1040
    height: 680
    visible: true
    color: Theme.bg

    property var modules: []
    property string accent: ""
    property string city: "Madrid"
    property string vault: ""
    readonly property bool hasWidgets: modules.some(m => m.name === "widgets" && m.on)
    readonly property bool anyOn: modules.some(m => m.on)

    // Argumentos de install.sh: "@vault\t<ruta>" y una línea "<módulo>\t<descripción>\t<on|off>" por módulo.
    Component.onCompleted: {
        const mods = [];
        for (const s of Qt.application.arguments) {
            if (s.startsWith("@vault\t")) { vault = s.slice(7); continue; }
            const f = s.split("\t");
            if (f.length === 3 && /^[a-z]+$/.test(f[0])) mods.push({ name: f[0], desc: f[1], on: f[2] === "on" });
        }
        modules = mods;
    }

    function toggle(i) {
        const m = modules.slice();
        m[i] = Object.assign({}, m[i], { on: !m[i].on });
        modules = m;
    }

    function install() {
        for (const m of modules) if (m.on) console.log("CORE:mod:" + m.name);
        if (accent) console.log("CORE:accent:" + accent);
        if (hasWidgets) {
            console.log("CORE:city:" + city.trim());
            console.log("CORE:vault:" + vault.trim());
        }
        console.log("CORE:done");
        Qt.quit();
    }

    ColorDialog {
        id: colorDialog
        onAccepted: root.accent = selectedColor.toString().slice(0, 7)
    }

    FolderDialog {
        id: folderDialog
        onAccepted: root.vault = decodeURIComponent(selectedFolder.toString().replace("file://", ""))
    }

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
                    text: "Core desktop"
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
                    text: "Instalador"
                    color: Theme.dim
                    font.pixelSize: 11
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
                    Tag { text: "Mod // qué instalar" }
                    Repeater {
                        model: root.modules
                        delegate: Rectangle {
                            id: modRow
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 52
                            color: "transparent"
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggle(modRow.index)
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
                                        color: Theme.dim
                                        font.pixelSize: 10
                                    }
                                }
                                Chip {
                                    text: modRow.modelData.on ? "On" : "Off"
                                    active: modRow.modelData.on
                                    onClicked: root.toggle(modRow.index)
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: Theme.rule }

                // ===== OPCIONES =====
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14
                    Tag { text: "Set // opciones" }

                    GridLayout {
                        columns: 2
                        columnSpacing: 20
                        rowSpacing: 16

                        Label { text: "Color de acento"; color: Theme.dim; font.pixelSize: 11; Layout.preferredWidth: 160 }
                        RowLayout {
                            spacing: 10
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 18
                                color: root.accent || "transparent"
                                border.color: Theme.dim
                            }
                            Label { text: root.accent || "Del tema"; font.pixelSize: 11 }
                            Chip {
                                text: "Elegir"
                                onClicked: { colorDialog.selectedColor = root.accent || "#15c3a7"; colorDialog.open(); }
                            }
                            Chip { text: "Del tema"; visible: root.accent !== ""; onClicked: root.accent = "" }
                        }

                        Label { text: "Ciudad del tiempo"; visible: root.hasWidgets; color: Theme.dim; font.pixelSize: 11 }
                        Field {
                            visible: root.hasWidgets
                            text: root.city
                            onTextChanged: root.city = text
                        }

                        Label { text: "Bóveda de Obsidian"; visible: root.hasWidgets; color: Theme.dim; font.pixelSize: 11 }
                        RowLayout {
                            visible: root.hasWidgets
                            spacing: 10
                            Field {
                                implicitWidth: 360
                                text: root.vault
                                onTextChanged: root.vault = text
                            }
                            Chip { text: "Elegir"; onClicked: folderDialog.open() }
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: root.hasWidgets
                        text: "La bóveda es opcional: déjala vacía si no usas Obsidian."
                        color: Theme.dim
                        font.pixelSize: 10
                        font.capitalization: Font.MixedCase
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            Rule {}

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Chip { text: "Instalar"; enabled: root.anyOn; onClicked: root.install() }
                Chip { text: "Cancelar"; onClicked: Qt.quit() }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: "Los paquetes se instalan en la terminal y pueden pedir tu contraseña"
                    color: Theme.dim
                    font.pixelSize: 10
                    font.capitalization: Font.MixedCase
                }
            }
        }
    }
}
