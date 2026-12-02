# Pantalla de bloqueo: reloj de puntos y rejilla animada que se ilumina bajo el ratón.
DESC="Bloqueo con reloj de puntos y rejilla animada"
DEPS=(python otf-nothing-font-git)

# El bloqueo de Plasma 6 sale del shell del sistema (/usr/share): el parche lo aplica root
# y un hook de pacman lo repite cuando se actualiza plasma-desktop.
root() { if [[ -t 0 ]]; then sudo "$@"; else pkexec "$@"; fi; }

apply() { root "$D/core-lock-patch" install "$D"; }
remove() { root /usr/local/bin/core-lock-patch remove; }
capture() { log "lockscreen: no hay nada que capturar, los ajustes van en kscreenlockerrc"; }

SETTINGS=(
    "backgroundColor|color|Color de fondo"
    "showGrid|bool|Rejilla animada"
    "gridColor|color|Color de la rejilla"
    "hoverColor|color|Color bajo el ratón"
    "cellSize|number:16:120:4|Tamaño de celda (px)"
    "gridSpeed|number:0:3:0.1|Velocidad de la rejilla"
    "clockStyle|choice:puntos,simple,apilado|Estilo del reloj"
    "clockScale|number:0.5:2:0.1|Tamaño del reloj"
    "showDate|bool|Fecha"
    "clockFont|font|Fuente del reloj"
    "clockColor|color|Color del reloj"
)
LNF=(--file kscreenlockerrc --group Greeter --group LnF --group General)
declare -gA DEFAULTS=([backgroundColor]='#0c0c0c' [showGrid]=true [gridColor]='#2a2a2a' [hoverColor]='#ffffff'
    [cellSize]=40 [gridSpeed]=0.5 [clockFont]='Ndot 57' [clockColor]='#ffffff'
    [clockStyle]=puntos [clockScale]=1 [showDate]=true)
setting_get() { kreadconfig6 "${LNF[@]}" --key "$1" --default "${DEFAULTS[$1]}"; }
setting_set() { kwriteconfig6 "${LNF[@]}" --key "$1" -- "$2"; }
