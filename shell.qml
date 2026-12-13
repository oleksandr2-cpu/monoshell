// Monochrome top bar for Hyprland.
// Singletons used: Quickshell, Quickshell.Hyprland, Quickshell.Io,
// Pipewire, UPower, SystemTray.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower

ShellRoot {
    PanelWindow {
        id: bar

        // Required for Pipewire to report live volume changes.
        PwObjectTracker {
            objects: [Pipewire.defaultAudioSink]
        }

        anchors {
            top: true
            left: true
            right: true
        }

        implicitHeight: 30
        exclusiveZone: 30
        color: theme.bg

        QtObject {
            id: theme
            readonly property color bg: "#0b0b0b"
            readonly property color fg: "#f2f2f2"
            readonly property color dim: "#9a9a9a"
            readonly property color faint: "#4d4d4d"
            readonly property color hover: "#1d1d1d"
            readonly property color border: "#262626"
            readonly property string font: "JetBrainsMono Nerd Font"
        }

        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }

        // Hyprland's active window. Hyprland.activeToplevel is null until the
        // first focus event after startup, so track it over the IPC socket and
        // seed it with a one-shot query.
        property string winClass: ""
        property string winTitle: ""

        Process {
            id: activeWindowQuery
            command: ["hyprctl", "activewindow", "-j"]
            running: true

            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const w = JSON.parse(text);
                        if (w) {
                            bar.winClass = w.class ?? "";
                            bar.winTitle = w.title ?? "";
                        }
                    } catch (e) {
                        console.log("activewindow parse failed:", e);
                    }
                }
            }
        }

        Socket {
            path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket2.sock`
            connected: true

            parser: SplitParser {
                onRead: msg => {
                    if (msg.startsWith("activewindow>>")) {
                        const payload = msg.slice("activewindow>>".length);
                        const i = payload.indexOf(",");
                        if (i === -1) {
                            bar.winClass = "";
                            bar.winTitle = "";
                        } else {
                            bar.winClass = payload.slice(0, i);
                            bar.winTitle = payload.slice(i + 1);
                        }
                    } else if (msg.startsWith("windowtitle>>")) {
                        const payload = msg.slice("windowtitle>>".length);
                        const i = payload.indexOf(",");
                        if (i !== -1)
                            bar.winTitle = payload.slice(i + 1);
                    }
                }
            }
        }

        // hairline along the bottom edge
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: theme.border
        }

        // ---------- left: workspaces + active window ----------
        Row {
            anchors {
                left: parent.left
                leftMargin: 10
                verticalCenter: parent.verticalCenter
            }
            spacing: 6

            Repeater {
                model: Hyprland.workspaces

                delegate: Rectangle {
                    id: wsPill

                    required property var modelData

                    visible: modelData.id > 0
                    width: visible ? 22 : 0
                    height: 18
                    radius: 4
                    color: modelData.focused ? theme.fg
                        : (wsMouse.containsMouse ? theme.hover
                        : (modelData.toplevels.length > 0 ? "#161616" : "transparent"))
                    border.width: modelData.urgent ? 1 : 0
                    border.color: theme.fg

                    Text {
                        anchors.centerIn: parent
                        text: wsPill.modelData.id
                        color: wsPill.modelData.focused ? theme.bg
                            : (wsPill.modelData.toplevels.length > 0 ? theme.dim : theme.faint)
                        font.family: theme.font
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wsPill.modelData.activate()
                    }
                }
            }

            Rectangle {
                width: 1
                height: 12
                color: theme.border
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 480)
                text: bar.winTitle
                color: theme.dim
                font.family: theme.font
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        // ---------- center: clock ----------
        Text {
            anchors.centerIn: parent
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: theme.fg
            font.family: theme.font
            font.pixelSize: 12
            font.weight: Font.Medium
        }

        // ---------- right: volume, battery, tray, power ----------
        Row {
            anchors {
                right: parent.right
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            spacing: 12

            // volume
            Item {
                width: volRow.implicitWidth + 8
                height: 20

                Row {
                    id: volRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        text: {
                            const a = Pipewire.defaultAudioSink?.audio;
                            if (!a)
                                return "\uF026";
                            if (a.muted || a.volume <= 0)
                                return "\uF026";
                            return a.volume > 0.66 ? "\uF028" : "\uF027";
                        }
                        color: theme.dim
                        font.family: theme.font
                        font.pixelSize: 11
                    }

                    Text {
                        id: volText
                        text: {
                            const a = Pipewire.defaultAudioSink?.audio;
                            if (!a)
                                return "--";
                            return a.muted ? "muted" : Math.round(a.volume * 100) + "%";
                        }
                        color: theme.fg
                        font.family: theme.font
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                    onWheel: (wheel) => {
                        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", wheel.angleDelta.y > 0 ? "5%+" : "5%-"]);
                    }
                }
            }

            // battery (only shown on laptops)
            Row {
                visible: UPower.displayDevice.isLaptopBattery
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: {
                        const p = UPower.displayDevice.percentage;
                        if (p > 75)
                            return "\uF240";
                        if (p > 50)
                            return "\uF241";
                        if (p > 25)
                            return "\uF242";
                        return "\uF244";
                    }
                    color: theme.dim
                    font.family: theme.font
                    font.pixelSize: 11
                }

                Text {
                    text: Math.round(UPower.displayDevice.percentage) + "%"
                    color: theme.fg
                    font.family: theme.font
                    font.pixelSize: 11
                }
            }

            // system tray
            Row {
                spacing: 6

                Repeater {
                    model: SystemTray.items

                    delegate: Item {
                        id: trayItem

                        required property var modelData

                        width: 16
                        height: 16

                        Image {
                            anchors.fill: parent
                            source: trayItem.modelData.icon
                            sourceSize.width: 16
                            sourceSize.height: 16
                            smooth: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton && trayItem.modelData.hasMenu) {
                                    const p = mapToItem(bar.contentItem, mouse.x, mouse.y);
                                    trayItem.modelData.display(bar, p.x, p.y);
                                } else {
                                    trayItem.modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            // wallpaper switcher
            Rectangle {
                width: 22
                height: 20
                radius: 4
                color: "#000000"

                Text {
                    anchors.centerIn: parent
                    text: "\uF03E"
                    color: theme.dim
                    font.family: theme.font
                    font.pixelSize: 11
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wallpaperSwitcher.toggle()
                }
            }

            // power
            Rectangle {
                width: 22
                height: 20
                radius: 4
                color: "#000000"

                Text {
                    anchors.centerIn: parent
                    text: "\uF011"
                    color: theme.dim
                    font.family: theme.font
                    font.pixelSize: 12
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: powerMenu.toggle()
                }
            }
        }
    }

    PanelWindow {
        id: powerMenu

        property bool shown: false
        property int currentIndex: 0
        readonly property var actions: [
            { label: "Logout",   cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
            { label: "Reboot",   cmd: ["systemctl", "reboot"] },
            { label: "Shutdown", cmd: ["systemctl", "poweroff"] }
        ]

        visible: shown
        color: "transparent"
        exclusiveZone: 0

        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-powermenu"

        function showMenu() { shown = true; currentIndex = 0; pmTimer.restart(); }
        function hideMenu() { shown = false; }
        function toggle() { if (shown) hideMenu(); else showMenu(); }
        function runCurrent() {
            if (currentIndex < 0 || currentIndex >= actions.length) return;
            const a = actions[currentIndex];
            hideMenu();
            Quickshell.execDetached(a.cmd);
        }

        Timer { id: pmTimer; interval: 50; onTriggered: pmBox.forceActiveFocus() }

        MouseArea { anchors.fill: parent; onClicked: powerMenu.hideMenu() }

        Rectangle {
            id: pmBox
            anchors.centerIn: parent
            width: 320
            height: pmCol.implicitHeight + 48
            color: "#000000"
            border.width: 1
            border.color: "#ffffff"
            focus: powerMenu.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { powerMenu.hideMenu(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { powerMenu.currentIndex = Math.min(powerMenu.currentIndex + 1, powerMenu.actions.length - 1); event.accepted = true; }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) { powerMenu.currentIndex = Math.max(powerMenu.currentIndex - 1, 0); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { powerMenu.runCurrent(); event.accepted = true; }
            }

            MouseArea { anchors.fill: parent }

            Column {
                id: pmCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                spacing: 6

                Text {
                    text: "Power"
                    color: "#f2f2f2"
                    font.family: "Iosevka Nerd Font"
                    font.pixelSize: 20
                    bottomPadding: 10
                }

                Repeater {
                    model: powerMenu.actions
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: pmCol.width
                        height: 40
                        color: powerMenu.currentIndex === index ? "#2a2a2a" : "transparent"

                        Text {
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            text: modelData.label
                            color: powerMenu.currentIndex === index ? "#ffffff" : "#c9c9c9"
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 17
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: powerMenu.currentIndex = index
                            onClicked: { powerMenu.currentIndex = index; powerMenu.runCurrent(); }
                        }
                    }
                }

                Text {
                    text: "Esc cancel   Enter confirm"
                    color: "#6a6a6a"
                    font.family: "Iosevka Nerd Font"
                    font.pixelSize: 11
                    topPadding: 10
                }
            }
        }
    }

    WallpaperSwitcher { id: wallpaperSwitcher }
    Launcher {}
}
