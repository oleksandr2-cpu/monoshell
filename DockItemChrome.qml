pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// Static per-item chrome for every dock style except islands. Ported from
// Ryoku's DockItemChrome.qml and themed via DockTheme.
Item {
    id: chrome

    required property var item
    required property var band

    readonly property string style: chrome.band.style
    readonly property bool horizontal: chrome.item.horizontal
    readonly property string edge: chrome.item.edge
    readonly property var theme: chrome.band.theme

    readonly property bool outerTop: chrome.horizontal && chrome.edge === "top"
    readonly property bool outerBottom: chrome.horizontal && chrome.edge === "bottom"
    readonly property bool outerLeft: !chrome.horizontal && chrome.edge === "left"
    readonly property bool outerRight: !chrome.horizontal && chrome.edge === "right"

    readonly property int total: chrome.band.pins.length + chrome.band.running.length
    readonly property bool firstCell: chrome.item.ordinal === 0
    readonly property bool lastCell: chrome.item.ordinal === chrome.total - 1

    Loader {
        anchors.fill: parent
        sourceComponent: chrome.style === "rail" ? railC
            : chrome.style === "ledger" ? ledgerC
            : chrome.style === "tanzaku" ? tanzakuC
            : chrome.style === "seal" ? sealC
            : null
    }

    // ── rail: a bone underline on the outer edge ──────────────────────────────
    Component {
        id: railC
        Item {
            id: rail
            anchors.fill: parent
            readonly property real inset: 10
            readonly property real thick: chrome.item.count === 1 ? 1 : 2
            Rectangle {
                visible: chrome.item.count >= 1
                color: chrome.band.bone
                width: chrome.horizontal ? chrome.band.baseSize - rail.inset : rail.thick
                height: chrome.horizontal ? rail.thick : chrome.band.baseSize - rail.inset
                anchors.horizontalCenter: chrome.horizontal ? rail.horizontalCenter : undefined
                anchors.verticalCenter: chrome.horizontal ? undefined : rail.verticalCenter
                anchors.top: chrome.outerTop ? rail.top : undefined
                anchors.bottom: chrome.outerBottom ? rail.bottom : undefined
                anchors.left: chrome.outerLeft ? rail.left : undefined
                anchors.right: chrome.outerRight ? rail.right : undefined
            }
        }
    }

    // ── ledger: a numbered cell with active inversion ─────────────────────────
    Component {
        id: ledgerC
        Item {
            id: ledger
            anchors.fill: parent
            readonly property real r: chrome.band.radius

            Rectangle {
                visible: chrome.item.isActive
                anchors.fill: parent
                color: chrome.band.bone
                topLeftRadius:     chrome.firstCell ? ledger.r : 0
                bottomRightRadius: chrome.lastCell ? ledger.r : 0
                topRightRadius:    (chrome.horizontal ? chrome.lastCell : chrome.firstCell) ? ledger.r : 0
                bottomLeftRadius:  (chrome.horizontal ? chrome.firstCell : chrome.lastCell) ? ledger.r : 0
                Behavior on color { enabled: chrome.band.animate; ColorAnimation { duration: 150 } }
            }

            Rectangle {
                visible: chrome.item.ordinal > 0
                    && !(chrome.band.sepShown && chrome.item.ordinal === chrome.band.pins.length)
                color: chrome.band.hairline
                width: chrome.horizontal ? 1 : chrome.band.baseSize
                height: chrome.horizontal ? chrome.band.baseSize : 1
                x: chrome.horizontal ? -chrome.band.gap / 2 : 0
                y: chrome.horizontal ? 0 : -chrome.band.gap / 2
            }

            Text {
                text: (chrome.item.ordinal + 1 < 10 ? "0" : "") + (chrome.item.ordinal + 1)
                color: chrome.item.isActive ? chrome.band.inkOnBone : chrome.band.inkFaint
                font.family: chrome.theme.monoFont
                font.pixelSize: 8
                anchors.margins: 4
                anchors.left:   (chrome.horizontal || chrome.outerRight) ? ledger.left : undefined
                anchors.right:  (!chrome.horizontal && chrome.outerLeft) ? ledger.right : undefined
                anchors.top:    (chrome.outerBottom || !chrome.horizontal) ? ledger.top : undefined
                anchors.bottom: chrome.outerTop ? ledger.bottom : undefined
            }
        }
    }

    // ── tanzaku: hanging paper strip with two-letter abbreviation ─────────────
    Component {
        id: tanzakuC
        Item {
            id: tanzaku
            anchors.fill: parent
            readonly property bool run: chrome.item.count >= 1
            readonly property real r: chrome.band.radius
            readonly property string appName: chrome.band.dock.appLabel(chrome.item.className)
            readonly property string abbr: tanzaku.appName.substring(0, 2).toUpperCase()

            GradientSurface {
                id: strip
                anchors.fill: parent
                anchors.topMargin:    chrome.outerTop ? -chrome.band.edgeReach : 0
                anchors.bottomMargin: chrome.outerBottom ? -chrome.band.edgeReach : 0
                anchors.leftMargin:   chrome.outerLeft ? -chrome.band.edgeReach : 0
                anchors.rightMargin:  chrome.outerRight ? -chrome.band.edgeReach : 0
                gradientStart: tanzaku.run ? chrome.band.bone : chrome.band.theme.surfaceContainerGradientStart
                gradientMid: tanzaku.run ? chrome.band.bone : chrome.band.theme.surfaceContainerGradientMid
                gradientEnd: tanzaku.run ? chrome.band.bone : chrome.band.theme.surfaceContainerGradientEnd
                verticalGradient: !chrome.horizontal
                border.width: 1
                border.color: chrome.band.hairline
                topLeftRadius:     (chrome.outerBottom || chrome.outerRight) ? tanzaku.r : 0
                topRightRadius:    (chrome.outerBottom || chrome.outerLeft) ? tanzaku.r : 0
                bottomLeftRadius:  (chrome.outerTop || chrome.outerRight) ? tanzaku.r : 0
                bottomRightRadius: (chrome.outerTop || chrome.outerLeft) ? tanzaku.r : 0

                RectangularShadow {
                    anchors.fill: parent
                    radius: tanzaku.r
                    blur: 12
                    spread: 0
                    offset: chrome.horizontal
                        ? Qt.vector2d(0, chrome.edge === "bottom" ? -2 : 2)
                        : Qt.vector2d(chrome.edge === "right" ? -2 : 2, 0)
                    color: Qt.rgba(chrome.theme.shadow.r, chrome.theme.shadow.g, chrome.theme.shadow.b, 0.5)
                    visible: chrome.band.shadow
                    z: -1
                }
            }

            Text {
                text: tanzaku.abbr
                color: tanzaku.run ? chrome.band.inkOnBone : chrome.band.inkFaint
                font.family: chrome.theme.monoFont
                font.pixelSize: 9
                font.weight: Font.Medium
                anchors.margins: 3
                anchors.horizontalCenter: chrome.horizontal ? strip.horizontalCenter : undefined
                anchors.verticalCenter: chrome.horizontal ? undefined : strip.verticalCenter
                anchors.top: chrome.outerTop ? strip.top : undefined
                anchors.bottom: chrome.outerBottom ? strip.bottom : undefined
                anchors.left: chrome.outerLeft ? strip.left : undefined
                anchors.right: chrome.outerRight ? strip.right : undefined
            }
        }
    }

    // ── seal: square plate, hairline border, active corner tick ───────────────
    Component {
        id: sealC
        Item {
            id: seal
            anchors.fill: parent
            GradientSurface {
                id: sealPlate
                anchors.fill: parent
                radius: 0
                gradientStart: chrome.band.theme.surfaceContainerGradientStart
                gradientMid: chrome.band.theme.surfaceContainerGradientMid
                gradientEnd: chrome.band.theme.surfaceContainerGradientEnd
                border.width: 1
                border.color: chrome.band.hairline

                RectangularShadow {
                    anchors.fill: parent
                    radius: 0
                    blur: 12
                    spread: 0
                    offset: chrome.horizontal
                        ? Qt.vector2d(0, chrome.edge === "bottom" ? -2 : 2)
                        : Qt.vector2d(chrome.edge === "right" ? -2 : 2, 0)
                    color: Qt.rgba(chrome.theme.shadow.r, chrome.theme.shadow.g, chrome.theme.shadow.b, 0.5)
                    visible: chrome.band.shadow
                    z: -1
                }
            }

            Item {
                visible: chrome.item.isActive
                anchors.top: sealPlate.top
                anchors.left: sealPlate.left
                anchors.margins: 3
                width: 9
                height: 9
                Rectangle { width: parent.width; height: 2; color: chrome.band.bone }
                Rectangle { width: 2; height: parent.height; color: chrome.band.bone }
            }
        }
    }
}
