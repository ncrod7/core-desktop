#!/usr/bin/env bash
# Comprueba que enable/disable de un módulo de ficheros respeta lo que el usuario ya tenía.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T XDG_CONFIG_HOME=$T/.config XDG_STATE_HOME=$T/.local/state

mkdir -p "$T/.config/fish"; echo "mio" >"$T/.config/fish/config.fish"
"$ROOT/core-ctl" enable terminal >/dev/null
[[ $(cat "$T/.config/fish/config.fish") != mio ]] || { echo "FALLO: no se aplicó"; exit 1; }
[[ -f $T/.config/konsolerc ]] || { echo "FALLO: falta konsolerc"; exit 1; }

"$ROOT/core-ctl" disable terminal >/dev/null
[[ $(cat "$T/.config/fish/config.fish") == mio ]] || { echo "FALLO: no se restauró el original"; exit 1; }
[[ ! -e $T/.config/konsolerc ]] || { echo "FALLO: quedó un fichero que no existía"; exit 1; }
grep -qx 'terminal=off' "$T/.config/core-desktop/state" || { echo "FALLO: estado"; exit 1; }
"$ROOT/core-ctl" enable terminal >/dev/null
"$ROOT/core-ctl" off >/dev/null
[[ $(cat "$T/.config/fish/config.fish") == mio ]] || { echo "FALLO: off no restauró el original"; exit 1; }
grep -qx 'terminal=off' "$T/.config/core-desktop/state" && grep -qx 'paused=terminal' "$T/.config/core-desktop/state" || { echo "FALLO: off no apuntó lo activo"; exit 1; }
"$ROOT/core-ctl" on >/dev/null
[[ $(cat "$T/.config/fish/config.fish") != mio ]] || { echo "FALLO: on no volvió a Core"; exit 1; }
grep -qx 'terminal=on' "$T/.config/core-desktop/state" && grep -qx 'paused=' "$T/.config/core-desktop/state" || { echo "FALLO: estado tras on"; exit 1; }
mkdir -p "$T/.local/bin"; ln -s "$ROOT/core-ctl" "$T/.local/bin/core-ctl"
"$ROOT/core-ctl" uninstall >/dev/null
[[ $(cat "$T/.config/fish/config.fish") == mio ]] || { echo "FALLO: uninstall no restauró el original"; exit 1; }
[[ ! -e $T/.config/core-desktop && ! -e $T/.local/bin/core-ctl ]] || { echo "FALLO: uninstall dejó restos"; exit 1; }
echo "ok"
