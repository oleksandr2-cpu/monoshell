// Monochrome top bar for Hyprland and niri.
// Singletons used: Quickshell, Quickshell.Io, Quickshell.Wayland,
// Pipewire, UPower, SystemTray. Compositor state comes from wm_helper.py.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Widgets

ShellRoot {
    id: root

    property var windowInfo: ({}) // key -> { c: class, f: fullscreen, w: workspaceId, wn: workspaceName, p: pid, t: title }
    property string activeWindowKey: ""
    property var workspaces: []
    readonly property var windowClassByAddress: {
        const out = {};
        const info = windowInfo || {};
        for (const k in info) out[k] = (info[k] && info[k].c) ? String(info[k].c) : "";
        return out;
    }

    function applyWmState(line) {
        try {
            const o = JSON.parse(line);
            root.windowInfo = o.clients || {};
            root.activeWindowKey = String(o.active || "");
            root.workspaces = Array.isArray(o.workspaces) ? o.workspaces : [];
        } catch (e) {}
    }

    function activateWorkspace(ws) {
        if (!ws) return;
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/wm_helper.py", "focus-workspace", String(ws.ref ?? ws.id)]);
    }

    // Event-driven compositor state (Hyprland socket2 events or niri event-stream).
    Process {
        id: wmWatch
        command: ["python3", Quickshell.shellDir + "/wm_helper.py", "watch"]
        running: true
        stdout: SplitParser {
            onRead: data => root.applyWmState(data)
        }
        onExited: wmWatchRestart.restart()
    }

    Timer {
        id: wmWatchRestart
        interval: 1000
        repeat: false
        onTriggered: wmWatch.running = true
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

        GradientSurface {
            anchors.fill: parent
            z: -1
            gradientStart: theme.bgGradientStart
            gradientMid: theme.bgGradientMid
            gradientEnd: theme.bgGradientEnd
            verticalGradient: bar.vertical
            snowfall: theme.snowfall
            snowColor: theme.fg
        }

        QtObject {
            id: config
            property string fontFamily: "JetBrainsMono Nerd Font"
            property bool showClock: true
            property string locale: "en"
            property string themeName: "matteBlack"
            property var today: new Date()
            property date newYearNow: new Date()
            property date lastNewYearTick: new Date()
            property int newYearCelebratedYear: -1
            property bool adaptToWallpaperColors: false
            property var wallpaperPalette: null
            property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
            property bool setupCompleted: false
            property var pinnedDockApps: [] // [{desktopId, name, icon}]
            property string barPosition: "top" // top, bottom, left, right
            property string layoutMode: "scrolling" // scrolling, dwindle
            property string dockStyle: "islands" // islands, rail, ledger, tanzaku, seal
            property bool dockPinsConfigured: false
            property string kbLauncher: "Super+D"
            property string kbWallpaper: "Super+W"
            property string kbLock: "Super+L"
            readonly property string compositor: (Quickshell.env("NIRI_SOCKET") || "") ? "niri" : "hyprland"
            readonly property bool isNiri: compositor === "niri"
            readonly property bool newYearSeason: {
                const d = today;
                if (!d) return false;
                const month = d.getMonth();
                const day = d.getDate();
                return (month === 11 && day === 31) || (month === 0 && day >= 1 && day <= 5);
            }
            readonly property bool isNewYearsEve: {
                const d = newYearNow;
                return !!d && d.getMonth() === 11 && d.getDate() === 31;
            }
            readonly property string newYearCountdown: {
                const d = newYearNow;
                if (!d || !isNewYearsEve) return "";
                const target = new Date(d.getFullYear() + 1, 0, 1, 0, 0, 0, 0);
                const total = Math.max(0, Math.ceil((target.getTime() - d.getTime()) / 1000));
                const hours = Math.floor(total / 3600);
                const minutes = Math.floor((total % 3600) / 60);
                const seconds = total % 60;
                const pad = (n) => (n < 10 ? "0" : "") + n;
                return pad(hours) + ":" + pad(minutes) + ":" + pad(seconds);
            }
            function updateNewYearClock(now) {
                const prev = lastNewYearTick;
                lastNewYearTick = now;
                newYearNow = now;
                if (!prev || !now) return;
                const rolledOver = prev.getFullYear() === now.getFullYear() - 1
                    && prev.getMonth() === 11 && prev.getDate() === 31
                    && now.getMonth() === 0 && now.getDate() === 1;
                if (rolledOver && newYearCelebratedYear !== now.getFullYear()) {
                    newYearCelebratedYear = now.getFullYear();
                    today = now;
                    if (!sessionLock.locked)
                        launcher.startCelebration();
                }
            }
            readonly property var themeOptions: {
                const list = ["matteBlack", "gruvboxDark", "catppuccinMocha", "rosePine"];
                if (newYearSeason) list.push("newYear");
                return list;
            }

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
                },
                newYear: {
                    name: "New Year",
                    bg: "#10281c", panelBg: "#0a1a12", panelBgAlpha: "#10281cf2",
                    bgGradientStart: "#123b26", bgGradientMid: "#1d1c17", bgGradientEnd: "#52121a",
                    panelGradientStart: "#0b2417", panelGradientMid: "#171014", panelGradientEnd: "#300c12",
                    panelBgAlphaGradientStart: "#0b2417f2", panelBgAlphaGradientMid: "#171014f2", panelBgAlphaGradientEnd: "#300c12f2",
                    fg: "#fff5ec", text: "#e8f0e6", dim: "#b4d1b9", faint: "#5d7d67",
                    hover: "#3b1518", sel: "#7f1d27", border: "#8f3039", borderStrong: "#ff5a66",
                    snowfall: true
                }
            })

            readonly property string effectiveThemeName: (themeName === "newYear" && !newYearSeason) ? "matteBlack" : themeName
            readonly property var themePalette: themes[effectiveThemeName] || themes.matteBlack
            readonly property var palette: (adaptToWallpaperColors && wallpaperPalette) ? wallpaperPalette : themePalette

            readonly property var locales: ({
                en: { power: "Power", lock: "Lock", logout: "Logout", reboot: "Reboot", shutdown: "Shutdown",
                      newYearIn: "New Year in",
                      powerHint: "Esc cancel   Enter confirm", search: "Search...", noMatches: "no matches",
                      wallpapers: "Wallpapers", noWallpapers: "no wallpapers found",
                      wallpaperHint: "Enter apply   Esc cancel   j/k or arrows navigate",
                      noSelection: "no selection", loading: "loading...", previewUnavailable: "preview unavailable",
                      settings: "Settings", font: "Font", clock: "Clock", language: "Language", theme: "Theme",
                      wallpaperColors: "Wallpaper colors",
                      wallpaperPath: "Wallpaper folder",
                      barPosition: "Bar position", posTop: "Top", posBottom: "Bottom", posLeft: "Left", posRight: "Right",
                      layout: "Layout", overview: "Overview", dockStyle: "Dock style",
                      dockOpen: "Open", dockNewWindow: "New window", dockPin: "Pin", dockUnpin: "Unpin", dockClose: "Close",
                      setupWizard: "Setup wizard", runSetupWizard: "Run setup wizard",
                      keybinds: "Keybinds", keybindsHint: "Enter to change   Esc close", pressKey: "Press keys...", apply: "Apply",
                      setupTitle: "Welcome to monoshell", setupSubtitle: "Choose your basic settings. You can change them later in Settings.",
                      setupFinish: "Finish", setupNext: "Next", setupBack: "Back",
                      enterPassword: "Enter password", password: "Password", unlocking: "Unlocking...", unlock: "Unlock",
                      passwordRequired: "Password required", incorrectPassword: "Incorrect password", unlockHint: "Press Enter to unlock",
                      on: "On", off: "Off", close: "Close" },
                uk: { power: "Живлення", lock: "Заблокувати", logout: "Вийти", reboot: "Перезавантажити", shutdown: "Вимкнути",
                      newYearIn: "До Нового року",
                      powerHint: "Esc скасувати   Enter підтвердити", search: "Пошук...", noMatches: "немає збігів",
                      wallpapers: "Шпалери", noWallpapers: "шпалер не знайдено",
                      wallpaperHint: "Enter застосувати   Esc скасувати   j/k або стрілки",
                      noSelection: "нічого не вибрано", loading: "завантаження...", previewUnavailable: "попередній перегляд недоступний",
                      settings: "Налаштування", font: "Шрифт", clock: "Годинник", language: "Мова", theme: "Тема",
                      wallpaperColors: "Кольори шпалер",
                      wallpaperPath: "Папка шпалер",
                      barPosition: "Позиція панелі", posTop: "Зверху", posBottom: "Знизу", posLeft: "Ліворуч", posRight: "Праворуч",
                      layout: "Розкладка", overview: "Огляд вікон", dockStyle: "Стиль дока",
                      dockOpen: "Відкрити", dockNewWindow: "Нове вікно", dockPin: "Закріпити", dockUnpin: "Відкріпити", dockClose: "Закрити",
                      setupWizard: "Майстер налаштування", runSetupWizard: "Запустити майстер",
                      keybinds: "Клавіші", keybindsHint: "Enter змінити   Esc закрити", pressKey: "Натисніть клавіші...", apply: "Застосувати",
                      setupTitle: "Вітаємо в monoshell", setupSubtitle: "Оберіть базові налаштування. Пізніше їх можна змінити в Налаштуваннях.",
                      setupFinish: "Готово", setupNext: "Далі", setupBack: "Назад",
                      enterPassword: "Введіть пароль", password: "Пароль", unlocking: "Розблокування...", unlock: "Розблокувати",
                      passwordRequired: "Потрібен пароль", incorrectPassword: "Невірний пароль", unlockHint: "Натисніть Enter, щоб розблокувати",
                      on: "Увімк", off: "Вимк", close: "Закрити" },
                pl: { power: "Zasilanie", lock: "Zablokuj", logout: "Wyloguj", reboot: "Uruchom ponownie", shutdown: "Wyłącz",
                      newYearIn: "Do Nowego Roku",
                      powerHint: "Esc anuluj   Enter potwierdź", search: "Szukaj...", noMatches: "brak wyników",
                      wallpapers: "Tapety", noWallpapers: "nie znaleziono tapet",
                      wallpaperHint: "Enter zastosuj   Esc anuluj   j/k lub strzałki",
                      noSelection: "brak wyboru", loading: "ładowanie...", previewUnavailable: "podgląd niedostępny",
                      settings: "Ustawienia", font: "Czcionka", clock: "Zegar", language: "Język", theme: "Motyw",
                      wallpaperColors: "Kolory tapety",
                      wallpaperPath: "Folder tapet",
                      barPosition: "Pozycja paska", posTop: "Góra", posBottom: "Dół", posLeft: "Lewo", posRight: "Prawo",
                      layout: "Układ", overview: "Przegląd okien", dockStyle: "Styl docka",
                      dockOpen: "Otwórz", dockNewWindow: "Nowe okno", dockPin: "Przypnij", dockUnpin: "Odepnij", dockClose: "Zamknij",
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
                return "";
            }

            function extractWallpaperPalette(path) {
                const explicit = String(path || "").replace(/'/g, "'\\''");
                const helper = (Quickshell.shellDir + "/wallpaper_helper.py").replace(/'/g, "'\\''");
                const cmd = "img='" + explicit + "'; " +
                    "if [ -z \"$img\" ] || [ ! -f \"$img\" ]; then " +
                    "  img=$(python3 '" + helper + "' get 2>/dev/null); " +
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
                    dockStyle: dockStyle,
                    dockPinsConfigured: dockPinsConfigured,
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
                    if (typeof o.themeName === "string" && themes[o.themeName] && (o.themeName !== "newYear" || newYearSeason)) themeName = o.themeName;
                    if (typeof o.adaptToWallpaperColors === "boolean") adaptToWallpaperColors = o.adaptToWallpaperColors;
                    if (typeof o.wallpaperDir === "string" && o.wallpaperDir.length > 0) wallpaperDir = o.wallpaperDir;
                    if (typeof o.setupCompleted === "boolean") setupCompleted = o.setupCompleted;
                    if (Array.isArray(o.pinnedDockApps)) pinnedDockApps = o.pinnedDockApps;
                    if (typeof o.barPosition === "string" && ["top","bottom","left","right"].indexOf(o.barPosition) !== -1) barPosition = o.barPosition;
                    if (typeof o.layoutMode === "string" && ["scrolling","dwindle"].indexOf(o.layoutMode) !== -1) layoutMode = o.layoutMode;
                    if (typeof o.dockStyle === "string" && ["islands","rail","ledger","tanzaku","seal"].indexOf(o.dockStyle) !== -1) dockStyle = o.dockStyle;
                    if (typeof o.dockPinsConfigured === "boolean") dockPinsConfigured = o.dockPinsConfigured;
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

        Timer {
            id: newYearSeasonTimer
            interval: 60000
            repeat: true
            running: true
            onTriggered: {
                config.today = new Date();
                if (config.themeName === "newYear" && !config.newYearSeason) {
                    config.themeName = "matteBlack";
                    config.save();
                }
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
            readonly property color bgGradientStart: config.palette.bgGradientStart || config.palette.bg
            readonly property color bgGradientMid: config.palette.bgGradientMid || config.palette.bg
            readonly property color bgGradientEnd: config.palette.bgGradientEnd || config.palette.bg
            readonly property color panelGradientStart: config.palette.panelGradientStart || config.palette.panelBg
            readonly property color panelGradientMid: config.palette.panelGradientMid || config.palette.panelBg
            readonly property color panelGradientEnd: config.palette.panelGradientEnd || config.palette.panelBg
            readonly property bool snowfall: config.palette.snowfall === true
            readonly property string font: config.fontFamily
        }

        DockTheme {
            id: dockTheme
            config: config
        }

        DockService {
            id: dockService
            config: config
            winState: root
        }

        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }

        SystemClock {
            id: newYearClock
            precision: SystemClock.Seconds
        }

        Connections {
            target: newYearClock
            function onDateChanged() { config.updateNewYearClock(new Date()); }
        }

        // Active window class/title derived from the wm_helper state stream.
        readonly property string winClass: {
            const w = root.windowInfo[root.activeWindowKey];
            return w ? String(w.c || "") : "";
        }
        readonly property string winTitle: {
            const w = root.windowInfo[root.activeWindowKey];
            return w ? String(w.t || "") : "";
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
                model: root.workspaces

                delegate: Rectangle {
                    id: wsPill

                    required property var modelData

                    visible: modelData.id > 0
                    width: visible ? 22 : 0
                    height: 18
                    radius: 4
                    color: modelData.focused ? theme.borderStrong
                        : (wsMouse.containsMouse ? theme.hover
                        : (modelData.windowCount > 0 ? theme.hover : "transparent"))
                    border.width: modelData.urgent ? 1 : 0
                    border.color: theme.fg

                    Text {
                        anchors.centerIn: parent
                        text: wsPill.modelData.label
                        color: wsPill.modelData.focused ? theme.bg
                            : (wsPill.modelData.windowCount > 0 ? theme.dim : theme.faint)
                        font.family: theme.font
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activateWorkspace(wsPill.modelData)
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

        // ---------- center: clock + New Year countdown (Dec 31 only) ----------
        Row {
            id: clockRow
            visible: !bar.vertical && (config.showClock || config.isNewYearsEve)
            anchors.centerIn: parent
            spacing: 10

            Text {
                visible: config.showClock
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: theme.fg
                font.family: theme.font
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            Rectangle {
                visible: config.showClock && config.isNewYearsEve
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: theme.border
            }

            Text {
                visible: config.isNewYearsEve
                anchors.verticalCenter: parent.verticalCenter
                text: config.t.newYearIn + " " + config.newYearCountdown
                color: theme.borderStrong
                font.family: theme.font
                font.pixelSize: 11
                font.weight: Font.Medium
            }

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
                model: root.workspaces
                delegate: Rectangle {
                    id: vwsPill
                    required property var modelData
                    visible: modelData.id > 0
                    width: visible ? 22 : 0
                    height: 18
                    radius: 4
                    color: modelData.focused ? theme.borderStrong
                        : (vwsMouse.containsMouse ? theme.hover
                        : (modelData.windowCount > 0 ? theme.hover : "transparent"))
                    border.width: modelData.urgent ? 1 : 0
                    border.color: theme.fg
                    Text {
                        anchors.centerIn: parent
                        text: vwsPill.modelData.label
                        color: vwsPill.modelData.focused ? theme.bg
                            : (vwsPill.modelData.windowCount > 0 ? theme.dim : theme.faint)
                        font.family: theme.font
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                    MouseArea { id: vwsMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activateWorkspace(vwsPill.modelData) }
                }
            }
        }

        Text {
            id: verticalClock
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

        Text {
            visible: bar.vertical && config.isNewYearsEve
            anchors {
                top: verticalClock.bottom
                topMargin: 4
                horizontalCenter: parent.horizontalCenter
            }
            text: config.newYearCountdown
            color: theme.borderStrong
            font.family: theme.font
            font.pixelSize: 7
            font.weight: Font.Medium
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
            { label: config.t.logout,   cmd: config.isNiri
                ? ["niri", "msg", "action", "quit", "--skip-confirmation"]
                : ["hyprctl", "dispatch", "hl.dsp.exit()"] },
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

        GradientSurface {
            id: pmBox
            anchors.centerIn: parent
            width: 320
            height: pmCol.implicitHeight + 48
            gradientStart: theme.panelGradientStart
            gradientMid: theme.panelGradientMid
            gradientEnd: theme.panelGradientEnd
            verticalGradient: true
            snowfall: theme.snowfall
            snowColor: theme.fg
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
            "Departure Mono",
            "Hasklug Nerd Font Mono",
            "Maple Mono NF",
            "FiraCode Nerd Font",
            "Hack Nerd Font",
            "monospace"
        ]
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
            const opts = config.themeOptions;
            let i = opts.indexOf(config.effectiveThemeName);
            if (i < 0) i = 0;
            i = (i + dir + opts.length) % opts.length;
            config.themeName = opts[i];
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
            Quickshell.execDetached(["sh", "-c", "nohup sh -c 'sleep 0.4; pkill -x qs; sleep 0.2; exec qs -n' >/tmp/monoshell-restart.log 2>&1 &"]);
        }


        function cycleLayout() {
            if (config.isNiri) return;
            config.layoutMode = (config.layoutMode === "scrolling") ? "dwindle" : "scrolling";
            config.save();
            const nl = config.layoutMode;
            Quickshell.execDetached(["python3", "-c", "import os,re,sys; nl=sys.argv[1]; p=os.path.expanduser('~/.config/hypr/hyprland.lua'); s=open(p).read(); open(p,'w').write(re.sub(r'layout\\s*=\\s*\"[^\"]*\"', 'layout = \"'+nl+'\"', s, count=1))", nl]);
            Quickshell.execDetached(["hyprctl", "reload"]);
        }

        function cycleDockStyle(dir) {
            const opts = ["islands", "rail", "ledger", "tanzaku", "seal"];
            let i = opts.indexOf(config.dockStyle);
            if (i < 0) i = 0;
            i = (i + dir + opts.length) % opts.length;
            config.dockStyle = opts[i];
            config.save();
        }

        readonly property var rows: {
            const r = [
                { id: "font", label: config.t.font, value: config.fontFamily },
                { id: "clock", label: config.t.clock, value: config.showClock ? config.t.on : config.t.off },
                { id: "language", label: config.t.language, value: ({en:"English", uk:"Українська", pl:"Polski"})[config.locale] || "English" },
                { id: "theme", label: config.t.theme, value: config.palette.name },
                { id: "wallpaperColors", label: config.t.wallpaperColors, value: config.adaptToWallpaperColors ? config.t.on : config.t.off },
                { id: "barPosition", label: config.t.barPosition, value: ({top: config.t.posTop, bottom: config.t.posBottom, left: config.t.posLeft, right: config.t.posRight})[config.barPosition] || config.t.posTop }
            ];
            if (!config.isNiri)
                r.push({ id: "layout", label: config.t.layout, value: config.layoutMode });
            r.push({ id: "dockStyle", label: config.t.dockStyle, value: ({islands:"Islands", rail:"Rail", ledger:"Ledger", tanzaku:"Tanzaku", seal:"Seal"})[config.dockStyle] || config.dockStyle });
            r.push({ id: "setupWizard", label: config.t.setupWizard, value: config.t.runSetupWizard });
            return r;
        }

        function currentRowId() {
            return (currentIndex >= 0 && currentIndex < rows.length) ? rows[currentIndex].id : "";
        }

        function activateRow() {
            const id = currentRowId();
            if (id === "font") cycleFont(1);
            else if (id === "clock") toggleClock();
            else if (id === "language") cycleLocale(1);
            else if (id === "theme") cycleTheme(1);
            else if (id === "wallpaperColors") toggleWallpaperColors();
            else if (id === "barPosition") cycleBarPosition(1);
            else if (id === "layout") cycleLayout();
            else if (id === "dockStyle") cycleDockStyle(1);
            else if (id === "setupWizard") { hideMenu(); setupWizard.open(); }
        }

        function adjustRow(dir) {
            const id = currentRowId();
            if (id === "font") cycleFont(dir);
            else if (id === "clock") toggleClock();
            else if (id === "language") cycleLocale(dir);
            else if (id === "theme") cycleTheme(dir);
            else if (id === "wallpaperColors") toggleWallpaperColors();
            else if (id === "barPosition") cycleBarPosition(dir);
            else if (id === "layout") cycleLayout();
            else if (id === "dockStyle") cycleDockStyle(dir);
            else if (id === "setupWizard") { hideMenu(); setupWizard.open(); }
        }

        Timer { id: settingsTimer; interval: 50; onTriggered: settingsBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: settingsMenu.hideMenu() }

        GradientSurface {
            id: settingsBox
            anchors.centerIn: parent
            width: 460
            height: settingsCol.implicitHeight + 48
            gradientStart: theme.panelGradientStart
            gradientMid: theme.panelGradientMid
            gradientEnd: theme.panelGradientEnd
            verticalGradient: true
            snowfall: theme.snowfall
            snowColor: theme.fg
            border.width: 1
            border.color: theme.borderStrong
            focus: settingsMenu.shown

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { settingsMenu.hideMenu(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { settingsMenu.currentIndex = Math.min(settingsMenu.currentIndex + 1, settingsMenu.rows.length - 1); event.accepted = true; }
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
                    model: settingsMenu.rows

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
            bindUpdater.command = ["sh", "-c", "printf '%s' " + JSON.stringify(payload) + " | python3 " + JSON.stringify(Quickshell.shellDir + "/keybinds_helper.py") + " update && (hyprctl reload >/dev/null 2>&1 || niri msg action load-config-file >/dev/null 2>&1 || true)"];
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

        GradientSurface {
            id: kbBox
            anchors.centerIn: parent
            width: 760
            height: Math.min(parent.height - 80, 620)
            gradientStart: theme.panelGradientStart
            gradientMid: theme.panelGradientMid
            gradientEnd: theme.panelGradientEnd
            verticalGradient: true
            snowfall: theme.snowfall
            snowColor: theme.fg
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
        function finish() { close(true); Quickshell.execDetached(["sh", "-c", "nohup sh -c 'sleep 0.4; pkill -x qs; sleep 0.2; exec qs -n' >/tmp/monoshell-restart.log 2>&1 &"]); }

        function cycleLocale(dir) {
            const opts = ["en", "uk", "pl"];
            let i = opts.indexOf(config.locale);
            if (i < 0) i = 0;
            i = (i + dir + opts.length) % opts.length;
            config.locale = opts[i];
        }
        function cycleTheme(dir) {
            const opts = config.themeOptions;
            let i = opts.indexOf(config.effectiveThemeName);
            if (i < 0) i = 0;
            i = (i + dir + opts.length) % opts.length;
            config.themeName = opts[i];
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

        GradientSurface {
            id: wizardBox
            anchors.centerIn: parent
            width: 560
            height: wizardCol.implicitHeight + 48
            gradientStart: theme.panelGradientStart
            gradientMid: theme.panelGradientMid
            gradientEnd: theme.panelGradientEnd
            verticalGradient: true
            snowfall: theme.snowfall
            snowColor: theme.fg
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

        GradientSurface {
            id: calBox
            anchors.centerIn: parent
            width: 340
            height: calCol.implicitHeight + 40
            gradientStart: theme.panelGradientStart
            gradientMid: theme.panelGradientMid
            gradientEnd: theme.panelGradientEnd
            verticalGradient: true
            snowfall: theme.snowfall
            snowColor: theme.fg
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

        function showOverview() { currentIndex = 0; loadWindows(); shown = true; ovTimer.restart(); }
        function hideOverview() { shown = false; }
        function toggle() { if (shown) hideOverview(); else showOverview(); }

        function loadWindows() {
            const info = root.windowInfo || {};
            const wsLabel = {};
            const wsList = root.workspaces || [];
            for (let i = 0; i < wsList.length; i++) {
                const w = wsList[i];
                wsLabel[w.key] = String(w.label ?? w.name ?? "?");
            }
            const wins = [];
            for (const key in info) {
                const c = info[key];
                if (!c) continue;
                wins.push({
                    address: key,
                    title: c.t || "(untitled)",
                    className: c.c || c.wn || "",
                    workspace: wsLabel[c.w] ?? (c.wn || "?"),
                    workspaceId: Number(c.w || 0)
                });
            }
            wins.sort((a, b) => (a.workspaceId - b.workspaceId) || a.className.localeCompare(b.className));
            windowsModel = wins;
            if (currentIndex >= wins.length) currentIndex = Math.max(0, wins.length - 1);
        }

        function focusWindow(addr, wsId) {
            if (!addr) return;
            hideOverview();
            Quickshell.execDetached(["python3", Quickshell.shellDir + "/wm_helper.py", "focus-window", String(addr)]);
        }

        Timer { id: ovTimer; interval: 50; onTriggered: ovBox.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: overview.hideOverview() }

        GradientSurface {
            id: ovBox
            anchors.centerIn: parent
            width: Math.min(parent.width - 120, 980)
            height: Math.min(parent.height - 120, 640)
            gradientStart: theme.panelGradientStart
            gradientMid: theme.panelGradientMid
            gradientEnd: theme.panelGradientEnd
            verticalGradient: true
            snowfall: theme.snowfall
            snowColor: theme.fg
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
        id: launcher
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
        command: ["python3", Quickshell.shellDir + "/wallpaper_helper.py", "get"]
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


    DockSurface {
        id: dock
        service: dockService
        theme: dockTheme
        enabled: !sessionLock.locked
    }

    DockMenuOverlay {
        id: dockMenuOverlay
        dock: dockService
        theme: dockTheme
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
