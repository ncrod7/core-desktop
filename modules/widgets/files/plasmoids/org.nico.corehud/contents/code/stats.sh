#!/bin/sh
echo CPU $(head -1 /proc/stat | cut -d' ' -f2-)
echo MEM $(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{print t, a}' /proc/meminfo)
echo NET $(awk -F'[: ]+' 'NR>2 && $2!="lo" {rx+=$3; tx+=$11} END{print rx+0, tx+0}' /proc/net/dev)
echo BAT $(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1) $(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -1)
echo TMP $(cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -n | tail -1)
echo UP $(cut -d' ' -f1 /proc/uptime)
ps -eo comm=,rss= --sort=-rss | head -5 | sed "s/^/TOP /"
# Acento del esquema (Plasma no avisa a los widgets cuando solo cambia el acento).
sed -n '/^\[Colors:Window\]/,/^\[/s/^DecorationFocus=/ACCENT /p' ${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals
