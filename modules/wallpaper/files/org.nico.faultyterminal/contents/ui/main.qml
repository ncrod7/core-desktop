/*
    SPDX-FileCopyrightText: 2026 ncrod7

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    readonly property bool isPreview: root.pluginName === "org.kde.image.preview"

    onOpenUrlRequested: (url) => {}

    Component.onCompleted: {
        root.loading = true;
    }

    // Plasma waits for this before hiding the splash screen
    Timer {
        interval: 600
        running: true
        onTriggered: root.loading = false
    }

    FaultyTerminal {
        id: terminal

        anchors.fill: parent

        tint: root.configuration.TintColor
        glyphs: root.configuration.Glyphs
        zoom: root.configuration.Zoom
        digitSize: root.configuration.DigitSize
        speed: root.configuration.Speed
        brightness: root.configuration.Brightness
        glow: root.configuration.Glow
        persistence: root.configuration.Persistence
        scanline: root.configuration.Scanline
        glitch: root.configuration.Glitch
        flicker: root.configuration.Flicker
        noiseAmp: root.configuration.Noise
        curvature: root.configuration.Curvature
        vignette: root.configuration.Vignette
        mouseStrength: root.configuration.MouseStrength
        mouseGlow: root.configuration.MouseGlow
        mouseReact: root.configuration.MouseReact
        clickEffect: root.configuration.ClickEffect
        quality: root.configuration.Quality

        // no mouse interaction while editing the desktop
        enabled: !root.isPreview
    }
}
