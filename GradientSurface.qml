import QtQuick

// Rectangle background with an optional three-stop gradient. Themes without
// gradient colours pass the same solid colour for every stop.
Rectangle {
    id: surface

    property color gradientStart: "#000000"
    property color gradientMid: gradientStart
    property color gradientEnd: gradientStart
    property bool verticalGradient: false
    property bool snowfall: false
    property color snowColor: "#fff5ec"
    property int snowCount: 0 // 0 = automatic based on surface size

    color: gradientStart
    gradient: Gradient {
        orientation: surface.verticalGradient ? Gradient.Vertical : Gradient.Horizontal
        GradientStop { position: 0.0; color: surface.gradientStart }
        GradientStop { position: 0.5; color: surface.gradientMid }
        GradientStop { position: 1.0; color: surface.gradientEnd }
    }

    Snowfall {
        anchors.fill: parent
        visible: surface.snowfall
        active: surface.snowfall
        flakeColor: surface.snowColor
        flakeCount: surface.snowCount
    }
}
