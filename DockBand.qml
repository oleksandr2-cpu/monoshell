pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// The dock row, ported from Ryoku's DockBand.qml: pinned launchers in user
// order first, then running-unpinned apps, one separator between the two runs,
// cursor-tracked magnification, hover name label, and drag-to-reorder pins.
Item {
    id: band

    required property var dock
    required property var theme
    required property string edge
    required property string screenName
    property real reservedDepth: 0

    readonly property bool horizontal: band.edge === "top" || band.edge === "bottom"

    // ── sizing + look knobs ──────────────────────────────────────────────────
    readonly property real baseSize: Math.max(28, Math.min(72, Number(band.dock.cfg("size", 44)))) + 2
    readonly property real iconSize: Math.max(18, baseSize - 16)
    readonly property real gap: Math.max(10, Math.round(baseSize * 0.35))
    readonly property real sepWidth: 15
    readonly property real radius: 12
    readonly property real maxScale: 1.4
    readonly property real reach: (baseSize + gap) * 1.9
    readonly property real step: baseSize + gap

    readonly property bool magnify: band.dock.cfg("magnify", true)
    readonly property bool animate: true
    readonly property bool shadow: band.dock.cfg("shadow", true)
    readonly property bool labels: band.dock.cfg("labels", true)
    readonly property string style: band.dock.cfg("style", "islands")

    // Hairline vocabulary derived from the active monoshell palette.
    readonly property color hairline: band.theme.line
    readonly property color rule: band.theme.rule
    readonly property color inkFaint: band.theme.inkFaint
    readonly property color bone: band.theme.bone
    readonly property color inkOnBone: band.theme.inkOnBone

    // ── the two runs ─────────────────────────────────────────────────────────
    readonly property var basePins: band.dock.pinnedOrStarter()
    property var workOrder: []
    readonly property var pins: band.dragging ? band.workOrder : band.basePins
    onBasePinsChanged: if (!band.dragging) band.workOrder = band.basePins.slice()

    readonly property var running: {
        const out = [], seen = {};
        const p = band.pins, cs = band.dock.clients;
        for (let i = 0; i < cs.length; ++i) {
            const cn = cs[i].className;
            if (cn && !seen[cn] && p.indexOf(cn) === -1) { seen[cn] = true; out.push(cn); }
        }
        return out;
    }
    readonly property bool sepShown: band.pins.length > 0 && band.running.length > 0

    // ── hover label room ─────────────────────────────────────────────────────
    readonly property real labelGap: 8
    readonly property real labelPad: 16
    readonly property real labelMaxWidth: 240
    function appLabel(cn) {
        return band.dock.appLabel(cn);
    }
    function labelWidthFor(name) {
        return Math.min(band.labelMaxWidth, Math.ceil(labelMetrics.advanceWidth(name)) + band.labelPad);
    }
    FontMetrics {
        id: labelMetrics
        font.family: band.theme.fontFamily
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }
    readonly property real labelRoom: {
        void labelMetrics.font;
        if (!band.labels) return 0;
        if (band.horizontal) return 22 + band.labelGap;
        let widest = 0;
        const names = band.basePins.concat(band.running);
        for (let i = 0; i < names.length; ++i)
            widest = Math.max(widest, band.labelWidthFor(band.appLabel(names[i])));
        return widest > 0 ? widest + band.labelGap : 0;
    }

    // ── geometry (along the band; cross axis is always baseSize) ──────────────
    function pinStart(i) { return i * band.step; }
    readonly property real afterPins: band.pins.length > 0 ? band.pins.length * band.step : 0
    readonly property real runBase: band.afterPins + (band.sepShown ? band.sepWidth + band.gap : 0)
    function runStart(j) { return band.runBase + j * band.step; }
    readonly property real afterRun: band.running.length > 0 ? band.runBase + band.running.length * band.step : band.runBase
    readonly property real totalSpan: {
        let e = 0;
        if (band.pins.length) e = Math.max(e, band.pins.length * band.step - band.gap);
        if (band.sepShown) e = Math.max(e, band.afterPins + band.sepWidth);
        if (band.running.length) e = Math.max(e, band.runBase + band.running.length * band.step - band.gap);
        return Math.max(1, e);
    }

    readonly property real runSpan: {
        let e = 0;
        if (band.pins.length) e = Math.max(e, band.pins.length * band.step - band.gap);
        if (band.sepShown) e = Math.max(e, band.afterPins + band.sepWidth);
        if (band.running.length) e = Math.max(e, band.runBase + band.running.length * band.step - band.gap);
        return Math.max(1, e);
    }
    readonly property real edgeReach: Math.max(0, band.reservedDepth - band.baseSize)

    implicitWidth: band.horizontal ? band.totalSpan : band.baseSize
    implicitHeight: band.horizontal ? band.baseSize : band.totalSpan

    // ── cursor tracking ──────────────────────────────────────────────────────
    property real cursorAlong: 0
    readonly property bool hovered: bandHover.hovered
    HoverHandler {
        id: bandHover
        onPointChanged: band.cursorAlong = band.horizontal ? point.position.x : point.position.y
    }

    // ── drag-to-reorder (pinned islands only) ─────────────────────────────────
    property int dragIndex: -1
    property string dragClass: ""
    property point dragScene: Qt.point(0, 0)
    readonly property bool dragging: band.dragIndex >= 0

    function beginDrag(pinIndex, className) {
        if (pinIndex < 0) return;
        band.workOrder = band.basePins.slice();
        band.dragClass = className;
        band.dragIndex = pinIndex;
    }
    function dragMove(scene) {
        band.dragScene = scene;
        if (band.dragIndex < 0) return;
        const lp = band.mapFromItem(null, scene.x, scene.y);
        const along = band.horizontal ? lp.x : lp.y;
        const cur = band.dragIndex;
        let best = cur, bd = Infinity;
        for (let i = 0; i < band.workOrder.length; ++i) {
            if (i === cur) continue;
            const d = Math.abs(along - (band.pinStart(i) + band.baseSize / 2));
            if (d < bd) { bd = d; best = i; }
        }
        if (best === cur) return;
        const nc = band.pinStart(best) + band.baseSize / 2;
        const crossed = best > cur ? (along >= nc) : (along <= nc);
        if (crossed) {
            const arr = band.workOrder.slice();
            const tmp = arr[cur]; arr[cur] = arr[best]; arr[best] = tmp;
            band.workOrder = arr;
            band.dragIndex = best;
        }
    }
    function endDrag() {
        if (band.dragIndex < 0) return;
        band.dock.setPinned(band.workOrder.slice());
        band.dragIndex = -1;
        band.dragClass = "";
    }

    // ── diffed models: create only genuinely new islands, slide the rest ───────
    ListModel { id: pinsModel }
    ListModel { id: runningModel }
    function syncModel(model, desired) {
        for (let i = model.count - 1; i >= 0; --i)
            if (desired.indexOf(model.get(i).className) === -1)
                model.remove(i);
        for (let j = 0; j < desired.length; ++j) {
            const cn = desired[j];
            let cur = -1;
            for (let k = 0; k < model.count; ++k)
                if (model.get(k).className === cn) { cur = k; break; }
            if (cur === -1)
                model.insert(j, { className: cn });
            else if (cur !== j)
                model.move(cur, j, 1);
        }
    }
    onPinsChanged: band.syncModel(pinsModel, band.pins)
    onRunningChanged: band.syncModel(runningModel, band.running)
    Component.onCompleted: {
        band.workOrder = band.basePins.slice();
        band.syncModel(pinsModel, band.pins);
        band.syncModel(runningModel, band.running);
    }

    // ── the shared hover label ────────────────────────────────────────────────
    readonly property var hoveredApp: {
        if (!bandHover.hovered || band.dragging) return null;
        let best = null, bd = 1e9;
        for (let i = 0; i < band.pins.length; ++i) {
            const c = band.pinStart(i) + band.baseSize / 2, d = Math.abs(c - band.cursorAlong);
            if (d < bd) { bd = d; best = { cn: band.pins[i], center: c }; }
        }
        for (let j = 0; j < band.running.length; ++j) {
            const c = band.runStart(j) + band.baseSize / 2, d = Math.abs(c - band.cursorAlong);
            if (d < bd) { bd = d; best = { cn: band.running[j], center: c }; }
        }
        return best;
    }
    readonly property string hoveredClass: band.hoveredApp ? band.hoveredApp.cn : ""
    property bool labelReady: false
    Timer { id: labelTimer; interval: 420; onTriggered: band.labelReady = true }
    onHoveredClassChanged: {
        if (band.labels && band.hoveredClass !== "")
            labelTimer.restart();
        else {
            labelTimer.stop();
            band.labelReady = false;
        }
    }

    DockBackdrop {
        band: band
        z: -1
    }

    // ── pinned run ───────────────────────────────────────────────────────────
    Repeater {
        model: pinsModel
        delegate: Item {
            id: pw
            required property int index
            required property string className
            readonly property bool beingDragged: band.dragging && band.dragIndex === pw.index

            property bool ready: false
            Component.onCompleted: pw.ready = true
            width: band.baseSize
            height: band.baseSize
            x: band.horizontal ? band.pinStart(pw.index) : 0
            y: band.horizontal ? 0 : band.pinStart(pw.index)
            Behavior on x { enabled: band.animate && pw.ready && !pw.beingDragged; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: band.animate && pw.ready && !pw.beingDragged; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            opacity: pw.beingDragged ? 0 : 1
            Behavior on opacity { enabled: band.animate; NumberAnimation { duration: 150 } }

            DockItem {
                anchors.fill: parent
                band: band
                alongCenter: band.pinStart(pw.index) + band.baseSize / 2
                pinIndex: pw.index
                className: pw.className
                ordinal: pw.index
            }
        }
    }

    // Gap mark / ruled divider between the pin and running runs.
    Rectangle {
        readonly property bool full: band.style === "rail" || band.style === "ledger"
        visible: band.sepShown
        width: band.horizontal ? (full ? 1 : 2) : (full ? band.baseSize : Math.round(band.baseSize * 0.5))
        height: band.horizontal ? (full ? band.baseSize : Math.round(band.baseSize * 0.5)) : (full ? 1 : 2)
        radius: full ? 0 : 1
        color: band.rule
        x: band.horizontal ? (band.afterPins + (band.sepWidth - width) / 2) : (band.baseSize - width) / 2
        y: band.horizontal ? (band.baseSize - height) / 2 : (band.afterPins + (band.sepWidth - height) / 2)
    }

    // ── running-unpinned run ──────────────────────────────────────────────────
    Repeater {
        model: runningModel
        delegate: Item {
            id: rw
            required property int index
            required property string className

            property bool ready: false
            Component.onCompleted: rw.ready = true
            width: band.baseSize
            height: band.baseSize
            x: band.horizontal ? band.runStart(rw.index) : 0
            y: band.horizontal ? 0 : band.runStart(rw.index)
            Behavior on x { enabled: band.animate && rw.ready; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: band.animate && rw.ready; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            DockItem {
                anchors.fill: parent
                band: band
                alongCenter: band.runStart(rw.index) + band.baseSize / 2
                pinIndex: -1
                className: rw.className
                ordinal: band.pins.length + rw.index
            }
        }
    }

    // ── the hover name label ──────────────────────────────────────────────────
    Rectangle {
        id: label
        visible: band.labels && band.hoveredApp !== null && band.labelReady
        readonly property string appName: band.hoveredApp ? band.appLabel(band.hoveredApp.cn) : ""
        readonly property real along: band.hoveredApp ? band.hoveredApp.center : 0
        readonly property real labelGap: band.labelGap
        width: labelText.width + band.labelPad
        height: 22
        radius: 6
        color: band.theme.surfaceContainerHigh
        border.width: 1
        border.color: band.hairline
        z: 200
        x: band.horizontal
            ? (label.along - width / 2)
            : (band.edge === "left" ? band.baseSize + label.labelGap : -(width + label.labelGap))
        y: band.horizontal
            ? (band.edge === "bottom" ? -(height + label.labelGap) : band.baseSize + label.labelGap)
            : (label.along - height / 2)
        Text {
            id: labelText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, band.labelMaxWidth - band.labelPad)
            elide: Text.ElideRight
            text: label.appName
            color: band.theme.onSurface
            font.family: band.theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }

    // ── drag ghost (follows the cursor while a pin is dragged) ────────────────
    Item {
        id: ghost
        visible: band.dragging
        z: 300
        width: band.baseSize
        height: band.baseSize
        readonly property point p: band.mapFromItem(null, band.dragScene.x, band.dragScene.y)
        x: ghost.p.x - width / 2
        y: ghost.p.y - height / 2
        scale: band.dragging ? 1.15 : 0.9
        Behavior on scale { enabled: band.animate; NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
        Image {
            anchors.centerIn: parent
            width: band.iconSize
            height: band.iconSize
            source: band.dragging ? band.dock.iconFor(band.dragClass) : ""
            sourceSize.width: Math.round(band.iconSize * 1.3)
            sourceSize.height: Math.round(band.iconSize * 1.3)
            smooth: true
            opacity: 0.9
        }
    }
}
