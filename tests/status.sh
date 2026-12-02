#!/usr/bin/env bash
# Comprueba que status.sh de Core Bar traduce la salida de las herramientas del sistema.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SH=$ROOT/modules/widgets/files/plasmoids/org.nico.corebar/contents/code/status.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/sys/class/power_supply/BAT0"
echo 87 >"$T/sys/class/power_supply/BAT0/capacity"; echo Charging >"$T/sys/class/power_supply/BAT0/status"
stub() { printf '#!/bin/sh\n%s\n' "$2" >"$T/bin/$1"; chmod +x "$T/bin/$1"; }
stub wpctl 'echo "Volume: 0.35 [MUTED]"'
stub nmcli 'case "$*" in
  *"TYPE,STATE,CONNECTION"*) printf "loopback:connected:lo\nwifi:connected:Casa: 5G\n" ;;
  *"IN-USE,SIGNAL,SSID"*) printf "*:70:Casa: 5G\n :40:Vecino\n :30:Vecino\n" ;;
  *"IN-USE,SIGNAL"*) printf " :40\n*:70\n" ;;
  *radio*) echo enabled ;; esac'
stub bluetoothctl 'case "$*" in
  show) echo "	Powered: yes" ;;
  "devices Connected") echo "Device AA:BB:CC:DD:EE:FF Mis cascos" ;;
  "devices Paired") printf "Device AA:BB:CC:DD:EE:FF Mis cascos\nDevice 11:22:33:44:55:66 Ratón\n" ;; esac'
stub ip 'echo "1.1.1.1 via 10.0.0.1 dev wlan0 src 10.0.0.5 uid 1000"'
stub lsblk 'echo "{\"blockdevices\":[{\"path\":\"/dev/sda\",\"children\":[{\"path\":\"/dev/sda1\",\"fstype\":\"ext4\",\"label\":\"USB\",\"size\":\"29G\",\"mountpoints\":[null],\"hotplug\":true}]},{\"path\":\"/dev/nvme0n1p1\",\"fstype\":\"vfat\",\"size\":\"4G\",\"mountpoints\":[\"/boot\"]},{\"path\":\"/dev/nvme0n1p2\",\"fstype\":\"btrfs\",\"size\":\"472G\",\"mountpoints\":[\"/home\",\"/\"],\"fsuse%\":\"78%\"}]}"'
export PATH=$T/bin:$PATH CORE_SYS=$T/sys
check() { grep -qxF "$(printf "$2")" <<<"$1" || { echo "FALLO: falta «$2» en:"; echo "$1"; exit 1; }; }
o=$(sh "$SH")
check "$o" 'VOL\t0.35\t1'
check "$o" 'NET\twifi\t70\tCasa: 5G'
check "$o" 'BT\t1\t1'
check "$o" 'BAT\t87\tCharging'
o=$(sh "$SH" net)
check "$o" 'IP\t10.0.0.5'
check "$o" 'AP\t1\t70\tCasa: 5G'
[[ $(grep -c Vecino <<<"$o") == 1 ]] || { echo "FALLO: redes repetidas"; exit 1; }
o=$(sh "$SH" bt)
check "$o" 'DEV\tAA:BB:CC:DD:EE:FF\t1\tMis cascos'
check "$o" 'DEV\t11:22:33:44:55:66\t0\tRatón'
check "$o" 'USB\t1'
o=$(sh "$SH" disk)
check "$o" 'DISK\t/dev/sda1\t1\t\t29G\t\tUSB'
check "$o" 'DISK\t/dev/nvme0n1p2\t0\t/\t472G\t78%%\tSistema'
! grep -q nvme0n1p1 <<<"$o" || { echo "FALLO: /boot listado"; exit 1; }
echo ok
