# Apariencia de Plasma: colores, estilo, tema de Plasma, iconos, cursor, fuentes y decoración.
DESC="Colores, iconos, cursor, fuentes y decoración de ventanas"
if [[ -f $D/theme.conf ]]; then source "$D/theme.conf"; fi

FONT_KEYS=(General/font General/fixed General/menuFont General/toolBarFont General/smallestReadableFont WM/activeFont)

kr() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }
kw() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }

# Lo que tenías antes de Core ("fichero/grupo/clave=valor"; vacío es el valor por defecto de Plasma), para que remove lo devuelva.
PREV_KEYS=(kdeglobals/General/ColorScheme kdeglobals/KDE/widgetStyle kdeglobals/Icons/Theme plasmarc/Theme/name
    kcminputrc/Mouse/cursorTheme kwinrc/org.kde.kdecoration2/library kwinrc/org.kde.kdecoration2/theme "${FONT_KEYS[@]/#/kdeglobals/}")
PREV=$STATE/backup/look-previous
prev() { sed -n "s|^$1=||p" "$PREV" 2>/dev/null; }

apply() {
    local k f g n
    if [[ ! -f $PREV ]]; then
        mkdir -p "${PREV%/*}"
        for k in "${PREV_KEYS[@]}"; do IFS=/ read -r f g n <<<"$k"; echo "$k=$(kr "$f" "$g" "$n")"; done >"$PREV"
    fi
    mkdir -p ~/.local/share/color-schemes ~/.local/share/aurorae/themes ~/.local/share/icons
    [[ -d $D/color-schemes ]] && cp -a "$D/color-schemes/." ~/.local/share/color-schemes/
    [[ -d $D/aurorae ]] && cp -a "$D/aurorae/." ~/.local/share/aurorae/themes/
    [[ -d $D/icons ]] && cp -a "$D/icons/." ~/.local/share/icons/
    [[ -d $D/desktoptheme ]] && mkdir -p ~/.local/share/plasma/desktoptheme && cp -a "$D/desktoptheme/." ~/.local/share/plasma/desktoptheme/
    # Estilo de Darkly: esquinas rectas, opaco y sin sombras, como los widgets.
    if [[ -f $D/darklyrc ]]; then backup .config/darklyrc; cp "$D/darklyrc" ~/.config/darklyrc; fi
    plasma-apply-colorscheme "$COLORSCHEME" >/dev/null || true
    plasma-apply-desktoptheme "$PLASMA_THEME" >/dev/null || true
    plasma-apply-cursortheme "$CURSOR" >/dev/null || true
    /usr/lib/plasma-changeicons "$ICONS" >/dev/null 2>&1 || kw kdeglobals Icons Theme "$ICONS"
    kw kdeglobals KDE widgetStyle "$WIDGET_STYLE"
    local k
    for k in "${FONT_KEYS[@]}"; do
        local v=FONT_${k//\//_}
        [[ -n ${!v:-} ]] && kw kdeglobals "${k%/*}" "${k#*/}" "${!v}"
    done
    kw kwinrc org.kde.kdecoration2 library "$DECO_LIBRARY"
    kw kwinrc org.kde.kdecoration2 theme "$DECO_THEME"
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
}

remove() {
    restore
    local v k
    plasma-apply-colorscheme "$(v=$(prev kdeglobals/General/ColorScheme); echo "${v:-BreezeDark}")" >/dev/null || true
    plasma-apply-desktoptheme "$(v=$(prev plasmarc/Theme/name); echo "${v:-default}")" >/dev/null || true
    plasma-apply-cursortheme "$(v=$(prev kcminputrc/Mouse/cursorTheme); echo "${v:-breeze_cursors}")" >/dev/null || true
    v=$(prev kdeglobals/Icons/Theme); /usr/lib/plasma-changeicons "${v:-breeze-dark}" >/dev/null 2>&1 || true
    v=$(prev kdeglobals/KDE/widgetStyle); kw kdeglobals KDE widgetStyle "${v:-Breeze}"
    for k in "${FONT_KEYS[@]}"; do
        v=$(prev "kdeglobals/$k")
        if [[ -n $v ]]; then kw kdeglobals "${k%/*}" "${k#*/}" "$v"; else kwriteconfig6 --file kdeglobals --group "${k%/*}" --key "${k#*/}" --delete; fi
    done
    v=$(prev kwinrc/org.kde.kdecoration2/library); kw kwinrc org.kde.kdecoration2 library "${v:-org.kde.breeze}"
    v=$(prev kwinrc/org.kde.kdecoration2/theme)
    if [[ -n $v ]]; then kw kwinrc org.kde.kdecoration2 theme "$v"; else kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme --delete; fi
    rm -rf ~/.local/share/icons/Core ~/.local/share/plasma/desktoptheme/Core "$PREV"
    # Avisa a las aplicaciones abiertas de que cambió la fuente (FontChanged = 1).
    dbus-send --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:1 int32:0
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
}

# Paquete que instala una ruta del sistema (vacío si es del usuario o no existe).
owner() { [[ -e $1 ]] && pacman -Qqo "$1" 2>/dev/null || true; }

capture() {
    local scheme style ptheme icons cursor lib deco k v deps=()
    scheme=$(kr kdeglobals General ColorScheme)
    style=$(kr kdeglobals KDE widgetStyle)
    ptheme=$(kr plasmarc Theme name)
    icons=$(kr kdeglobals Icons Theme)
    cursor=$(kr kcminputrc Mouse cursorTheme)
    lib=$(kr kwinrc org.kde.kdecoration2 library)
    deco=$(kr kwinrc org.kde.kdecoration2 theme)

    rm -rf "$D/color-schemes" "$D/aurorae"
    if [[ -f ~/.local/share/color-schemes/$scheme.colors ]]; then
        mkdir -p "$D/color-schemes"; cp -a ~/.local/share/color-schemes/"$scheme.colors" "$D/color-schemes/"
    fi
    local aur=${deco#__aurorae__svg__}
    if [[ $aur != "$deco" && -d ~/.local/share/aurorae/themes/$aur ]]; then
        mkdir -p "$D/aurorae"; cp -a ~/.local/share/aurorae/themes/"$aur" "$D/aurorae/"
    fi

    deps+=("$(owner /usr/share/color-schemes/"$scheme".colors)")
    deps+=("$(owner /usr/share/plasma/desktoptheme/"$ptheme")")
    deps+=("$(owner /usr/share/icons/"$icons")" "$(owner /usr/share/icons/"$cursor")")
    deps+=("$(owner /usr/lib/qt6/plugins/styles/"${style,,}"6.so)")
    deps+=("$(owner "$(fc-match -f '%{file}' "$(kr kdeglobals General font | cut -d, -f1)")")")
    deps+=("$(owner "$(fc-match -f '%{file}' "$(kr kdeglobals General fixed | cut -d, -f1)")")")
    [[ $aur != "$deco" && ! -d ~/.local/share/aurorae/themes/$aur ]] && deps+=("$(owner /usr/share/aurorae/themes/"$aur")")

    {
        echo "# Generado por: core-ctl capture look"
        printf 'COLORSCHEME=%q\nWIDGET_STYLE=%q\nPLASMA_THEME=%q\nICONS=%q\nCURSOR=%q\nDECO_LIBRARY=%q\nDECO_THEME=%q\n' \
            "$scheme" "$style" "$ptheme" "$icons" "$cursor" "$lib" "$deco"
        for k in "${FONT_KEYS[@]}"; do
            v=$(kr kdeglobals "${k%/*}" "${k#*/}")
            [[ -n $v ]] && printf 'FONT_%s=%q\n' "${k//\//_}" "$v"
        done
        printf 'DEPS=(%s)\n' "$(printf '%s\n' "${deps[@]}" | grep -v '^$' | sort -u | tr '\n' ' ')"
    } >"$D/theme.conf"
}

schemes() { find /usr/share/color-schemes ~/.local/share/color-schemes -name '*.colors' -printf '%f\n' 2>/dev/null | sed 's/\.colors$//' | sort -u | paste -sd,; }
SETTINGS=(
    "accent|color|Color de acento"
    "ColorScheme|choice:$(schemes)|Esquema de color"
    "font|font|Fuente del sistema"
    "fontSize|number:6:20:1|Tamaño de letra"
    "fixed|font|Fuente monoespaciada"
)
# Las fuentes son "familia,tamaño,…" en kdeglobals: font y fontSize cambian un campo de la misma clave.
font_field() { case $1 in font | fixed) echo 1 ;; fontSize) echo 2 ;; esac; }
font_key() { [[ $1 == fixed ]] && echo fixed || echo font; }
setting_get() {
    case $1 in
    accent) get accent ;;
    ColorScheme) kr kdeglobals General ColorScheme ;;
    *) kr kdeglobals General "$(font_key "$1")" | cut -d, -f"$(font_field "$1")" ;;
    esac
}
setting_set() {
    case $1 in
    accent) "$ROOT/core-ctl" accent "$2" ;;
    ColorScheme)
        plasma-apply-colorscheme "$2" >/dev/null
        local a; a=$(get accent); [[ -z $a ]] || apply_accent "$a" ;;
    *)
        local k f; k=$(font_key "$1"); f=$(kr kdeglobals General "$k")
        [[ -n $f ]] || f="Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
        kw kdeglobals General "$k" "$(awk -F, -v OFS=, -v n="$(font_field "$1")" -v s="$2" '{ $n = s; print }' <<<"$f")"
        # Avisa a las aplicaciones abiertas de que cambió la fuente (FontChanged = 1).
        dbus-send --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:1 int32:0 ;;
    esac
}
