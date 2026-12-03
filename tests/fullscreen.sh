#!/usr/bin/env bash
# Comprueba que «pantalla completa» cambia el hueco de un widget y que al apagarlo vuelve el de antes.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export XDG_CONFIG_HOME=$T
CONF=$T/core-desktop
get() { sed -n "s/^$1=//p" "$T/state" | tail -n1; }
source <(sed -n '/^fit_widget() {/,/^}/p' "$ROOT/modules/widgets/module.sh")
RC=$T/plasma-org.kde.plasma.desktop-appletsrc
cat >"$RC" <<RC
[Containments][5]
ItemGeometries-1920x1080=Applet-7:64,48,1792,960,0;Applet-9:1,2,3,4,0;
ItemGeometriesHorizontal=Applet-7:64,48,1792,960,0;
RC
printf '[PlasmaViews][Panel 2][Defaults]\nthickness=30\n' >"$T/plasmashellrc"
has() { grep -qxF "$1" "$RC" || { echo "FALLO: falta $1"; cat "$RC"; exit 1; }; }
echo corehud.fullscreen=true >"$T/state"
fit_widget 5 7 corehud; fit_widget 5 7 corehud
has 'ItemGeometries-1920x1080=Applet-7:0,0,1920,1050,0;Applet-9:1,2,3,4,0;'
has 'ItemGeometriesHorizontal=Applet-7:0,0,1920,1050,0;'
echo corehud.fullscreen=false >"$T/state"
fit_widget 5 7 corehud
has 'ItemGeometries-1920x1080=Applet-7:64,48,1792,960,0;Applet-9:1,2,3,4,0;'
has 'ItemGeometriesHorizontal=Applet-7:64,48,1792,960,0;'
[[ ! -f $CONF/geometry.corehud ]] || { echo "FALLO: queda la copia"; exit 1; }
echo ok
