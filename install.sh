#!/usr/bin/env bash
# Instalador de Core Desktop. Uso: ./install.sh [--all]
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
CTL=$ROOT/core-ctl

die() { echo "install: $*" >&2; exit 1; }
((EUID)) || die "no lo ejecutes como root: se instala en tu usuario"
command -v pacman >/dev/null || die "solo para Arch y derivadas (no encuentro pacman)"
[[ $(plasmashell --version 2>/dev/null) =~ plasmashell\ 6 ]] || die "necesita KDE Plasma 6"
[[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]] || die "ejecútalo dentro de tu sesión de Plasma"

GUI=; command -v kdialog >/dev/null && [[ ${1:-} != --tty ]] && GUI=1

mapfile -t MODS < <("$CTL" list)
chosen=()
if [[ ${1:-} == --all ]]; then
    for l in "${MODS[@]}"; do chosen+=("${l%%$'\t'*}"); done
elif [[ -n $GUI ]]; then
    args=()
    # wallpaper (fondo animado) es opcional: por defecto el tema deja el fondo negro liso.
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
((${#chosen[@]})) || { echo "Nada que instalar."; exit 0; }

accent=
if [[ ${1:-} != --all ]]; then
    if [[ -n $GUI ]]; then
        kdialog --title "Core Desktop" --yesno "¿Quieres elegir un color de acento?\n(Puedes cambiarlo luego en Core Settings)" && accent=$(kdialog --getcolor || true)
    else
        read -rp "Color de acento #rrggbb (Intro para dejar el del tema): " accent
    fi
fi

if [[ " ${chosen[*]} " == *" widgets "* ]]; then
    pacman -Qq jq &>/dev/null || sudo pacman -S --needed jq
    city=
    if [[ ${1:-} == --all ]]; then :
    elif [[ -n $GUI ]]; then
        city=$(kdialog --title "Core Desktop" --inputbox "¿De qué ciudad quieres el tiempo?" "Madrid" || true)
    else
        read -rp "Ciudad para el tiempo [Madrid]: " city
    fi
    "$CTL" city "${city:-Madrid}" || echo "No encuentro «$city»: se queda Madrid (cámbiala con core-ctl city)."
    # La bóveda abierta, o la última usada, de Obsidian (paquete o Flatpak).
    for f in ~/.config/obsidian/obsidian.json ~/.var/app/md.obsidian.Obsidian/config/obsidian/obsidian.json; do
        [[ -f $f ]] || continue
        vault=$(jq -r '[.vaults[]?] | sort_by(.open // false, .ts // 0) | last | .path // empty' "$f")
        [[ -n $vault ]] && "$CTL" vault "$vault" && break
    done
fi

echo "Instalando: ${chosen[*]}"
"$CTL" enable "${chosen[@]}"
[[ -n $accent ]] && "$CTL" accent "$accent"

mkdir -p ~/.local/bin ~/.local/share/applications
ln -sf "$CTL" ~/.local/bin/core-ctl
sed "s|@ROOT@|$ROOT|g" "$ROOT/settings/core-settings.desktop" >~/.local/share/applications/core-settings.desktop
update-desktop-database ~/.local/share/applications 2>/dev/null || true

msg="Listo. Cambia módulos y acento desde «Core Settings» en el menú, o con core-ctl."
[[ :$PATH: == *:$HOME/.local/bin:* ]] || msg+="\n(Añade ~/.local/bin a tu PATH para usar core-ctl)"
if [[ -n $GUI ]]; then kdialog --title "Core Desktop" --msgbox "$(echo -e "$msg")"; else echo -e "$msg"; fi
