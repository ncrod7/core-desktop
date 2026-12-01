# Faulty Terminal — fondo de pantalla para KDE Plasma 6

Port nativo a QML/ShaderEffect del fondo animado **Faulty Terminal** de
[React Bits](https://www.reactbits.dev/c/backgrounds/faulty-terminal), con el
tinte `#15c3a7`.

Sirve a la vez como **fondo de escritorio** (reactivo al ratón y a los clics) y
como **fondo de la pantalla de bloqueo**.

## Instalación

Ya está instalado como paquete de usuario en:

```
~/.local/share/plasma/wallpapers/org.nico.faultyterminal/
```

Para reinstalar o llevarlo a otra máquina:

```bash
kpackagetool6 --type Plasma/Wallpaper --install <ruta-del-paquete>
# actualizar sobre una instalación existente:
kpackagetool6 --type Plasma/Wallpaper --upgrade <ruta-del-paquete>
```

O simplemente copiar la carpeta a `~/.local/share/plasma/wallpapers/`.

## Usarlo como fondo de escritorio (reactivo)

Clic derecho en el escritorio → **Configurar escritorio y pantalla de fondo** →
**Fondo de pantalla** → *Faulty Terminal*. Ahí mismo están todos los ajustes
(color, glifos, brillo, etc.).

En el escritorio el fondo reacciona al **puntero** (halo que sigue al ratón) y a
los **clics** (efecto de *glitch* en bandas o *degauss* de tubo, configurable).

## Usarlo en la pantalla de bloqueo

```ini
# ~/.config/kscreenlockerrc
[Greeter]
WallpaperPlugin=org.nico.faultyterminal

[Greeter][Wallpaper][org.nico.faultyterminal][General]
TintColor=#15c3a7
```

(El grupo con corchetes hay que escribirlo **literal** en el fichero;
`kwriteconfig6` escapa `[` y `]` como `\x5b`/`\x5d` y el plugin no lo lee.)

En la pantalla de bloqueo la animación corre sola (parpadeo, *glitch*, intro de
encendido), pero **no reacciona al ratón**: el tema Breeze pone una `MouseArea`
a pantalla completa por encima del fondo y se traga los eventos. Es una
limitación de kscreenlocker, no del plugin.

Probar sin bloquear la sesión:

```bash
/usr/lib/kscreenlocker_greet --testing
```

## Ajustes

Todos viven en `contents/config/main.xml` (valores por defecto) y se editan
desde la vista de configuración de Plasma: color del tinte, glifos
(`blocks`/`dots`), zoom, tamaño de celda, velocidad, brillo, *glow*, persistencia
del fósforo, líneas de barrido, *glitch*, parpadeo, ruido, curvatura del tubo,
viñeta, fuerza del halo y del *glow* del ratón, reactividad al ratón, efecto de
clic y calidad de render (1 = nativa).

## Recompilar los shaders

Qt 6 solo carga shaders preprocesados (`.qsb`). Tras tocar cualquier
`contents/ui/shaders/*.frag|.vert`:

```bash
./build-shaders.sh          # usa /usr/lib/qt6/bin/qsb --qt6
```

Detalle importante: en `FaultyTerminal.qml` las rutas apuntan al `.qsb` de forma
explícita (`shaders/main.frag.qsb`). Si se deja `shaders/main.frag`, Qt resuelve
primero el fichero de texto que está al lado y falla con
«Failed to deserialize QShader».

## Deshacer

```ini
# ~/.config/kscreenlockerrc
[Greeter]
WallpaperPlugin=org.kde.image
```

y en el escritorio elegir cualquier otro fondo. Para borrar el paquete:

```bash
kpackagetool6 --type Plasma/Wallpaper --remove org.nico.faultyterminal
```

## Créditos

Diseño y matemática original: React Bits (MIT) — *Faulty Terminal*. Este port
es una reimplementación en QML + GLSL sin WebGL2/MRT: dos pases de celdas a una
textura pequeña, persistencia del fósforo aproximada con 6 muestras temporales y
el ratón suavizado por CPU.
