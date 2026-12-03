#!/usr/bin/env bash
# Comprueba que core-ctl mode guarda el modo y manda a Plasma el estilo, el panel y el fondo de cada uno.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T XDG_CONFIG_HOME=$T/.config XDG_STATE_HOME=$T/.local/state
# qdbus6 falso: apunta cada script que recibiría plasmashell.
mkdir -p "$T/bin" "$T/.config/core-desktop"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/js"\n' "$T" >"$T/bin/qdbus6"; chmod +x "$T/bin/qdbus6"
# systemctl falso: apunta lo que se pide al usuario de systemd.
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/sd"\n' "$T" >"$T/bin/systemctl"; chmod +x "$T/bin/systemctl"
export PATH=$T/bin:$PATH
echo widgets=on >"$T/.config/core-desktop/state"
has() { grep -qF -- "$1" "$T/js" || { echo "FALLO: falta $1"; cat "$T/js"; exit 1; }; }

"$ROOT/core-ctl" mode pixel night >/dev/null
[[ $("$ROOT/core-ctl" mode) == pixel ]] || { echo "FALLO: no guardó el modo"; exit 1; }
has "writeConfig('mode', 'pixel')"
has "p.floating = true"
wall=$(ls "$T"/.local/state/core-desktop/pixel/night_*.png 2>/dev/null) || { echo "FALLO: no pintó el fondo"; exit 1; }
has "file://$wall"
grep -q "enable --now core-pixel.timer" "$T/sd" || { echo "FALLO: no activó el timer del fondo"; exit 1; }
grep -q "walls.py --apply" "$T/.config/systemd/user/core-pixel.service" || { echo "FALLO: el servicio no lanza walls.py"; exit 1; }

: >"$T/js"
"$ROOT/core-ctl" mode core >/dev/null
has "writeConfig('mode', 'core')"
has "p.floating = false"
has "d.wallpaperPlugin = 'org.kde.color'"
[[ ! -f $T/.config/systemd/user/core-pixel.timer ]] || { echo "FALLO: el timer sigue al salir de pixel"; exit 1; }

python3 "$ROOT/tools/walls.py" --test >/dev/null

if "$ROOT/core-ctl" mode neon 2>/dev/null; then echo "FALLO: aceptó un modo que no existe"; exit 1; fi
echo ok
