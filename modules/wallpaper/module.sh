# Fondo animado del escritorio y de la pantalla de bloqueo.
DESC="Fondo animado Faulty Terminal en escritorio y bloqueo"
if [[ -f $D/wallpaper.conf ]]; then source "$D/wallpaper.conf"; fi

shell_js() { qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1"; }
set_desktops() { shell_js "desktops().forEach(function (d) { d.wallpaperPlugin = '$1' })" >/dev/null; }

apply() {
    local b=$STATE/backup/wallpaper
    if [[ ! -f $b/.done ]]; then
        backup ".local/share/plasma/wallpapers/$PLUGIN" .config/kscreenlockerrc
        shell_js 'print(desktops()[0].wallpaperPlugin)' >"$b/previous"
    fi
    mkdir -p ~/.local/share/plasma/wallpapers
    cp -a "$D/$PLUGIN" ~/.local/share/plasma/wallpapers/
    # Los modos instrument, dots y glass llevan su propio fondo: el animado vuelve al pasar a core.
    if [[ $(get mode) != @(instrument|dots|glass) ]]; then set_desktops "$PLUGIN"; fi
    kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin "$PLUGIN"
}

remove() {
    local prev; prev=$(cat "$STATE/backup/wallpaper/previous" 2>/dev/null || echo org.kde.image)
    [[ $(get mode) == @(instrument|dots|glass) ]] || set_desktops "$prev"
    restore
}

capture() {
    local cur; cur=$(shell_js 'print(desktops()[0].wallpaperPlugin)')
    if [[ ! -d ~/.local/share/plasma/wallpapers/$cur ]]; then
        log "el fondo actual ($cur) es de sistema: se mantiene ${PLUGIN:-ninguno}"
        return 0
    fi
    [[ -n ${PLUGIN:-} ]] && rm -rf "${D:?}/$PLUGIN"
    cp -a ~/.local/share/plasma/wallpapers/"$cur" "$D/"
    echo "PLUGIN=$cur" >"$D/wallpaper.conf"
}

# Se guardan en la config del fondo de cada escritorio y en la del bloqueo.
SETTINGS=(
    "TintColor|color|Color"
    "Speed|number:0:2:0.1|Velocidad"
    "Brightness|number:0:1.5:0.05|Brillo"
    "Glitch|number:0:2:0.1|Glitch"
    "Scanline|number:0:1:0.05|Líneas de barrido"
    "Curvature|number:0:0.5:0.05|Curvatura"
)
GREETER_WP=(--file kscreenlockerrc --group Greeter --group Wallpaper --group "$PLUGIN" --group General)
setting_get() {
    local def; def=$(sed -n "/name=\"$1\"/,/<default>/ s|.*<default>\(.*\)</default>.*|\1|p" "$D/$PLUGIN/contents/config/main.xml")
    kreadconfig6 "${GREETER_WP[@]}" --key "$1" --default "$def"
}
setting_set() {
    kwriteconfig6 "${GREETER_WP[@]}" --key "$1" -- "$2"
    shell_js "desktops().forEach(function (d) { d.currentConfigGroup = ['Wallpaper', '$PLUGIN', 'General']; d.writeConfig('$1', '$2'); d.reloadConfig() })" >/dev/null
}
