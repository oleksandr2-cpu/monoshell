pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// Rail and ledger draw one plate behind the whole app run; every other dock
// style leaves this empty. Ported from Ryoku's DockBackdrop.qml and themed via
// DockTheme. Rail keeps its square outer corners and rounded inner corners,
// outlined on every side so the sheet reads as one continuous rail.
Item {
    id: backdrop

    required property var band

    readonly property string style: backdrop.band.style
    readonly property bool horizontal: backdrop.band.horizontal
    readonly property string edge: backdrop.band.edge
    readonly property bool ledger: backdrop.style === "ledger"
    readonly property real r: backdrop.band.radius
    visible: backdrop.style === "rail" || backdrop.ledger

    width: backdrop.horizontal ? backdrop.band.runSpan : backdrop.band.baseSize
    height: backdrop.horizontal ? backdrop.band.baseSize : backdrop.band.runSpan
    Behavior on width { enabled: backdrop.band.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: backdrop.band.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    readonly property bool outerTop: backdrop.horizontal && backdrop.edge === "top"
    readonly property bool outerBottom: backdrop.horizontal && backdrop.edge === "bottom"
    readonly property bool outerLeft: !backdrop.horizontal && backdrop.edge === "left"
    readonly property bool outerRight: !backdrop.horizontal && backdrop.edge === "right"

    GradientSurface {
        id: plate
        anchors.fill: parent
        gradientStart: backdrop.band.theme.surfaceContainerGradientStart
        gradientMid: backdrop.band.theme.surfaceContainerGradientMid
        gradientEnd: backdrop.band.theme.surfaceContainerGradientEnd
        verticalGradient: !backdrop.horizontal
        snowfall: backdrop.band.theme.snowfall
        snowColor: backdrop.band.theme.fg
        border.width: 1
        border.color: backdrop.band.hairline
        topLeftRadius:     backdrop.ledger ? backdrop.r : ((backdrop.outerBottom || backdrop.outerRight) ? backdrop.r : 0)
        topRightRadius:    backdrop.ledger ? backdrop.r : ((backdrop.outerBottom || backdrop.outerLeft) ? backdrop.r : 0)
        bottomLeftRadius:  backdrop.ledger ? backdrop.r : ((backdrop.outerTop || backdrop.outerRight) ? backdrop.r : 0)
        bottomRightRadius: backdrop.ledger ? backdrop.r : ((backdrop.outerTop || backdrop.outerLeft) ? backdrop.r : 0)

        RectangularShadow {
            anchors.fill: parent
            radius: backdrop.r
            blur: 12
            spread: 0
            offset: backdrop.horizontal
                ? Qt.vector2d(0, backdrop.edge === "bottom" ? -2 : 2)
                : Qt.vector2d(backdrop.edge === "right" ? -2 : 2, 0)
            color: Qt.rgba(backdrop.band.theme.shadow.r, backdrop.band.theme.shadow.g, backdrop.band.theme.shadow.b, 0.5)
            visible: backdrop.band.shadow
            z: -1
        }
    }

}
