import QtQuick
import QtQuick.Controls as QQC2

// Barra de desplazamiento fina y blanca (la del esquema), en vez de la gris de Qt.
QQC2.ScrollBar {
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
    contentItem: Rectangle {
        implicitWidth: 4
        color: Theme.ink
        opacity: bar.pressed || bar.hovered ? 1 : 0.75
    }
    background: Rectangle { color: Theme.shade(0.13) }
}
