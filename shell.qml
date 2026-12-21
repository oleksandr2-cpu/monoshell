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
import Quickshell.Widgets

ShellRoot {
    id: root

    property var windowInfo: ({}) // addrKey -> { c: class, f: fullscreen, w: workspaceId }
    property string activeWindowKey: ""
    readonly property var windowClassByAddress: {
        const out = {};
        const info = windowInfo || {};
        for (const k in info) out[k] = (info[k] && info[k].c) ? String(info[k].c) : "";
        return out;
    }

    Process {
        id: windowClassProc
        command: ["sh", "-c", "hyprctl clients -j 2>/dev/null | python3 -c \"import sys,json,subprocess; d=json.load(sys.stdin); a={'clients':{c.get('address','').lower().replace('0x',''):{'c':c.get('class',''),'f':c.get('fullscreen',0),'w':(c.get('workspace') or {}).get('id',0)} for c in d if c.get('mapped') and not c.get('hidden')}}; aw=json.loads(subprocess.check_output(['hyprctl','activewindow','-j']) or '{}'); a['active']=str(aw.get('address','') or '').lower().replace('0x',''); print(json.dumps(a))\""]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const o = JSON.parse(data);
                    root.windowInfo = o.clients || {};
                    root.activeWindowKey = String(o.active || "");
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: windowClassProc.running = true
    }


    PanelWindow {
        id: bar

        readonly property bool vertical: config.barPosition === "left" || config.barPosition === "right"
        readonly property bool isBottom: config.barPosition === "bottom"

        // Required for Pipewire to report live volume changes.
        PwObjectTracker {
            objects: [Pipewire.defaultAudioSink]
        }

        anchors.top: config.barPosition === "top" || bar.vertical
        anchors.bottom: config.barPosition === "bottom" || bar.vertical
        anchors.left: config.barPosition === "left" || !bar.vertical
        anchors.right: config.barPosition === "right" || !bar.vertical

        implicitHeight: bar.vertical ? 0 : 30
        implicitWidth: bar.vertical ? 40 : 0
        exclusiveZone: bar.vertical ? 40 : 30
        color: config.palette.bg

        Rectangle {
            anchors.fill: parent
            color: config.palette.bg
            z: -1
        }

        QtObject {
            id: config
            property string fontFamily: "JetBrainsMono Nerd Font"
            property bool showClock: true
            property string locale: "en"
            property string themeName: "matteBlack"
            property bool adaptToWallpaperColors: false
            property var wallpaperPalette: null
            property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
            property bool setupCompleted: false
            property var pinnedDockApps: [] // [{desktopId, name, icon}]
            property string barPosition: "top" // top, bottom, left, right
            property string layoutMode: "scrolling" // scrolling, dwindle
            property string kbLauncher: "Super+D"
            property string kbWallpaper: "Super+W"
            property string kbLock: "Super+L"

            readonly property var themes: ({
                matteBlack: {
                    name: "Matte Black",
                    bg: "#000000", panelBg: "#000000", panelBgAlpha: "#000000ff",
                    fg: "#f2f2f2", text: "#c9c9c9", dim: "#9a9a9a", faint: "#4d4d4d",
                    hover: "#141414", sel: "#1f1f1f", border: "#1f1f1f", borderStrong: "#ffffff"
                },
                gruvboxDark: {
                    name: "Gruvbox Dark",
                    bg: "#282828", panelBg: "#1d2021", panelBgAlpha: "#282828f2",
                    fg: "#ebdbb2", text: "#d5c4a1", dim: "#bdae93", faint: "#665c54",
                    hover: "#3c3836", sel: "#504945", border: "#504945", borderStrong: "#ebdbb2"
                },
                catppuccinMocha: {
                    name: "Catppuccin Mocha",
                    bg: "#1e1e2e", panelBg: "#181825", panelBgAlpha: "#1e1e2ef2",
                    fg: "#cdd6f4", text: "#bac2de", dim: "#a6adc8", faint: "#585b70",
                    hover: "#313244", sel: "#45475a", border: "#45475a", borderStrong: "#cdd6f4"
                },
                rosePine: {
                    name: "Rose Pine",
                    bg: "#191724", panelBg: "#1f1d2e", panelBgAlpha: "#191724f2",
                    fg: "#e0def4", text: "#e0def4", dim: "#908caa", faint: "#6e6a86",
                    hover: "#26233a", sel: "#403d52", border: "#403d52", borderStrong: "#e0def4"
                }
            })

            readonly property var themePalette: themes[themeName] || themes.matteBlack
            readonly property var palette: (adaptToWallpaperColors && wallpaperPalette) ? wallpaperPalette : themePalette

            readonly property var locales: ({
                en: { power: "Power", lock: "Lock", logout: "Logout", reboot: "Reboot", shutdown: "Shutdown",
                      powerHint: "Esc cancel   Enter confirm", search: "Search...", noMatches: "no matches",
                      wallpapers: "Wallpapers", noWallpapers: "no wallpapers found",
                      wallpaperHint: "Enter apply   Esc cancel   j/k or arrows navigate",
                      noSelection: "no selection", loading: "loading...", previewUnavailable: "preview unavailable",
                      settings: "Settings", font: "Font", clock: "Clock", language: "Language", theme: "Theme",
                      wallpaperColors: "Wallpaper colors",
                      wallpaperPath: "Wallpaper folder",
                      barPosition: "Bar position", posTop: "Top", posBottom: "Bottom", posLeft: "Left", posRight: "Right",
                      layout: "Layout", overview: "Overview",
                      setupWizard: "Setup wizard", runSetupWizard: "Run setup wizard",
                      keybinds: "Keybinds", keybindsHint: "Enter to change   Esc close", pressKey: "Press keys...", apply: "Apply",
                      setupTitle: "Welcome to monoshell", setupSubtitle: "Choose your basic settings. You can change them later in Settings.",
                      setupFinish: "Finish", setupNext: "Next", setupBack: "Back",
                      enterPassword: "Enter password", password: "Password", unlocking: "Unlocking...", unlock: "Unlock",
                      passwordRequired: "Password required", incorrectPassword: "Incorrect password", unlockHint: "Press Enter to unlock",
                      on: "On", off: "Off", close: "Close" },
                uk: { power: "Живлення", lock: "Заблокувати", logout: "Вийти", reboot: "Перезавантажити", shutdown: "Вимкнути",
                      powerHint: "Esc скасувати   Enter підтвердити", search: "Пошук...", noMatches: "немає збігів",
                      wallpapers: "Шпалери", noWallpapers: "шпалер не знайдено",
                      wallpaperHint: "Enter застосувати   Esc скасувати   j/k або стрілки",
                      noSelection: "нічого не вибрано", loading: "завантаження...", previewUnavailable: "попередній перегляд недоступний",
                      settings: "Налаштування", font: "Шрифт", clock: "Годинник", language: "Мова", theme: "Тема",
                      wallpaperColors: "Кольори шпалер",
                      wallpaperPath: "Папка шпалер",
                      barPosition: "Позиція панелі", posTop: "Зверху", posBottom: "Знизу", posLeft: "Ліворуч", posRight: "Праворуч",
                      layout: "Розкладка", overview: "Огляд вікон",
                      setupWizard: "Майстер налаштування", runSetupWizard: "Запустити майстер",
                      keybinds: "Клавіші", keybindsHint: "Enter змінити   Esc закрити", pressKey: "Натисніть клавіші...", apply: "Застосувати",
                      setupTitle: "Вітаємо в monoshell", setupSubtitle: "Оберіть базові налаштування. Пізніше їх можна змінити в Налаштуваннях.",
                      setupFinish: "Готово", setupNext: "Далі", setupBack: "Назад",
                      enterPassword: "Введіть пароль", password: "Пароль", unlocking: "Розблокування...", unlock: "Розблокувати",
                      passwordRequired: "Потрібен пароль", incorrectPassword: "Невірний пароль", unlockHint: "Натисніть Enter, щоб розблокувати",
                      on: "Увімк", off: "Вимк", close: "Закрити" },
                pl: { power: "Zasilanie", lock: "Zablokuj", logout: "Wyloguj", reboot: "Uruchom ponownie", shutdown: "Wyłącz",
                      powerHint: "Esc anuluj   Enter potwierdź", search: "Szukaj...", noMatches: "brak wyników",
                      wallpapers: "Tapety", noWallpapers: "nie znaleziono tapet",
                      wallpaperHint: "Enter zastosuj   Esc anuluj   j/k lub strzałki",
                      noSelection: "brak wyboru", loading: "ładowanie...", previewUnavailable: "podgląd niedostępny",
                      settings: "Ustawienia", font: "Czcionka", clock: "Zegar", language: "Język", theme: "Motyw",
                      wallpaperColors: "Kolory tapety",
                      wallpaperPath: "Folder tapet",
                      barPosition: "Pozycja paska", posTop: "Góra", posBottom: "Dół", posLeft: "Lewo", posRight: "Prawo",
                      layout: "Układ", overview: "Przegląd okien",
                      setupWizard: "Kreator konfiguracji", runSetupWizard: "Uruchom kreator",
                      keybinds: "Skróty klawiszowe", keybindsHint: "Enter zmień   Esc zamknij", pressKey: "Naciśnij klawisze...", apply: "Zastosuj",
                      setupTitle: "Witamy w monoshell", setupSubtitle: "Wybierz podstawowe ustawienia. Możesz je później zmienić w Ustawieniach.",
                      setupFinish: "Gotowe", setupNext: "Dalej", setupBack: "Wstecz",
                      enterPassword: "Wpisz hasło", password: "Hasło", unlocking: "Odblokowywanie...", unlock: "Odblokuj",
                      passwordRequired: "Wymagane hasło", incorrectPassword: "Nieprawidłowe hasło", unlockHint: "Naciśnij Enter, aby odblokować",
                      on: "Wł.", off: "Wył.", close: "Zamknij" }
            })

            readonly property var t: locales[locale] || locales.en

            function currentWallpaperPath() {
                // Ask hyprland config for the current swaybg image.
                return "";
            }

            function extractWallpaperPalette(path) {
                const explicit = String(path || "").replace(/'/g, "'\\''");
                const cmd = "img='" + explicit + "'; " +
                    "if [ -z \"$img\" ] || [ ! -f \"$img\" ]; then " +
                    "  img=$(sed -n \"s/.*swaybg -i \\([^ \\\"']*\\).*/\\1/p\" \"$HOME/.config/hypr/hyprland.lua\" 2>/dev/null | head -1 | sed \"s#^~#$HOME#\"); " +
                    "fi; " +
                    "if [ -z \"$img\" ] || [ ! -f \"$img\" ]; then " +
                    "  img=$(find \"$HOME/Pictures/Wallpapers\" -type f \\( -name '*.jpg' -o -name '*.png' -o -name '*.jpeg' -o -name '*.webp' \\) | head -1); " +
                    "fi; " +
                    "if [ -n \"$img\" ] && [ -f \"$img\" ]; then magick \"$img\" -resize 64x64! -colors 6 -unique-colors txt:- | awk 'NR>1{print $3}'; fi";
                paletteProc.command = ["sh", "-c", cmd];
                paletteProc.running = false;
                paletteProc.running = true;
            }

            function _luma(hex) {
                const h = String(hex || "").replace('#','');
                if (h.length < 6) return 0;
                const r = parseInt(h.slice(0,2),16), g = parseInt(h.slice(2,4),16), b = parseInt(h.slice(4,6),16);
                return 0.2126*r + 0.7152*g + 0.0722*b;
            }

            function _mix(a, b, t) {
                const ah = String(a).replace('#','');
                const bh = String(b).replace('#','');
                const ar = parseInt(ah.slice(0,2),16), ag = parseInt(ah.slice(2,4),16), ab = parseInt(ah.slice(4,6),16);
                const br = parseInt(bh.slice(0,2),16), bg = parseInt(bh.slice(2,4),16), bb = parseInt(bh.slice(4,6),16);
                const rr = Math.round(ar + (br-ar)*t).toString(16).padStart(2,'0');
                const gg = Math.round(ag + (bg-ag)*t).toString(16).padStart(2,'0');
                const bb2 = Math.round(ab + (bb-ab)*t).toString(16).padStart(2,'0');
                return '#' + rr + gg + bb2;
            }

            function applyExtractedColors(colors) {
                if (!colors || colors.length === 0)
                    return;
                const uniq = [];
                for (let i = 0; i < colors.length; i++) {
                    const c = String(colors[i]).trim();
                    if (/^#[0-9A-Fa-f]{6}$/.test(c) && uniq.indexOf(c) === -1)
                        uniq.push(c);
                }
                if (uniq.length === 0)
                    return;
                uniq.sort((a,b) => _luma(a) - _luma(b));
                let dark = uniq[0];
                let light = uniq[uniq.length - 1];
                let mid = uniq[Math.floor(uniq.length / 2)];

                // Ensure minimum contrast so UI stays readable on dark wallpapers.
                if (_luma(light) - _luma(dark) < 90) {
                    light = _mix(light, "#ffffff", 0.65);
                    mid = _mix(mid, "#bbbbbb", 0.45);
                }
                if (_luma(light) < 140)
                    light = _mix(light, "#ffffff", 0.5);

                wallpaperPalette = {
                    name: themePalette.name,
                    bg: dark,
                    panelBg: _mix(dark, "#000000", 0.25),
                    panelBgAlpha: _mix(dark, "#000000", 0.10) + "f2",
                    fg: light,
                    text: _mix(light, mid, 0.25),
                    dim: _mix(light, dark, 0.45),
                    faint: _mix(light, dark, 0.70),
                    hover: _mix(dark, light, 0.12),
                    sel: _mix(dark, light, 0.20),
                    border: _mix(dark, light, 0.22),
                    borderStrong: light
                };
            }

            function save() {
                configFile.setText(JSON.stringify({
                    fontFamily: fontFamily,
                    showClock: showClock,
                    locale: locale,
                    themeName: themeName,
                    adaptToWallpaperColors: adaptToWallpaperColors,
                    wallpaperDir: wallpaperDir,
                    setupCompleted: setupCompleted,
                    pinnedDockApps: pinnedDockApps,
                    barPosition: barPosition,
                    layoutMode: layoutMode,
                    kbLauncher: kbLauncher,
                    kbWallpaper: kbWallpaper,
                    kbLock: kbLock
                }, null, 2));
            }

            function loadFrom(text) {
                let loadedExisting = false;
                try {
                    const o = JSON.parse(text);
                    const hasKnown = ("fontFamily" in o) || ("locale" in o) || ("themeName" in o) || ("showClock" in o) || ("adaptToWallpaperColors" in o) || ("wallpaperDir" in o);
                    if (typeof o.fontFamily === "string" && o.fontFamily.length > 0) fontFamily = o.fontFamily;
                    if (typeof o.showClock === "boolean") showClock = o.showClock;
                    if (typeof o.locale === "string" && locales[o.locale]) locale = o.locale;
                    if (typeof o.themeName === "string" && themes[o.themeName]) themeName = o.themeName;
                    if (typeof o.adaptToWallpaperColors === "boolean") adaptToWallpaperColors = o.adaptToWallpaperColors;
                    if (typeof o.wallpaperDir === "string" && o.wallpaperDir.length > 0) wallpaperDir = o.wallpaperDir;
                    if (typeof o.setupCompleted === "boolean") setupCompleted = o.setupCompleted;
                    if (Array.isArray(o.pinnedDockApps)) pinnedDockApps = o.pinnedDockApps;
                    if (typeof o.barPosition === "string" && ["top","bottom","left","right"].indexOf(o.barPosition) !== -1) barPosition = o.barPosition;
                    if (typeof o.layoutMode === "string" && ["scrolling","dwindle"].indexOf(o.layoutMode) !== -1) layoutMode = o.layoutMode;
                    if (typeof o.kbLauncher === "string" && o.kbLauncher.length > 0) kbLauncher = o.kbLauncher;
                    if (typeof o.kbWallpaper === "string" && o.kbWallpaper.length > 0) kbWallpaper = o.kbWallpaper;
                    if (typeof o.kbLock === "string" && o.kbLock.length > 0) kbLock = o.kbLock;
                    else if (hasKnown) setupCompleted = true; // existing users
                    loadedExisting = hasKnown || o.setupCompleted === true;
                } catch (e) {
                    console.log("monoshell config load failed:", e);
                }
                if (adaptToWallpaperColors)
                    extractWallpaperPalette();
                if (!setupCompleted)
                    setupWizard.open();
            }
        }

        FileView {
            id: configFile
            path: Quickshell.env("HOME") + "/.config/quickshell/monoshell.json"
            blockLoading: true
            printErrors: false
            onLoaded: config.loadFrom(text())
        }

        Timer {
            id: setupWizardStartup
            interval: 400
            repeat: false
            running: true
            onTriggered: {
                if (!config.setupCompleted)
                    setupWizard.open();
            }
        }

        Process {
            id: paletteProc
            stdout: StdioCollector {
                onStreamFinished: {
                    const lines = String(text || "").trim().split(/\s+/).filter(Boolean);
                    if (lines.length > 0)
                        config.applyExtractedColors(lines);
                }
            }
        }

        QtObject {
            id: theme
            readonly property color bg: config.palette.bg
            readonly property color fg: config.palette.fg
            readonly property color dim: config.palette.dim
            readonly property color faint: config.palette.faint
            readonly property color hover: config.palette.hover
            readonly property color border: config.palette.border
            readonly property color panelBg: config.palette.panelBg
            readonly property color panelBgAlpha: config.palette.panelBgAlpha
            readonly property color text: config.palette.text
            readonly property color sel: config.palette.sel
            readonly property color borderStrong: config.palette.borderStrong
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

        // hairline along the bar edge
        Rectangle {
            anchors {
                left: bar.vertical ? (config.barPosition === "right" ? parent.left : undefined) : parent.left
                right: bar.vertical ? (config.barPosition === "left" ? parent.right : undefined) : parent.right
                top: bar.vertical ? parent.top : (bar.isBottom ? parent.top : undefined)
                bottom: bar.vertical ? parent.bottom : (bar.isBottom ? undefined : parent.bottom)
            }
            width: bar.vertical ? 1 : 0
            height: bar.vertical ? 0 : 1
            color: theme.border
        }

        // ---------- left: workspaces + active window ----------
        Row {
            visible: !bar.vertical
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
                        : (modelData.toplevels.length > 0 ? theme.hover : "transparent"))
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
            visible: config.showClock && !bar.vertical
            anchors.centerIn: parent
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: theme.fg
            font.family: theme.font
            font.pixelSize: 12
            font.weight: Font.Medium

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: calendarMenu.toggle()
            }
        }

        // ---------- right: volume, battery, tray, power ----------
        Row {
            visible: !bar.vertical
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

            // overview
            Rectangle {
                width: 22
                height: 20
                radius: 4
                color: "#000000"

                Text {
                    anchors.centerIn: parent
                    text: "󰕰"
                    color: theme.dim
                    font.family: theme.font
                    font.pixelSize: 11
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: overview.toggle()
                }
            }

            // calendar
            Rectangle {
                width: 22
                height: 20
                radius: 4
                color: "#000000"

                Text {
                    anchors.centerIn: parent
                    text: ""
                    color: theme.dim
                    font.family: theme.font
                    font.pixelSize: 11
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calendarMenu.toggle()
                }
            }

            // keybinds
            Rectangle {
                width: 24
                height: 22
                radius: 4
                color: "#000000"

                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 14
                    source: Quickshell.shellDir + "/bar_icon.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: keybindsMenu.toggle()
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

        // ---------- vertical layout (left/right bar) ----------
        Column {
            visible: bar.vertical
            anchors {
                top: parent.top
                topMargin: 8
                horizontalCenter: parent.horizontalCenter
            }
            spacing: 8

            Repeater {
                model: Hyprland.workspaces
                delegate: Rectangle {
                    id: vwsPill
                    required property var modelData
                    visible: modelData.id > 0
                    width: visible ? 22 : 0
                    height: 18
                    radius: 4
                    color: modelData.focused ? theme.fg
                        : (vwsMouse.containsMouse ? theme.hover
                        : (modelData.toplevels.length > 0 ? theme.hover : "transparent"))
                    border.width: modelData.urgent ? 1 : 0
                    border.color: theme.fg
                    Text {
                        anchors.centerIn: parent
                        text: vwsPill.modelData.id
                        color: vwsPill.modelData.focused ? theme.bg
                            : (vwsPill.modelData.toplevels.length > 0 ? theme.dim : theme.faint)
                        font.family: theme.font
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                    MouseArea { id: vwsMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: vwsPill.modelData.activate() }
                }
            }
        }

        Text {
            visible: bar.vertical && config.showClock
            anchors.centerIn: parent
            text: Qt.formatDateTime(clock.date, "HH\nmm")
            color: theme.fg
            font.family: theme.font
            font.pixelSize: 11
            font.weight: Font.Medium
            horizontalAlignment: Text.AlignHCenter

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: calendarMenu.toggle()
            }
        }

        Column {
            visible: bar.vertical
            anchors {
                bottom: parent.bottom
                bottomMargin: 8
                horizontalCenter: parent.horizontalCenter
            }
            spacing: 10

            Rectangle {
                width: 22; height: 20; radius: 4; color: "transparent"
                Text { anchors.centerIn: parent; text: "\uF03E"; color: theme.dim; font.family: theme.font; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wallpaperSwitcher.toggle() }
            }
            Rectangle {
                width: 22; height: 20; radius: 4; color: "transparent"
                Text { anchors.centerIn: parent; text: "󰕰"; color: theme.dim; font.family: theme.font; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: overview.toggle() }
            }
            Rectangle {
                width: 22; height: 20; radius: 4; color: "transparent"
                Text { anchors.centerIn: parent; text: ""; color: theme.dim; font.family: theme.font; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: calendarMenu.toggle() }
            }
            Rectangle {
                width: 24; height: 22; radius: 4; color: "transparent"
                Image { anchors.centerIn: parent; width: 18; height: 14; source: Quickshell.shellDir + "/bar_icon.png"; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: keybindsMenu.toggle() }
            }
            Rectangle {
                width: 22; height: 20; radius: 4; color: "transparent"
                Text { anchors.centerIn: parent; text: "\uF013"; color: theme.dim; font.family: theme.font; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: settingsMenu.toggle() }
            }
            Rectangle {
                width: 22; height: 20; radius: 4; color: "#000000"
                Text { anchors.centerIn: parent; text: "\uF011"; color: theme.dim; font.family: theme.font; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: powerMenu.toggle() }
            }
        }
    }

    PanelWindow {
        id: powerMenu

        property bool shown: false
        property int currentIndex: 0
        readonly property var actions: [
            { label: config.t.lock,     action: "lock" },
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
            if (a.action === "lock") {
                lockController.lock();
                return;
            }
            Quickshell.execDetached(a.cmd);
        }

        Timer { id: pmTimer; interval: 50; onTriggered: pmBox.forceActiveFocus() }

        MouseArea { anchors.fill: parent; onClicked: powerMenu.hideMenu() }

        Rectangle {
            id: pmBox
            anchors.centerIn: parent
            width: 320
            height: pmCol.implicitHeight + 48
            color: theme.panelBg
            border.width: 1
            border.color: theme.borderStrong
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
                    color: theme.fg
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
                        color: powerMenu.currentIndex === index ? theme.sel : "transparent"

                        Text {
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            text: modelData.label
                            color: powerMenu.currentIndex === index ? theme.fg : theme.text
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
                    color: theme.dim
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
        readonly property var themeOptions: ["matteBlack", "gruvboxDark", "catppuccinMocha", "rosePine"]
        readonly property var positionOptions: ["top", "bottom", "left", "right"]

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

        function cycleTheme(dir) {
            let i = themeOptions.indexOf(config.themeName);
            if (i < 0) i = 0;
            i = (i + dir + themeOptions.length) % themeOptions.length;
            config.themeName = themeOptions[i];
            config.save();
        }

        function toggleWallpaperColors() {
            config.adaptToWallpaperColors = !config.adaptToWallpaperColors;
            config.save();
            if (config.adaptToWallpaperColors)
                config.extractWallpaperPalette();
        }

        function cycleBarPosition(dir) {
            let i = positionOptions.indexOf(config.barPosition);
            if (i < 0) i = 0;
            i = (i + dir + positionOptions.length) % positionOptions.length;
            config.barPosition = positionOptions[i];
            config.save();
            Quickshell.execDetached(["sh", "-c", "nohup sh -c 'sleep 0.4; pkill -x qs; sleep 0.2; exec qs -n' >/tmp/opencode/quickshell-restart.log 2>&1 &"]);
        }


        function cycleLayout() {
            config.layoutMode = (config.layoutMode === "scrolling") ? "dwindle" : "scrolling";
            config.save();
            const nl = config.layoutMode;
            Quickshell.execDetached(["python3", "-c", "import os,re,sys; nl=sys.argv[1]; p=os.path.expanduser('~/.config/hypr/hyprland.lua'); s=open(p).read(); open(p,'w').write(re.sub(r'layout\\s*=\\s*\"[^\"]*\"', 'layout = \"'+nl+'\"', s, count=1))", nl]);
            Quickshell.execDetached(["hyprctl", "reload"]);
        }

        function activateRow() {
            if (currentIndex === 0) cycleFont(1);
            else if (currentIndex === 1) toggleClock();
            else if (currentIndex === 2) cycleLocale(1);
            else if (currentIndex === 3) cycleTheme(1);
            else if (currentIndex === 4) toggleWallpaperColors();
            else if (currentIndex === 5) cycleBarPosition(1);
            else if (currentIndex === 6) cycleLayout();
            else if (currentIndex === 7) { hideMenu(); setupWizard.open(); }
        }

        function adjustRow(dir) {
            if (currentIndex === 0) cycleFont(dir);
            else if (currentIndex === 1) toggleClock();
            else if (currentIndex === 2) cycleLocale(dir);
            else if (currentIndex === 3) cycleTheme(dir);
            else if (currentIndex === 4) toggleWallpaperColors();
            else if (currentIndex === 5) cycleBarPosition(dir);
            else if (currentIndex === 6) cycleLayout();
            else if (currentIndex === 7) { hideMenu(); setupWizard.open(); }
        }

        Timer { id: settingsTimer; interval: 50; onTriggered: settingsBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: settingsMenu.hideMenu() }

        Rectangle {
            id: settingsBox
            anchors.centerIn: parent
            width: 460
            height: settingsCol.implicitHeight + 48
            color: theme.panelBg
            border.width: 1
            border.color: theme.borderStrong
            focus: settingsMenu.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { settingsMenu.hideMenu(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { settingsMenu.currentIndex = Math.min(settingsMenu.currentIndex + 1, 8); event.accepted = true; }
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
                    color: theme.fg
                    font.family: config.fontFamily
                    font.pixelSize: 20
                    bottomPadding: 10
                }

                Repeater {
                    model: [
                        { label: config.t.font, value: config.fontFamily },
                        { label: config.t.clock, value: config.showClock ? config.t.on : config.t.off },
                        { label: config.t.language, value: ({en:"English", uk:"Українська", pl:"Polski"})[config.locale] || "English" },
                        { label: config.t.theme, value: config.palette.name },
                        { label: config.t.wallpaperColors, value: config.adaptToWallpaperColors ? config.t.on : config.t.off },
                        { label: config.t.barPosition, value: ({top: config.t.posTop, bottom: config.t.posBottom, left: config.t.posLeft, right: config.t.posRight})[config.barPosition] || config.t.posTop },
                        { label: config.t.layout, value: config.layoutMode },
                        { label: config.t.setupWizard, value: config.t.runSetupWizard }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: settingsCol.width
                        height: 38
                        color: settingsMenu.currentIndex === index ? theme.sel : "transparent"

                        Text {
                            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: modelData.label
                            color: settingsMenu.currentIndex === index ? theme.fg : theme.text
                            font.family: config.fontFamily
                            font.pixelSize: 15
                        }

                        Text {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: modelData.value
                            color: settingsMenu.currentIndex === index ? theme.fg : theme.dim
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
                    color: theme.dim
                    font.family: config.fontFamily
                    font.pixelSize: 11
                    topPadding: 10
                }
            }
        }
    }

    PanelWindow {
        id: keybindsMenu

        property bool shown: false
        property int currentIndex: 0
        property bool capturing: false
        property var bindModel: []

        onCurrentIndexChanged: kbFlick.ensureVisible(currentIndex)

        visible: shown
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-keybinds"

        function showMenu() { shown = true; currentIndex = 0; capturing = false; loadBinds(); kbTimer.restart(); }
        function hideMenu() { shown = false; capturing = false; }
        function toggle() { if (shown) hideMenu(); else showMenu(); }

        function loadBinds() {
            bindsLoader.command = ["python3", Quickshell.shellDir + "/keybinds_helper.py", "list"];
            bindsLoader.running = false;
            bindsLoader.running = true;
        }

        function keyToToken(key) {
            const map = { 32:"Space",45:"Minus",61:"Equal",91:"BracketLeft",93:"BracketRight",92:"Backslash",59:"Semicolon",39:"Apostrophe",44:"Comma",46:"Period",47:"Slash",96:"Grave" };
            if (map[key]) return map[key];
            if (key >= 65 && key <= 90) return String.fromCharCode(key);
            if (key >= 48 && key <= 57) return String.fromCharCode(key);
            if (key >= 16777264 && key <= 16777275) return "F" + (key - 16777264 + 1);
            if (key === Qt.Key_Return || key === Qt.Key_Enter) return "Return";
            if (key === Qt.Key_Escape) return "Escape";
            if (key === Qt.Key_Tab) return "Tab";
            if (key === Qt.Key_Backspace) return "BackSpace";
            if (key === Qt.Key_Left) return "Left";
            if (key === Qt.Key_Right) return "Right";
            if (key === Qt.Key_Up) return "Up";
            if (key === Qt.Key_Down) return "Down";
            return "";
        }

        function eventToBindString(event) {
            const token = keyToToken(event.key);
            if (token === "") return "";
            const parts = [];
            if (event.modifiers & Qt.MetaModifier) parts.push("Super");
            if (event.modifiers & Qt.ControlModifier) parts.push("Ctrl");
            if (event.modifiers & Qt.AltModifier) parts.push("Alt");
            if (event.modifiers & Qt.ShiftModifier) parts.push("Shift");
            parts.push(token);
            return parts.join("+");
        }

        function applyEdit(newKey) {
            if (currentIndex < 0 || currentIndex >= bindModel.length) return;
            const item = bindModel[currentIndex];
            const payload = JSON.stringify({ oldBlock: item.block, newKey: newKey });
            bindUpdater.command = ["sh", "-c", "printf '%s' " + JSON.stringify(payload) + " | python3 " + JSON.stringify(Quickshell.shellDir + "/keybinds_helper.py") + " update && hyprctl reload >/dev/null 2>&1 || true"];
            bindUpdater.running = false;
            bindUpdater.running = true;
        }

        Process {
            id: bindsLoader
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const arr = JSON.parse(String(text || "[]"));
                        keybindsMenu.bindModel = arr;
                        if (keybindsMenu.currentIndex >= arr.length) keybindsMenu.currentIndex = Math.max(0, arr.length - 1);
                    } catch (e) {
                        console.log("keybinds parse failed:", e);
                    }
                }
            }
        }

        Process {
            id: bindUpdater
            stdout: StdioCollector {
                onStreamFinished: {
                    keybindsMenu.loadBinds();
                }
            }
            onExited: keybindsMenu.loadBinds()
        }

        Timer { id: kbTimer; interval: 50; onTriggered: kbBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: { if (!keybindsMenu.capturing) keybindsMenu.hideMenu(); } }

        Rectangle {
            id: kbBox
            anchors.centerIn: parent
            width: 760
            height: Math.min(parent.height - 80, 620)
            color: theme.panelBg
            border.width: 1
            border.color: theme.borderStrong
            focus: keybindsMenu.shown

            Keys.onPressed: (event) => {
                if (keybindsMenu.capturing) {
                    if (event.key === Qt.Key_Escape) { keybindsMenu.capturing = false; event.accepted = true; return; }
                    if (event.key === Qt.Key_Control || event.key === Qt.Key_Alt || event.key === Qt.Key_Shift || event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R) { event.accepted = true; return; }
                    const bind = keybindsMenu.eventToBindString(event);
                    if (bind !== "") {
                        keybindsMenu.capturing = false;
                        keybindsMenu.applyEdit(bind);
                    }
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Escape) { keybindsMenu.hideMenu(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { keybindsMenu.currentIndex = Math.min(keybindsMenu.currentIndex + 1, keybindsMenu.bindModel.length - 1); event.accepted = true; }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) { keybindsMenu.currentIndex = Math.max(keybindsMenu.currentIndex - 1, 0); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { keybindsMenu.capturing = true; event.accepted = true; }
            }

            MouseArea { anchors.fill: parent }

            Column {
                id: kbCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                spacing: 8

                Text {
                    text: config.t.keybinds
                    color: theme.fg
                    font.family: config.fontFamily
                    font.pixelSize: 20
                    bottomPadding: 6
                }

                Text {
                    text: keybindsMenu.capturing ? config.t.pressKey : (config.t.keybindsHint + "   (" + keybindsMenu.bindModel.length + ")")
                    color: keybindsMenu.capturing ? theme.fg : theme.dim
                    font.family: config.fontFamily
                    font.pixelSize: 11
                    bottomPadding: 6
                }

                Flickable {
                    id: kbFlick
                    width: parent.width
                    height: kbBox.height - 130
                    clip: true
                    contentWidth: width
                    contentHeight: kbList.implicitHeight

                    function ensureVisible(idx) {
                        const itemH = 36; // 34 height + 2 spacing
                        const top = idx * itemH;
                        const bottom = top + itemH;
                        const maxY = Math.max(0, contentHeight - height);
                        if (top < contentY) contentY = Math.max(0, top);
                        else if (bottom > contentY + height) contentY = Math.min(maxY, bottom - height);
                    }

                    Column {
                        id: kbList
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: keybindsMenu.bindModel
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: kbList.width
                                height: 34
                                color: keybindsMenu.currentIndex === index ? theme.sel : "transparent"
                                border.width: keybindsMenu.currentIndex === index ? 1 : 0
                                border.color: theme.border

                                Text {
                                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                    width: 260
                                    text: modelData.key
                                    color: keybindsMenu.currentIndex === index ? theme.fg : theme.text
                                    font.family: config.fontFamily
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                }

                                Text {
                                    anchors { left: parent.left; leftMargin: 280; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    text: (keybindsMenu.capturing && keybindsMenu.currentIndex === index) ? config.t.pressKey : modelData.action
                                    color: keybindsMenu.currentIndex === index ? theme.fg : theme.dim
                                    font.family: config.fontFamily
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: keybindsMenu.currentIndex = index
                                    onClicked: {
                                        keybindsMenu.currentIndex = index;
                                        keybindsMenu.capturing = true;
                                        kbBox.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    PanelWindow {
        id: setupWizard

        property bool shown: false
        property int currentIndex: 0
        readonly property var themeOptions: ["matteBlack", "gruvboxDark", "catppuccinMocha", "rosePine"]
        readonly property var positionOptions: ["top", "bottom", "left", "right"]

        visible: shown
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-setupwizard"

        function open() { if (shown) return; shown = true; currentIndex = 0; wizardTimer.restart(); }
        function close(save) {
            shown = false;
            if (save) {
                config.setupCompleted = true;
                config.save();
                if (config.adaptToWallpaperColors) config.extractWallpaperPalette();
            }
        }
        function finish() { close(true); Quickshell.execDetached(["sh", "-c", "nohup sh -c 'sleep 0.4; pkill -x qs; sleep 0.2; exec qs -n' >/tmp/opencode/quickshell-restart.log 2>&1 &"]); }

        function cycleLocale(dir) {
            const opts = ["en", "uk", "pl"];
            let i = opts.indexOf(config.locale);
            if (i < 0) i = 0;
            i = (i + dir + opts.length) % opts.length;
            config.locale = opts[i];
        }
        function cycleTheme(dir) {
            let i = themeOptions.indexOf(config.themeName);
            if (i < 0) i = 0;
            i = (i + dir + themeOptions.length) % themeOptions.length;
            config.themeName = themeOptions[i];
        }
        function toggleWallpaperColors() {
            config.adaptToWallpaperColors = !config.adaptToWallpaperColors;
        }
        function cycleBarPosition(dir) {
            let i = positionOptions.indexOf(config.barPosition);
            if (i < 0) i = 0;
            i = (i + dir + positionOptions.length) % positionOptions.length;
            config.barPosition = positionOptions[i];
            config.save();
        }
        function activateRow() {
            if (currentIndex === 0) cycleLocale(1);
            else if (currentIndex === 1) cycleTheme(1);
            else if (currentIndex === 2) cycleBarPosition(1);
            else if (currentIndex === 3) toggleWallpaperColors();
            else if (currentIndex === 4) { /* click the path field to edit */ }
            else if (currentIndex === 5) finish();
        }
        function adjustRow(dir) {
            if (currentIndex === 0) cycleLocale(dir);
            else if (currentIndex === 1) cycleTheme(dir);
            else if (currentIndex === 2) cycleBarPosition(dir);
            else if (currentIndex === 3) toggleWallpaperColors();
            else if (currentIndex === 4) { /* path edited manually */ }
            else if (currentIndex === 5) finish();
        }

        Timer { id: wizardTimer; interval: 50; onTriggered: wizardBox.forceActiveFocus() }

        MouseArea { anchors.fill: parent; onClicked: wizardBox.forceActiveFocus() }

        Rectangle {
            id: wizardBox
            anchors.centerIn: parent
            width: 560
            height: wizardCol.implicitHeight + 48
            color: theme.panelBg
            border.width: 1
            border.color: theme.borderStrong
            focus: setupWizard.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { setupWizard.finish(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { setupWizard.currentIndex = Math.min(setupWizard.currentIndex + 1, 5); event.accepted = true; }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) { setupWizard.currentIndex = Math.max(setupWizard.currentIndex - 1, 0); event.accepted = true; }
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) { setupWizard.adjustRow(1); event.accepted = true; }
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) { setupWizard.adjustRow(-1); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { setupWizard.activateRow(); event.accepted = true; }
            }

            MouseArea { anchors.fill: parent }

            Column {
                id: wizardCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                spacing: 10

                Text {
                    text: config.t.setupTitle
                    color: theme.fg
                    font.family: config.fontFamily
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                }

                Text {
                    text: config.t.setupSubtitle
                    color: theme.dim
                    font.family: config.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    width: parent.width
                    bottomPadding: 8
                }

                Repeater {
                    model: [
                        { label: config.t.language, value: ({en:"English", uk:"Українська", pl:"Polski"})[config.locale] || "English", kind: "choice" },
                        { label: config.t.theme, value: config.palette.name, kind: "choice" },
                        { label: config.t.barPosition, value: ({top: config.t.posTop, bottom: config.t.posBottom, left: config.t.posLeft, right: config.t.posRight})[config.barPosition] || config.t.posTop, kind: "choice" },
                        { label: config.t.wallpaperColors, value: config.adaptToWallpaperColors ? config.t.on : config.t.off, kind: "choice" },
                        { label: config.t.wallpaperPath, value: config.wallpaperDir, kind: "path" },
                        { label: config.t.setupFinish, value: "Enter", kind: "action" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: wizardCol.width
                        height: modelData.kind === "path" ? 64 : 40
                        radius: 4
                        color: setupWizard.currentIndex === index ? theme.sel : "transparent"
                        border.width: setupWizard.currentIndex === index ? 1 : 0
                        border.color: theme.border

                        Column {
                            anchors {
                                left: parent.left
                                right: parent.right
                                leftMargin: 10
                                rightMargin: 10
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 8

                                Text {
                                    width: parent.width - valueText.implicitWidth - 8
                                    text: modelData.label
                                    color: setupWizard.currentIndex === index ? theme.fg : theme.text
                                    font.family: config.fontFamily
                                    font.pixelSize: 14
                                    elide: Text.ElideRight
                                }

                                Text {
                                    id: valueText
                                    text: modelData.kind === "path" ? "" : modelData.value
                                    color: setupWizard.currentIndex === index ? theme.fg : theme.dim
                                    font.family: config.fontFamily
                                    font.pixelSize: 13
                                }
                            }

                            Rectangle {
                                visible: modelData.kind === "path"
                                width: parent.width
                                height: 28
                                radius: 4
                                color: theme.hover
                                border.width: 1
                                border.color: pathInput.activeFocus ? theme.fg : theme.border

                                TextInput {
                                    id: pathInput
                                    anchors {
                                        fill: parent
                                        leftMargin: 8
                                        rightMargin: 8
                                    }
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: theme.fg
                                    selectionColor: theme.sel
                                    selectedTextColor: theme.fg
                                    font.family: config.fontFamily
                                    font.pixelSize: 12
                                    clip: true
                                    Component.onCompleted: text = config.wallpaperDir
                                    onTextEdited: config.wallpaperDir = text
                                    onActiveFocusChanged: if (activeFocus) setupWizard.currentIndex = index
                                    Connections {
                                        target: config
                                        function onWallpaperDirChanged() {
                                            if (!pathInput.activeFocus) pathInput.text = config.wallpaperDir;
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        if (event.key === Qt.Key_Escape) { wizardBox.forceActiveFocus(); event.accepted = true; }
                                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { wizardBox.forceActiveFocus(); event.accepted = true; }
                                        else if (event.key === Qt.Key_Down) { wizardBox.forceActiveFocus(); setupWizard.currentIndex = Math.min(setupWizard.currentIndex + 1, 5); event.accepted = true; }
                                        else if (event.key === Qt.Key_Up) { wizardBox.forceActiveFocus(); setupWizard.currentIndex = Math.max(setupWizard.currentIndex - 1, 0); event.accepted = true; }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton
                            onEntered: setupWizard.currentIndex = index
                            onClicked: {
                                setupWizard.currentIndex = index;
                                if (modelData.kind === "path") pathInput.forceActiveFocus();
                                else setupWizard.activateRow();
                            }
                        }
                    }
                }

                Text {
                    text: "↑/↓ navigate   ←/→ change   Enter select   Esc finish"
                    color: theme.dim
                    font.family: config.fontFamily
                    font.pixelSize: 11
                    topPadding: 8
                }
            }
        }
    }

    PanelWindow {
        id: calendarMenu

        property bool shown: false
        property date viewDate: new Date()

        visible: shown
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-calendar"

        function showMenu() { viewDate = new Date(); shown = true; calTimer.restart(); }
        function hideMenu() { shown = false; }
        function toggle() { if (shown) hideMenu(); else showMenu(); }

        function monthName(d) {
            return Qt.formatDateTime(d, "MMMM yyyy");
        }
        function daysInMonth(year, month) { return new Date(year, month + 1, 0).getDate(); }
        function firstDayOffset(year, month) { // Monday=0
            const d = new Date(year, month, 1).getDay(); // Sun=0
            return (d + 6) % 7;
        }
        function prevMonth() { const d = new Date(viewDate); d.setMonth(d.getMonth() - 1); viewDate = d; }
        function nextMonth() { const d = new Date(viewDate); d.setMonth(d.getMonth() + 1); viewDate = d; }

        Timer { id: calTimer; interval: 50; onTriggered: calBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: calendarMenu.hideMenu() }

        Rectangle {
            id: calBox
            anchors.centerIn: parent
            width: 340
            height: calCol.implicitHeight + 40
            color: theme.panelBg
            border.width: 1
            border.color: theme.borderStrong
            focus: calendarMenu.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { calendarMenu.hideMenu(); event.accepted = true; }
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) { calendarMenu.prevMonth(); event.accepted = true; }
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) { calendarMenu.nextMonth(); event.accepted = true; }
            }

            MouseArea { anchors.fill: parent }

            Column {
                id: calCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                spacing: 10

                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: 28; height: 28; radius: 4; color: prevMouse.containsMouse ? theme.hover : "transparent"
                        Text { anchors.centerIn: parent; text: "<"; color: theme.fg; font.family: config.fontFamily; font.pixelSize: 14 }
                        MouseArea { id: prevMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: calendarMenu.prevMonth() }
                    }

                    Text {
                        width: parent.width - 72
                        horizontalAlignment: Text.AlignHCenter
                        text: calendarMenu.monthName(calendarMenu.viewDate)
                        color: theme.fg
                        font.family: config.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        width: 28; height: 28; radius: 4; color: nextMouse.containsMouse ? theme.hover : "transparent"
                        Text { anchors.centerIn: parent; text: ">"; color: theme.fg; font.family: config.fontFamily; font.pixelSize: 14 }
                        MouseArea { id: nextMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: calendarMenu.nextMonth() }
                    }
                }

                Grid {
                    width: parent.width
                    columns: 7
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                        delegate: Item {
                            width: 38; height: 24
                            Text { anchors.centerIn: parent; text: modelData; color: theme.dim; font.family: config.fontFamily; font.pixelSize: 11 }
                        }
                    }

                    Repeater {
                        model: {
                            const y = calendarMenu.viewDate.getFullYear();
                            const m = calendarMenu.viewDate.getMonth();
                            const dim = calendarMenu.daysInMonth(y, m);
                            const off = calendarMenu.firstDayOffset(y, m);
                            const cells = [];
                            for (let i = 0; i < off; i++) cells.push({ day: 0, today: false });
                            const today = new Date();
                            for (let d = 1; d <= dim; d++) {
                                cells.push({ day: d, today: today.getFullYear() === y && today.getMonth() === m && today.getDate() === d });
                            }
                            while (cells.length % 7 !== 0) cells.push({ day: 0, today: false });
                            return cells;
                        }

                        delegate: Rectangle {
                            required property var modelData
                            width: 38
                            height: 30
                            radius: 4
                            color: modelData.today ? theme.fg : "transparent"
                            border.width: (!modelData.today && modelData.day > 0) ? 0 : 0
                            border.color: theme.border

                            Text {
                                anchors.centerIn: parent
                                visible: modelData.day > 0
                                text: modelData.day > 0 ? modelData.day : ""
                                color: modelData.today ? theme.bg : theme.text
                                font.family: config.fontFamily
                                font.pixelSize: 12
                                font.weight: modelData.today ? Font.DemiBold : Font.Normal
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDateTime(new Date(), "ddd, dd MMM yyyy")
                    color: theme.dim
                    font.family: config.fontFamily
                    font.pixelSize: 11
                }
            }
        }
    }

    PanelWindow {
        id: overview

        property bool shown: false
        property var windowsModel: []
        property int currentIndex: 0

        visible: shown
        color: "transparent"
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-overview"

        function showOverview() { shown = true; currentIndex = 0; loadWindows(); ovTimer.restart(); }
        function hideOverview() { shown = false; }
        function toggle() { if (shown) hideOverview(); else showOverview(); }

        function loadWindows() {
            clientsProc.command = ["sh", "-c", "hyprctl clients -j 2>/dev/null"];
            clientsProc.running = false;
            clientsProc.running = true;
        }

        function focusWindow(addr, wsId) {
            if (!addr) return;
            hideOverview();
            Quickshell.execDetached(["python3", Quickshell.shellDir + "/focus_window.py", String(addr)]);
        }

        Process {
            id: clientsProc
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const arr = JSON.parse(String(text || "[]"));
                        const wins = arr.filter(w => w && w.mapped && !w.hidden).map(w => ({
                            address: w.address || "",
                            title: w.title || w.initialTitle || "(untitled)",
                            className: w.class || w.initialClass || "",
                            workspace: (w.workspace && w.workspace.name) ? w.workspace.name : "?",
                            workspaceId: (w.workspace && w.workspace.id) ? w.workspace.id : 0
                        }));
                        wins.sort((a,b) => (a.workspaceId - b.workspaceId) || a.className.localeCompare(b.className));
                        overview.windowsModel = wins;
                        if (overview.currentIndex >= wins.length) overview.currentIndex = Math.max(0, wins.length - 1);
                    } catch (e) {
                        console.log("overview parse failed:", e);
                        overview.windowsModel = [];
                    }
                }
            }
        }

        Timer { id: ovTimer; interval: 50; onTriggered: ovBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: overview.hideOverview() }

        Rectangle {
            id: ovBox
            anchors.centerIn: parent
            width: Math.min(parent.width - 120, 980)
            height: Math.min(parent.height - 120, 640)
            color: theme.panelBg
            border.width: 1
            border.color: theme.borderStrong
            focus: overview.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { overview.hideOverview(); event.accepted = true; }
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) { overview.currentIndex = Math.min(overview.currentIndex + 1, overview.windowsModel.length - 1); event.accepted = true; }
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) { overview.currentIndex = Math.max(overview.currentIndex - 1, 0); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { overview.currentIndex = Math.min(overview.currentIndex + 4, overview.windowsModel.length - 1); event.accepted = true; }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) { overview.currentIndex = Math.max(overview.currentIndex - 4, 0); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (overview.currentIndex >= 0 && overview.currentIndex < overview.windowsModel.length)
                        overview.focusWindow(overview.windowsModel[overview.currentIndex].address, overview.windowsModel[overview.currentIndex].workspaceId);
                    event.accepted = true;
                }
            }

            Column {
                anchors { fill: parent; margins: 24 }
                spacing: 14

                Row {
                    width: parent.width
                    Text {
                        width: parent.width - 120
                        text: config.t.overview
                        color: theme.fg
                        font.family: config.fontFamily
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: 120
                        horizontalAlignment: Text.AlignRight
                        text: overview.windowsModel.length + " windows"
                        color: theme.dim
                        font.family: config.fontFamily
                        font.pixelSize: 12
                    }
                }

                Flickable {
                    width: parent.width
                    height: parent.height - 50
                    clip: true
                    contentWidth: width
                    contentHeight: ovGrid.implicitHeight

                    Grid {
                        id: ovGrid
                        width: parent.width
                        columns: Math.max(1, Math.floor((width + 12) / 232))
                        spacing: 12

                        Repeater {
                            model: overview.windowsModel
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: 220
                                height: 110
                                radius: 8
                                color: overview.currentIndex === index ? theme.sel : theme.hover
                                border.width: 1
                                border.color: overview.currentIndex === index ? theme.borderStrong : theme.border

                                Column {
                                    anchors { fill: parent; margins: 12 }
                                    spacing: 8

                                    Row {
                                        width: parent.width
                                        spacing: 8

                                        Rectangle {
                                            width: 22; height: 22; radius: 4; color: theme.bg
                                            Text {
                                                anchors.centerIn: parent
                                                text: String(modelData.className || "?").charAt(0).toUpperCase()
                                                color: theme.fg
                                                font.family: config.fontFamily
                                                font.pixelSize: 10
                                            }
                                        }

                                        Text {
                                            width: parent.width - 30
                                            text: String(modelData.className || "window")
                                            color: theme.fg
                                            font.family: config.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: String(modelData.title || "")
                                        color: theme.dim
                                        font.family: config.fontFamily
                                        font.pixelSize: 11
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: "ws " + String(modelData.workspace || "?")
                                        color: theme.faint
                                        font.family: config.fontFamily
                                        font.pixelSize: 10
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: overview.currentIndex = index
                                    onPressed: {
                                        overview.currentIndex = index;
                                        overview.focusWindow(modelData.address, modelData.workspaceId);
                                    }
                                }
                            }
                        }
                    }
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

    // ---------- lock screen ----------
    QtObject {
        id: lockController
        property string wallpaperPath: ""

        function refreshWallpaper() {
            lockWallpaperProc.running = false;
            lockWallpaperProc.running = true;
        }

        function lock() {
            refreshWallpaper();
            lockContext.reset();
            sessionLock.locked = true;
        }
    }

    Process {
        id: lockWallpaperProc
        command: ["sh", "-c", "sed -n \"s/.*swaybg -i \\([^ \\\"']*\\).*/\\1/p\" \"$HOME/.config/hypr/hyprland.lua\" 2>/dev/null | head -1 | sed \"s#^~#$HOME#\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = String(text || "").trim();
                if (p !== "") lockController.wallpaperPath = p;
            }
        }
    }

    LockContext {
        id: lockContext
        onUnlocked: sessionLock.locked = false
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        WlSessionLockSurface {
            LockSurface {
                anchors.fill: parent
                context: lockContext
                palette: config.palette
                fontFamily: config.fontFamily
                t: config.t
                wallpaperPath: lockController.wallpaperPath
            }
        }
    }


    PanelWindow {
        id: dock

        visible: !sessionLock.locked
        color: "transparent"
        exclusiveZone: 0
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "quickshell-dock"

        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: revealed ? 102 : 4

        readonly property real baseSize: 46
        readonly property real iconSize: 30
        readonly property real slotGap: 10
        readonly property real edgeGap: 6
        readonly property real maxScale: 1.35
        readonly property real reach: (baseSize + slotGap) * 1.9

        property real cursorX: -99999
        property bool rowHovered: false
        property int hoverIndex: -1
        property bool labelReady: false
        property bool hidePending: false

        readonly property bool pointerInside: rootHover.hovered
        readonly property bool revealed: pointerInside || hidePending

        onPointerInsideChanged: {
            if (pointerInside) {
                hideTimer.stop();
                hidePending = false;
            } else {
                hidePending = true;
                hideTimer.restart();
            }
        }

        Timer {
            id: hideTimer
            interval: 400
            repeat: false
            onTriggered: dock.hidePending = false
        }

        Timer {
            id: labelTimer
            interval: 420
            repeat: false
            onTriggered: dock.labelReady = true
        }

        onHoverIndexChanged: {
            labelReady = false;
            if (hoverIndex >= 0) labelTimer.restart();
            else labelTimer.stop();
        }

        HoverHandler {
            id: rootHover
        }

        property var dockModel: []
        property string dockModelKey: ""

        Timer {
            interval: 700
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: dock.refreshModel()
        }

        function runningMap() {
            const info = root.windowInfo || {};
            const map = {};
            for (const k in info) {
                const c = info[k] || {};
                const cls = String(c.c || "");
                if (!cls) continue;
                if (!map[cls]) map[cls] = { count: 0, addrs: [], active: false };
                map[cls].count += 1;
                map[cls].addrs.push(k);
                if (root.activeWindowKey === k) map[cls].active = true;
            }
            return map;
        }

        function findDesktopEntry(appClass) {
            const cls = String(appClass || "").toLowerCase();
            if (!cls) return null;
            const apps = DesktopEntries.applications.values || [];
            for (let i = 0; i < apps.length; i++) {
                const a = apps[i];
                const id = String(a.id || "").toLowerCase().replace(".desktop", "");
                if (!id) continue;
                if (id === cls || id.startsWith(cls) || cls.startsWith(id)) return a;
            }
            try {
                const h = DesktopEntries.heuristicLookup(appClass);
                if (h) return h;
            } catch (e) {}
            return null;
        }

        function buildItems() {
            const map = runningMap();
            const pinned = config.pinnedDockApps || [];
            const items = [];
            const usedClasses = {};

            for (let i = 0; i < pinned.length; i++) {
                const p = pinned[i] || {};
                const cls = String(p.appClass || p.desktopId || "");
                const key = cls.toLowerCase();
                if (!key) continue;
                let run = map[cls] || null;
                if (!run) {
                    for (const k in map) {
                        if (k.toLowerCase() === key) { run = map[k]; break; }
                    }
                }
                const de = findDesktopEntry(cls);
                items.push({
                    pinned: true,
                    desktopId: String(p.desktopId || ""),
                    appClass: cls,
                    name: String(p.name || (de && de.name) || cls),
                    iconName: String(p.icon || (de && de.icon) || cls),
                    count: run ? run.count : 0,
                    active: run ? run.active : false,
                    address: (run && run.addrs.length) ? run.addrs[0] : ""
                });
                usedClasses[key] = true;
            }

            for (const cls in map) {
                if (usedClasses[cls.toLowerCase()]) continue;
                const run = map[cls];
                const de = findDesktopEntry(cls);
                items.push({
                    pinned: false,
                    desktopId: de && de.id ? String(de.id) : "",
                    appClass: cls,
                    name: de && de.name ? String(de.name) : cls,
                    iconName: (de && de.icon) ? String(de.icon) : cls,
                    count: run.count,
                    active: run.active,
                    address: run.addrs.length ? run.addrs[0] : ""
                });
            }
            return items;
        }

        function refreshModel() {
            const items = buildItems();
            const key = JSON.stringify(items.map(it => [it.pinned, it.appClass, it.desktopId, it.count, it.active, it.address, it.name, it.iconName]));
            if (key !== dockModelKey) {
                dockModelKey = key;
                dockModel = items;
            }
        }

        function togglePin(item) {
            const pinned = (config.pinnedDockApps || []).slice();
            const id = String(item.appClass || item.desktopId || "").toLowerCase();
            let idx = -1;
            for (let i = 0; i < pinned.length; i++) {
                const p = pinned[i] || {};
                const pid = String(p.appClass || p.desktopId || "").toLowerCase();
                if (pid && pid === id) { idx = i; break; }
            }
            if (idx >= 0) pinned.splice(idx, 1);
            else pinned.push({
                desktopId: String(item.desktopId || ""),
                appClass: String(item.appClass || ""),
                name: String(item.name || ""),
                icon: String(item.iconName || "")
            });
            config.pinnedDockApps = pinned;
            config.save();
            dockModelKey = "";
            refreshModel();
        }

        function launchItem(item) {
            const desktopId = String(item.desktopId || "");
            if (desktopId !== "") {
                const id = desktopId.replace(".desktop", "");
                Quickshell.execDetached(["sh", "-c", "cd \"$HOME\" && exec gtk-launch '" + id + "'"]);
                return;
            }
            const appClass = String(item.appClass || "");
            if (appClass !== "") Quickshell.execDetached(["sh", "-c", "cd \"$HOME\" && exec " + appClass]);
        }

        function activateItem(item) {
            if (!item) return;
            if ((item.count || 0) > 0 && item.address) {
                Quickshell.execDetached(["python3", Quickshell.shellDir + "/focus_window.py", String(item.address)]);
            } else {
                launchItem(item);
            }
        }

        Rectangle {
            id: dockBand
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: dock.revealed ? dock.edgeGap : -(dock.baseSize + 24)
            height: dock.baseSize
            width: dockRow.implicitWidth + 20
            radius: 16
            color: config.palette.panelBg
            border.width: 1
            border.color: config.palette.border
            opacity: dock.revealed ? 1 : 0

            Behavior on opacity { NumberAnimation { duration: 120 } }
            Behavior on anchors.bottomMargin { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

            Row {
                id: dockRow
                anchors.centerIn: parent
                spacing: dock.slotGap

                HoverHandler {
                    id: rowHover
                    onHoveredChanged: {
                        dock.rowHovered = hovered;
                        if (!hovered) dock.cursorX = -99999;
                    }
                    onPointChanged: dock.cursorX = point.position.x
                }

                Repeater {
                    model: dock.dockModel

                    delegate: Item {
                        id: slot
                        required property var modelData
                        required property int index
                        readonly property var item: modelData
                        readonly property bool isActive: !!item.active
                        readonly property bool isRunning: (item.count || 0) > 0
                        readonly property real centerX: slot.x + slot.width / 2
                        readonly property real mag: {
                            if (!dock.rowHovered) return 1;
                            const t = Math.max(0, 1 - Math.abs(centerX - dock.cursorX) / dock.reach);
                            return 1 + (dock.maxScale - 1) * t * t;
                        }
                        property real bounce: 1

                        width: dock.baseSize
                        height: dock.baseSize

                        function launchBounce() {
                            bounceAnim.restart();
                        }

                        SequentialAnimation {
                            id: bounceAnim
                            NumberAnimation { target: slot; property: "bounce"; to: 1.18; duration: 140; easing.type: Easing.OutBack }
                            NumberAnimation { target: slot; property: "bounce"; to: 1.0; duration: 160; easing.type: Easing.OutBack }
                        }

                        Item {
                            id: content
                            anchors.fill: parent
                            transform: [
                                Scale {
                                    origin.x: content.width / 2
                                    origin.y: content.height
                                    xScale: slot.mag
                                    yScale: slot.mag
                                    Behavior on xScale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                    Behavior on yScale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                },
                                Scale {
                                    origin.x: content.width / 2
                                    origin.y: content.height
                                    xScale: slot.bounce
                                    yScale: slot.bounce
                                }
                            ]

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: 12
                                color: slot.isActive ? config.palette.sel : (slotHover.hovered ? config.palette.hover : "transparent")
                                border.width: slot.isActive ? 1 : 0
                                border.color: config.palette.border
                            }

                            Image {
                                id: dockIcon
                                anchors.centerIn: parent
                                width: dock.iconSize
                                height: dock.iconSize
                                source: Quickshell.iconPath(String(slot.item.iconName || slot.item.appClass || ""), "application-x-executable")
                                sourceSize.width: Math.round(dock.iconSize * dock.maxScale)
                                sourceSize.height: Math.round(dock.iconSize * dock.maxScale)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                            }

                            Row {
                                visible: slot.item.count >= 1 && slot.item.count <= 3
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 3
                                spacing: 3
                                Repeater {
                                    model: Math.min(3, slot.item.count || 0)
                                    delegate: Rectangle {
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: slot.isActive ? config.palette.fg : config.palette.dim
                                    }
                                }
                            }

                            Rectangle {
                                visible: slot.item.count >= 4
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 3
                                width: 14
                                height: 4
                                radius: 2
                                color: slot.isActive ? config.palette.fg : config.palette.dim
                            }
                        }

                        HoverHandler {
                            id: slotHover
                            onHoveredChanged: {
                                if (hovered) dock.hoverIndex = slot.index;
                                else if (dock.hoverIndex === slot.index) dock.hoverIndex = -1;
                            }
                        }

                        MouseArea {
                            id: slotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    dock.togglePin(slot.item);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    dock.launchItem(slot.item);
                                    slot.launchBounce();
                                } else {
                                    if (!slot.isRunning) slot.launchBounce();
                                    dock.activateItem(slot.item);
                                }
                            }
                        }

                        Rectangle {
                            visible: dock.hoverIndex === slot.index && dock.labelReady
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 22
                            width: labelText.implicitWidth + 14
                            height: 22
                            radius: 6
                            color: config.palette.panelBg
                            border.width: 1
                            border.color: config.palette.border
                            z: 200

                            Text {
                                id: labelText
                                anchors.centerIn: parent
                                text: String(slot.item.name || slot.item.appClass || "")
                                color: config.palette.fg
                                font.family: config.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { lockController.lock(); }
        function toggle(): void {
            if (sessionLock.locked) return;
            lockController.lock();
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { overview.toggle(); }
        function show(): void { overview.showOverview(); }
        function hide(): void { overview.hideOverview(); }
    }

    IpcHandler {
        target: "layout"
        function toggle(): void { settingsMenu.cycleLayout(); }
    }

}
