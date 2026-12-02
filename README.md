# Core Desktop

Escritorio KDE Plasma 6 monocromo, estilo HUD, empaquetado como tema modular: cada parte se instala, se quita o se cambia por separado, y siempre puedes volver a tu configuración anterior.

**Core Dashboard** (pantalla principal): fecha y hora, tiempo, enlaces, notas y tareas, sistema, archivos y mapa de tu bóveda de Obsidian.

![Core Dashboard](docs/dashboard.png)

**Core HUD** (segunda pantalla): reloj, calendario, gráficas de CPU y RAM, previsión del tiempo, música, procesos y mascotas de Claude Code, opencode (un fantasma) y Codex (un libro). Las mascotas reaccionan a lo que hace el agente en la terminal, VS Code o la app de escritorio; las de opencode y Codex solo aparecen si tienes el programa, y cada una se activa o se quita en Core Settings.

![Core HUD](docs/hud.png)

## Instalación

Requisitos: Arch Linux o derivada (CachyOS, EndeavourOS, Manjaro…) con KDE Plasma 6.

```bash
git clone https://github.com/ncrod7/core-desktop.git ~/.local/share/core-desktop
~/.local/share/core-desktop/install.sh
```

El instalador abre una ventana con la misma estética que Core Settings: eliges los módulos, el color de acento, la ciudad del tiempo y la bóveda de Obsidian (detecta la tuya). Después instala los paquetes en la terminal, donde pacman puede pedir tu contraseña; si lo lanzas desde el menú, se abre en Konsole. Tras la primera instalación queda como «Core Installer» en el menú de aplicaciones, para volver a elegir módulos cuando quieras. Las dependencias se instalan con `paru` o `yay`; si no tienes ninguno y hacen falta paquetes de AUR, instala `yay`. No borres la carpeta clonada: los ajustes la usan.

- `./install.sh --all`: instala todo sin preguntar.
- `./install.sh --tty`: hace las preguntas en la terminal en vez de en una ventana.

Si la ventana no puede abrirse, usa ventanas de `kdialog` o la terminal.

![Instalador de Core Desktop](docs/installer.png)

## Módulos

| Módulo | Qué incluye |
|---|---|
| `look` | Esquema de color Core, estilo Darkly, tema de Plasma, iconos, cursor, fuentes JetBrainsMono Nerd Font y decoración Monochrome |
| `widgets` | Paneles y widgets: Core Bar, Core HUD y Core Dashboard, con la fuente Doto (OFL) |
| `wallpaper` | Fondo animado Faulty Terminal en el escritorio y en la pantalla de bloqueo. Es opcional y no viene marcado: sin él el fondo es negro liso |
| `lockscreen` | Pantalla de bloqueo con reloj de puntos (fuente Ndot) y rejilla animada que se ilumina bajo el ratón. Modifica el bloqueo de Plasma en `/usr/share`, así que pide contraseña de administrador; un hook de pacman lo vuelve a aplicar cuando se actualiza `plasma-desktop` |
| `terminal` | Perfil de Konsole, fish, btop, fastfetch y starship |

Antes de aplicar un módulo se guarda una copia de lo que sustituye (en `~/.local/state/core-desktop/backup/`). Al desactivarlo, esa copia vuelve a su sitio.

## Ajustes

**Core Settings** aparece en el menú de aplicaciones. Desde ahí puedes activar o desactivar módulos, volver a aplicar el tema y guardar tu escritorio actual en el tema. El botón de ajustes de cada módulo abre sus opciones:

| Módulo | Ajustes |
|---|---|
| `look` | Color de acento, esquema de color (también lo siguen Core Bar, Core HUD, Core Dashboard y Core Settings), fuente del sistema, tamaño de letra y fuente monoespaciada |
| `widgets` | Ciudad del tiempo, bóveda de Obsidian y qué paneles enseñan el Dashboard y el HUD (los visibles ocupan el hueco de los ocultos) |
| `wallpaper` | Color, velocidad, brillo, glitch, líneas de barrido y curvatura |
| `lockscreen` | Estilo del reloj (puntos, simple, apilado), tamaño, fecha, fuente y colores; rejilla (activar, colores, celda y velocidad) y color de fondo |
| `terminal` | Tamaño de letra de Konsole |

![Core Settings](docs/settings.png)

Lo mismo desde la terminal:

```bash
core-ctl list                 # módulos y estado
core-ctl enable wallpaper     # activa un módulo
core-ctl disable terminal     # lo quita y restaura lo anterior
core-ctl accent '#15c3a7'     # cambia el color de acento
core-ctl city Sevilla         # ciudad del tiempo (Dashboard y HUD)
core-ctl vault ~/Notas        # bóveda de Obsidian del Dashboard
core-ctl settings lockscreen  # ajustes de un módulo y su valor
core-ctl set lockscreen gridColor '#15c3a7'
core-ctl update               # actualiza el tema
core-ctl capture              # copia tu escritorio actual al tema
```

## Actualizar

```bash
core-ctl update               # descarga la última versión y reaplica solo los módulos que cambiaron
core-ctl update --yes         # igual, y también widgets sin preguntar
```

Mantiene tus ajustes (acento, ciudad, bóveda, paneles visibles). `widgets` pregunta antes de reaplicarse porque sustituye tus paneles por los del tema. Si la versión nueva trae un módulo que no tenías, avisa con la orden para activarlo. Necesita que la carpeta clonada no tenga cambios locales.

## Desinstalar

```bash
core-ctl uninstall            # quita todos los módulos y te devuelve tu configuración anterior
core-ctl uninstall --deps     # lo mismo y borra los paquetes que instaló Core Desktop
```

`--deps` solo quita los paquetes que no tenías antes de instalar (yay incluido, si lo instaló el tema) y deja los que necesite otro programa. Después puedes borrar la carpeta clonada.

## Crear tu propio tema

1. Haz un fork de este repo y clónalo.
2. Deja tu escritorio como lo quieras.
3. Ejecuta `core-ctl capture`: guarda tus colores, fuentes, decoración, paneles, plasmoides y terminal en `modules/*/files`, y calcula qué paquetes de pacman necesitan.
4. Haz commit y comparte tu fork.

## Escribir un módulo

Un módulo es una carpeta `modules/<nombre>/` con un `module.sh` que define:

```bash
DESC="Descripción corta"
DEPS=(paquete1 paquete2)   # paquetes de pacman o AUR
apply()   { …; }           # aplica $D (los ficheros del módulo) al escritorio
remove()  { …; }           # deshace apply (normalmente: restore)
capture() { …; }           # copia el escritorio actual a $D

# Opcional: ajustes para Core Settings (tipos: color, bool, text, folder, font, number:min:max:paso)
SETTINGS=("clave|color|Etiqueta")
setting_get() { …; }       # imprime el valor de $1
setting_set() { …; }       # guarda $2 en $1 (ya validado por core-ctl)
```

`core-ctl` lo carga con `set -euo pipefail`, y desde el módulo están disponibles `backup <rutas relativas a $HOME…>` (guarda el original una sola vez), `restore` y `log`. Para que el módulo se aplique, añade su nombre a `ORDER` en `core-ctl`.

## Tests

```bash
tests/backup.sh
```
