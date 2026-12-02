# Funciones comunes de claude.sh y opencode.sh: tipo de comando de Bash y detalle de una herramienta.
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
    elif $i.path then ($i.path | split("/")[-1])
    elif $i.description then $i.description
    elif $i.skill then $i.skill
    else (.name | sub("^mcp__.*?__"; "")) end | short;
