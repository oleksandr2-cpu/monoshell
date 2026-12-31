import QtQuick

// Rectangle background with an optional three-stop gradient. Themes without
// gradient colours pass the same solid colour for every stop.
Rectangle {
    id: surface

    property color gradientStart: "#000000"
    property color gradientMid: gradientStart
    property color gradientEnd: gradientStart
    property bool verticalGradient: false

    color: gradientStart
    gradient: Gradient {
        orientation: surface.verticalGradient ? Gradient.Vertical : Gradient.Horizontal
        GradientStop { position: 0.0; color: surface.gradientStart }
        GradientStop { position: 0.5; color: surface.gradientMid }
        GradientStop { position: 1.0; color: surface.gradientEnd }
    }
}
