// Monochrome wallpaper switcher overlay with preview.
// Lists images from ~/Pictures/Wallpapers and applies with swaybg.

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root

    property bool shown: false
    property string wallpapersDir: (cfg && cfg.wallpaperDir && cfg.wallpaperDir.length > 0)
        ? cfg.wallpaperDir : (Quickshell.env("HOME") + "/Pictures/Wallpapers")
    property string currentWall: ""
    property string currentPath: ""
    property string selectedPath: ""
    property var cfg: null

    readonly property var t: cfg ? cfg.t : ({
        wallpapers: "Wallpapers",
        noWallpapers: "no wallpapers found",
        wallpaperHint: "Enter apply   Esc cancel   j/k or arrows navigate",
        noSelection: "no selection",
        loading: "loading...",
        previewUnavailable: "preview unavailable"
    })

    readonly property var p: cfg ? cfg.palette : ({
        panelBg: "#000000", borderStrong: "#ffffff", fg: "#f2f2f2",
        text: "#c9c9c9", dim: "#7a7a7a", sel: "#2a2a2a", border: "#333333", bg: "#0a0a0a"
    })
    readonly property color colBg: p.panelBg
    readonly property color colBgStart: p.panelGradientStart || p.panelBg
    readonly property color colBgMid: p.panelGradientMid || p.panelBg
    readonly property color colBgEnd: p.panelGradientEnd || p.panelBg
    readonly property color colBorder: p.borderStrong
    readonly property color colFg: p.fg
    readonly property color colDim: p.text
    readonly property color colSel: p.sel
    readonly property string mono: cfg ? cfg.fontFamily : "Iosevka Nerd Font"

    visible: shown
    color: "transparent"
    exclusiveZone: 0

    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-wallpapers"

    function showSwitcher() { shown = true; detectCurrent.running = true; focusTimer.restart(); }
    function hideSwitcher() { shown = false; }
    function toggle() { if (shown) hideSwitcher(); else showSwitcher(); }

    function syncSelection() {
        if (list.currentIndex >= 0 && list.currentIndex < wallpapers.count)
            root.selectedPath = wallpapers.get(list.currentIndex, "filePath");
        else
            root.selectedPath = "";
    }

    function applyWallpaper(path) {
        if (!path || path.length === 0)
            return;
        root.currentWall = path;
        root.currentPath = path;
        // Apply now and persist for the active compositor.
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/wallpaper_helper.py", "set", path]);
        if (cfg && cfg.adaptToWallpaperColors)
            cfg.extractWallpaperPalette(path);
        hideSwitcher();
    }

    Timer {
        id: focusTimer
        interval: 50
        onTriggered: { list.forceActiveFocus(); root.syncSelection(); }
    }

    Process {
        id: detectCurrent
        command: ["python3", Quickshell.shellDir + "/wallpaper_helper.py", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = String(text || "").trim();
                if (p.length > 0) {
                    root.currentPath = p;
                    for (let i = 0; i < wallpapers.count; i++) {
                        if (wallpapers.get(i, "filePath") === p) {
                            list.currentIndex = i;
                            break;
                        }
                    }
                }
            }
        }
    }

    FolderListModel {
        id: wallpapers
        folder: "file://" + root.wallpapersDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
        showDirs: false
        showHidden: false
        sortField: FolderListModel.Name
        onCountChanged: {
            if (list.currentIndex >= count)
                list.currentIndex = count - 1;
            if (list.currentIndex < 0 && count > 0)
                list.currentIndex = 0;
            root.syncSelection();
        }
    }

    MouseArea { anchors.fill: parent; onClicked: root.hideSwitcher() }

    GradientSurface {
        id: box
        anchors.centerIn: parent
        width: Math.min(980, parent.width - 120)
        height: Math.min(560, parent.height - 120)
        gradientStart: root.colBgStart
        gradientMid: root.colBgMid
        gradientEnd: root.colBgEnd
        verticalGradient: true
        snowfall: root.p.snowfall === true
        snowColor: root.p.fg
        border.width: 1
        border.color: root.colBorder

        MouseArea { anchors.fill: parent }

        // Header
        Column {
            id: header
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
            spacing: 6

            Text {
                text: root.t.wallpapers
                color: root.colFg
                font.family: root.mono
                font.pixelSize: 20
            }

            Text {
                text: root.wallpapersDir
                color: root.colDim
                font.family: root.mono
                font.pixelSize: 11
                bottomPadding: 8
            }

            Rectangle { width: parent.width; height: 1; color: root.p.border }
        }

        // Left: list
        ListView {
            id: list
            anchors {
                left: parent.left
                top: header.bottom
                bottom: hint.top
                margins: 24
                topMargin: 14
                bottomMargin: 10
            }
            width: Math.round((box.width - 72) * 0.38)
            clip: true
            model: wallpapers
            currentIndex: 0
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0

            onCurrentIndexChanged: root.syncSelection()

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) { root.hideSwitcher(); event.accepted = true; }
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) { list.incrementCurrentIndex(); event.accepted = true; }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) { list.decrementCurrentIndex(); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (list.currentIndex >= 0 && list.currentIndex < wallpapers.count)
                        root.applyWallpaper(wallpapers.get(list.currentIndex, "filePath"));
                    event.accepted = true;
                }
            }

            delegate: Rectangle {
                required property string fileName
                required property string filePath
                required property int index

                readonly property bool isCurrent: root.currentPath === filePath

                width: list.width
                height: 36
                color: ListView.isCurrentItem ? root.colSel : "transparent"

                Text {
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 10 }
                    text: (isCurrent ? "● " : "  ") + fileName
                    color: ListView.isCurrentItem ? root.colFg : (isCurrent ? root.colFg : root.colDim)
                    font.family: root.mono
                    font.pixelSize: 15
                    elide: Text.ElideMiddle
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: list.currentIndex = index
                    onClicked: root.applyWallpaper(filePath)
                }
            }

            Text {
                anchors.centerIn: parent
                visible: wallpapers.count === 0
                text: root.t.noWallpapers
                color: root.colDim
                font.family: root.mono
                font.pixelSize: 14
            }
        }

        // Divider
        Rectangle {
            id: divider
            anchors {
                top: header.bottom
                bottom: hint.top
                left: list.right
                topMargin: 14
                bottomMargin: 10
                leftMargin: 12
            }
            width: 1
            color: root.p.border
        }

        // Right: preview
        Item {
            id: previewPane
            anchors {
                top: header.bottom
                bottom: hint.top
                left: divider.right
                right: parent.right
                margins: 24
                topMargin: 14
                bottomMargin: 10
                leftMargin: 12
            }

            Rectangle {
                id: previewFrame
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    bottom: previewName.top
                    bottomMargin: 10
                }
                color: root.p.bg
                border.width: 1
                border.color: root.p.border

                Image {
                    id: previewImage
                    anchors.fill: parent
                    anchors.margins: 1
                    source: root.selectedPath !== "" ? "file://" + root.selectedPath : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    cache: true
                    sourceSize.width: Math.round(width * 2)
                    sourceSize.height: Math.round(height * 2)
                }

                Text {
                    anchors.centerIn: parent
                    visible: previewImage.status !== Image.Ready
                    text: root.selectedPath === "" ? root.t.noSelection : (previewImage.status === Image.Loading ? root.t.loading : root.t.previewUnavailable)
                    color: root.colDim
                    font.family: root.mono
                    font.pixelSize: 13
                }
            }

            Text {
                id: previewName
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                text: root.selectedPath !== "" ? root.selectedPath.split("/").pop() : ""
                color: root.colDim
                font.family: root.mono
                font.pixelSize: 12
                elide: Text.ElideMiddle
                horizontalAlignment: Text.AlignHCenter
            }
        }

        Text {
            id: hint
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24; bottomMargin: 16 }
            text: root.t.wallpaperHint
            color: root.colDim
            font.family: root.mono
            font.pixelSize: 11
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.toggle(); }
        function show(): void { root.showSwitcher(); }
        function hide(): void { root.hideSwitcher(); }
    }
}
