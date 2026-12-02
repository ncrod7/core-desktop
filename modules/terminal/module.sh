# Terminal: perfil y colores de Konsole, fish, btop, fastfetch y starship.
DESC="Konsole, fish, btop, fastfetch y starship"
DEPS=(konsole fish btop fastfetch atuin)
if [[ -f $D/deps.conf ]]; then source "$D/deps.conf"; fi

H=$D/home
# Rutas relativas a $HOME que forman el módulo, sin el perfil de Konsole (depende del usuario).
FIXED=(.config/konsolerc .config/fish/config.fish .config/btop/btop.conf .config/fastfetch .config/starship.toml)

apply() {
    local files=()
    mapfile -t files < <(cd "$H" && find . -type f -printf '%P\n')
    backup "${files[@]}"
    cp -a "$H/." ~/
}

remove() { restore; }

capture() {
    local profile scheme p list=("${FIXED[@]}")
    profile=$(kreadconfig6 --file konsolerc --group 'Desktop Entry' --key DefaultProfile)
    if [[ -n $profile && -f ~/.local/share/konsole/$profile ]]; then
        list+=(".local/share/konsole/$profile")
        scheme=$(kreadconfig6 --file ~/.local/share/konsole/"$profile" --group Appearance --key ColorScheme)
        [[ -f ~/.local/share/konsole/$scheme.colorscheme ]] && list+=(".local/share/konsole/$scheme.colorscheme")
    fi
    rm -rf "$H"; mkdir -p "$H"
    for p in "${list[@]}"; do [[ -e ~/$p ]] && (cd ~ && cp -a --parents "$p" "$H/"); done
    # Paquetes de los ficheros que sourcea fish (p. ej. cachyos-fish-config).
    local deps=()
    for p in $(grep -ho '^\s*source /usr/[^ ]*' "$H/.config/fish/config.fish" 2>/dev/null | awk '{print $2}'); do
        deps+=("$(pacman -Qqo "$p" 2>/dev/null || true)")
    done
    printf 'DEPS+=(%s)\n' "$(printf '%s\n' "${deps[@]}" | grep -v '^$' | sort -u | tr '\n' ' ')" >"$D/deps.conf"
}

SETTINGS=("fontSize|number:6:32:1|Tamaño de letra")
profile() { echo ~/.local/share/konsole/"$(kreadconfig6 --file konsolerc --group 'Desktop Entry' --key DefaultProfile)"; }
setting_get() { kreadconfig6 --file "$(profile)" --group Appearance --key Font | cut -d, -f2; }
# La fuente es "familia,tamaño,…": solo cambia el segundo campo.
setting_set() {
    local f; f=$(kreadconfig6 --file "$(profile)" --group Appearance --key Font)
    kwriteconfig6 --file "$(profile)" --group Appearance --key Font "$(awk -F, -v OFS=, -v s="$2" '{ $2 = s; print }' <<<"$f")"
}
