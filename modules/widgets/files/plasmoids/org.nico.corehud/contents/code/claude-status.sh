#!/bin/sh
# Línea de estado de Claude Code: guarda su JSON (límites de uso de 5 h y 7 días) para el HUD
# y se lo pasa a la línea de estado que hubiera antes, que sigue saliendo igual.
d=${XDG_CACHE_HOME:-$HOME/.cache}/core-desktop
mkdir -p "$d"
in=$(cat)
printf '%s' "$in" >"$d/claude-status.json.tmp" && mv "$d/claude-status.json.tmp" "$d/claude-status.json"
orig=$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/core-desktop/claude-statusline" 2>/dev/null)
[ -z "$orig" ] || printf '%s' "$in" | sh -c "$orig"
