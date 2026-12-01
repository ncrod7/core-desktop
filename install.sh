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
    for l in "${MODS[@]}"; do IFS=$'\t' read -r m _ d <<<"$l"; args+=("$m" "$d" on); done
    out=$(kdialog --title "Core Desktop" --separate-output --checklist "¿Qué partes quieres instalar?" "${args[@]}") || exit 0
    mapfile -t chosen <<<"$out"
    [[ -n ${chosen[0]} ]] || chosen=()
else
    for l in "${MODS[@]}"; do
        IFS=$'\t' read -r m _ d <<<"$l"
        read -rp "¿Instalar $m ($d)? [S/n] " a
        [[ ${a,,} == n* ]] || chosen+=("$m")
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
