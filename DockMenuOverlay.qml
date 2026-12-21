pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

// Full-screen overlay that renders the dock's right-click context menu and
// dismisses on an outside click. Ported from Ryoku's DockMenuOverlay.qml.
PanelWindow {
    id: overlay

    required property var dock
    required property var theme

    readonly property string screenName: overlay.screen ? overlay.screen.name : ""
    readonly property bool shown: overlay.dock.menuOpen
        && (overlay.dock.menuScreen === "" || overlay.dock.menuScreen === overlay.screenName)
    readonly property bool horizontalEdge: overlay.dock.menuEdge === "top" || overlay.dock.menuEdge === "bottom"

    color: "transparent"
    visible: overlay.shown
    WlrLayershell.namespace: "monoshell-dock-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // Outside click dismisses.
    MouseArea {
        id: dismiss
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: overlay.dock.closeMenu()
    }

    DockMenu {
        id: ctxMenu
        dock: overlay.dock
        theme: overlay.theme
        readonly property real gap: 8
        readonly property point ic: dismiss.mapFromGlobal(overlay.dock.menuGx, overlay.dock.menuGy)
        readonly property real edgeOff: overlay.dock.menuEdgeClear + gap
        x: overlay.horizontalEdge
            ? Math.max(gap, Math.min(overlay.width - width - gap, ic.x - width / 2))
            : (overlay.dock.menuEdge === "left" ? edgeOff : (overlay.width - edgeOff - width))
        y: overlay.horizontalEdge
            ? (overlay.dock.menuEdge === "top" ? edgeOff : (overlay.height - edgeOff - height))
            : Math.max(gap, Math.min(overlay.height - height - gap, ic.y - height / 2))
    }
}
