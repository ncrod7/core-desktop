# Core Desktop

Escritorio KDE Plasma 6 monocromo, estilo HUD, empaquetado como tema modular: cada parte se instala, se quita o se cambia por separado, y siempre puedes volver a tu configuración anterior.

**Core Dashboard** (pantalla principal): fecha y hora, tiempo, enlaces, notas y tareas, sistema, archivos y mapa de tu bóveda de Obsidian.

![Core Dashboard](docs/dashboard.png)

**Core HUD** (segunda pantalla): reloj, calendario, gráficas de CPU y RAM, previsión del tiempo, música, procesos y mascotas de Claude Code, opencode (un fantasma) y Codex (un libro). Las mascotas reaccionan a lo que hace el agente en la terminal, VS Code o la app de escritorio; las de opencode y Codex solo aparecen si tienes el programa, y cada una se activa o se quita en Core Settings.

![Core HUD](docs/hud.png)

**Core Bar** (panel inferior): menú de aplicaciones propio, escritorios virtuales, ventanas abiertas (el título al pasar el ratón; clic derecho abre su menú, ver abajo), medidores de CPU y RAM (al pulsarlos abren el monitor del sistema), volumen, red, Bluetooth (con «Añadir dispositivo»), batería, distribución de teclado (si tienes más de una: clic para elegir, rueda para cambiar), portapapeles (texto e imágenes) y discos y dispositivos (montar, abrir, expulsar) con iconos de contorno en píxeles y desplegables propios, reloj en Doto con calendario y, en una flecha, el resto de la bandeja de Plasma.

**Menú de ventana** (clic derecho en una ventana de Core Bar): cabecera con icono, título y escritorio de la ventana; botones de estado con iconos en píxeles (minimizar, maximizar, pantalla completa, mantener encima, mantener debajo y sin bordes; el activo va marcado y los que la ventana no admite, apagados); mover y cambiar tamaño; enviar a otro escritorio, a uno nuevo o a todos; las acciones propias de la aplicación según su `.desktop` (en Konsole, nueva pestaña; en navegadores, nueva pestaña, nueva ventana, incógnito o privada y abrir el enlace del portapapeles); y cerrar, cerrar todas sus ventanas o forzar el cierre de una aplicación colgada (con un segundo clic de confirmación). Se maneja también con el teclado: flechas, Intro y Esc. «Nueva pestaña» activa esa ventana y pulsa Ctrl+T con `ydotool`, así que abre la página de nueva pestaña del navegador; sin `ydotool`, abre una pestaña en blanco.

## Requisitos

- Arch Linux o una derivada (CachyOS, EndeavourOS, Manjaro…). Usa `pacman`, y `paru` o `yay` para los paquetes de AUR (si no tienes ninguno y hacen falta, instala `yay`).
- KDE Plasma 6 (probado en Wayland). Ejecuta el instalador dentro de tu sesión de Plasma, con tu usuario (no como root).
- `git` y permisos de `sudo` (para instalar paquetes y, con `lockscreen`, modificar la pantalla de bloqueo).
- Conexión a internet para el tiempo (usa [Open-Meteo](https://open-meteo.com), sin cuenta ni clave).
- Opcional: Obsidian (para el mapa y las notas del Dashboard) y Claude Code, opencode o Codex (para las mascotas del HUD).

Está pensado para dos pantallas: el Dashboard en la principal y el HUD en la segunda. Con una sola pantalla los dos widgets acaban en la misma; oculta los paneles que no quieras en Core Settings o quita uno de los dos widgets del escritorio (clic derecho → Eliminar).

## Instalación

```bash
git clone https://github.com/ncrod7/core-desktop.git ~/.local/share/core-desktop
~/.local/share/core-desktop/install.sh
```

El instalador abre una ventana con la misma estética que Core Settings: eliges los módulos, el color de acento, la ciudad del tiempo y la bóveda de Obsidian (detecta la tuya). Después instala los paquetes en la terminal, donde pacman puede pedir tu contraseña; si lo lanzas desde el menú, se abre en Konsole. Tras la primera instalación queda como «Core Installer» en el menú de aplicaciones, para volver a elegir módulos cuando quieras. Las dependencias se instalan con `paru` o `yay`; si no tienes ninguno y hacen falta paquetes de AUR, instala `yay`. No borres la carpeta clonada: los ajustes la usan.

Al terminar tienes `core-ctl` en `~/.local/bin` y dos entradas en el menú de aplicaciones: **Core Settings** y **Core Installer**. Si `~/.local/bin` no está en tu `PATH`, el instalador te avisa; en fish: `fish_add_path ~/.local/bin`, y en bash o zsh añade `export PATH="$HOME/.local/bin:$PATH"` a tu `~/.bashrc` o `~/.zshrc`.

- `./install.sh --all`: instala todo sin preguntar.
- `./install.sh --tty`: hace las preguntas en la terminal en vez de en una ventana.

Si la ventana no puede abrirse, usa ventanas de `kdialog` o la terminal.

![Instalador de Core Desktop](docs/installer.png)

## Módulos

| Módulo | Qué incluye | Paquetes que instala |
|---|---|---|
| `look` | Esquema de color Core, estilo Darkly ajustado a los widgets (esquinas rectas, opaco, sin sombras, pestañas con subrayado), tema de Plasma Core (notificaciones, diálogos y tooltips rectos con marcas de corte; el resto, de Darkly), iconos Core (carpetas, lugares y papelera en contorno de píxeles sobre Breeze), cursor, fuentes JetBrainsMono Nerd Font y decoración Monochrome | `darkly-bin` (AUR), `breeze-icons`, `breeze-cursors`, `ttf-jetbrains-mono-nerd` |
| `widgets` | Paneles y widgets: Core Bar, Core HUD y Core Dashboard, con la fuente Doto (OFL) | `jq`, `python`, `python-numpy`, `python-pillow`, `sqlite`, `ydotool` |
| `wallpaper` | Fondo animado Faulty Terminal en el escritorio y en la pantalla de bloqueo. Es opcional y no viene marcado: sin él el fondo es negro liso | — |
| `lockscreen` | Pantalla de bloqueo con reloj de puntos (fuente Ndot) y rejilla animada que se ilumina bajo el ratón. Modifica el bloqueo de Plasma en `/usr/share`, así que pide contraseña de administrador; un hook de pacman lo vuelve a aplicar cuando se actualiza `plasma-desktop` | `python`, `otf-nothing-font-git` (AUR) |
| `terminal` | Perfil de Konsole, fish, btop, fastfetch y starship | `konsole`, `fish`, `btop`, `fastfetch`, `atuin` |

Los iconos Core son originales y se regeneran con `tools/icons.py` (solo Python): a 32 px o más dibujan las carpetas en píxeles con los colores del esquema, y en tamaños pequeños usan los de Breeze.

Con `look`, las notificaciones, diálogos y tooltips de Plasma usan el tema Core (borde fino y marcas de corte en las esquinas) y los menús de las aplicaciones y de la bandeja marcan el elemento bajo el ratón con un velo tenue y un subrayado.

Antes de aplicar un módulo se guarda una copia de lo que sustituye (en `~/.local/state/core-desktop/backup/`). Al desactivarlo, esa copia vuelve a su sitio.

## Ajustes

**Core Settings** aparece en el menú de aplicaciones. Desde ahí puedes activar o desactivar módulos, volver a aplicar el tema y guardar tu escritorio actual en el tema. El botón de ajustes de cada módulo abre sus opciones:

| Módulo | Ajustes |
|---|---|
| `look` | Color de acento, esquema de color (también lo siguen Core Bar, Core HUD, Core Dashboard y Core Settings), fuente del sistema, tamaño de letra y fuente monoespaciada |
| `widgets` | Modo (core, instrument, dots, pixel) y paisaje de pixel, ciudad del tiempo, bóveda de Obsidian, qué paneles enseñan el Dashboard y el HUD (los visibles ocupan el hueco de los ocultos), widget extra del HUD en los modos minimalistas y «Widgets en color» |
| `wallpaper` | Color, velocidad, brillo, glitch, líneas de barrido y curvatura |
| `lockscreen` | Estilo del reloj (puntos, simple, apilado), tamaño, fecha, fuente (desplegable con las instaladas; Doto, que instala `widgets`, da los cuadrados del reloj del HUD) y colores; rejilla (activar, colores, celda y velocidad) y color de fondo |
| `terminal` | Tamaño de letra de Konsole |

Los cambios de esquema de color se aplican también a Core Bar, Core HUD, Core Dashboard y Core Settings, así que cualquier esquema (también los claros) queda legible.

Con **Dashboard · Pantalla completa** y **HUD · Pantalla completa** (`core-ctl set widgets corehud.fullscreen true`) cada widget ocupa toda su pantalla; al apagarlo vuelve a su hueco anterior.

Con **Widgets sin bordes** (`core-ctl set widgets borderless true`), Core HUD y Core Dashboard pierden el marco y el fondo y quedan integrados en el fondo de pantalla; se lee mejor con fondos que contrasten con el texto.

Con un acento claro (el blanco, por ejemplo) la selección de las aplicaciones se queda gris oscuro con texto blanco para que se lea, el botón por defecto y los activados pasan a gris medio (si no, saldrían blancos con texto blanco) y el acento se sigue usando en los widgets.

Por defecto los widgets son monocromos. Si activas **Widgets en color** (`core-ctl set widgets colorful true`), barras, gráficas, anillos, botones activos, el día de hoy, la canción y el escritorio activo usan el color de acento del esquema, la CPU, la RAM y el disco pasan a ámbar o rojo cuando van cargados, y los iconos del lanzador recuperan su color. Si el esquema no tiene un acento que contraste con el fondo (el esquema Core, sin acento elegido), se usa su verde de estado.

El botón **Reboot EAC** del menú de energía de la barra viene desactivado; actívalo con **Barra · Botón Reboot EAC** (`core-ctl set widgets corebar.showEac true`). Solo aparece si `eac-setup` ha creado su entrada.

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
core-ctl uninstall            # lo quita todo y restaura tu configuración anterior
```

## Modos

Además del modo de siempre (`core`, el HUD) hay tres modos minimalistas. Cambian el Dashboard, el HUD, la barra, los paneles y el fondo; el esquema de color, el bloqueo y la terminal no se tocan. Se eligen en Core Settings → `widgets` → Modo, o:

```bash
core-ctl mode                 # modo actual
core-ctl mode instrument      # core, instrument, dots o pixel
core-ctl mode pixel night     # pixel con otro paisaje: dusk, night, sea, dune, mono, forest, snow o city
```

| Modo | Estética | Barra y fondo |
|---|---|---|
| `core` | HUD monocromo con todos los paneles, mascotas y mapa de la bóveda | Barra recta a todo lo ancho; fondo del módulo `wallpaper` o negro |
| `instrument` | Aparato de laboratorio: retícula de puntos, marcas de corte, cifras en Doto, barras por segmentos y un solo acento | Barra sin bordes, con medidores; negro |
| `dots` | Matriz de puntos: reloj Ndot centrado, anillos y medidores de puntos, un punto rojo de firma (el acento si activas «Widgets en color») | Barra flotante con celdas redondas; negro |
| `pixel` | Pixel art con aire, a lo Susan Kare: hora centrada sobre un paisaje, paneles de ventana clásica (esquinas escalonadas, sombra tramada), iconos del tiempo y del reproductor en píxeles y paneles alineados en una rejilla común de módulos | Barra flotante sin bordes; paisaje que sigue al sol |

En los tres modos minimalistas el HUD puede llevar un widget más, dibujado con las formas del modo (cuadrados en instrument y pixel, puntos en dots): mascotas de los agentes con su contexto y, en Claude, el uso de las ventanas de 5 h y 7 días (lo toma de la línea de estado de Claude Code, que sigue mostrando la tuya), calendario, procesos que más memoria usan o las tareas y la nota del Dashboard (se pueden añadir y tachar desde el HUD). Se elige en Core Settings → `widgets` → «HUD · Widget extra», o con `core-ctl set widgets corehud.extra agentes` (`ninguno`, `agentes`, `calendario`, `procesos` o `tareas`). La RAM se muestra en porcentaje y en GB usados en todos los modos.

**instrument** (Dashboard a la izquierda, HUD a la derecha):

![Modo instrument](docs/mode-instrument.png)

**dots**:

![Modo dots](docs/mode-dots.png)

**pixel**:

![Modo pixel](docs/mode-pixel.png)

El paisaje de `pixel` a lo largo del 21 de diciembre (arriba: madrugada, alba, mediodía, ocaso y anochecer) y del 21 de junio (abajo: alba, mañana, mediodía, ocaso y anochecer):

![Fondo pixel según la hora y la estación](docs/pixel-sky.png)

Los modos minimalistas no tienen animaciones en bucle: solo transiciones cortas cuando cambia un dato, y la vista `core` se destruye al salir de ella (sin sus temporizadores ni GIF). Los paisajes de `pixel` son originales (cielo tramado con Bayer, nubes, sol o luna con su fase real, estrellas, montañas por capas con bruma al pie, mar con olas, pinos en `forest`, cumbres nevadas en `snow` y edificios con ventanas encendidas de noche en `city`) y siguen al sol de tu ciudad: `tools/walls.py` calcula su altura y azimut, así que la luz cambia con la hora, el ocaso y la estación. El timer `core-pixel` lo lanza cada 10 min y solo repinta si la imagen cambiaría (de noche, nunca); se pinta a 480×270 y se amplía ×4 sin suavizado. Necesita `python-numpy` y `python-pillow`. Ndot viene con `lockscreen`; sin él, `dots` usa Doto.

## Mascotas del HUD

El HUD tiene una mascota por agente de programación. Cada una enseña lo que hace el agente (pensar, leer, editar, ejecutar comandos, hacer commits, probar, esperar tu respuesta…), se duerme cuando no lo usas y baila si suena música. Debajo se encienden **CLI**, **VS Code** o **Desktop** según dónde lo tengas abierto. Cada mascota se activa o se quita en Core Settings → `widgets`.

| Mascota | Agente | De dónde lee la actividad |
|---|---|---|
| Vasija | Claude Code | `~/.claude/projects` |
| Fantasma | opencode | `~/.local/share/opencode/opencode.db` (aparece solo si tienes opencode) |
| Libro | Codex (OpenAI) | `~/.codex/sessions` o `$CODEX_HOME` (aparece solo si tienes Codex) |

En los modos minimalistas, el widget extra `agentes` del HUD pone junto a cada mascota el modelo, el modo, una barra de contexto y, en Claude, el uso de las ventanas de 5 h y 7 días con el tiempo que falta para el reinicio. Claude Code solo da ese uso a su línea de estado: `widgets` pone en `~/.claude/settings.json` un envoltorio (`claude-status.sh`) que lo guarda en `~/.cache/core-desktop/claude-status.json` y llama a la línea de estado que tuvieras, que se sigue viendo igual. Al quitar `widgets` vuelve la tuya.

Los dibujos son originales y se regeneran con `tools/mascots.py clay|ghost|codex` (necesita `python-pillow`). Para Claude Code la mascota es una **vasija de barro**: el personaje de Claude es de Anthropic y no se distribuye. Si tienes GIF propios de ese personaje, cópialos en `~/.local/share/plasma/plasmoids/org.nico.corehud/contents/images/mascot/` con los nombres que usa `Mascot.qml` (los mismos que en `images/clay/`, más sus variantes `-fluid`): el HUD los usa si están todos, y si falta alguno vuelve a la vasija.

## Actualizar

```bash
core-ctl update               # descarga la última versión y reaplica solo los módulos que cambiaron
core-ctl update --yes         # igual, y también widgets sin preguntar
```

Mantiene tus ajustes (acento, ciudad, bóveda, paneles visibles). `widgets` pregunta antes de reaplicarse porque sustituye tus paneles por los del tema. Si la versión nueva trae un módulo que no tenías, avisa con la orden para activarlo. Necesita que la carpeta clonada no tenga cambios locales.

## Desinstalar

Para volver a tu Plasma de antes sin desinstalar nada, pulsa **Salir de Core** en Core Settings (o `core-ctl off`); luego puedes reactivar los módulos desde ahí mismo.

```bash
core-ctl uninstall            # quita todos los módulos y te devuelve tu configuración anterior
core-ctl uninstall --deps     # lo mismo y borra los paquetes que instaló Core Desktop
```

`--deps` solo quita los paquetes que no tenías antes de instalar (yay incluido, si lo instaló el tema) y deja los que necesite otro programa. Después puedes borrar la carpeta clonada.

## Problemas frecuentes

- **La pantalla de bloqueo no cambia**: ejecuta `core-ctl enable lockscreen` en una terminal; necesita `sudo` y no puede pedirlo desde Core Settings.
- **Los widgets no aparecen o se ven mal colocados**: `core-ctl apply` los vuelve a aplicar. Si siguen igual, reinicia Plasma con `systemctl --user restart plasma-plasmashell`.
- **El tiempo no carga**: comprueba la ciudad con `core-ctl city` y que tienes conexión.
- **Una mascota no reacciona**: comprueba que el agente está abierto y que tienes `jq` (y `sqlite` para opencode). Los errores de los widgets salen en `journalctl --user -u plasma-plasmashell`.
- **No salen las barras de 5 h y 7 días de Claude**: solo se actualizan con Claude Code abierto. Comprueba que `jq .statusLine ~/.claude/settings.json` apunta a `claude-status.sh`; si no, `core-ctl apply` lo vuelve a poner.
- **«Nueva pestaña» abre una pestaña en blanco**: falta `ydotool` o su servicio; `systemctl --user enable --now ydotool.service`.
- **El fondo de `pixel` no cambia con la hora**: comprueba el timer con `systemctl --user list-timers core-pixel.timer`; `core-ctl mode pixel` lo vuelve a crear.
- **`core-ctl: orden no encontrada`**: añade `~/.local/bin` a tu `PATH` (ver Instalación).
- **`core-ctl update` se niega a actualizar**: la carpeta clonada tiene cambios locales. Guárdalos o descártalos con `git -C "$(core-ctl dir)" stash`.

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

# Opcional: ajustes para Core Settings (tipos: color, bool, text, folder, font, number:min:max:paso, choice:a,b,c)
SETTINGS=("clave|color|Etiqueta")
setting_get() { …; }       # imprime el valor de $1
setting_set() { …; }       # guarda $2 en $1 (ya validado por core-ctl)
```

`core-ctl` lo carga con `set -euo pipefail`, y desde el módulo están disponibles `backup <rutas relativas a $HOME…>` (guarda el original una sola vez), `restore` y `log`. Para que el módulo se aplique, añade su nombre a `ORDER` en `core-ctl`.

## Tests

```bash
for t in tests/*.sh; do $t; done
```

Prueban las copias de seguridad, el instalador, `core-ctl update`, los modos (incluido el cálculo del sol del fondo pixel), la pantalla completa por widget, el estado del sistema de Core Bar, el parche del bloqueo y los lectores de actividad de opencode y Codex, sin tocar tu escritorio.

## Créditos

- Fuentes: [Doto](https://fonts.google.com/specimen/Doto) (OFL) y Ndot (`otf-nothing-font-git`).
- Los fondos Faulty Terminal y ShapeGrid están adaptados de [React Bits](https://reactbits.dev) (MIT).
- Proyecto de la comunidad, sin relación con Anthropic, OpenAI ni opencode.
