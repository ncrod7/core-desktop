pragma Singleton
import QtQuick

// Colores del esquema de color de KDE (se actualizan al cambiarlo); con el esquema Core, los grises de siempre.
QtObject {
    readonly property string mono: "JetBrainsMono Nerd Font Mono"
    readonly property SystemPalette palette: SystemPalette { colorGroup: SystemPalette.Active }
    readonly property color bg: palette.window
    readonly property color ink: palette.windowText
    readonly property color dim: shade(0.49)
    readonly property color rule: shade(0.26)
    readonly property color chip: shade(0.82)
    // Mezcla del texto sobre el fondo: 0 = fondo, 1 = texto.
    function shade(t) { return Qt.tint(bg, Qt.rgba(ink.r, ink.g, ink.b, t)) }
}
