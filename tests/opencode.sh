#!/usr/bin/env bash
# Comprueba que opencode.sh traduce la última actividad de opencode a los estados de la mascota.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SH=$ROOT/modules/widgets/files/plasmoids/org.nico.corehud/contents/code/opencode.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export XDG_DATA_HOME=$T; mkdir -p "$T/opencode" "$T/bin"; DB=$T/opencode/opencode.db
# ps falso con opencode abierto en una terminal: sin proceso, el script no lee la sesión.
printf '#!/bin/sh\necho "100 1 fish"\necho "200 100 opencode"\n' >"$T/bin/ps"; chmod +x "$T/bin/ps"
export PATH=$T/bin:$PATH
now=$(($(date +%s) * 1000))
sqlite3 "$DB" "create table session_v2 (id text, parent_id text, model text, agent text, time_updated integer);
    create table session_message (id text, session_id text, type text, seq integer, time_updated integer, data text);
    insert into session_v2 values ('ses_1', null, '{\"id\":\"glm 5\"}', 'build', $now);"
last() {
    sqlite3 "$DB" "delete from session_message; insert into session_message values
        ('m1', 'ses_1', 'assistant', 1, $now, '{\"tokens\":{\"input\":100,\"cache\":{\"read\":20,\"write\":3}},\"content\":[]}'),
        ('m2', 'ses_1', '$1', 2, $now, '$2');"
    sh "$SH" | sed -n 's/^SESSION //p' | sed 's/ *$//' | { read -r age rest; [[ $age == 99999 ]] && echo "$age $rest" || echo "$rest"; }
}
check() { [[ $1 == "$2" ]] || { echo "FALLO: «$1» (esperaba «$2»)"; exit 1; }; }

tool() { echo "{\"content\":[{\"type\":\"tool\",\"name\":\"$1\",\"state\":{\"status\":\"$2\",\"input\":$3}}]}"; }
check "$(last assistant "$(tool shell running '{"command":"git commit -m x"}')")" "tool:Bash commit 0 123 build 2 ses_1 glm_5 git"
check "$(last assistant "$(tool read pending '{"path":"/a/b/notas.md"}')")" "tool:Read - 0 123 build 2 ses_1 glm_5 notas.md"
check "$(last assistant "$(tool edit error '{"path":"x"}')")" "result - 1 123 build 2 ses_1 glm_5"
check "$(last assistant '{"finish":"stop","content":[{"type":"text","text":"ok"}]}')" "text:end - 0 123 build 2 ses_1 glm_5"
check "$(last assistant '{"content":[{"type":"reasoning","text":"…"}]}')" "thinking - 0 123 build 2 ses_1 glm_5"
check "$(last idle '{}')" "text:end - 0 123 build 2 ses_1 glm_5"
check "$(last compaction '{}')" "compact - 0 123 build 2 ses_1 glm_5"
printf '#!/bin/sh\necho "100 1 fish"\n' >"$T/bin/ps"
check "$(last idle '{}')" "99999 none - 0 0 default 0 none -"
echo "ok"
