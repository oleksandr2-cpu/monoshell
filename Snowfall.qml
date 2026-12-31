import QtQuick

// Lightweight falling-snowflake overlay used by seasonal themes.
Item {
    id: root

    property bool active: true
    property color flakeColor: "#fff5ec"
    property int flakeCount: 0 // 0 = automatic based on surface size
    property real elapsed: 0
    property var flakes: []

    readonly property int maxFlakes: 160
    readonly property bool windowVisible: Window.window ? Window.window.visible : true

    function rebuild() {
        const w = Math.max(1, width);
        const h = Math.max(1, height);
        const autoCount = Math.min(90, Math.max(4, Math.round((w + h) / 55)));
        const count = flakeCount > 0 ? Math.min(maxFlakes, flakeCount) : autoCount;
        const out = [];
        let seed = 0x9e3779b9;
        function rnd() {
            seed = (seed * 1664525 + 1013904223) >>> 0;
            return seed / 4294967296;
        }
        for (let i = 0; i < count; ++i) {
            out.push({
                x: rnd(),
                phase: rnd(),
                period: 4.5 + rnd() * 5.5,
                size: 2.8 + rnd() * 3.8,
                drift: (rnd() - 0.5) * 0.12,
                sway: 6 + rnd() * 12,
                swaySpeed: 0.8 + rnd() * 1.4,
                alpha: 0.35 + rnd() * 0.55,
                rot: rnd() * Math.PI / 3,
                spin: (rnd() - 0.5) * 0.9
            });
        }
        flakes = out;
        canvas.requestPaint();
    }

    onWidthChanged: rebuild()
    onHeightChanged: rebuild()
    onFlakeCountChanged: rebuild()
    Component.onCompleted: rebuild()
    onActiveChanged: canvas.requestPaint()

    Timer {
        interval: 50
        repeat: true
        running: root.visible && root.active && root.windowVisible
        onTriggered: {
            root.elapsed += interval / 1000;
            canvas.requestPaint();
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            const w = canvas.width;
            const h = canvas.height;
            ctx.clearRect(0, 0, w, h);
            if (!root.active || root.flakes.length === 0)
                return;

            const t0 = root.elapsed;
            ctx.lineCap = "round";
            for (let i = 0; i < root.flakes.length; ++i) {
                const f = root.flakes[i];
                const t = ((t0 / f.period) + f.phase) % 1;
                const y = t * (h + f.size * 4) - f.size * 2;
                let x = f.x * w + f.drift * w * t
                    + Math.sin(t0 * f.swaySpeed + f.phase * 6.283) * f.sway;
                x = ((x % w) + w) % w;

                const r = f.size;
                ctx.save();
                ctx.globalAlpha = f.alpha;
                ctx.strokeStyle = root.flakeColor;
                ctx.lineWidth = Math.max(0.8, r * 0.14);
                ctx.translate(x, y);
                ctx.rotate(f.rot + t0 * f.spin);
                ctx.beginPath();
                for (let arm = 0; arm < 6; ++arm) {
                    ctx.moveTo(0, 0);
                    ctx.lineTo(0, -r);
                    if (r > 4.2) {
                        ctx.moveTo(0, -r * 0.55);
                        ctx.lineTo(-r * 0.28, -r * 0.80);
                        ctx.moveTo(0, -r * 0.55);
                        ctx.lineTo(r * 0.28, -r * 0.80);
                    }
                    ctx.rotate(Math.PI / 3);
                }
                ctx.stroke();
                ctx.restore();
            }
        }
    }
}
