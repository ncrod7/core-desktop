/*
    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2025 Thomas Duckworth <tduck@filotimoproject.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root

    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software

    // Estilos: puntos (dos puntos dibujados), simple (":") y apilado (horas encima de minutos).
    Grid {
        id: timeRow
        Layout.alignment: Qt.AlignHCenter
        readonly property var parts: Qt.formatTime(timeSource.dateTime, Qt.locale(), "HH:mm").split(":")
        columns: config.clockStyle === "apilado" ? 1 : 3
        horizontalItemAlignment: Grid.AlignHCenter
        component DotText: PlasmaComponents3.Label {
            textFormat: Text.PlainText
            font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 7.2 * config.clockScale)
            color: config.clockColor
            font.family: config.clockFont
            // Doto en su peso máximo da los cuadrados del reloj del HUD; en normal son puntos finos.
            font.weight: config.clockFont === "Doto" ? Font.Black : Font.Normal
            font.letterSpacing: 2.0
            font.features: { "tnum": 1 }
            renderType: Text.NativeRendering
        }
        DotText { id: hh; text: timeRow.parts[0] }
        Item {
            visible: config.clockStyle === "puntos"
            width: hh.font.pixelSize > 0 ? hh.font.pixelSize * 0.35 : hh.height * 0.35
            height: hh.height
            DotText { text: "\u02d9"; anchors.horizontalCenter: parent.horizontalCenter; y: hh.height * 0.145 }
            DotText { text: "\u02d9"; anchors.horizontalCenter: parent.horizontalCenter; y: hh.height * 0.30 }
        }
        DotText { visible: config.clockStyle === "simple"; text: ":" }
        DotText { text: timeRow.parts[1] }
    }
    PlasmaComponents3.Label {
        visible: config.showDate
        color: config.clockColor
        text: Qt.formatDate(timeSource.dateTime, Qt.locale(), Locale.LongFormat)
        textFormat: Text.PlainText
        style: root.softwareRendering ? Text.Outline : Text.Normal
        styleColor: root.softwareRendering ? Kirigami.Theme.backgroundColor : "transparent" //no outline, doesn't matter
        font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 2.4)
        renderType: Text.NativeRendering // looks better than QtTextRendering at large sizes, while CurveRendering suffers from jagged diagonals with some fonts (QTBUG-146898)
        Layout.alignment: Qt.AlignHCenter
    }

    PlasmaClock.Clock {
        id: timeSource
        trackSeconds: false
    }
}
