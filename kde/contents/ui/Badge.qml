import QtQuick

// The cut-out mark is readable even without colour.
Canvas {
    id: badge
    required property string condition
    property color tint: {
        switch (condition) {
            case "active":
            case "partial": return "#ff5366"
            case "clear": return "#24c998"
            case "unknown": return "#f8b449"
            default: return "#65acfa"
        }
    }
    onTintChanged: requestPaint()
    onConditionChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const edge = Math.min(width, height)
        ctx.translate((width - edge) / 2, (height - edge) / 2)
        ctx.scale(edge / 32, edge / 32)
        ctx.fillStyle = tint
        ctx.beginPath()
        ctx.moveTo(16, 1.2)
        ctx.lineTo(29, 6)
        ctx.lineTo(29, 13.5)
        ctx.bezierCurveTo(29, 21, 24.4, 27.3, 16, 31)
        ctx.bezierCurveTo(7.6, 27.3, 3, 21, 3, 13.5)
        ctx.lineTo(3, 6)
        ctx.closePath()
        ctx.fill()
        ctx.strokeStyle = "#101c2d"
        ctx.fillStyle = "#101c2d"
        ctx.lineWidth = 3.4
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.beginPath()
        if (condition === "clear") {
            ctx.moveTo(9.6, 15.8)
            ctx.lineTo(14, 20.1)
            ctx.lineTo(22.5, 11.1)
        } else if (condition === "active" || condition === "partial") {
            ctx.moveTo(16, 9)
            ctx.lineTo(16, 16)
        } else if (condition === "unknown") {
            ctx.moveTo(12, 11)
            ctx.bezierCurveTo(12, 6, 21, 6, 20, 11.3)
            ctx.bezierCurveTo(20, 14, 16, 14, 16, 16.5)
        } else if (condition === "setup") {
            ctx.moveTo(10, 15)
            ctx.lineTo(22, 15)
            ctx.moveTo(16, 9)
            ctx.lineTo(16, 21)
        } else {
            ctx.moveTo(16, 9)
            ctx.lineTo(16, 15)
            ctx.lineTo(20, 18)
        }
        ctx.stroke()
        if (condition === "active" || condition === "partial" || condition === "unknown") {
            ctx.beginPath()
            ctx.arc(16, 21.3, 2, 0, 2 * Math.PI)
            ctx.fill()
        }
    }
}
