pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

// Monoshell dock surface, ported from Ryoku's DockSurface.qml.
// One edge-strip surface on the edge opposite the bar; always auto-hides and
// reveals from its screen-edge peek strip, while hovered, dragging pins, or
// while its context menu is open. The input mask covers only the band and the
// peek strip, so the magnify/label headroom stays click-through.
PanelWindow {
    id: dock

    required property var service
    required property var theme
    property bool enabled: true

    readonly property string edge: service.resolvedEdge()
    readonly property bool horizontal: dock.edge === "top" || dock.edge === "bottom"
    readonly property string screenName: dock.screen ? dock.screen.name : ""

    // ── sizing ────────────────────────────────────────────────────────────────
    readonly property bool autohide: true
    readonly property real configuredEdgeGap: Math.max(-24, Math.min(64, Number(service.cfg("edgeGap", 0))))
    readonly property real edgeGap: Math.max(0, 8 + dock.configuredEdgeGap)
    readonly property real peek: 3
    readonly property real depth: band.baseSize
    readonly property real headroom: 22 + band.labelRoom

    // Headroom for magnified icons and the hover label (inside the surface,
    // never past the screen edge). The geometry stays stable so the peek strip
    // is always mapped.
    readonly property real extent: dock.depth + dock.edgeGap + dock.headroom

    color: "transparent"
    visible: dock.enabled && service.cfg("enabled", true)
    WlrLayershell.namespace: "monoshell-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0

    anchors {
        left: dock.horizontal || dock.edge === "left"
        right: dock.horizontal || dock.edge === "right"
        top: !dock.horizontal || dock.edge === "top"
        bottom: !dock.horizontal || dock.edge === "bottom"
    }
    implicitHeight: dock.horizontal ? dock.extent : 0
    implicitWidth: dock.horizontal ? 0 : dock.extent

    // ── reveal state ──────────────────────────────────────────────────────────
    readonly property bool pointerInside: band.hovered || peekHover.hovered
    readonly property bool menuHere: service.menuOpen
        && (service.menuScreen === "" || service.menuScreen === dock.screenName)
    readonly property bool revealed: dock.enabled && (dock.pointerInside || band.dragging || dock.menuHere)

    // Perp offset of the band's resting outer corner, and the hide slide.
    readonly property real slideDist: dock.depth + dock.edgeGap - dock.peek
    readonly property real perpRest: (dock.edge === "bottom" || dock.edge === "right") ? dock.headroom : dock.edgeGap
    readonly property int perpSign: (dock.edge === "bottom" || dock.edge === "right") ? 1 : -1
    property real perpSlide: dock.revealed ? 0 : dock.perpSign * dock.slideDist
    Behavior on perpSlide {
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }
    readonly property real perpPos: dock.perpRest + dock.perpSlide

    Item {
        id: frameLayer
        anchors.fill: parent

        DockBand {
            id: band
            dock: dock.service
            theme: dock.theme
            edge: dock.edge
            screenName: dock.screenName
            reservedDepth: dock.depth + dock.edgeGap

            x: dock.horizontal ? Math.round((frameLayer.width - band.implicitWidth) / 2) : dock.perpPos
            y: dock.horizontal ? dock.perpPos : Math.round((frameLayer.height - band.implicitHeight) / 2)
            opacity: dock.revealed ? 1 : 0

            Behavior on x {
                enabled: dock.horizontal
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                enabled: !dock.horizontal
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }
        }

        // Thin always-masked strip pinned to the screen edge, so the hidden
        // dock can be revealed by moving the pointer there.
        Item {
            id: peekStrip
            x: dock.horizontal ? band.x : (dock.edge === "left" ? 0 : frameLayer.width - dock.edgeGap)
            y: dock.horizontal ? (dock.edge === "top" ? 0 : frameLayer.height - dock.edgeGap) : band.y
            width: dock.horizontal ? band.width : dock.edgeGap
            height: dock.horizontal ? dock.edgeGap : band.height
            HoverHandler { id: peekHover }
        }
    }

    // Input mask = band rect ∪ peek strip. Empty margins and the headroom for
    // magnified icons/labels stay click-through.
    readonly property rect bandInputRect: Qt.rect(band.x, band.y, band.width, band.height)
    readonly property rect peekInputRect: Qt.rect(peekStrip.x, peekStrip.y, peekStrip.width, peekStrip.height)
    mask: Region {
        Region {
            x: Math.round(dock.bandInputRect.x)
            y: Math.round(dock.bandInputRect.y)
            width: Math.round(dock.bandInputRect.width)
            height: Math.round(dock.bandInputRect.height)
        }
        Region {
            x: Math.round(dock.peekInputRect.x)
            y: Math.round(dock.peekInputRect.y)
            width: Math.round(dock.peekInputRect.width)
            height: Math.round(dock.peekInputRect.height)
        }
    }
}
