pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// Right-click context menu for a dock item, ported from Ryoku's DockMenu.qml
// and themed with the active monoshell palette.
Item {
    id: menu

    required property var dock
    required property var theme

    readonly property bool pinned: menu.dock.menuPinned
    readonly property int count: menu.dock.menuCount

    readonly property var rows: {
        const t = menu.theme.t || {};
        const r = [];
        r.push({
            key: "open",
            label: menu.count > 0 ? (t.dockNewWindow || "New window") : (t.dockOpen || "Open")
        });
        r.push({
            key: "pin",
            label: menu.pinned ? (t.dockUnpin || "Unpin") : (t.dockPin || "Pin")
        });
        if (menu.count > 0)
            r.push({ key: "close", label: t.dockClose || "Close" });
        return r;
    }

    function close() { menu.dock.closeMenu(); }
    function act(key) {
        if (key === "open") menu.dock.menuActOpen();
        else if (key === "pin") menu.dock.menuActPin();
        else menu.dock.menuActClose();
    }

    implicitWidth: 196
    implicitHeight: card.height

    GradientSurface {
        id: card
        width: parent.width
        height: col.implicitHeight + 16
        radius: 10
        gradientStart: menu.theme.surfaceContainerGradientStart
        gradientMid: menu.theme.surfaceContainerGradientMid
        gradientEnd: menu.theme.surfaceContainerGradientEnd
        verticalGradient: true
        snowfall: menu.theme.snowfall
        snowColor: menu.theme.fg
        border.width: 1
        border.color: menu.theme.border

        RectangularShadow {
            anchors.fill: parent
            radius: parent.radius
            blur: 24
            spread: 0
            offset: Qt.vector2d(0, 8)
            color: Qt.rgba(menu.theme.shadow.r, menu.theme.shadow.g, menu.theme.shadow.b, 0.55)
            z: -1
        }

        // Swallow stray clicks on the plate so they never reach the dismiss layer.
        MouseArea { anchors.fill: parent }

        Column {
            id: col
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 4

            Repeater {
                model: menu.rows
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: col.width
                    height: 34
                    radius: 6
                    color: rowMouse.containsMouse ? menu.theme.sel : "transparent"

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label
                        color: menu.theme.fg
                        font.family: menu.theme.fontFamily
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: menu.act(row.modelData.key)
                    }
                }
            }
        }
    }
}
