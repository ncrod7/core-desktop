#!/usr/bin/env bash
# Comprueba que core-ctl mode guarda el modo y manda a Plasma el estilo, el panel y el fondo de cada uno.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T XDG_CONFIG_HOME=$T/.config XDG_STATE_HOME=$T/.local/state
# qdbus6 falso: apunta cada script que recibiría plasmashell.
mkdir -p "$T/bin" "$T/.config/core-desktop"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/js"\n' "$T" >"$T/bin/qdbus6"; chmod +x "$T/bin/qdbus6"
export PATH=$T/bin:$PATH
echo widgets=on >"$T/.config/core-desktop/state"
has() { grep -qF -- "$1" "$T/js" || { echo "FALLO: falta $1"; cat "$T/js"; exit 1; }; }

"$ROOT/core-ctl" mode glass dusk >/dev/null
[[ $("$ROOT/core-ctl" mode) == glass ]] || { echo "FALLO: no guardó el modo"; exit 1; }
has "writeConfig('mode', 'glass')"
has "writeConfig('glassWall', \"$ROOT/modules/widgets/files/modes/glass/dusk.jpg\")"
has "p.floating = true"
has "file://$ROOT/modules/widgets/files/modes/glass/dusk.jpg"
[[ -f $ROOT/modules/widgets/files/modes/glass/dusk.jpg ]] || { echo "FALLO: falta el fondo"; exit 1; }

: >"$T/js"
"$ROOT/core-ctl" mode core >/dev/null
has "writeConfig('mode', 'core')"
has "p.floating = false"
has "d.wallpaperPlugin = 'org.kde.color'"

if "$ROOT/core-ctl" mode neon 2>/dev/null; then echo "FALLO: aceptó un modo que no existe"; exit 1; fi
echo ok
