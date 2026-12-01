# Paneles, widgets del escritorio y plasmoides propios (Core Bar, Core HUD, Core Dashboard…).
DESC="Paneles y widgets: Core Bar, Core HUD y Core Dashboard"

PLASMOIDS=~/.local/share/plasma/plasmoids
shell_js() { qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell."$@"; }
plugins() { grep -o '"plugin": "[^"]*"' "$1" | cut -d'"' -f4 | sort -u; }

# Borra paneles y widgets del escritorio y carga el layout indicado.
load_layout() {
    local fixes
    fixes=$(shell_js evaluateScript "$(
        echo 'panels().forEach(function (p) { p.remove() });'
        # remove() no es inmediato: los ids viejos se apuntan para no confundirlos con los nuevos.
        echo 'var old = {}; desktops().forEach(function (d) { d.widgets().forEach(function (w) { old[w.id] = 1; w.remove() }) });'
        cat "$1"
        cat <<'JS'
// loadSerializedLayout deja todos los paneles en la pantalla 0: se devuelven a la suya.
var created = panels().sort(function (a, b) { return a.id - b.id });
layout.panels.forEach(function (lp, i) {
    var s = parseInt(((lp.config || {})["/"] || {}).lastScreen || "0");
    if (created[i] && s < screenCount) created[i].screen = s;
});
// La posición de los widgets del escritorio va en ItemGeometries con el id viejo
// ("Applet-123:x,y,w,h,rot;"): se imprime reescrita con los ids nuevos para guardarla en disco.
// shortcut: empareja por orden de id, válido si el volcado lista los applets en orden de creación.
layout.desktops.forEach(function (ld) {
    var cfg = (ld.config || {})["/"] || {};
    var d = desktops().filter(function (x) { return x.screen == parseInt(cfg.lastScreen || "0") })[0];
    if (!d) return;
    var ws = d.widgets().filter(function (w) { return !old[w.id] }).sort(function (a, b) { return a.id - b.id });
    Object.keys(cfg).forEach(function (k) {
        if (k.indexOf("ItemGeometries") !== 0 || !cfg[k]) return;
        var entries = cfg[k].split(";").filter(Boolean).sort(function (a, b) { return parseInt(a.slice(7)) - parseInt(b.slice(7)) });
        print(d.id + "\t" + k + "\t" + entries.map(function (e, j) {
            return ws[j] ? "Applet-" + ws[j].id + ":" + e.split(":")[1] + ";" : "";
        }).join("") + "\n");
    });
});
JS
    )")
    # En caliente plasmashell pisa ItemGeometries, y un panel movido de pantalla no se pinta
    # hasta reiniciar: se para, se escribe la geometría y se arranca.
    systemctl --user stop plasma-plasmashell
    local cid key val
    while IFS=$'\t' read -r cid key val; do
        [[ -n $cid ]] && kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$cid" --key "$key" "$val"
    done <<<"$fixes"
    systemctl --user start plasma-plasmashell
}

apply() {
    local b=$STATE/backup/widgets id targets=()
    for id in "$D"/plasmoids/*/; do targets+=(".local/share/plasma/plasmoids/$(basename "$id")"); done
    if [[ ! -f $b/.done ]]; then
        backup "${targets[@]}"
        shell_js dumpCurrentLayoutJS >"$b/layout.js"
    fi
    mkdir -p "$PLASMOIDS"
    cp -a "$D/plasmoids/." "$PLASMOIDS/"
    load_layout "$D/layout.js"
}

remove() {
    local b=$STATE/backup/widgets
    [[ -f $b/layout.js ]] && load_layout "$b/layout.js"
    restore
}

# El volcado trae datos personales (rutas de $HOME, iconos del escritorio, notas, tareas,
# ubicación, fondos de otros plugins): se quitan para que el tema se pueda publicar.
strip_private() {
    local js; js=$(cat)
    js=${js#*var layout = }
    js=${js%;*plasma.loadSerializedLayout*}
    printf 'var plasma = getApiVersion(1);\n\nvar layout = %s\n;\n\nplasma.loadSerializedLayout(layout);\n' "$(jq --indent 4 '
        (.desktops[], .panels[]) |= (.wallpaperPlugin as $w | .config |= with_entries(
            select((.key | startswith("/Wallpaper/") | not) or .key == "/Wallpaper/\($w)/General")))
        | walk(if type == "object" then del(.note, .todos, .priLinks, .secLinks, .city, .latitude, .longitude,
            .vaultPath, .vaultName, .positions, .changedPositions, .url) else . end)' <<<"$js")"
}

capture() {
    local id deps=()
    shell_js dumpCurrentLayoutJS | strip_private >"$D/layout.js"
    rm -rf "$D/plasmoids"; mkdir -p "$D/plasmoids"
    for id in $(plugins "$D/layout.js"); do
        if [[ -d $PLASMOIDS/$id ]]; then
            cp -a "$PLASMOIDS/$id" "$D/plasmoids/"
        elif [[ -d /usr/share/plasma/plasmoids/$id ]]; then
            deps+=("$(pacman -Qqo /usr/share/plasma/plasmoids/"$id" 2>/dev/null || true)")
        fi
    done
    printf 'DEPS+=(%s)\n' "$(printf '%s\n' "${deps[@]}" | grep -v '^$' | grep -vx 'plasma-workspace\|plasma-desktop' | sort -u | tr '\n' ' ')" >"$D/deps.conf"
}

DEPS=(jq python)
if [[ -f $D/deps.conf ]]; then source "$D/deps.conf"; fi
