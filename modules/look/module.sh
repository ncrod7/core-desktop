# Apariencia de Plasma: colores, estilo, tema de Plasma, iconos, cursor, fuentes y decoración.
DESC="Colores, iconos, cursor, fuentes y decoración de ventanas"
if [[ -f $D/theme.conf ]]; then source "$D/theme.conf"; fi

FONT_KEYS=(General/font General/fixed General/menuFont General/toolBarFont General/smallestReadableFont WM/activeFont)

kr() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }
kw() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }

apply() {
    mkdir -p ~/.local/share/color-schemes ~/.local/share/aurorae/themes
    [[ -d $D/color-schemes ]] && cp -a "$D/color-schemes/." ~/.local/share/color-schemes/
    [[ -d $D/aurorae ]] && cp -a "$D/aurorae/." ~/.local/share/aurorae/themes/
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
    plasma-apply-colorscheme BreezeDark >/dev/null || true
    plasma-apply-desktoptheme default >/dev/null || true
    plasma-apply-cursortheme breeze_cursors >/dev/null || true
    /usr/lib/plasma-changeicons breeze-dark >/dev/null 2>&1 || true
    kw kdeglobals KDE widgetStyle Breeze
    local k
    for k in "${FONT_KEYS[@]}"; do kwriteconfig6 --file kdeglobals --group "${k%/*}" --key "${k#*/}" --delete; done
    kw kwinrc org.kde.kdecoration2 library org.kde.breeze
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme --delete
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
