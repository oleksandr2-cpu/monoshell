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
            id: config
            property string fontFamily: "JetBrainsMono Nerd Font"
            property bool showClock: true
            property string locale: "en"

            readonly property var locales: ({
                en: { power: "Power", logout: "Logout", reboot: "Reboot", shutdown: "Shutdown",
                      powerHint: "Esc cancel   Enter confirm", search: "Search...", noMatches: "no matches",
                      wallpapers: "Wallpapers", noWallpapers: "no wallpapers found",
                      wallpaperHint: "Enter apply   Esc cancel   j/k or arrows navigate",
                      noSelection: "no selection", loading: "loading...", previewUnavailable: "preview unavailable",
                      settings: "Settings", font: "Font", clock: "Clock", language: "Language",
                      on: "On", off: "Off", close: "Close" },
                uk: { power: "Живлення", logout: "Вийти", reboot: "Перезавантажити", shutdown: "Вимкнути",
                      powerHint: "Esc скасувати   Enter підтвердити", search: "Пошук...", noMatches: "немає збігів",
                      wallpapers: "Шпалери", noWallpapers: "шпалер не знайдено",
                      wallpaperHint: "Enter застосувати   Esc скасувати   j/k або стрілки",
                      noSelection: "нічого не вибрано", loading: "завантаження...", previewUnavailable: "попередній перегляд недоступний",
                      settings: "Налаштування", font: "Шрифт", clock: "Годинник", language: "Мова",
                      on: "Увімк", off: "Вимк", close: "Закрити" },
                pl: { power: "Zasilanie", logout: "Wyloguj", reboot: "Uruchom ponownie", shutdown: "Wyłącz",
                      powerHint: "Esc anuluj   Enter potwierdź", search: "Szukaj...", noMatches: "brak wyników",
                      wallpapers: "Tapety", noWallpapers: "nie znaleziono tapet",
                      wallpaperHint: "Enter zastosuj   Esc anuluj   j/k lub strzałki",
                      noSelection: "brak wyboru", loading: "ładowanie...", previewUnavailable: "podgląd niedostępny",
                      settings: "Ustawienia", font: "Czcionka", clock: "Zegar", language: "Język",
                      on: "Wł.", off: "Wył.", close: "Zamknij" }
            })

            readonly property var t: locales[locale] || locales.en

            function save() {
                configFile.setText(JSON.stringify({
                    fontFamily: fontFamily,
                    showClock: showClock,
                    locale: locale
                }, null, 2));
            }

            function loadFrom(text) {
                try {
                    const o = JSON.parse(text);
                    if (typeof o.fontFamily === "string" && o.fontFamily.length > 0) fontFamily = o.fontFamily;
                    if (typeof o.showClock === "boolean") showClock = o.showClock;
                    if (typeof o.locale === "string" && locales[o.locale]) locale = o.locale;
                } catch (e) {
                    console.log("monoshell config load failed:", e);
                }
            }
        }

        FileView {
            id: configFile
            path: Quickshell.env("HOME") + "/.config/quickshell/monoshell.json"
            blockLoading: true
            printErrors: false
            onLoaded: config.loadFrom(text())
        }

        QtObject {
            id: theme
            readonly property color bg: "#0b0b0b"
            readonly property color fg: "#f2f2f2"
            readonly property color dim: "#9a9a9a"
            readonly property color faint: "#4d4d4d"
            readonly property color hover: "#1d1d1d"
            readonly property color border: "#262626"
            readonly property string font: config.fontFamily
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
            visible: config.showClock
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

            // settings
            Rectangle {
                width: 22
                height: 20
                radius: 4
                color: "#000000"

                Text {
                    anchors.centerIn: parent
                    text: "\uF013"
                    color: theme.dim
                    font.family: theme.font
                    font.pixelSize: 11
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsMenu.toggle()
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
            { label: config.t.logout,   cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
            { label: config.t.reboot,   cmd: ["systemctl", "reboot"] },
            { label: config.t.shutdown, cmd: ["systemctl", "poweroff"] }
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
                    text: config.t.power
                    color: "#f2f2f2"
                    font.family: config.fontFamily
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
                            font.family: config.fontFamily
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
                    text: config.t.powerHint
                    color: "#6a6a6a"
                    font.family: config.fontFamily
                    font.pixelSize: 11
                    topPadding: 10
                }
            }
        }
    }

    PanelWindow {
        id: settingsMenu

        property bool shown: false
        property int currentIndex: 0
        readonly property var fontOptions: [
            "JetBrainsMono Nerd Font",
            "Iosevka Nerd Font",
            "FiraCode Nerd Font",
            "Hack Nerd Font",
            "monospace"
        ]

        visible: shown
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-settings"

        function showMenu() { shown = true; currentIndex = 0; settingsTimer.restart(); }
        function hideMenu() { shown = false; }
        function toggle() { if (shown) hideMenu(); else showMenu(); }

        function cycleFont(dir) {
            let i = fontOptions.indexOf(config.fontFamily);
            if (i < 0) i = 0;
            i = (i + dir + fontOptions.length) % fontOptions.length;
            config.fontFamily = fontOptions[i];
            config.save();
        }

        function toggleClock() {
            config.showClock = !config.showClock;
            config.save();
        }

        function cycleLocale(dir) {
            const opts = ["en", "uk", "pl"];
            let i = opts.indexOf(config.locale);
            if (i < 0) i = 0;
            i = (i + dir + opts.length) % opts.length;
            config.locale = opts[i];
            config.save();
        }

        function activateRow() {
            if (currentIndex === 0) cycleFont(1);
            else if (currentIndex === 1) toggleClock();
            else if (currentIndex === 2) cycleLocale(1);
        }

        function adjustRow(dir) {
            if (currentIndex === 0) cycleFont(dir);
            else if (currentIndex === 1) toggleClock();
            else if (currentIndex === 2) cycleLocale(dir);
        }

        Timer { id: settingsTimer; interval: 50; onTriggered: settingsBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: settingsMenu.hideMenu() }

        Rectangle {
            id: settingsBox
            anchors.centerIn: parent
            width: 460
            height: settingsCol.implicitHeight + 48
            color: "#000000"
            border.width: 1
            border.color: "#ffffff"
            focus: settingsMenu.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { settingsMenu.hideMenu(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { settingsMenu.currentIndex = Math.min(settingsMenu.currentIndex + 1, 2); event.accepted = true; }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) { settingsMenu.currentIndex = Math.max(settingsMenu.currentIndex - 1, 0); event.accepted = true; }
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { settingsMenu.adjustRow(1); event.accepted = true; }
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) { settingsMenu.adjustRow(-1); event.accepted = true; }
            }

            MouseArea { anchors.fill: parent }

            Column {
                id: settingsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                spacing: 8

                Text {
                    text: config.t.settings
                    color: "#f2f2f2"
                    font.family: config.fontFamily
                    font.pixelSize: 20
                    bottomPadding: 10
                }

                Repeater {
                    model: [
                        { label: config.t.font, value: config.fontFamily },
                        { label: config.t.clock, value: config.showClock ? config.t.on : config.t.off },
                        { label: config.t.language, value: ({en:"English", uk:"Українська", pl:"Polski"})[config.locale] || "English" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: settingsCol.width
                        height: 38
                        color: settingsMenu.currentIndex === index ? "#2a2a2a" : "transparent"

                        Text {
                            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: modelData.label
                            color: settingsMenu.currentIndex === index ? "#ffffff" : "#c9c9c9"
                            font.family: config.fontFamily
                            font.pixelSize: 15
                        }

                        Text {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: modelData.value
                            color: settingsMenu.currentIndex === index ? "#ffffff" : "#8a8a8a"
                            font.family: config.fontFamily
                            font.pixelSize: 14
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: settingsMenu.currentIndex = index
                            onClicked: { settingsMenu.currentIndex = index; settingsMenu.activateRow(); }
                        }
                    }
                }

                Text {
                    text: config.t.close + ": Esc   ←/→ change"
                    color: "#6a6a6a"
                    font.family: config.fontFamily
                    font.pixelSize: 11
                    topPadding: 10
                }
            }
        }
    }

    WallpaperSwitcher {
        id: wallpaperSwitcher
        cfg: config
    }
    Launcher {
        cfg: config
    }
}
