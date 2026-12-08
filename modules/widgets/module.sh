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
        # Un volcado sin url (la carpeta por defecto) no pisaría la del layout anterior: se vuelve al Escritorio.
        echo "desktops().forEach(function (d) { d.currentConfigGroup = ['General']; d.writeConfig('url', 'desktop:/') });"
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
// Se imprime: id del escritorio, posición de su pantalla, resolución guardada y geometrías.
layout.desktops.forEach(function (ld) {
    var cfg = (ld.config || {})["/"] || {};
    var d = desktops().filter(function (x) { return x.screen == parseInt(cfg.lastScreen || "0") })[0];
    if (!d) return;
    var ws = d.widgets().filter(function (w) { return !old[w.id] }).sort(function (a, b) { return a.id - b.id });
    var k = Object.keys(cfg).filter(function (k) { return /^ItemGeometries-\d+x\d+$/.test(k) && cfg[k] })[0];
    if (!k) return;
    var g = screenGeometry(d.screen);
    var entries = cfg[k].split(";").filter(Boolean).sort(function (a, b) { return parseInt(a.slice(7)) - parseInt(b.slice(7)) });
    print([d.id, g.x, g.y, k.slice(15).replace("x", "\t"), entries.map(function (e, j) {
        return ws[j] ? "Applet-" + ws[j].id + ":" + e.split(":")[1] + ";" : "";
    }).join("")].join("\t") + "\n");
});
JS
    )")
    # Plasma guarda la geometría por resolución lógica, que cambia con el escalado: se escribe
    # escalada a la pantalla real para cada factor habitual, y así no se salen al cambiarlo.
    local outs
    outs=$(kscreen-doctor -j | jq -r '.outputs[] | select(.enabled) | [.pos.x, .pos.y,
        (.currentModeId as $m | .modes[] | select(.id == $m) | .size | .width, .height)] | @tsv')
    # En caliente plasmashell pisa ItemGeometries, y un panel movido de pantalla no se pinta
    # hasta reiniciar: se para, se escribe la geometría y se arranca.
    systemctl --user stop plasma-plasmashell
    write_user_config || log "no se pudo escribir la ciudad o la bóveda en los widgets"
    local cid sx sy w h val pw ph key
    while IFS=$'\t' read -r cid sx sy w h val; do
        [[ -n $cid ]] || continue
        read -r pw ph < <(awk -v x="$sx" -v y="$sy" '$1 == x && $2 == y { print $3, $4 }' <<<"$outs")
        while IFS=$'\t' read -r key val; do
            kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$cid" --key "$key" "$val"
        done < <(scale_geometries "${pw:-$w}" "${ph:-$h}" "$w" "$h" "$val")
    done <<<"$fixes"
    # loadSerializedLayout no conserva hiddenItems de la bandeja: se escriben los del layout cargado, o los de $2
    # (el volcado de Core al pausar no los trae). Sin ninguno, la bandeja muestra todo.
    local hidden c a
    hidden=$(grep -o '"hiddenItems": "[^"]*"' "${2:-$1}" | head -1 | cut -d'"' -f4 || true)
    while read -r c a; do
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$c" \
            --group Applets --group "$a" --group General --key hiddenItems "$hidden"
    done < <(awk -F'[][]' '/^\[/ { g = $4 " " $8 } /^plugin=org.kde.plasma.systemtray$/ { print g }' \
        "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc")
    bar_thickness
    systemctl --user start plasma-plasmashell
}

# Con «Barra · Ventanas solo con iconos» el panel de Core Bar crece para que los iconos se vean: 40 px en vez de 23.
bar_height() { [[ $(setting_get corebar.showIcons) == true ]] && echo 40 || echo 23; }
# Con plasmashell parado (lo pisa al salir); en caliente lo hace setting_set.
bar_thickness() {
    local c h; h=$(bar_height)
    for c in $(awk -F'[][]' '/^\[/ { c = $4 } /^plugin=org\.nico\.corebar$/ { print c }' \
        "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" | sort -u); do
        kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel $c" --group Defaults --key thickness "$h"
    done
}

# Pantalla completa por widget (core.fullscreen, corehud.fullscreen): cambia su hueco en ItemGeometries y
# guarda el anterior para poder volver. Solo con plasmashell parado.
# shortcut: un hueco guardado por widget y reserva del panel más grueso; revisar si hay dos copias o paneles laterales.
fit_widget() {
    local c=$1 a=$2 saved=$CONF/geometry.$3 want key val old new size big reserve keys
    local conf=${XDG_CONFIG_HOME:-$HOME/.config}
    local rc=$conf/plasma-org.kde.plasma.desktop-appletsrc
    want=$(get "$3.fullscreen")
    [[ $want == true || -f $saved ]] || return 0
    reserve=$(sed -n 's/^thickness=//p' "$conf/plasmashellrc" 2>/dev/null | sort -n | tail -1)
    keys=$(awk -v s="[Containments][$c]" '/^\[/ { on = ($0 == s); next } on && /^ItemGeometries/' "$rc")
    big=$(sed -n 's/^ItemGeometries-\([0-9]*x[0-9]*\)=.*/\1/p' <<<"$keys" | sort -t x -k1,1n | tail -1)
    while IFS='=' read -r key val; do
        [[ $val =~ (^|;)Applet-$a:([^;]*) ]] || continue
        old=${BASH_REMATCH[2]}
        if [[ $want == true ]]; then
            grep -qs "^$key=" "$saved" || { mkdir -p "$CONF"; echo "$key=$old" >>"$saved"; }
            size=$big; [[ $key == ItemGeometries-* ]] && size=${key#ItemGeometries-}
            new=0,0,${size%x*},$((${size#*x} - ${reserve:-30})),0
        else
            new=$(sed -n "s/^$key=//p" "$saved")
            [[ -n $new ]] || continue
        fi
        kwriteconfig6 --file "$rc" --group Containments --group "$c" --key "$key" "${val/"Applet-$a:$old"/"Applet-$a:$new"}"
    done <<<"$keys"
    [[ $want == true ]] || rm -f "$saved"
}

# Ciudad y bóveda elegidas con core-ctl (city, vault) a la config del Dashboard y del HUD.
# Se escribe con plasmashell parado, que si no la pisa al salir.
write_user_config() {
    local rc=${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc c a p k v
    [[ -f $rc ]] || return 0
    while read -r c a p; do
        local keys=(city latitude longitude)
        local w=(kwriteconfig6 --file "$rc" --group Containments --group "$c" --group Applets --group "$a" --group Configuration --group General)
        [[ $p == org.nico.core ]] && keys+=(vault)
        [[ $p == org.nico.corebar ]] || fit_widget "$c" "$a" "${p#org.nico.}"
        for k in colorful borderless mode; do v=$(get "$k"); [[ -z $v ]] || "${w[@]}" --key "$k" "$v"; done
        for k in $(sed -n "s/^${p#org.nico.}\.\(show[A-Za-z]*\|extra\|pinned\)=.*/\1/p" "$STATE_FILE" 2>/dev/null); do
            "${w[@]}" --key "$k" "$(get "${p#org.nico.}.$k")"
        done
        for k in "${keys[@]}"; do
            v=$(get "$k"); [[ -n $v ]] || continue
            if [[ $k == vault ]]; then
                "${w[@]}" --key vaultPath -- "$v"; "${w[@]}" --key vaultName -- "$(basename "$v")"
            else
                "${w[@]}" --key "$k" -- "$v"
            fi
        done
    done < <(awk -F'[][]' '/^\[/ { c = ""; if (/^\[Containments\]\[[0-9]+\]\[Applets\]\[[0-9]+\]$/) { c = $4; a = $8 } next }
        c && /^plugin=org\.nico\.core(hud|bar)?$/ { print c, a, substr($0, 8) }' "$rc")
}

reconfigure() {
    systemctl --user stop plasma-plasmashell
    write_user_config || log "no se pudo escribir la ciudad o la bóveda en los widgets"
    systemctl --user start plasma-plasmashell
}

# scale_geometries ANCHO ALTO ANCHO_GUARDADO ALTO_GUARDADO "Applet-N:x,y,w,h,rot;…"
# shortcut: factores fijos y redondeo al entero, válido para los escalados del slider de Plasma.
scale_geometries() {
    awk -v pw="$1" -v ph="$2" -v w="$3" -v h="$4" -v e="$5" 'BEGIN {
        n = split("1 1.25 1.5 1.75 2", sc, " "); m = split(e, it, ";")
        for (i = 1; i <= n; i++) {
            lw = int(pw / sc[i] + 0.5); lh = int(ph / sc[i] + 0.5); v = ""
            for (j = 1; j <= m; j++) {
                if (!split(it[j], a, ":")) continue
                split(a[2], g, ",")
                v = v sprintf("%s:%d,%d,%d,%d,%s;", a[1], g[1] * lw / w, g[2] * lh / h, g[3] * lw / w, g[4] * lh / h, g[5])
            }
            printf "ItemGeometries-%dx%d\t%s\n", lw, lh, v
            if (i == 1) printf "ItemGeometriesHorizontal\t%s\n", v
        }
    }'
}

apply() {
    local b=$STATE/backup/widgets id targets=()
    for id in "$D"/plasmoids/*/; do targets+=(".local/share/plasma/plasmoids/$(basename "$id")"); done
    targets+=(.local/share/fonts/doto)
    if [[ ! -f $b/.done ]]; then
        backup "${targets[@]}"
        shell_js dumpCurrentLayoutJS >"$b/layout.js"
    fi
    mkdir -p "$PLASMOIDS" ~/.local/share/fonts
    cp -a "$D/plasmoids/." "$PLASMOIDS/"
    cp -a "$D/fonts/doto" ~/.local/share/fonts/
    fc-cache -f ~/.local/share/fonts
    statusline on
    # ydotool pulsa Ctrl+T en «Nueva pestaña» del menú de ventana de Core Bar; su servicio corre con el usuario.
    systemctl --user enable --now ydotool.service >/dev/null 2>&1 || true
    # Tras core-ctl off se vuelve al escritorio de Core que había (notas, posiciones); si no, al del tema.
    if [[ -f $STATE/paused-layout.js ]]; then load_layout "$STATE/paused-layout.js" "$D/layout.js"; rm -f "$STATE/paused-layout.js"
    else load_layout "$D/layout.js"; fi
    # El layout trae los paneles y el fondo del modo core.
    [[ $(setting_get mode) == core ]] || { wait_shell && apply_mode; }
}

# Límites de uso de Claude para el HUD: solo llegan a la línea de estado de Claude Code. Se pone un envoltorio
# que guarda su JSON y llama a la línea de estado anterior (apuntada en $CONF/claude-statusline).
statusline() {
    local f=~/.claude/settings.json orig=$CONF/claude-statusline cur
    local wrap=$PLASMOIDS/org.nico.corehud/contents/code/claude-status.sh
    [[ -f $f ]] || return 0
    cur=$(jq -r '.statusLine.command // ""' "$f") || return 0
    if [[ $1 == on ]]; then
        [[ $cur == *claude-status.sh* ]] && return 0
        mkdir -p "$CONF"; printf '%s' "$cur" >"$orig"
        jq --arg c "$wrap" '.statusLine = ((.statusLine // {}) + {type: "command", command: $c})' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
    else
        [[ $cur == *claude-status.sh* ]] || return 0
        if [[ -s $orig ]]; then
            jq --arg c "$(cat "$orig")" '.statusLine.command = $c' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
        else
            jq 'del(.statusLine)' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
        fi
        rm -f "$orig"
    fi
}

wait_shell() {
    local i
    for i in {1..40}; do shell_js evaluateScript 'print(1)' &>/dev/null && return 0; sleep 0.25; done
    log "plasmashell no responde: aplica el modo con core-ctl mode $(setting_get mode)"
    return 1
}

# En pixel el fondo sigue al sol: tools/walls.py lo repinta cuando cambia y un timer lo lanza cada 10 min.
UNITS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
sky_timer() {
    if [[ $1 == on ]]; then
        mkdir -p "$UNITS"
        printf '[Unit]\nDescription=Fondo del modo pixel según el sol\n\n[Service]\nType=oneshot\nExecStart=/usr/bin/python3 %s --apply\n' \
            "$ROOT/tools/walls.py" >"$UNITS/core-pixel.service"
        printf '[Unit]\nDescription=Fondo del modo pixel según el sol\n\n[Timer]\nOnCalendar=*:0/10\nAccuracySec=1min\nPersistent=true\n\n[Install]\nWantedBy=timers.target\n' \
            >"$UNITS/core-pixel.timer"
        systemctl --user daemon-reload && systemctl --user enable --now core-pixel.timer 2>/dev/null
    elif [[ -f $UNITS/core-pixel.timer ]]; then
        systemctl --user disable --now core-pixel.timer 2>/dev/null
        rm -f "$UNITS"/core-pixel.{service,timer}; systemctl --user daemon-reload
    fi
}

# Modo del escritorio: estilo de los widgets, paneles flotantes o no y fondo de pantalla.
# En core el fondo es el del módulo wallpaper si está activo y, si no, negro como en el layout.
apply_mode() {
    local m wall float=false plugin=org.kde.color cfg="d.writeConfig('Color', '0,0,0')"
    m=$(setting_get mode)
    live_config 'org.nico.core(hud|bar)?' mode "'$m'"
    case $m in
    instrument) cfg="d.writeConfig('Color', '10,10,10')" ;;
    dots) float=true ;;
    pixel)
        float=true; plugin=org.kde.image; wall=$(python3 "$ROOT/tools/walls.py") || return 1
        cfg="d.writeConfig('Image', $(jq -Rn --arg p "file://$wall" '$p')); d.writeConfig('FillMode', 2)" ;;
    core) if [[ $(get wallpaper) == on ]]; then plugin=; (load wallpaper; apply); fi ;;
    esac
    shell_js evaluateScript "panels().forEach(function (p) { p.floating = $float });
        if ('$plugin') desktops().forEach(function (d) {
            d.wallpaperPlugin = '$plugin'; d.currentConfigGroup = ['Wallpaper', '$plugin', 'General']; $cfg })" >/dev/null
    sky_timer "$([[ $m == pixel ]] && echo on || echo off)" || log "no se pudo programar el timer del fondo pixel"
}

remove() {
    local b=$STATE/backup/widgets
    sky_timer off
    statusline off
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

DEPS=(jq python python-numpy python-pillow sqlite ydotool)
if [[ -f $D/deps.conf ]]; then source "$D/deps.conf"; fi

# Paneles de cada widget que se pueden ocultar (clave de su config, sin el "show"); los visibles ocupan el hueco.
PANELS_CORE=(Notes:"Notas y tareas" Files:"Archivos" Weather:"Tiempo" Links:"Enlaces" Sys:"Sistema" Map:"Mapa de Obsidian")
PANELS_HUD=(Calendar:"Calendario" System:"Sistema" Weather:"Tiempo" Media:"Música" Claude:"Mascota de Claude Code" Opencode:"Mascota de OpenCode (si lo tienes)" Codex:"Mascota de Codex (si lo tienes)" Top:"Procesos")
SETTINGS=("mode|choice:core,instrument,dots,pixel|Modo: core (HUD), instrument, dots o pixel"
    "pixelWall|choice:dusk,night,sea,dune,mono,forest,snow,city|Pixel · Paisaje"
    "pixelImage|file|Pixel · Imagen propia")
SETTINGS+=("city|text|Ciudad del tiempo" "vault|folder|Bóveda de Obsidian" "colorful|bool|Widgets en color (acento y colores de estado del esquema)" "borderless|bool|Widgets sin bordes (fundidos con el fondo)")
SETTINGS+=("corebar.showEac|bool|Barra · Botón Reboot EAC (si tienes eac-setup)")
SETTINGS+=("corebar.showIcons|bool|Barra · Ventanas solo con iconos" "corebar.showPinned|bool|Barra · Mostrar las fijadas (con iconos)"
    "corebar.pinned|apps|Barra · Apps fijadas")
SETTINGS+=("core.fullscreen|bool|Dashboard · Pantalla completa" "corehud.fullscreen|bool|HUD · Pantalla completa")
for p in "${PANELS_CORE[@]}"; do SETTINGS+=("core.show${p%%:*}|bool|Dashboard · ${p#*:}"); done
for p in "${PANELS_HUD[@]}"; do SETTINGS+=("corehud.show${p%%:*}|bool|HUD · ${p#*:}"); done
SETTINGS+=("corehud.extra|choice:ninguno,agentes,calendario,procesos,tareas|HUD · Widget extra")

setting_get() {
    local v; v=$(get "$1")
    case $1 in
    corebar.showEac | corebar.showIcons | corebar.showPinned) echo "${v:-false}" ;;
    # Sin elegir aún: los fijados del gestor de tareas que había antes de Core.
    corebar.pinned) grep -q '^corebar.pinned=' "$STATE_FILE" 2>/dev/null && echo "$v" ||
        grep -o '"launchers": "[^"]*"' "$STATE/backup/widgets/layout.js" 2>/dev/null | head -1 | cut -d'"' -f4 ;;
    mode) echo "${v:-core}" ;;
    pixelWall) echo "${v:-dusk}" ;;
    *.show*) echo "${v:-true}" ;;
    corehud.extra) echo "${v:-ninguno}" ;;
    *.fullscreen) echo "${v:-false}" ;;
    colorful | borderless) echo "${v:-false}" ;;
    *) echo "$v" ;;
    esac
}
setting_set() {
    case $1 in
    *.fullscreen) set_ "$1" "$2"; reconfigure ;;
    pixelWall) set_ pixelImage ""; set_ "$1" "$2"; apply_mode ;;
    mode | pixelImage) set_ "$1" "$2"; apply_mode ;;
    # Guarda la lista al activarla: así write_user_config la reescribe aunque no se haya tocado.
    corebar.showPinned) set_ corebar.pinned "$(setting_get corebar.pinned)"; set_ "$1" "$2"
        live_config org.nico.corebar pinned "'$(get corebar.pinned)'"; live_config org.nico.corebar showPinned "$2" ;;
    corebar.pinned) set_ "$1" "$2"; live_config org.nico.corebar pinned "'$2'" ;;
    corebar.showIcons) set_ "$1" "$2"; live_config org.nico.corebar showIcons "$2"
        shell_js evaluateScript "panels().forEach(function (p) {
            if (p.widgets().some(function (w) { return w.type == 'org.nico.corebar' })) p.height = $(bar_height) })" >/dev/null ;;
    *.show*) set_ "$1" "$2"; live_config "org.nico.${1%%.*}" "${1#*.}" "$2" ;;
    corehud.extra) set_ "$1" "$2"; live_config org.nico.corehud extra "'$2'" ;;
    colorful) set_ colorful "$2"; live_config 'org.nico.core(hud|bar)?' colorful "$2" ;;
    borderless) set_ borderless "$2"; live_config 'org.nico.core(hud)?' borderless "$2" ;;
    *) "$ROOT/core-ctl" "$1" "$2" ;;
    esac
}
# Escribe un ajuste en los widgets que ya están en el escritorio o en los paneles y los recarga.
live_config() {
    shell_js evaluateScript "desktops().concat(panels()).forEach(function (c) { c.widgets().forEach(function (w) {
        if (!/^$1\$/.test(w.type)) return;
        w.currentConfigGroup = ['General']; w.writeConfig('$2', $3); w.reloadConfig() }) })" >/dev/null
}
