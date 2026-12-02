#!/usr/bin/env bash
# Comprueba que codex.sh traduce la última línea del registro de Codex a los estados de la mascota.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SH=$ROOT/modules/widgets/files/plasmoids/org.nico.corehud/contents/code/codex.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export CODEX_HOME=$T/codex; mkdir -p "$CODEX_HOME/sessions/2026/12/02" "$T/bin"
LOG=$CODEX_HOME/sessions/2026/12/02/rollout-2026-12-02T10-00-00-01a1350f-30ee-7ae1-8efc-a96eda336fdd.jsonl
# ps falso con codex abierto en una terminal: sin proceso, el script no lee la sesión.
printf '#!/bin/sh\necho "100 1 fish"\necho "200 100 codex"\n' >"$T/bin/ps"; chmod +x "$T/bin/ps"
export PATH=$T/bin:$PATH
HEAD='{"type":"turn_context","payload":{"model":"gpt 5","approval_policy":"never"}}
{"type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":129200},"model_context_window":258400}}}'
last() {
    printf '%s\n%s\n' "$HEAD" "$1" >"$LOG"
    sh "$SH" | sed -n 's/^SESSION [0-9]* //p' | sed 's/ *$//'
}
check() { [[ $1 == "$2" ]] || { echo "FALLO: «$1» (esperaba «$2»)"; exit 1; }; }
R='{"type":"response_item","payload":'
S="auto 3 01a1350f-30ee-7ae1-8efc-a96eda336fdd gpt_5"

# formato nuevo: "exec" con JS que llama a tools.*
check "$(last "$R"'{"type":"custom_tool_call","name":"exec","input":"const r = await tools.exec_command({\"cmd\":\"git commit -m x\",\"workdir\":\"/a\"});"}}')" "tool:Bash commit 0 500000 $S git"
# formato viejo: function_call "shell" con la orden como lista
check "$(last "$R"'{"type":"function_call","name":"shell","arguments":"{\"command\":[\"bash\",\"-lc\",\"pytest -q\"]}"}}')" "tool:Bash test 0 500000 $S pytest"
check "$(last "$R"'{"type":"custom_tool_call","name":"apply_patch","input":"*** Begin Patch\n*** Update File: src/app/main.py\n@@"}}')" "tool:Edit - 0 500000 $S main.py"
check "$(last "$R"'{"type":"function_call","name":"update_plan","arguments":"{}"}}')" "tool:TodoWrite - 0 500000 $S TodoWrite"
check "$(last "$R"'{"type":"custom_tool_call_output","output":"Script failed\nExit code: 2"}}')" "result - 1 500000 $S"
check "$(last "$R"'{"type":"function_call_output","output":"{\"output\":\"ok\",\"metadata\":{\"exit_code\":0}}"}}')" "result - 0 500000 $S"
check "$(last "$R"'{"type":"function_call_output","output":"{\"output\":\"\",\"metadata\":{\"exit_code\":1}}"}}')" "result - 1 500000 $S"
check "$(last "$R"'{"type":"reasoning","summary":[]}}')" "thinking - 0 500000 $S"
check "$(last "$R"'{"type":"message","role":"assistant","content":[]}}')" "text - 0 500000 $S"
check "$(last "$R"'{"type":"message","role":"user","content":[]}}')" "prompt - 0 500000 $S"
check "$(last '{"type":"event_msg","payload":{"type":"task_complete"}}')" "text:end - 0 500000 $S"
check "$(last '{"type":"compacted","payload":{}}')" "compact - 0 500000 $S"
printf '#!/bin/sh\necho "100 1 fish"\n' >"$T/bin/ps"
check "$(sh "$SH" | tail -1)" "SESSION 99999 none - 0 0 default 0 none -"
echo "ok"
