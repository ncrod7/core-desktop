/*
    SPDX-FileCopyrightText: 2026 ncrod7

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls

Kirigami.FormLayout {
    id: root
    twinFormLayouts: parentLayout

    property alias cfg_TintColor: colorButton.color
    property int cfg_Glyphs: 0
    property real cfg_Zoom: 1.5
    property real cfg_DigitSize: 1.2
    property real cfg_Speed: 0.5
    property real cfg_Brightness: 0.75
    property real cfg_Glow: 0.5
    property real cfg_Persistence: 0.5
    property real cfg_Scanline: 0.5
    property real cfg_Glitch: 1
    property real cfg_Flicker: 1
    property real cfg_Noise: 1
    property real cfg_Curvature: 0.1
    property real cfg_Vignette: 0.25
    property real cfg_MouseStrength: 0.5
    property real cfg_MouseGlow: 0.6
    property bool cfg_MouseReact: true
    property int cfg_ClickEffect: 1
    property real cfg_Quality: 1

    readonly property var sliders: [
        { key: "Zoom", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Zoom:"), from: 0.5, to: 3.0, step: 0.05 },
        { key: "DigitSize", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Glyph size:"), from: 1.0, to: 2.0, step: 0.01 },
        { key: "Speed", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Speed:"), from: 0, to: 2.0, step: 0.01 },
        { key: "Brightness", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Brightness:"), from: 0.1, to: 1.5, step: 0.01 },
        { key: "Glow", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Phosphor glow:"), from: 0, to: 1.0, step: 0.01 },
        { key: "Persistence", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Phosphor trail:"), from: 0, to: 1.0, step: 0.01 },
        { key: "Scanline", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Scanlines:"), from: 0, to: 1.0, step: 0.01 },
        { key: "Glitch", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Glitch:"), from: 0, to: 2.0, step: 0.01 },
        { key: "Flicker", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Flicker:"), from: 0, to: 2.0, step: 0.01 },
        { key: "Noise", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Noise:"), from: 0, to: 2.0, step: 0.01 },
        { key: "Curvature", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "CRT curvature:"), from: 0, to: 0.5, step: 0.01 },
        { key: "Vignette", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Vignette:"), from: 0, to: 1.0, step: 0.01 },
        { key: "MouseStrength", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Pointer influence:"), from: 0, to: 2.0, step: 0.01 },
        { key: "MouseGlow", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Pointer glow:"), from: 0, to: 1.5, step: 0.01 },
        { key: "Quality", label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Render quality:"), from: 0.5, to: 1.0, step: 0.01 }
    ]

    KQuickControls.ColorButton {
        id: colorButton
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Phosphor tint:")
        dialogTitle: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Select Phosphor Tint")
    }

    QQC2.ComboBox {
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Glyphs:")
        model: [
            i18nd("plasma_wallpaper_org.nico.faultyterminal", "Blocks"),
            i18nd("plasma_wallpaper_org.nico.faultyterminal", "Dots")
        ]
        currentIndex: root.cfg_Glyphs
        onActivated: root.cfg_Glyphs = currentIndex
    }

    QQC2.ComboBox {
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Click effect:")
        model: [
            i18nd("plasma_wallpaper_org.nico.faultyterminal", "None"),
            i18nd("plasma_wallpaper_org.nico.faultyterminal", "Glitch"),
            i18nd("plasma_wallpaper_org.nico.faultyterminal", "Degauss")
        ]
        currentIndex: root.cfg_ClickEffect
        onActivated: root.cfg_ClickEffect = currentIndex
    }

    QQC2.CheckBox {
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.nico.faultyterminal", "Interaction:")
        text: i18nd("plasma_wallpaper_org.nico.faultyterminal", "React to the mouse pointer")
        checked: root.cfg_MouseReact
        onToggled: root.cfg_MouseReact = checked
    }

    Repeater {
        model: root.sliders

        delegate: QQC2.Slider {
            id: slider
            required property var modelData

            Kirigami.FormData.label: modelData.label
            from: modelData.from
            to: modelData.to
            stepSize: modelData.step
            value: root["cfg_" + modelData.key]
            onMoved: root["cfg_" + modelData.key] = value
            QQC2.ToolTip.text: Math.round(value * 100) / 100
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
