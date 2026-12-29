import QtQuick
import Quickshell

// Shared dock model for monoshell: pins, running windows and actions, adapted
// from Ryoku's dock service to monoshell's compositor window state and config file.
QtObject {
    id: service

    required property var config
    required property var winState

    property var _entryCache: ({})
    property var _idCache: ({})
    property var _iconCache: ({})

    readonly property string style: service.config.dockStyle || "islands"

    function cfg(key, fallback) {
        if (key === "style") return service.style;
        if (key === "size") return 44;
        if (key === "magnify") return true;
        if (key === "labels") return true;
        if (key === "shadow") return true;
        if (key === "frost") return false;
        if (key === "autohide") return true;
        if (key === "edgeGap") return 0;
        if (key === "windowPreviews") return false;
        if (key === "media") return false;
        if (key === "enabled") return true;
        return fallback;
    }

    function resolvedEdge() {
        const barEdge = service.config.barPosition;
        if (barEdge === "bottom") return "top";
        if (barEdge === "left") return "right";
        if (barEdge === "right") return "left";
        return "bottom";
    }

    function shQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'";
    }

    function plainId(value) {
        return String(value ?? "").trim().replace(/\.desktop$/i, "");
    }

    function entryIdCandidates(value) {
        const raw = String(value ?? "").trim();
        if (!raw) return [];
        if (/\.desktop$/i.test(raw)) {
            const bare = raw.replace(/\.desktop$/i, "");
            return bare ? [raw, bare] : [raw];
        }
        return [raw, raw + ".desktop"];
    }

    function entryFor(value) {
        const raw = String(value ?? "").trim();
        if (!raw) return null;
        const key = raw.toLowerCase();
        if (key in service._entryCache) return service._entryCache[key];

        let found = null;
        for (const id of service.entryIdCandidates(raw)) {
            try {
                const entry = DesktopEntries.heuristicLookup(id);
                if (entry) { found = entry; break; }
            } catch (e) {}
        }
        if (!found) {
            const cls = raw.toLowerCase().replace(/\.desktop$/i, "");
            const apps = DesktopEntries.applications.values || [];
            for (let i = 0; i < apps.length; i++) {
                const a = apps[i];
                const id = String(a.id || "").toLowerCase().replace(/\.desktop$/i, "");
                if (!id) continue;
                if (id === cls || id.startsWith(cls) || cls.startsWith(id)) { found = a; break; }
            }
        }
        service._entryCache[key] = found;
        return found;
    }

    function canonicalId(value) {
        const raw = String(value ?? "").trim();
        if (!raw) return "";
        const key = raw.toLowerCase();
        if (key in service._idCache) return service._idCache[key];
        const entry = service.entryFor(raw);
        const id = entry && entry.id ? String(entry.id) : service.plainId(raw).toLowerCase();
        service._idCache[key] = id;
        return id;
    }

    function sameApp(a, b) {
        const left = service.canonicalId(a);
        return left.length > 0 && left === service.canonicalId(b);
    }

    function appLabel(className) {
        const e = service.entryFor(className);
        return (e && e.name) ? String(e.name) : String(className || "");
    }

    function iconFor(className) {
        const raw = String(className ?? "").trim();
        if (!raw) return "";
        const e = service.entryFor(raw);
        const name = (e && e.icon) ? String(e.icon) : raw.toLowerCase();
        if (!name) return "";
        if (name in service._iconCache) return service._iconCache[name];
        const path = Quickshell.iconPath(name, "application-default-icon");
        service._iconCache[name] = path;
        return path;
    }

    // Running windows, grouped under canonical desktop-entry ids and ordered
    // by pid (then address) like Ryoku's running-unpinned run.
    readonly property var clients: {
        const info = service.winState ? (service.winState.windowInfo || {}) : {};
        const out = [];
        for (const k in info) {
            const c = info[k] || {};
            const cls = String(c.c || "");
            if (!cls) continue;
            out.push({
                className: service.canonicalId(cls),
                rawClass: cls,
                address: String(k),
                workspace: Number(c.w || 0),
                workspaceName: String(c.wn || ""),
                pid: Number(c.p || 0),
                title: String(c.t || "")
            });
        }
        out.sort((a, b) => (a.pid - b.pid) || (a.address < b.address ? -1 : a.address > b.address ? 1 : 0));
        return out;
    }

    readonly property var activeClient: {
        const key = service.winState ? String(service.winState.activeWindowKey || "") : "";
        const list = service.clients;
        for (let i = 0; i < list.length; ++i)
            if (list[i].address === key) return list[i];
        return null;
    }
    readonly property bool anyFocused: service.winState ? String(service.winState.activeWindowKey || "") !== "" : false
    readonly property string activeClass: service.activeClient ? service.activeClient.className : ""

    function countFor(className) {
        const list = service.clients;
        let n = 0;
        for (let i = 0; i < list.length; ++i)
            if (service.sameApp(list[i].className, className)) ++n;
        return n;
    }

    function normalizedPins(values) {
        const out = [];
        for (const value of Array.from(values ?? [])) {
            const raw = value && typeof value === "object"
                ? (value.desktop_id ?? value.appClass ?? value.desktopId ?? value.id ?? "")
                : value;
            const id = service.canonicalId(raw);
            if (id.length > 0 && !out.includes(id)) out.push(id);
        }
        return out;
    }

    function starterPins() {
        const out = [];
        for (const className of ["kitty", "chromium", "nautilus"]) {
            const e = service.entryFor(className);
            if (e) {
                const id = service.canonicalId(className);
                if (id.length > 0 && !out.includes(id)) out.push(id);
            }
        }
        return out;
    }

    function pinnedOrStarter() {
        const p = service.normalizedPins(service.config.pinnedDockApps || []);
        if (p.length || service.config.dockPinsConfigured === true) return p;
        return service.starterPins();
    }

    function pin(pinned, className) {
        const pins = service.normalizedPins(pinned);
        const id = service.canonicalId(className);
        return id.length > 0 && !pins.includes(id) ? pins.concat([id]) : pins;
    }

    function unpin(pinned, className) {
        const id = service.canonicalId(className);
        return service.normalizedPins(pinned).filter(pinId => pinId !== id);
    }

    function setPinned(array) {
        const pins = service.normalizedPins(array);
        const apps = [];
        for (const id of pins) {
            const e = service.entryFor(id);
            apps.push({
                desktopId: e && e.id ? String(e.id) : id,
                appClass: id,
                name: e && e.name ? String(e.name) : id,
                icon: e && e.icon ? String(e.icon) : id
            });
        }
        service.config.pinnedDockApps = apps;
        service.config.dockPinsConfigured = true;
        service.config.save();
    }

    function togglePin(className) {
        const pins = service.pinnedOrStarter();
        service.setPinned(pins.includes(service.canonicalId(className))
            ? service.unpin(pins, className) : service.pin(pins, className));
    }

    function launch(className) {
        const e = service.entryFor(className);
        const id = e && e.id ? String(e.id) : service.canonicalId(className);
        if (id !== "") {
            const arg = service.shQuote(id.replace(/\.desktop$/i, ""));
            Quickshell.execDetached(["sh", "-c", "cd \"$HOME\" && exec gtk-launch " + arg]);
            return;
        }
        const raw = String(className || "");
        if (raw !== "") {
            Quickshell.execDetached(["sh", "-c", "cd \"$HOME\" && exec " + service.shQuote(raw)]);
        }
    }

    function focusAddress(addr) {
        if (!addr) return;
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/wm_helper.py", "focus-window", String(addr)]);
    }

    function activate(className) {
        const id = service.canonicalId(className);
        const matches = [];
        const list = service.clients;
        for (let i = 0; i < list.length; ++i)
            if (service.sameApp(list[i].className, id)) matches.push(list[i]);
        if (matches.length === 0) {
            service.launch(id);
            return;
        }
        matches.sort((a, b) => a.address < b.address ? -1 : (a.address > b.address ? 1 : 0));
        const activeKey = service.winState ? String(service.winState.activeWindowKey || "") : "";
        const idx = matches.findIndex(m => m.address === activeKey);
        let target;
        if (idx >= 0) {
            target = matches[(idx + 1) % matches.length];
        } else {
            const active = service.activeClient;
            target = (active && active.workspace ? matches.find(m => m.workspace === active.workspace) : null) || matches[0];
        }
        if (target) service.focusAddress(target.address);
    }

    function closeAll(className) {
        const list = service.clients;
        for (let i = 0; i < list.length; ++i) {
            if (service.sameApp(list[i].className, className)) {
                Quickshell.execDetached(["python3", Quickshell.shellDir + "/wm_helper.py", "close-window", String(list[i].address)]);
            }
        }
    }

    // ── right-click context menu ─────────────────────────────────────────────
    property string menuClass: ""
    property bool menuPinned: false
    property int menuCount: 0
    property real menuGx: 0
    property real menuGy: 0
    property string menuScreen: ""
    property string menuEdge: "bottom"
    property real menuEdgeClear: 54
    readonly property bool menuOpen: service.menuClass !== ""

    function openMenu(className, pinned, count, gx, gy, screenName, edge, edgeClear) {
        service.menuClass = className;
        service.menuPinned = pinned;
        service.menuCount = count;
        service.menuGx = gx;
        service.menuGy = gy;
        service.menuScreen = screenName;
        service.menuEdge = edge;
        service.menuEdgeClear = edgeClear;
    }

    function closeMenu() { service.menuClass = ""; }

    function menuActOpen() {
        if (service.menuCount > 0) service.launch(service.menuClass);
        else service.activate(service.menuClass);
        service.closeMenu();
    }

    function menuActPin() {
        const pins = service.pinnedOrStarter();
        service.setPinned(service.menuPinned
            ? service.unpin(pins, service.menuClass)
            : service.pin(pins, service.menuClass));
        service.closeMenu();
    }

    function menuActClose() {
        service.closeAll(service.menuClass);
        service.closeMenu();
    }
}
