import QtQuick

// A scrolling bar graph, newest sample on the right, one pixel per sample,
// coloured bottom to top. max 0 scales to the peak shown.
Canvas {
    id: graph
    property var values: []
    property real max: 0
    property bool logScale: true
    property color from: Theme.blue
    property color to: Theme.purple

    onValuesChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const n = Math.min(values.length, Math.floor(width));
        let m = max;
        if (m <= 0)
            for (let i = 1; i <= n; i++) m = Math.max(m, values[values.length - i]);
        if (n === 0 || m <= 0) return;
        const grad = ctx.createLinearGradient(0, height, 0, 0);
        grad.addColorStop(0, from);
        grad.addColorStop(1, to);
        ctx.fillStyle = grad;
        const scale = v => logScale ? Math.log(1 + v) / Math.log(1 + m) : v / m;
        for (let i = 1; i <= n; i++) {
            const h = Math.max(0, Math.min(1, scale(values[values.length - i]))) * height;
            if (h > 0) ctx.fillRect(width - i, height - h, 1, h);
        }
    }
}
