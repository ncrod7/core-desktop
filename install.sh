#!/usr/bin/env bash
# Instalador de Core Desktop. Uso: ./install.sh [--all | --tty]
#   (sin opciones)  asistente gráfico; si no puede abrirse, ventanas de kdialog o preguntas en la terminal
#   --all           instala todo sin preguntar
#   --tty           preguntas en la terminal
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
CTL=$ROOT/core-ctl

die() { echo "install: $*" >&2; exit 1; }
((EUID)) || die "no lo ejecutes como root: se instala en tu usuario"
command -v pacman >/dev/null || die "solo para Arch y derivadas (no encuentro pacman)"
[[ $(plasmashell --version 2>/dev/null) =~ plasmashell\ 6 ]] || die "necesita KDE Plasma 6"
[[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]] || die "ejecútalo dentro de tu sesión de Plasma"
# pacman y sudo piden la contraseña por la terminal: si se lanzó desde el menú, se reabre en Konsole.
if [[ ! -t 0 ]]; then
    command -v konsole >/dev/null && exec konsole --hold -e "$ROOT/install.sh" "$@"
    die "ejecútalo desde una terminal"
fi

GUI=; WIZ=
if [[ ${1:-} != --tty && ${1:-} != --all ]]; then
    command -v kdialog >/dev/null && GUI=1
    command -v qml6 >/dev/null && WIZ=1
fi

# Bóveda abierta, o la última usada, de Obsidian (paquete o Flatpak); vacío si no hay.
detect_vault() {
    local f
    for f in ~/.config/obsidian/obsidian.json ~/.var/app/md.obsidian.Obsidian/config/obsidian/obsidian.json; do
        [[ -f $f ]] || continue
        python3 - "$f" <<'EOF' 2>/dev/null && return 0 || true
import json, sys
v = sorted(json.load(open(sys.argv[1])).get("vaults", {}).values(), key=lambda x: (x.get("open", False), x.get("ts", 0)))
print(v[-1]["path"] if v else "")
EOF
    done
}

mapfile -t MODS < <("$CTL" list)
chosen=(); accent=; city=; vault=; asked=

# Asistente gráfico: devuelve la elección con líneas "CORE:..." (ver installer/main.qml).
# 0 = elegido, 2 = cancelado, otro = no se pudo abrir.
wizard() {
    local args=($'@vault\t'"$(detect_vault)") l m d out rc=0
    for l in "${MODS[@]}"; do
        IFS=$'\t' read -r m _ d <<<"$l"
        # wallpaper (fondo animado) es opcional: por defecto el tema deja el fondo negro liso.
        args+=("$m"$'\t'"$d"$'\t'"$([[ $m == wallpaper ]] && echo off || echo on)")
    done
    # Sin esto, con JOURNAL_STREAM, Qt manda console.log al journal en vez de a la salida.
    out=$(QT_FORCE_STDERR_LOGGING=1 qml6 "$ROOT/installer/main.qml" -- "${args[@]}" 2>&1) || rc=$?
    grep -q 'CORE:done' <<<"$out" || return $((rc ? 1 : 2))
    while IFS= read -r l; do
        case $l in
        *CORE:mod:*) chosen+=("${l##*CORE:mod:}") ;;
        *CORE:accent:*) accent=${l##*CORE:accent:} ;;
        *CORE:city:*) city=${l##*CORE:city:} ;;
        *CORE:vault:*) vault=${l##*CORE:vault:} ;;
        esac
    done <<<"$out"
}

if [[ -n $WIZ ]]; then
    rc=0; wizard || rc=$?
    case $rc in
    0) asked=1 ;;
    2) echo "Instalación cancelada."; exit 0 ;;
    *) echo "No se pudo abrir el asistente gráfico; sigo con las preguntas normales." ;;
    esac
fi

if [[ ${1:-} == --all ]]; then
    for l in "${MODS[@]}"; do chosen+=("${l%%$'\t'*}"); done
elif [[ -z $asked ]]; then
    if [[ -n $GUI ]]; then
        args=()
        for l in "${MODS[@]}"; do IFS=$'\t' read -r m _ d <<<"$l"; args+=("$m" "$d" "$([[ $m == wallpaper ]] && echo off || echo on)"); done
        out=$(kdialog --title "Core Desktop" --separate-output --checklist "¿Qué partes quieres instalar?" "${args[@]}") || exit 0
        mapfile -t chosen <<<"$out"
        [[ -n ${chosen[0]} ]] || chosen=()
    else
        for l in "${MODS[@]}"; do
            IFS=$'\t' read -r m _ d <<<"$l"
            if [[ $m == wallpaper ]]; then
                read -rp "¿Instalar $m ($d)? [s/N] " a
                [[ ${a,,} == s* ]] && chosen+=("$m")
            else
                read -rp "¿Instalar $m ($d)? [S/n] " a
                [[ ${a,,} == n* ]] || chosen+=("$m")
            fi
        done
    fi
fi
((${#chosen[@]})) || { echo "Nada que instalar."; exit 0; }

if [[ ${1:-} != --all && -z $asked ]]; then
    if [[ -n $GUI ]]; then
        kdialog --title "Core Desktop" --yesno "¿Quieres elegir un color de acento?\n(Puedes cambiarlo luego en Core Settings)" && accent=$(kdialog --getcolor || true)
    else
        read -rp "Color de acento #rrggbb (Intro para dejar el del tema): " accent
    fi
fi

if [[ " ${chosen[*]} " == *" widgets "* ]]; then
    pacman -Qq jq &>/dev/null || sudo pacman -S --needed jq
    if [[ ${1:-} == --all || -n $asked ]]; then :
    elif [[ -n $GUI ]]; then
        city=$(kdialog --title "Core Desktop" --inputbox "¿De qué ciudad quieres el tiempo?" "Madrid" || true)
    else
        read -rp "Ciudad para el tiempo [Madrid]: " city
    fi
    "$CTL" city "${city:-Madrid}" || echo "No encuentro «$city»: se queda Madrid (cámbiala con core-ctl city)."
    [[ -n $asked ]] || vault=$(detect_vault)
    if [[ -n $vault ]]; then "$CTL" vault "$vault" || echo "No encuentro la bóveda «$vault» (cámbiala con core-ctl vault)."; fi
fi

echo "Instalando: ${chosen[*]}"
"$CTL" enable "${chosen[@]}"
if [[ -n $accent ]]; then "$CTL" accent "$accent"; fi

mkdir -p ~/.local/bin ~/.local/share/applications
ln -sf "$CTL" ~/.local/bin/core-ctl
sed "s|@ROOT@|$ROOT|g" "$ROOT/settings/core-settings.desktop" >~/.local/share/applications/core-settings.desktop
sed "s|@ROOT@|$ROOT|g" "$ROOT/installer/core-install.desktop" >~/.local/share/applications/core-install.desktop
update-desktop-database ~/.local/share/applications 2>/dev/null || true

msg="Listo. Cambia módulos y ajustes desde «Core Settings» en el menú, o con core-ctl."
[[ :$PATH: == *:$HOME/.local/bin:* ]] || msg+="\n(Añade ~/.local/bin a tu PATH para usar core-ctl)"
if [[ -n $GUI ]]; then kdialog --title "Core Desktop" --msgbox "$(echo -e "$msg")"; else echo -e "$msg"; fi
