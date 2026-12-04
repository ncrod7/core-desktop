#!/bin/sh
# Estado del sistema para Core Bar, una línea por dato con campos separados por tabuladores.
# Uso: status.sh [vol|net|bt|bat|disk]   (sin argumento: lo que enseña la barra; con él, el detalle de ese desplegable)
export LC_ALL=C
t=$(printf '\t')
bt() { timeout 2 bluetoothctl "$@" 2>/dev/null; }
disks() { lsblk -J -o PATH,LABEL,FSTYPE,SIZE,MOUNTPOINTS,HOTPLUG,RM,TYPE,FSUSE% 2>/dev/null; }

v=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
[ -n "$v" ] && echo "$v" | awk -v t="$t" '{ print "VOL" t $2 t (/MUTED/ ? 1 : 0) }'

# Primera conexión activa por cable o wifi; con wifi, su señal.
net=$(nmcli -t --escape no -f TYPE,STATE,CONNECTION device 2>/dev/null |
    awk -F: -v t="$t" '($1 == "ethernet" || $1 == "wifi") && $2 == "connected" { k = $1; sub(/^[^:]*:[^:]*:/, ""); print k t $0; exit }')
if command -v nmcli >/dev/null 2>&1; then
    kind=${net%%"$t"*}; name=${net#*"$t"}; signal=0
    [ "$kind" = wifi ] && signal=$(nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no 2>/dev/null | awk -F: '$1 == "*" { print $2; exit }')
    echo "NET$t${kind:-none}$t${signal:-0}$t$name"
fi

if command -v bluetoothctl >/dev/null 2>&1; then
    show=$(bt show)
    [ -n "$show" ] && case $show in
        *"Powered: yes"*) echo "BT${t}1$t$(bt devices Connected | grep -c '^Device ')" ;;
        *) echo "BT${t}0${t}0" ;;
    esac
fi

sys=${CORE_SYS:-/sys}
for b in "$sys"/class/power_supply/BAT*; do
    [ -r "$b/capacity" ] && { echo "BAT$t$(cat "$b/capacity")$t$(cat "$b/status")"; break; }
done

# Discos extraíbles conectados.
command -v lsblk >/dev/null 2>&1 && disks | jq -r '"USB\t\([.. | objects | select(.fstype? != null and (.hotplug or .rm))] | length)"'

case $1 in
disk)
    # DISK <dispositivo> <extraíble> <punto de montaje> <tamaño> <ocupado> <nombre>
    disks | jq -r '.. | objects | select(.fstype? != null and .fstype != "swap")
        | (.mountpoints // [] | map(select(. != null))) as $m
        | select(($m | any(startswith("/boot"))) | not)
        | ["DISK", .path, (if .hotplug or .rm then 1 else 0 end), (if ($m | index("/")) then "/" else $m[0] // "" end),
           .size, (."fsuse%" // ""), (.label // (if ($m | index("/")) then "Sistema" else (.path | ltrimstr("/dev/")) end))] | @tsv' ;;
vol)
    def=$(pactl get-default-sink 2>/dev/null)
    pactl -f json list sinks 2>/dev/null | jq -r --arg d "$def" '.[] | ["SINK", .name, (if .name == $d then 1 else 0 end), .description] | @tsv'
    wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | awk -v t="$t" '{ print "MIC" t $2 t (/MUTED/ ? 1 : 0) }'
    def=$(pactl get-default-source 2>/dev/null)
    # Sin los monitores: son la salida vista como entrada, no micrófonos.
    pactl -f json list sources 2>/dev/null | jq -r --arg d "$def" '.[] | select(.name | endswith(".monitor") | not)
        | ["SOURCE", .name, (if .name == $d then 1 else 0 end), .description] | @tsv' ;;
net)
    echo "RADIO$t$(nmcli radio wifi 2>/dev/null)"
    echo "IP$t$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')"
    nmcli -t --escape no -f IN-USE,SIGNAL,SSID device wifi list --rescan no 2>/dev/null |
        awk -F: -v t="$t" '{ u = $1; s = $2; sub(/^[^:]*:[^:]*:/, ""); if ($0 != "" && !seen[$0]++ && ++n <= 6) print "AP" t (u == "*") t s t $0 }' ;;
bt)
    on=$(bt devices Connected | awk '{ print $2 }')
    bt devices Paired | head -8 | while read -r _ mac name; do
        case " $(echo $on) " in *" $mac "*) c=1 ;; *) c=0 ;; esac
        echo "DEV$t$mac$t$c$t$name"
    done ;;
bat)
    cur=$(powerprofilesctl get 2>/dev/null)
    for p in power-saver balanced performance; do
        [ -n "$cur" ] && echo "PROFILE$t$p$t$([ "$p" = "$cur" ] && echo 1 || echo 0)"
    done
    o="org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl"
    max=$(qdbus6 $o.brightnessMax 2>/dev/null)
    [ "${max:-0}" -gt 0 ] 2>/dev/null && echo "BRIGHT$t$(qdbus6 $o.brightness)$t$max" ;;
esac
true
