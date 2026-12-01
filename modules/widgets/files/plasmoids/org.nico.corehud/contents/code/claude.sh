#!/bin/sh
# CLAUDE <cli> <vscode> <desktop> <codeTicks> <desktopTicks>
ps -eo pid=,ppid=,comm= | awk '
{ ppid[$1] = $2; comm[$1] = $3 }
END {
    for (p in comm) {
        c = comm[p]
        if (c == "claude-desktop") kind = "desk"
        else if (c == "claude") {
            kind = "cli"
            for (q = ppid[p]; q > 1; q = ppid[q]) {
                if (comm[q] ~ /^(code|codium|vscodium|electron)/) { kind = "vs"; break }
                if (comm[q] == "claude-desktop") { kind = "desk"; break }
            }
        } else continue
        n[kind] = 1
        f = "/proc/" p "/stat"
        if ((getline line < f) > 0) {
            sub(/^.*\) /, "", line)
            split(line, s, " ")
            t[kind == "desk" && c == "claude-desktop" ? "desk" : "code"] += s[12] + s[13]
        }
        close(f)
    }
    printf "CLAUDE %d %d %d %d %d\n", n["cli"], n["vs"], n["desk"], t["code"], t["desk"]
}'

# SESSION <age s> <last event> <bash kind> <error 0/1> <context tokens> <permission mode> <lines> <session id> <model> <detail...>
f=$(ls -t "$HOME"/.claude/projects/*/*.jsonl 2>/dev/null | head -n 1)
[ -n "$f" ] || { echo "SESSION 99999 none - 0 0 default 0 none -"; exit 0; }
age=$(( $(date +%s) - $(stat -c %Y "$f") ))
lines=$(wc -l < "$f")
id=$(basename "$f" .jsonl)
info=$(tail -n 60 "$f" | jq -rRn '
    def bashkind: if test("git (commit|tag|merge|rebase)") then "commit"
        elif test("git push|deploy|vercel|netlify|rsync|scp |docker push|kubectl apply") then "deploy"
        elif test("pytest|jest|vitest|(npm|pnpm|yarn)( run)? test|cargo test|go test|astro check|phpunit|qmllint|tsc|lint") then "test"
        elif test("(npm|pnpm|yarn)( run)? (dev|start|preview)|astro dev|uvicorn|flask run|http\\.server|compose up|systemctl .*(start|restart)") then "server"
        elif test("^\\s*(grep|rg|find|fd|ls|cat|head|tail|sed -n|tree|wc)\\b") then "search"
        elif test("pacman|yay|paru|pip install|npm i|pnpm (add|i)|apt ") then "install"
        else "cmd" end;
    def short: tostring | gsub("[\\s]+"; " ") | .[0:40];
    def detail: .input as $i |
        if .name == "Bash" then ($i.command | sub("^\\s*cd [^&;]*(&&|;)\\s*"; "") | split(" ")[0] | split("/")[-1])
        elif ($i.file_path // $i.notebook_path) then (($i.file_path // $i.notebook_path) | split("/")[-1])
        elif $i.pattern then $i.pattern
        elif $i.query then $i.query
        elif $i.url then ($i.url | sub("^https?://"; "") | split("/")[0])
        elif $i.description then $i.description
        elif $i.skill then $i.skill
        else (.name | sub("^mcp__.*?__"; "")) end | short;
    [inputs | fromjson?] as $all
    | [$all[] | select(.type == "user" or .type == "assistant" or (.type == "system" and .subtype == "compact_boundary"))] as $ev
    | ($ev[-1] // {}) as $e
    | ([$all[] | select(.type == "assistant") | .message.usage | select(.)] [-1] // {}) as $u
    | ([$all[] | select(.type == "assistant") | .message.model | select(.)] [-1] // "-") as $model
    | ([$all[] | select(.permissionMode) | .permissionMode] [-1] // "default") as $mode
    | (if $e.type == "system" then {last: "compact", kind: "-", detail: ""}
       elif $e.type == "user" then
            (if ($e.message.content | type) == "array" and $e.message.content[0].type == "tool_result"
             then {last: "result", kind: "-", detail: "", err: ($e.message.content[0].is_error == true)}
             else {last: "prompt", kind: "-", detail: ""} end)
       elif $e.type == "assistant" then
            ($e.message.content[-1]) as $c
            | (if $c.type == "tool_use" then
                  {last: ("tool:" + $c.name), kind: (if $c.name == "Bash" then ($c.input.command | bashkind) else "-" end), detail: ($c | detail)}
               elif $c.type == "thinking" then {last: "thinking", kind: "-", detail: ""}
               else {last: "text", kind: "-", detail: ""} end)
            | .last += (if $e.message.stop_reason == "end_turn" then ":end" else "" end)
       else {last: "none", kind: "-", detail: ""} end) as $r
    | [$r.last, $r.kind, (if $r.err then 1 else 0 end),
       (($u.input_tokens // 0) + ($u.cache_read_input_tokens // 0) + ($u.cache_creation_input_tokens // 0)),
       $mode, $model, $r.detail] | map(tostring) | join(" ")' 2>/dev/null)
echo "SESSION $age ${info:-none - 0 0 default -} $lines $id" | awk '{ d = ""; for (i = 9; i <= NF - 2; i++) d = d (d ? " " : "") $i; print $1, $2, $3, $4, $5, $6, $7, $(NF-1), $NF, $8, d }'
