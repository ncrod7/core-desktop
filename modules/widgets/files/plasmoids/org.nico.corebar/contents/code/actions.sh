#!/bin/sh
# Acciones de una aplicación para el menú de ventana de Core Bar, desde su .desktop:
#   KIND <browser|app>
#   ACT<TAB>nombre<TAB>orden          (sin los códigos %u, %F…)
#   NEWTAB                            (navegador con ydotool: Core Bar activa la ventana y pulsa Ctrl+T)
# A un navegador le añade «Nueva pestaña» y, si el portapapeles trae un enlace, «Abrir enlace copiado».
# Uso: actions.sh <LauncherUrl>   (applications:x.desktop, file:///…/x.desktop o una ruta)
u=$1
case $u in
file://*) f=${u#file://} ;;
applications:*)
    id=${u#applications:}
    for d in "$HOME/.local/share/applications" /var/lib/flatpak/exports/share/applications \
        "$HOME/.local/share/flatpak/exports/share/applications" /usr/local/share/applications /usr/share/applications; do
        [ -f "$d/$id" ] && f=$d/$id && break
    done ;;
*) f=$u ;;
esac
[ -n "$f" ] && [ -f "$f" ] || exit 0
clip=""
command -v wl-paste >/dev/null && clip=$(timeout 1 wl-paste -n -t text 2>/dev/null | head -c 2048)
keys=0
command -v ydotool >/dev/null && keys=1
awk -v clip="$clip" -v keys="$keys" '
    function clean(e) { gsub(/ *@@[a-z]?/, "", e); gsub(/ *%[a-zA-Z]/, "", e); return e }
    /^\[/ { sec = $0; if (sec ~ /^\[Desktop Action /) { n++; id[n] = sec } next }
    sec == "[Desktop Entry]" && /^Exec=/ { exec = clean(substr($0, 6)) }
    sec == "[Desktop Entry]" && /^Categories=/ { browser = $0 ~ /WebBrowser/ }
    sec ~ /^\[Desktop Action / && /^Name\[es(_ES)?\]=/ { nes[n] = substr($0, index($0, "=") + 1) }
    sec ~ /^\[Desktop Action / && /^Name=/ { nm[n] = substr($0, 6) }
    sec ~ /^\[Desktop Action / && /^Exec=/ { ex[n] = clean(substr($0, 6)) }
    END {
        print "KIND " (browser ? "browser" : "app")
        if (browser && exec != "") {
            ff = exec ~ /(firefox|librewolf|zen|floorp|waterfox|icecat)/
            # Sin ydotool: Chromium abre en ventana nueva cualquier chrome:// de la línea de órdenes; una dirección normal va como pestaña.
            if (keys) print "NEWTAB"
            else printf "ACT\tNueva pestaña\t%s %s\n", exec, (ff ? "--new-tab about:newtab" : "about:blank")
            # Solo un enlace de una línea y sin comillas simples, que va entre comillas en la orden.
            if (clip ~ /^https?:\/\/[^ \t\n'\'']+$/)
                printf "ACT\tAbrir enlace copiado\t%s \047%s\047\n", exec, clip
        }
        for (i = 1; i <= n; i++)
            if (ex[i] != "") printf "ACT\t%s\t%s\n", (nes[i] ? nes[i] : nm[i]), ex[i]
    }' "$f"
