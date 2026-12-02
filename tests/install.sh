#!/usr/bin/env bash
# Comprueba install.sh con un qml6, un kdialog y un core-ctl falsos: la elección del asistente
# llega a core-ctl, cancelar no instala nada y, si el asistente falla, se sigue con las preguntas.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/repo/settings" "$T/repo/installer" "$T/bin" "$T/home"
cp "$ROOT/install.sh" "$T/repo/"; cp "$ROOT/settings/core-settings.desktop" "$T/repo/settings/"; cp "$ROOT/installer/core-install.desktop" "$T/repo/installer/"
cat >"$T/repo/core-ctl" <<'STUB'
#!/usr/bin/env bash
if [[ $1 == list ]]; then printf 'look\t\tColores\nwidgets\t\tPaneles\nwallpaper\t\tFondo\n'; else echo "$*" >>"$CALLS"; fi
STUB
cat >"$T/bin/qml6" <<'STUB'
#!/usr/bin/env bash
case $FAKE in
ok) printf 'qml: CORE:mod:look\nqml: CORE:mod:widgets\nqml: CORE:accent:#15c3a7\nqml: CORE:city:Granada\nqml: CORE:vault:/x/y z\nqml: CORE:done\n' ;;
cancel) ;;
fail) echo "módulo no encontrado" >&2; exit 1 ;;
esac
STUB
printf '#!/usr/bin/env bash\nexit 0\n' >"$T/bin/kdialog"
chmod +x "$T/repo/core-ctl" "$T/repo/install.sh" "$T/bin/"*
export HOME=$T/home CALLS=$T/calls PATH=$T/bin:$PATH
run() { : >"$CALLS"; FAKE=$1 script -qec "$T/repo/install.sh" /dev/null </dev/null; }

out=$(run ok)
grep -qx 'enable look widgets' "$CALLS" || { echo "FALLO: módulos mal elegidos: $(cat "$CALLS")"; exit 1; }
grep -qx 'city Granada' "$CALLS" && grep -qx 'vault /x/y z' "$CALLS" && grep -qx 'accent #15c3a7' "$CALLS" || { echo "FALLO: opciones mal pasadas: $(cat "$CALLS")"; exit 1; }
[[ -L $HOME/.local/bin/core-ctl && -f $HOME/.local/share/applications/core-settings.desktop && -f $HOME/.local/share/applications/core-install.desktop ]] || { echo "FALLO: sin enlace o lanzador"; exit 1; }

out=$(run cancel)
[[ ! -s $CALLS ]] && grep -q 'cancelada' <<<"$out" || { echo "FALLO: cancelar instaló algo"; exit 1; }

out=$(run fail)
grep -q 'No se pudo abrir' <<<"$out" || { echo "FALLO: no avisó del fallo del asistente"; exit 1; }
echo "ok"
