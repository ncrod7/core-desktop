#!/usr/bin/env bash
# Comprueba core-ctl update: trae un commit nuevo y reaplica solo el módulo que cambió.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
G=(git -c user.name=t -c user.email=t@t)
mkdir "$T/dev"; (cd "$ROOT" && git ls-files -co --exclude-standard -z | xargs -0 cp --parents -t "$T/dev")
"${G[@]}" -C "$T/dev" init -q -b main; "${G[@]}" -C "$T/dev" add -A; "${G[@]}" -C "$T/dev" commit -qm base
git clone -q --bare "$T/dev" "$T/origin.git"; git clone -q "$T/origin.git" "$T/user"
"${G[@]}" -C "$T/dev" remote add origin "$T/origin.git"; "${G[@]}" -C "$T/dev" fetch -q; "${G[@]}" -C "$T/dev" branch -q -u origin/main

export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_STATE_HOME=$T/home/.local/state
mkdir -p "$HOME"
"$T/user/core-ctl" enable terminal >/dev/null
"$T/user/core-ctl" update | grep -q 'ya tienes' || { echo "FALLO: sin cambios debía avisar"; exit 1; }

echo "# nuevo" >>"$T/dev/modules/terminal/files/home/.config/btop/btop.conf"
"${G[@]}" -C "$T/dev" commit -qam "cambia btop"; "${G[@]}" -C "$T/dev" push -q
out=$("$T/user/core-ctl" update)
grep -q 'aplicando terminal' <<<"$out" || { echo "FALLO: no reaplicó terminal"; exit 1; }
grep -q '# nuevo' "$HOME/.config/btop/btop.conf" || { echo "FALLO: el fichero nuevo no llegó"; exit 1; }
grep -q 'módulo nuevo' <<<"$out" && { echo "FALLO: módulo nuevo falso"; exit 1; }
echo "ok"
