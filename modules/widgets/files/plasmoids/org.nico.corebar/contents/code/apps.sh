#!/bin/sh
# One line per visible application: name<TAB>generic<TAB>icon<TAB>path (user entries override system ones)
dirs="$HOME/.local/share/applications /var/lib/flatpak/exports/share/applications $HOME/.local/share/flatpak/exports/share/applications /usr/local/share/applications /usr/share/applications"
for d in $dirs; do
    [ -d "$d" ] && find "$d" -name '*.desktop' 2>/dev/null
done | awk -F/ '!seen[$NF]++' | while IFS= read -r f; do
    awk -v path="$f" '
        /^\[/ { main = ($0 == "[Desktop Entry]"); next }
        !main { next }
        /^Name\[es\]=/ { nes = substr($0, 10) }
        /^Name=/ && !n { n = substr($0, 6) }
        /^GenericName\[es\]=/ { ges = substr($0, 17) }
        /^GenericName=/ && !g { g = substr($0, 13) }
        /^Icon=/ { icon = substr($0, 6) }
        /^Type=/ { type = substr($0, 6) }
        /^(NoDisplay|Hidden)=true/ { hide = 1 }
        END {
            if (type == "Application" && !hide && (nes || n))
                printf "%s\t%s\t%s\t%s\n", (nes ? nes : n), (ges ? ges : g), icon, path
        }' "$f"
done | sort -f -t "$(printf '\t')" -k1,1
