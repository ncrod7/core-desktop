test -f /usr/share/cachyos-fish-config/cachyos-config.fish; and source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

# Colores del prompt Pure al estilo de la captura antigua (fondo Breeze oscuro)
set -g pure_color_current_directory "#1abc9c"
set -g pure_color_prompt_on_success "#fcfcfc"
set -g pure_color_prompt_on_error "#ed1515"

if status is-interactive; and command -q atuin
    atuin init fish | source
end
