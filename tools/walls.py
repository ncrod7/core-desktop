#!/usr/bin/env python3
"""Fondo del modo pixel: paisaje en pixel art con el cielo del momento. Calcula la altura y el azimut reales
del sol para la latitud y longitud de core-desktop, así que la luz sigue la hora, el ocaso y la estación
(en invierno el sol va más bajo y anochece antes). De noche, luna y estrellas. Originales, sin licencias.

Para gastar lo mínimo solo pinta cuando la imagen cambiaría (altura en grados enteros, posición del sol en
saltos de 6 píxeles; de noche nunca), y numpy y pillow solo se cargan entonces.
Se pinta a 480x270 y se amplía x4 sin suavizado (1920x1080).

Uso: tools/walls.py           imprime la ruta del fondo de ahora (lo pinta si hace falta)
     tools/walls.py --apply   además lo pone en el escritorio si cambió (lo usa el timer core-pixel)
     tools/walls.py --test    comprueba el cálculo del sol
"""
import math
import os
import subprocess
import sys
import time
from pathlib import Path

W, H, SCALE = 480, 270, 4
CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "core-desktop/state"
OUT = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "core-desktop/pixel"

# Cielo según la altura del sol en grados: colores de arriba al horizonte.
SKY = [
    (-18, ["#03040a", "#070b1a", "#0d1630", "#16244a", "#1c2c55"]),
    (-9, ["#0a0f2a", "#1b2350", "#34366a", "#5a4a78", "#7a5a7c"]),
    (-2, ["#17122b", "#3b1f4a", "#7a2f55", "#c8584a", "#eea05f"]),
    (4, ["#2b3f73", "#5a6a9a", "#b07a7a", "#eea05f", "#f8cf8a"]),
    (15, ["#2a5a9a", "#4a7fbf", "#7fa8d6", "#b8cfe3", "#e6e1cf"]),
    (35, ["#1f5aa8", "#3a78c4", "#64a0dc", "#9cc6ec", "#cfe4f4"]),
]
# Color del sol según su altura: rojizo en el horizonte, casi blanco arriba.
SUN = [(0, "#ff9a5a"), (10, "#ffd9a0"), (30, "#fff6dc")]
MOON = (0.22, 0.2, 13, "#e8e6d8")

# Terreno de cada paisaje: estrellas máximas, capas de montaña de lejos a cerca (altura relativa,
# rugosidad, color con luz de día), mar (color con luz de día o None) y si va en blanco y negro.
SCENES = {
    "dusk": (60, [(0.58, 0.9, "#7a4a6a"), (0.66, 1.3, "#5a3a5a"), (0.78, 1.7, "#3a2440")], None, False),
    "night": (140, [(0.6, 1.0, "#4a5a7a"), (0.7, 1.4, "#34405e"), (0.82, 1.9, "#222a40")], None, False),
    "sea": (60, [(0.62, 0.5, "#4a6a7a")], "#2a5a7a", False),
    "dune": (60, [(0.64, 0.45, "#d08a52"), (0.74, 0.6, "#b06a40"), (0.86, 0.5, "#8a4a32")], None, False),
    "mono": (60, [(0.62, 1.0, "#5a5a5a"), (0.74, 1.4, "#404040"), (0.86, 1.8, "#262626")], None, True),
}


def sun_position(lat, lon, t):
    """Altura y azimut del sol (grados, azimut desde el norte hacia el este). Precisión de ~0.5°, de sobra aquí."""
    n = t / 86400 - 10957.5  # días desde J2000
    g = math.radians(357.528 + 0.9856003 * n)
    lam = math.radians(280.460 + 0.9856474 * n + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g))
    eps = math.radians(23.439 - 4e-7 * n)
    ra = math.atan2(math.cos(eps) * math.sin(lam), math.cos(lam))
    dec = math.asin(math.sin(eps) * math.sin(lam))
    ha = math.radians(280.46061837 + 360.98564736629 * n + lon) - ra
    la = math.radians(lat)
    elev = math.asin(math.sin(la) * math.sin(dec) + math.cos(la) * math.cos(dec) * math.cos(ha))
    az = math.atan2(-math.cos(dec) * math.sin(ha), math.sin(dec) * math.cos(la) - math.cos(dec) * math.cos(ha) * math.sin(la))
    return math.degrees(elev), math.degrees(az) % 360


def lerp_stops(stops, x):
    """Interpola entre paradas (x, valor) ordenadas; fuera del rango se queda en el extremo."""
    x = min(max(x, stops[0][0]), stops[-1][0])
    for (x0, a), (x1, b) in zip(stops, stops[1:]):
        if x <= x1:
            return a, b, (x - x0) / (x1 - x0)
    return stops[-1][1], stops[-1][1], 0


def horizon_of(layers, sea):
    return min(l[0] for l in layers) - 0.02 if sea is None else layers[0][0] + 0.04


def state(scene, lat, lon, t):
    """Lo que se ve, cuantizado: dos momentos con el mismo estado dan la misma imagen."""
    stars, layers, sea, _ = SCENES[scene]
    elev, az = sun_position(lat, lon, t)
    e = round(min(max(elev, -18), 35))
    sun = None
    if elev > -3:
        # De cara al sur: el este a la izquierda. La altura sube desde la línea del horizonte.
        hy = horizon_of(layers, sea) * H
        x = 0.05 + 0.9 * min(max((az - 60) / 240, 0), 1)
        sun = (round(x * W / 6) * 6, round((hy - elev / 80 * (hy - 0.06 * H)) / 6) * 6)
    return e, sun


def mix(a, b, t, np):
    return (a * (1 - t) + b * t).astype(np.uint8)


def render(scene, e, sun, seed=3):
    import numpy as np
    from PIL import Image

    def rgb(h):
        return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=float)

    stars, layers, sea, mono = SCENES[scene]
    rng = np.random.default_rng(seed)
    a, b, k = lerp_stops(SKY, e)
    sky = [rgb(x) * (1 - k) + rgb(y) * k for x, y in zip(a, b)]
    light = min(max((e + 10) / 25, 0.12), 1)
    img = np.zeros((H, W, 3), np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16
    dither = bayer[yy % 4, xx % 4]
    horizon = horizon_of(layers, sea)
    # Cielo: bandas de color con transición tramada (cada píxel elige banda según la matriz de Bayer).
    t = np.clip(yy / (horizon * H), 0, 0.999) * (len(sky) - 1)
    band = np.floor(t + dither - 0.5).clip(0, len(sky) - 1).astype(int)
    img[:] = np.stack(sky).astype(np.uint8)[band]
    for _ in range(round(stars * min(max((-e - 6) / 10, 0), 1))):
        x, y = rng.integers(0, W), rng.integers(0, int(H * 0.5))
        img[y, x] = (255, 255, 255) if rng.uniform() < 0.3 else sky[-1]
    if sun:
        lo, hi, k = lerp_stops([(s, rgb(c)) for s, c in SUN], e)
        body = (sun[0], sun[1], round(26 - 8 * min(max(e, 0), 30) / 30), lo * (1 - k) + hi * k)
    elif e <= -6:
        body = (MOON[0] * W, MOON[1] * H, MOON[2], rgb(MOON[3]))
    else:
        body = None
    if body:
        cx, cy, r, bc = body
        d = np.hypot(xx - cx, yy - cy)
        img[d <= r] = bc
        img[(d > r) & (d < r * 1.8) & (dither < (1 - (d - r) / (r * 0.8)) * 0.5)] = bc
    # El terreno toma la luz del momento y, cuanto más lejos, más color del horizonte (perspectiva aérea).
    haze = sky[-1]
    n = len(layers)
    shade = [mix(rgb(c) * light, haze, 0.45 * (n - 1 - i) / (n - 1) if n > 1 else 0.3, np) for i, (_, _, c) in enumerate(layers)]
    ridges = [(yy >= ridge(rng, h, rough)[None, :], c) for (h, rough, _), c in zip(layers, shade)]
    # Con mar, la tierra es una costa lejana: se pinta antes y el mar la corta en el horizonte.
    for m, c in ridges if sea is not None else []:
        img[m] = c
    if sea is not None:
        top = int(horizon * H)
        img[top:] = mix(rgb(sea) * light, haze, 0.25, np)
        if body:
            # Reflejo del astro: rayas horizontales que se ensanchan hacia la orilla.
            for y in range(top + 2, H, 3):
                w = int(r * (0.4 + 1.6 * (y - top) / (H - top)) * rng.uniform(0.6, 1))
                x0 = int(cx) - w // 2 + rng.integers(-3, 4)
                img[y, max(0, x0):min(W, x0 + w)] = bc
    for m, c in ridges if sea is None else []:
        img[m] = c
    if mono:
        img[:] = img.mean(axis=2, keepdims=True).astype(np.uint8)
    return Image.fromarray(img).resize((W * SCALE, H * SCALE), Image.NEAREST)


def ridge(rng, height, rough):
    import numpy as np
    x = np.arange(W) / W
    y = np.zeros(W)
    for k in range(1, 7):
        y += np.sin(2 * np.pi * (k * rough * x + rng.uniform())) * rng.uniform(0.3, 1) / k ** 1.3
    return (height - 0.07 * rough * y) * H


def settings():
    conf = {}
    if CONF.exists():
        for line in CONF.read_text().splitlines():
            k, _, v = line.partition("=")
            conf[k] = v
    scene = conf.get("pixelWall") if conf.get("pixelWall") in SCENES else "dusk"
    return scene, float(conf.get("latitude") or 40.42), float(conf.get("longitude") or -3.70), conf.get("mode")


def set_wallpaper(path):
    js = ("desktops().forEach(function (d) { d.wallpaperPlugin = 'org.kde.image';"
          " d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];"
          f" d.writeConfig('Image', 'file://{path}'); d.writeConfig('FillMode', 2) }})")
    return subprocess.run(["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", js],
                          stdout=subprocess.DEVNULL, check=False).returncode == 0


def test():
    # Granada, solsticio de invierno a mediodía solar (~12:14 UTC): altura 90 - 37.19 - 23.44 ≈ 29.4°, al sur.
    e, az = sun_position(37.19, -3.61, 1797855240)
    assert abs(e - 29.4) < 1 and abs(az - 180) < 3, (e, az)
    # Mismo sitio en el solsticio de verano: ≈ 76.3°.
    e, _ = sun_position(37.19, -3.61, 1782044040)
    assert abs(e - 76.3) < 1, e
    # Medianoche: noche cerrada, sin sol y sin repintar entre dos medianoches seguidas.
    assert state("dusk", 37.19, -3.61, 1797807600) == state("dusk", 37.19, -3.61, 1797807600 + 3600) == (-18, None)
    print("ok")


def main():
    if "--test" in sys.argv:
        return test()
    scene, lat, lon, mode = settings()
    if "--apply" in sys.argv and mode != "pixel":
        return
    e, sun = state(scene, lat, lon, time.time())
    path = OUT / f"{scene}_{e}_{sun[0]}_{sun[1]}.png" if sun else OUT / f"{scene}_{e}.png"
    if not path.exists():
        OUT.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".tmp")
        render(scene, e, sun).save(tmp, "PNG")
        tmp.replace(path)
    # Al iniciar sesión el timer puede adelantarse a plasmashell: se le espera hasta un minuto y, si aun así no
    # se pudo poner, se conservan los viejos, porque Plasma pone su fondo por defecto si el suyo ya no existe.
    if "--apply" in sys.argv and not any(set_wallpaper(path) or time.sleep(3) for _ in range(20)):
        print(path)
        return
    # Plasma solo recarga si cambia la ruta: un fichero por estado y se borran los viejos.
    for old in OUT.glob("*.png"):
        if old != path:
            old.unlink()
    print(path)


main()
