#!/usr/bin/env bash
# Comprueba el parche del bloqueo sobre una copia del de sistema: instala, repite, actualiza y quita.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SYS=/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen
P=$ROOT/modules/lockscreen/files/core-lock-patch
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export CORE_LOCK_ROOT=$T
L=$T$SYS
mkdir -p "$L"; cp -a "$SYS/." "$L/"
# Si el sistema ya está parcheado, se parte de su original.
for f in LockScreenUi.qml config.xml; do if [[ -f $SYS/$f.orig ]]; then cp "$SYS/$f.orig" "$L/$f"; fi; done
rm -f "$L"/*.orig "$L/DotClock.qml" "$L/ShapeGrid.qml"
cp "$L/LockScreenUi.qml" "$T/pristine-ui"; cp "$L/config.xml" "$T/pristine-xml"

"$P" install "$ROOT/modules/lockscreen/files"
grep -q 'config.gridColor' "$L/LockScreenUi.qml" && grep -q clockFont "$L/config.xml" || { echo "FALLO: no se parcheó"; exit 1; }
[[ -f $L/DotClock.qml && -x $T/usr/local/bin/core-lock-patch && -f $T/etc/pacman.d/hooks/core-lock.hook ]] || { echo "FALLO: instalación incompleta"; exit 1; }
cp "$L/LockScreenUi.qml" "$T/once"; "$P"
cmp -s "$T/once" "$L/LockScreenUi.qml" || { echo "FALLO: no es idempotente"; exit 1; }
{ cat "$T/pristine-ui"; echo "// nueva versión"; } >"$L/LockScreenUi.qml"; "$P"
grep -q 'nueva versión' "$L/LockScreenUi.qml.orig" || { echo "FALLO: no adoptó el fichero actualizado"; exit 1; }
"$P" remove
cmp -s "$L/config.xml" "$T/pristine-xml" || { echo "FALLO: config.xml no restaurado"; exit 1; }
[[ ! -e $L/DotClock.qml && ! -e $L/LockScreenUi.qml.orig && ! -e $T/usr/local/share/core-desktop/lock ]] || { echo "FALLO: quedaron restos"; exit 1; }
[[ -f $ROOT/modules/lockscreen/files/DotClock.qml ]] || { echo "FALLO: borró los ficheros del módulo"; exit 1; }
echo "ok"
