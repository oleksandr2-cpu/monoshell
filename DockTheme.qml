import QtQuick

// Colour adapter between the Ryoku dock components and monoshell's palettes.
// Every colour role is derived from config.palette, so the dock follows each
// shipped colourscheme (Matte Black, Gruvbox Dark, Catppuccin Mocha, Rose Pine, New Year)
// as well as the wallpaper-derived palette.
QtObject {
    id: theme

    required property var config
    readonly property var palette: config.palette
    readonly property var t: config.t
    readonly property string fontFamily: config.fontFamily
    readonly property string monoFont: config.fontFamily

    readonly property color bg: theme.palette.bg
    readonly property color panelBg: theme.palette.panelBg
    readonly property color panelBgAlpha: theme.palette.panelBgAlpha
    readonly property color fg: theme.palette.fg
    readonly property color text: theme.palette.text
    readonly property color dim: theme.palette.dim
    readonly property color faint: theme.palette.faint
    readonly property color hover: theme.palette.hover
    readonly property color sel: theme.palette.sel
    readonly property color border: theme.palette.border
    readonly property color borderStrong: theme.palette.borderStrong
    readonly property color surfaceGradientStart: theme.palette.bgGradientStart || theme.palette.bg
    readonly property color surfaceGradientMid: theme.palette.bgGradientMid || theme.palette.bg
    readonly property color surfaceGradientEnd: theme.palette.bgGradientEnd || theme.palette.bg
    readonly property color surfaceContainerGradientStart: theme.palette.panelGradientStart || theme.palette.panelBg
    readonly property color surfaceContainerGradientMid: theme.palette.panelGradientMid || theme.palette.panelBg
    readonly property color surfaceContainerGradientEnd: theme.palette.panelGradientEnd || theme.palette.panelBg

    // Ryoku dock vocabulary mapped onto monoshell's roles.
    readonly property color surface: theme.palette.bg
    readonly property color surfaceContainer: theme.palette.panelBg
    readonly property color surfaceContainerHigh: theme.palette.hover
    readonly property color onSurface: theme.palette.fg
    readonly property color onSurfaceVariant: theme.palette.dim
    readonly property bool snowfall: theme.palette.snowfall === true
    readonly property color outline: theme.palette.border
    readonly property color inverseSurface: theme.palette.borderStrong
    readonly property color inverseOnSurface: theme.palette.bg
    readonly property color primary: theme.palette.borderStrong
    readonly property color shadow: "#000000"
    readonly property color line: theme.palette.border
    readonly property color rule: theme.palette.sel
    readonly property color inkFaint: theme.palette.faint
    readonly property color bone: theme.palette.borderStrong
    readonly property color inkOnBone: theme.palette.bg
}
