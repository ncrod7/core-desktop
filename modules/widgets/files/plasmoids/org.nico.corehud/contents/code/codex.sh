#!/bin/sh
# Lo mismo que opencode.sh pero para Codex (OpenAI): lee el registro rollout-*.jsonl de la sesión más
# reciente y traduce sus herramientas a los nombres de Claude Code para que la mascota use la misma lógica.
# CODEX <instalado 0/1> <cli> <vscode> <desktop> <codeTicks> <desktopTicks>
home=${CODEX_HOME:-$HOME/.codex}
installed=0
{ command -v codex || [ -d "$home" ]; } >/dev/null 2>&1 && installed=1
procs=$(ps -eo pid=,ppid=,comm= | awk -v inst="$installed" '
{ ppid[$1] = $2; comm[$1] = $3 }
END {
    for (p in comm) {
        c = comm[p]
        if (c ~ /^(Codex|codex-desktop)/) kind = "desk"
        else if (c == "codex") {
            kind = "cli"
            # la extensión de VS Code y la app de escritorio lanzan su propio "codex app-server"
            for (q = ppid[p]; q > 1; q = ppid[q]) {
                if (comm[q] ~ /^(code|codium|vscodium|electron)/) { kind = "vs"; break }
                if (comm[q] ~ /^(Codex|codex-desktop)/) { kind = "desk"; break }
            }
        } else continue
        n[kind] = 1
        f = "/proc/" p "/stat"
        if ((getline line < f) > 0) {
            sub(/^.*\) /, "", line)
            split(line, s, " ")
            t[kind == "desk" && c != "codex" ? "desk" : "code"] += s[12] + s[13]
        }
        close(f)
    }
    printf "CODEX %d %d %d %d %d %d\n", inst, n["cli"], n["vs"], n["desk"], t["code"], t["desk"]
}')
echo "$procs"
none="SESSION 99999 none - 0 0 default 0 none -"
# Sin el programa abierto la mascota duerme: no hace falta leer la sesión.
case $procs in "CODEX "?" 0 0 0 "*) echo "$none"; exit 0 ;; esac

# SESSION <age s> <last event> <bash kind> <error 0/1> <context tokens> <mode> <lines> <session id> <model> <detail...>
# Registro más reciente de los dos últimos días (las sesiones se guardan en sessions/AAAA/MM/DD/).
f=$(find "$home/sessions" -name 'rollout-*.jsonl' -mmin -2880 -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -1 | cut -d' ' -f2-)
[ -n "$f" ] || { echo "$none"; exit 0; }
age=$(( $(date +%s) - $(stat -c %Y "$f") ))
lines=$(wc -l <"$f")
id=$(basename "$f" .jsonl | grep -oE '[0-9a-f]{8}-[0-9a-f-]{27}$')
ctx=$(grep '"token_count"' "$f" | tail -1)
turn=$(grep '"turn_context"' "$f" | tail -1)
info=$(tail -n 300 "$f" | jq -L "$(dirname "$0")" -rn --argjson ctx "${ctx:-null}" --argjson turn "${turn:-null}" '
    include "agent";
    def claude_name: {exec_command: "Bash", shell: "Bash", shell_command: "Bash", local_shell: "Bash",
        apply_patch: "Edit", update_plan: "TodoWrite", view_image: "Read", web_search: "WebSearch",
        spawn_agent: "Agent", request_user_input: "AskUserQuestion"}[.] // .;
    # Las versiones nuevas llaman a todo con "exec" y código JS: tools.exec_command({"cmd": ...}).
    def call: (.input // .arguments // "" | tostring) as $s
        | (if .name == "exec" then ($s | capture("tools\\.(?<n>[a-z_]+)\\(").n // "exec") else .name end) as $n
        | ($n | claude_name) as $tool
        | {tool: $tool, input:
            (if $tool == "Bash" then {command: ($s | capture("\"(cmd|command)\\\\?\":\\s*\\\\?\"(?<c>([^\"\\\\]|\\\\[^\"])*)").c // ($s | fromjson? | .command | if type == "array" then .[-1] else . end) // "")}
             elif $tool == "Edit" then {file_path: ($s | capture("\\*\\*\\* (Update|Add|Delete) File: (?<f>[^\\n\\\\]+)").f // "")}
             else ($s | fromjson? // {}) end)};
    [inputs | select(.type == "compacted"
        or (.type == "event_msg" and (.payload.type | IN("task_complete", "turn_aborted")))
        or (.type == "response_item" and (.payload.type != "message" or (.payload.role | IN("user", "assistant")))))]
    | .[-1] // {} | (.payload // {type: ""}) as $p
    | (if .type == "compacted" then {last: "compact"}
       elif $p.type | IN("task_complete", "turn_aborted") then {last: "text:end"}
       elif $p.type == "message" then {last: (if $p.role == "user" then "prompt" else "text" end)}
       elif $p.type == "reasoning" then {last: "thinking"}
       elif $p.type == "web_search_call" then {last: "tool:WebSearch"}
       elif $p.type | test("_output$") then
            {last: "result", err: ($p.output | tostring | test("[Ee]xit code:? [1-9]|\"exit_code\": ?[1-9]|Script failed"))}
       elif $p.type | test("call$") then ($p | call) as $c
            | {last: ("tool:" + $c.tool), kind: (if $c.tool == "Bash" then ($c.input.command | bashkind) else "-" end),
               detail: ({name: $c.tool, input: $c.input} | detail)}
       else {last: "none"} end) as $r
    # Tokens normalizados a una ventana de 1 M: Mascot compara con la ventana de su modelo y así no necesita saberla.
    | ($ctx.payload.info // {}) as $i
    | [$r.last, ($r.kind // "-"), (if $r.err then 1 else 0 end),
       (if ($i.model_context_window // 0) > 0 then (($i.last_token_usage.input_tokens // 0) * 1000000 / $i.model_context_window | floor) else 0 end),
       (if $turn.payload.approval_policy == "never" then "auto" else "default" end),
       ($turn.payload.model // "-" | gsub(" "; "_")), ($r.detail // "")] | map(tostring) | join(" ")' 2>/dev/null)
[ -n "$info" ] || { echo "$none"; exit 0; }
# Mismo orden que claude.sh: el detalle (puede llevar espacios) va al final.
echo "$age $info" | awk -v lines="$lines" -v id="${id:-none}" '{ d = ""; for (i = 8; i <= NF; i++) d = d (d ? " " : "") $i; print "SESSION", $1, $2, $3, $4, $5, $6, lines, id, $7, d }'
