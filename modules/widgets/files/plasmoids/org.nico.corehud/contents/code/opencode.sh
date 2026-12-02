#!/bin/sh
# Lo mismo que claude.sh pero para opencode, con las herramientas traducidas a los nombres de
# Claude Code para que la mascota use la misma lógica de estados.
# OPENCODE <instalado 0/1> <cli> <vscode> <desktop> <codeTicks> <desktopTicks>
data=${XDG_DATA_HOME:-$HOME/.local/share}/opencode
installed=0
{ command -v opencode || command -v opencode-desktop || [ -d "$data" ]; } >/dev/null 2>&1 && installed=1
procs=$(ps -eo pid=,ppid=,comm= | awk -v inst="$installed" '
{ ppid[$1] = $2; comm[$1] = $3 }
END {
    for (p in comm) {
        c = comm[p]
        # comm se corta a 15 caracteres: "opencode-deskto"
        if (c ~ /^(opencode-desk|OpenCode)/) kind = "desk"
        else if (c == "opencode" || c == ".opencode") {
            kind = "cli"
            for (q = ppid[p]; q > 1; q = ppid[q]) {
                if (comm[q] ~ /^(code|codium|vscodium|electron)/) { kind = "vs"; break }
                if (comm[q] ~ /^(opencode-desk|OpenCode)/) { kind = "desk"; break }
            }
        } else continue
        n[kind] = 1
        f = "/proc/" p "/stat"
        if ((getline line < f) > 0) {
            sub(/^.*\) /, "", line)
            split(line, s, " ")
            t[kind == "desk" && c !~ /^\.?opencode$/ ? "desk" : "code"] += s[12] + s[13]
        }
        close(f)
    }
    printf "OPENCODE %d %d %d %d %d %d\n", inst, n["cli"], n["vs"], n["desk"], t["code"], t["desk"]
}')
echo "$procs"
# Sin el programa abierto la mascota duerme: no hace falta leer la sesión.
case $procs in "OPENCODE "?" 0 0 0 "*) echo "SESSION 99999 none - 0 0 default 0 none -"; exit 0 ;; esac

# SESSION <age s> <last event> <bash kind> <error 0/1> <context tokens> <mode> <lines> <session id> <model> <detail...>
db=$data/opencode.db
if [ ! -r "$db" ] || ! command -v sqlite3 >/dev/null 2>&1; then echo "SESSION 99999 none - 0 0 default 0 none -"; exit 0; fi
# Último mensaje de la sesión principal más reciente (las de subagentes tienen parent_id).
info=$(sqlite3 -readonly -json "$db" "
    with s as (select id, model, agent from session_v2 where parent_id is null order by time_updated desc limit 1)
    select s.id, s.model, s.agent, m.type, m.time_updated as t, m.data,
        (select max(seq) from session_message where session_id = s.id) as lines,
        (select data from session_message where session_id = s.id and type = 'assistant'
            and json_extract(data, '$.tokens.input') > 0 order by seq desc limit 1) as last_assistant
    from s join session_message m on m.session_id = s.id order by m.seq desc limit 1" 2>/dev/null |
    jq -L "$(dirname "$0")" -r '
    include "agent";
    def claude_name: {shell: "Bash", execute: "Bash", read: "Read", grep: "Grep", glob: "Glob", edit: "Edit",
        write: "Write", webfetch: "WebFetch", websearch: "WebSearch", subagent: "Agent", question: "AskUserQuestion",
        todowrite: "TodoWrite", todoread: "TodoRead", skill: "Skill"}[.] // .;
    .[0] // empty
    | (.data | fromjson? // {}) as $d
    | ((.last_assistant // "{}") | fromjson? // {}) as $a
    | ($d.content // [] | .[-1] // {}) as $c
    | (($c.state.input // {}) | if .code and (.command | not) then .command = .code else . end) as $in
    | ($c.name // "" | claude_name) as $tool
    | (if .type == "idle" then {last: "text:end"}
       elif .type == "compaction" or $c.name == "compress" then {last: "compact"}
       elif .type != "assistant" then {last: "prompt"}
       elif $c.type == "tool" then
            (if $c.state.status == "error" then {last: "result", err: 1}
             elif $c.state.status == "completed" then {last: "result"}
             else {last: ("tool:" + $tool), kind: (if $tool == "Bash" then ($in.command // "" | bashkind) else "-" end),
                   detail: ({name: $tool, input: $in} | detail)} end)
       elif $c.type == "text" then {last: ("text" + (if $d.finish == "stop" then ":end" else "" end))}
       else {last: "thinking"} end) as $r
    | [(now - .t / 1000 | floor), $r.last, ($r.kind // "-"), ($r.err // 0),
       (($a.tokens.input // 0) + ($a.tokens.cache.read // 0) + ($a.tokens.cache.write // 0)),
       (.agent // "default"), (.lines // 0), .id, ((.model | fromjson? | .id) // "-" | gsub(" "; "_")),
       ($r.detail // "")] | map(tostring) | join(" ")')
echo "SESSION ${info:-99999 none - 0 0 default 0 none -}"
