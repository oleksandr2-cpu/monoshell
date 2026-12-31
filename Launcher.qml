// Monochrome application launcher (rofi drun replacement).
// Big centered black panel, thin gray border, "Search..." field, text-only list.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: launcher

    property bool shown: false
    property bool celebrating: false
    property var results: []
    property var cfg: null

    readonly property var t: cfg ? cfg.t : ({ search: "Search...", noMatches: "no matches" })
    readonly property string mono: cfg ? cfg.fontFamily : "Iosevka Nerd Font"
    property var launchCounts: ({})

    readonly property var p: cfg ? cfg.palette : ({
        panelBg: "#000000", panelBgAlpha: "#0c0c0cf2", borderStrong: "#ffffff",
        fg: "#f2f2f2", text: "#c9c9c9", dim: "#8a8a8a", faint: "#5f5f5f", sel: "#2a2a2a", border: "#333333", bg: "#0b0b0b"
    })
    readonly property color colBg: p.panelBg
    readonly property color colBgStart: p.panelGradientStart || p.panelBg
    readonly property color colBgMid: p.panelGradientMid || p.panelBg
    readonly property color colBgEnd: p.panelGradientEnd || p.panelBg
    readonly property color colBorder: p.borderStrong
    readonly property color colFg: p.fg
    readonly property color colText: p.text
    readonly property color colDim: p.dim
    readonly property color colFaint: p.faint
    readonly property color colSel: p.sel


    visible: shown
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-launcher"

    function showLauncher() {
        celebrationTimer.stop();
        celebrating = false;
        shown = true;
        queryInput.text = "";
        refresh();
        focusTimer.restart();
    }

    function hideLauncher() {
        celebrationTimer.stop();
        celebrating = false;
        shown = false;
    }

    function startCelebration() {
        celebrating = true;
        shown = true;
        queryInput.text = "";
        results = [];
        celebrationTimer.restart();
        focusTimer.restart();
    }

    function toggle() {
        if (shown)
            hideLauncher();
        else
            showLauncher();
    }

    function setQuery(text) {
        showLauncher();
        queryInput.text = text;
    }

    function subsequence(haystack, needle) {
        let i = 0;
        for (let j = 0; j < haystack.length && i < needle.length; j++) {
            if (haystack[j] === needle[i])
                i++;
        }
        return i === needle.length;
    }

    function score(entry, q) {
        if (q.length === 0)
            return 1;

        const name = entry.name.toLowerCase();
        const id = entry.id.toLowerCase();
        const generic = (entry.genericName || "").toLowerCase();
        const keywords = (entry.keywords || []).join(" ").toLowerCase();

        if (name === q)
            return 1000;
        if (name.startsWith(q))
            return 900 - name.length;

        const at = name.indexOf(q);
        if (at > 0)
            return 700 - at;
        if (generic.startsWith(q))
            return 500;
        if (generic.indexOf(q) >= 0)
            return 400;
        if (keywords.indexOf(q) >= 0)
            return 300;
        if (id.indexOf(q) >= 0)
            return 250;
        if (subsequence(name, q))
            return 100;
        return 0;
    }

    function refresh() {
        const q = queryInput.text.trim().toLowerCase();
        const all = DesktopEntries.applications.values;
        const found = [];

        for (let i = 0; i < all.length; i++) {
            const entry = all[i];
            if (!entry || entry.noDisplay || !entry.name)
                continue;
            const s = score(entry, q);
            if (s > 0)
                found.push({ entry: entry, score: s });
        }

        found.sort((a, b) => {
            if (b.score !== a.score)
                return b.score - a.score;
            const usageDifference = (launchCounts[b.entry.id] || 0) - (launchCounts[a.entry.id] || 0);
            if (usageDifference !== 0)
                return usageDifference;
            return a.entry.name.toLowerCase().localeCompare(b.entry.name.toLowerCase());
        });

        results = found.map(x => x.entry);
        appList.currentIndex = results.length > 0 ? 0 : -1;
    }

    function moveSelection(delta) {
        if (results.length === 0)
            return;
        let i = appList.currentIndex + delta;
        if (i < 0)
            i = results.length - 1;
        if (i >= results.length)
            i = 0;
        appList.currentIndex = i;
    }

    function runEntry(entry) {
        hideLauncher();
        if (!entry)
            return;

        const counts = Object.assign({}, launchCounts);
        counts[entry.id] = (counts[entry.id] || 0) + 1;
        launchCounts = counts;
        usageFile.setText(JSON.stringify(launchCounts));

        if (entry.runInTerminal) {
            const cmd = ["kitty", "-e"];
            for (let i = 0; i < entry.command.length; i++)
                cmd.push(entry.command[i]);
            Quickshell.execDetached({ command: cmd, workingDirectory: entry.workingDirectory });
        } else {
            entry.execute();
        }
    }

    function runCurrent() {
        if (appList.currentIndex >= 0 && appList.currentIndex < results.length)
            runEntry(results[appList.currentIndex]);
    }

    onShownChanged: {
        if (shown) {
            if (!celebrating) {
                queryInput.text = "";
                refresh();
            }
            focusTimer.restart();
        } else {
            celebrationTimer.stop();
        }
    }

    Timer {
        id: focusTimer
        interval: 60
        onTriggered: {
            if (launcher.celebrating)
                celebrationItem.forceActiveFocus();
            else
                queryInput.forceActiveFocus();
        }
    }

    Timer {
        id: celebrationTimer
        interval: 15000
        repeat: false
        onTriggered: launcher.hideLauncher()
    }

    FileView {
        id: usageFile
        path: Qt.resolvedUrl("launcher-usage.json")
        preload: true
        watchChanges: true

        onLoaded: {
            try {
                const saved = JSON.parse(text() || "{}");
                launcher.launchCounts = saved && typeof saved === "object" && !Array.isArray(saved) ? saved : {};
            } catch (e) {
                launcher.launchCounts = {};
                console.warn("Could not read launcher usage history:", e);
            }
            launcher.refresh();
        }
    }

    // Full-screen click-catcher: clicking outside the panel closes the launcher.
    MouseArea {
        anchors.fill: parent
        onClicked: launcher.hideLauncher()
    }

    GradientSurface {
        id: panel
        visible: !launcher.celebrating

        anchors.centerIn: parent
        width: Math.round(parent.width * 0.36)
        height: Math.round(parent.height * 0.42)
        gradientStart: launcher.colBgStart
        gradientMid: launcher.colBgMid
        gradientEnd: launcher.colBgEnd
        verticalGradient: true
        snowfall: launcher.p.snowfall === true
        snowColor: launcher.p.fg
        border.width: 1
        border.color: launcher.colBorder

        // Absorb clicks on the panel itself.
        MouseArea {
            anchors.fill: parent
        }

        // Left half: simple launcher mark.
        Image {
            anchors {
                verticalCenter: parent.verticalCenter
                horizontalCenter: parent.horizontalCenter
                horizontalCenterOffset: -panel.width * 0.28
            }
            width: 212
            height: 232
            source: Qt.resolvedUrl("arch-logo.png")
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        // Right half: search + results.
        Item {
            id: content

            x: panel.width * 0.49
            y: 0
            width: panel.width * 0.49 - 20
            height: panel.height

            Item {
                id: search

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    topMargin: 18
                }
                height: 48

                TextInput {
                    id: queryInput

                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    color: launcher.colFg
                    selectionColor: launcher.colFg
                    selectedTextColor: launcher.colBg
                    font.family: launcher.mono
                    font.pixelSize: 20
                    clip: true

                    onTextChanged: launcher.refresh()

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            launcher.hideLauncher();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down) {
                            launcher.moveSelection(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            launcher.moveSelection(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_PageDown) {
                            launcher.moveSelection(10);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_PageUp) {
                            launcher.moveSelection(-10);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Home) {
                            if (launcher.results.length > 0)
                                appList.currentIndex = 0;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_End) {
                            if (launcher.results.length > 0)
                                appList.currentIndex = launcher.results.length - 1;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            launcher.runCurrent();
                            event.accepted = true;
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: queryInput.text.length === 0
                    text: launcher.t.search
                    color: launcher.colDim
                    font.family: launcher.mono
                    font.pixelSize: 20
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: launcher.colBorder
                }
            }

            ListView {
                id: appList

                anchors {
                    top: search.bottom
                    topMargin: 6
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    bottomMargin: 16
                }

                clip: true
                spacing: 0
                currentIndex: -1
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                highlightResizeDuration: 0
                highlightFollowsCurrentItem: true

                model: launcher.results

                highlight: Rectangle {
                    width: ListView.view ? ListView.view.width : 0
                    height: 44
                    color: launcher.colSel
                }

                delegate: Item {
                    id: row

                    required property var modelData
                    required property int index

                    width: appList.width
                    height: 44

                    Row {
                        anchors {
                            left: parent.left
                            leftMargin: 12
                            right: parent.right
                            rightMargin: 12
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 12

                        Image {
                            width: 24
                            height: 24
                            source: Quickshell.iconPath(row.modelData.icon || "", "application-x-executable")
                            sourceSize: Qt.size(24, 24)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        Text {
                            width: parent.width - 36
                            height: 28
                            verticalAlignment: Text.AlignVCenter
                            text: row.modelData.name
                            color: ListView.isCurrentItem ? launcher.colFg : launcher.colText
                            font.family: launcher.mono
                            font.pixelSize: 19
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: appList.currentIndex = row.index
                        onClicked: {
                            appList.currentIndex = row.index;
                            launcher.runEntry(row.modelData);
                        }
                    }
                }

                onCurrentIndexChanged: {
                    if (currentIndex >= 0)
                        positionViewAtIndex(currentIndex, ListView.Contain);
                }
            }

            Text {
                anchors.centerIn: appList
                visible: launcher.results.length === 0
                text: launcher.t.noMatches
                color: launcher.colFaint
                font.family: launcher.mono
                font.pixelSize: 19
            }
        }
    }

    // Full-screen New Year celebration overlay: no app list, only snowflakes
    // and the greeting. Click or press any key to dismiss; auto-closes after 15s.
    Item {
        id: celebrationItem

        anchors.fill: parent
        visible: launcher.celebrating
        focus: launcher.celebrating

        GradientSurface {
            anchors.fill: parent
            gradientStart: launcher.colBgStart
            gradientMid: launcher.colBgMid
            gradientEnd: launcher.colBgEnd
            verticalGradient: true
            snowfall: true
            snowColor: launcher.colFg
            snowCount: 120
        }

        MouseArea {
            anchors.fill: parent
            onClicked: launcher.hideLauncher()
        }

        Text {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1400)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Happy New Year!"
            color: launcher.colFg
            font.family: launcher.mono
            font.pixelSize: Math.max(36, Math.min(parent.width * 0.065, 104))
            font.weight: Font.DemiBold
            style: Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.45)
        }

        Keys.onPressed: (event) => {
            launcher.hideLauncher();
            event.accepted = true;
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void { launcher.toggle() }
        function show(): void { launcher.showLauncher() }
        function hide(): void { launcher.hideLauncher() }
        function celebrate(): void { launcher.startCelebration() }
        function setQuery(text: string): void { launcher.setQuery(text) }
        function activate(): void { launcher.runCurrent() }
    }
}
