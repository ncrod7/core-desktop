/*
 * Faulty Terminal for Plasma
 *
 * A port of the React Bits "Faulty Terminal" background (DavidHDev / react-bits)
 * to a Plasma wallpaper plugin, so it can also be used on the lock screen.
 *
 * Original: https://www.reactbits.dev/c/backgrounds/faulty-terminal
 *
 * The original runs two WebGL programs with a multi render target feedback
 * buffer. Qt Quick's ShaderEffect has no MRT/texelFetch, so the cell pass writes
 * two tiny textures (three ring levels + level/heat each) and phosphor
 * persistence is approximated by evaluating the pattern at a few past instants.
 */

import QtQuick
import QtQuick.Window

Item {
    id: root

    // ---- public settings -------------------------------------------------
    property color tint: "#15c3a7"
    property int glyphs: 0               // 0 = blocks, 1 = dots
    property real zoom: 1.5
    property real digitSize: 1.2
    property real speed: 0.5
    property real brightness: 0.75
    property real glow: 0.5
    property real persistence: 0.5
    property real scanline: 0.5
    property real glitch: 1
    property real flicker: 1
    property real noiseAmp: 1
    property real curvature: 0.1
    property real vignette: 0.25
    property real mouseStrength: 0.5
    property real mouseGlow: 0.6
    property bool mouseReact: true
    property int clickEffect: 1          // 0 = none, 1 = glitch, 2 = degauss
    property bool pageLoadAnimation: true
    property real quality: 1
    property bool paused: false

    // ---- geometry --------------------------------------------------------
    readonly property real columns: Math.min(1, (height > 0 ? width / height : 1) / 1.5)
    readonly property real gridX: 15 * 2 * columns
    readonly property real gridY: 15
    readonly property real stepTime: 0.11

    readonly property real cellOriginX: {
        const reach = 1 + Math.max(0, curvature) * 2;
        const margin = 0.06 * Math.max(1, Math.abs(glitch)) * Math.max(1, Math.abs(flicker)) + 0.2;
        return Math.floor((0.5 - 0.5 * reach) * zoom * gridX - margin * gridX) - 2;
    }
    readonly property real cellOriginY: {
        const reach = 1 + Math.max(0, curvature) * 2;
        const margin = 0.06 * Math.max(1, Math.abs(glitch)) * Math.max(1, Math.abs(flicker)) + 0.2;
        return Math.floor((0.5 - 0.5 * reach) * zoom * gridY - margin * gridY) - 2;
    }
    readonly property int cellCountX: {
        const reach = 1 + Math.max(0, curvature) * 2;
        const margin = 0.06 * Math.max(1, Math.abs(glitch)) * Math.max(1, Math.abs(flicker)) + 0.2;
        const x1 = Math.floor((0.5 + 0.5 * reach) * zoom * gridX + margin * gridX) + 2;
        return Math.max(4, x1 - cellOriginX + 1);
    }
    readonly property int cellCountY: {
        const reach = 1 + Math.max(0, curvature) * 2;
        const margin = 0.06 * Math.max(1, Math.abs(glitch)) * Math.max(1, Math.abs(flicker)) + 0.2;
        const y1 = Math.floor((0.5 + 0.5 * reach) * zoom * gridY + margin * gridY) + 2;
        return Math.max(4, y1 - cellOriginY + 1);
    }

    // ---- animation state -------------------------------------------------
    property real iTime: Math.random() * 100 * speed
    property real clock: 0
    property real introProgress: 0
    property real hover: 0
    property real pointerX: 0.5
    property real pointerY: 0.5
    property bool mouseInside: false
    property real smoothX: 0.5
    property real smoothY: 0.5
    property real lastSample: 0
    property vector4d click0: Qt.vector4d(0, 0, -100, 0)
    property vector4d click1: Qt.vector4d(0, 0, -100, 0)
    property vector4d click2: Qt.vector4d(0, 0, -100, 0)
    property vector4d click3: Qt.vector4d(0, 0, -100, 0)
    property int clickIndex: 0

    property real m0x: 0.5
    property real m0y: 0.5
    property real m1x: 0.5
    property real m1y: 0.5
    property real m2x: 0.5
    property real m2y: 0.5
    property real m3x: 0.5
    property real m3y: 0.5
    property real m4x: 0.5
    property real m4y: 0.5
    property real m5x: 0.5
    property real m5y: 0.5

    readonly property real decay: Math.exp(-stepTime / (0.08 + persistence * 1.4))
    readonly property real clickSeconds: clickEffect === 2 ? 1.6 : 0.7

    onPageLoadAnimationChanged: if (pageLoadAnimation) { introProgress = 0 } else { introProgress = 1 }
    Component.onCompleted: introProgress = pageLoadAnimation ? 0 : 1

    // ---- input -----------------------------------------------------------
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onEntered: root.mouseInside = true
        onExited: root.mouseInside = false
        onPositionChanged: (mouse) => {
            root.pointerX = mouse.x / Math.max(1, root.width);
            root.pointerY = 1 - mouse.y / Math.max(1, root.height);
            root.mouseInside = true;
        }
        onPressed: (mouse) => {
            if (root.clickEffect === 0) return;
            root.clickIndex = (root.clickIndex + 1) % 4;
            const v = Qt.vector4d(mouse.x / Math.max(1, root.width),
                                  1 - mouse.y / Math.max(1, root.height),
                                  root.clock, 1);
            if (root.clickIndex === 0) root.click0 = v;
            else if (root.clickIndex === 1) root.click1 = v;
            else if (root.clickIndex === 2) root.click2 = v;
            else root.click3 = v;
        }
    }

    FrameAnimation {
        id: ticker
        running: !root.paused && root.visible && root.width > 1 && root.height > 1
        onTriggered: {
            const dt = Math.min(Math.max(ticker.smoothFrameTime, 0.001), 0.05);

            root.clock += dt;
            root.iTime += dt * root.speed;

            if (root.introProgress < 1) {
                root.introProgress = Math.min(1, root.introProgress + dt / 2);
            }

            const target = root.mouseInside ? 1 : 0;
            root.hover += (target - root.hover) * (1 - Math.exp(-dt / 0.35));

            const tx = root.mouseInside ? root.pointerX : 0.5;
            const ty = root.mouseInside ? root.pointerY : 0.5;
            const follow = 1 - Math.exp(-dt / (root.mouseInside ? 0.19988 : 0.6));
            root.smoothX += (tx - root.smoothX) * follow;
            root.smoothY += (ty - root.smoothY) * follow;

            if (root.clock - root.lastSample >= root.stepTime) {
                root.lastSample = root.clock;
                root.m5x = root.m4x; root.m5y = root.m4y;
                root.m4x = root.m3x; root.m4y = root.m3y;
                root.m3x = root.m2x; root.m3y = root.m2y;
                root.m2x = root.m1x; root.m2y = root.m1y;
                root.m1x = root.m0x; root.m1y = root.m0y;
                root.m0x = root.smoothX; root.m0y = root.smoothY;
            }
        }
    }

    // ---- render ----------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    ShaderEffectSource {
        id: cellsA
        sourceItem: passA
        live: true
        hideSource: true
        smooth: false
        mipmap: false
        wrapMode: ShaderEffectSource.ClampToEdge
    }

    ShaderEffectSource {
        id: cellsB
        sourceItem: passB
        live: true
        hideSource: true
        smooth: false
        mipmap: false
        wrapMode: ShaderEffectSource.ClampToEdge
    }

    ShaderEffect {
        id: passA
        width: root.cellCountX
        height: root.cellCountY
        fragmentShader: "shaders/cells.frag.qsb"
        vertexShader: "shaders/cells.vert.qsb"

        property int uPass: 0
        property vector2d uCellCount: Qt.vector2d(root.cellCountX, root.cellCountY)
        property vector2d uGrid: Qt.vector2d(root.gridX, root.gridY)
        property vector2d uOrigin: Qt.vector2d(root.cellOriginX, root.cellOriginY)
        property real uScale: root.zoom
        property real uTime: root.iTime
        property real uStepTime: root.stepTime
        property real uDecay: root.decay
        property real uNoiseAmp: root.noiseAmp
        property real uMouseStrength: root.mouseStrength
        property real uHover: root.hover
        property real uIntro: root.introProgress
        property real uUseMouse: root.mouseReact ? 1 : 0
        property real uUseIntro: root.pageLoadAnimation ? 1 : 0
        property vector2d uM0: Qt.vector2d(root.m0x, root.m0y)
        property vector2d uM1: Qt.vector2d(root.m1x, root.m1y)
        property vector2d uM2: Qt.vector2d(root.m2x, root.m2y)
        property vector2d uM3: Qt.vector2d(root.m3x, root.m3y)
        property vector2d uM4: Qt.vector2d(root.m4x, root.m4y)
        property vector2d uM5: Qt.vector2d(root.m5x, root.m5y)
    }

    ShaderEffect {
        id: passB
        width: root.cellCountX
        height: root.cellCountY
        fragmentShader: "shaders/cells.frag.qsb"
        vertexShader: "shaders/cells.vert.qsb"

        property int uPass: 1
        property vector2d uCellCount: Qt.vector2d(root.cellCountX, root.cellCountY)
        property vector2d uGrid: Qt.vector2d(root.gridX, root.gridY)
        property vector2d uOrigin: Qt.vector2d(root.cellOriginX, root.cellOriginY)
        property real uScale: root.zoom
        property real uTime: root.iTime
        property real uStepTime: root.stepTime
        property real uDecay: root.decay
        property real uNoiseAmp: root.noiseAmp
        property real uMouseStrength: root.mouseStrength
        property real uHover: root.hover
        property real uIntro: root.introProgress
        property real uUseMouse: root.mouseReact ? 1 : 0
        property real uUseIntro: root.pageLoadAnimation ? 1 : 0
        property vector2d uM0: Qt.vector2d(root.m0x, root.m0y)
        property vector2d uM1: Qt.vector2d(root.m1x, root.m1y)
        property vector2d uM2: Qt.vector2d(root.m2x, root.m2y)
        property vector2d uM3: Qt.vector2d(root.m3x, root.m3y)
        property vector2d uM4: Qt.vector2d(root.m4x, root.m4y)
        property vector2d uM5: Qt.vector2d(root.m5x, root.m5y)
    }

    ShaderEffect {
        id: mainPass
        width: Math.max(1, root.width * root.quality)
        height: Math.max(1, root.height * root.quality)
        transformOrigin: Item.TopLeft
        scale: 1 / Math.max(0.05, root.quality)
        fragmentShader: "shaders/main.frag.qsb"
        vertexShader: "shaders/main.vert.qsb"

        property real uTime: root.iTime
        property real uClock: root.clock
        property real uScale: root.zoom
        property vector2d uGrid: Qt.vector2d(root.gridX, root.gridY)
        property real uDigitSize: root.digitSize
        property real uScanline: root.scanline
        property real uGlitch: root.glitch
        property real uFlicker: root.flicker
        property real uCA: 0
        property real uDither: 0
        property real uCurvature: root.curvature
        property vector3d uTint: Qt.vector3d(root.tint.r, root.tint.g, root.tint.b)
        property real uBrightness: root.brightness
        property real uGlow: root.glow
        property real uMouseGlow: root.mouseGlow
        property real uVignette: root.vignette
        property int uGlyphs: root.glyphs
        property real uAspect: root.width / Math.max(1, root.height)
        property vector2d uTexel: Qt.vector2d(1 / Math.max(1, root.width * Screen.devicePixelRatio),
                                              1 / Math.max(1, root.height * Screen.devicePixelRatio))
        property vector2d uCellCount: Qt.vector2d(root.cellCountX, root.cellCountY)
        property vector2d uOrigin: Qt.vector2d(root.cellOriginX, root.cellOriginY)
        property ShaderEffectSource uCellsA: cellsA
        property ShaderEffectSource uCellsB: cellsB
        property vector4d uClick0: root.click0
        property vector4d uClick1: root.click1
        property vector4d uClick2: root.click2
        property vector4d uClick3: root.click3
        property int uClickMode: root.clickEffect
        property real uClickSeconds: root.clickSeconds
    }
}
