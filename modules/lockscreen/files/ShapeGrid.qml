import QtQuick

// Port mínimo de React Bits ShapeGrid (shape=square, direction=diagonal)
Canvas {
    id: grid
    property real cellSize: 40
    property real lineWidth: 1
    property real speed: 0.5
    property real radius: 1.5
    property real trail: 0.6
    property real fillOpacity: 0.15
    property color lineColor: "#2a2a2a"
    property color hoverColor: "#ffffff"
    property point pointer: Qt.point(0, 0)
    property bool active: false

    property real offX: 0
    property real offY: 0
    property var lit: ({})

    function smoothstep(a, b, v) {
        const t = Math.min(Math.max((v - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    FrameAnimation {
        running: true
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            grid.offX -= Math.SQRT1_2 * grid.speed * 60 * dt
            grid.offY += Math.SQRT1_2 * grid.speed * 60 * dt

            const decay = Math.exp(-dt / grid.trail)
            const next = {}
            for (const k in grid.lit) {
                const v = grid.lit[k] * decay
                if (v >= 0.004) next[k] = v
            }
            if (grid.active) {
                const wx = grid.pointer.x + grid.offX
                const wy = grid.pointer.y + grid.offY
                const reach = grid.radius * grid.cellSize
                const hi = Math.floor(wx / grid.cellSize)
                const hj = Math.floor(wy / grid.cellSize)
                const span = Math.ceil(grid.radius) + 2
                for (let i = hi - span; i <= hi + span; i++) {
                    for (let j = hj - span; j <= hj + span; j++) {
                        const d = Math.hypot((i + 0.5) * grid.cellSize - wx, (j + 0.5) * grid.cellSize - wy)
                        let v = grid.smoothstep(reach, reach * 0.15, d)
                        if (i === hi && j === hj) v = 1
                        const key = i + "," + j
                        if (v > 0.004 && v > (next[key] || 0)) next[key] = v
                    }
                }
            }
            grid.lit = next
            grid.requestPaint()
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        const s = cellSize
        ctx.clearRect(0, 0, width, height)
        ctx.lineWidth = lineWidth
        ctx.strokeStyle = lineColor
        ctx.beginPath()
        const x0 = -((offX % s) + s) % s
        const y0 = -((offY % s) + s) % s
        for (let x = x0; x <= width + s; x += s) { ctx.moveTo(x, 0); ctx.lineTo(x, height) }
        for (let y = y0; y <= height + s; y += s) { ctx.moveTo(0, y); ctx.lineTo(width, y) }
        ctx.stroke()

        ctx.strokeStyle = hoverColor
        ctx.fillStyle = hoverColor
        for (const k in lit) {
            const p = k.split(",")
            const x = Number(p[0]) * s - offX
            const y = Number(p[1]) * s - offY
            ctx.globalAlpha = lit[k] * fillOpacity
            ctx.fillRect(x, y, s, s)
            ctx.globalAlpha = lit[k] * 0.85
            ctx.strokeRect(x, y, s, s)
        }
        ctx.globalAlpha = 1
    }
}
