#!/usr/bin/env python3
"""Fondo del modo pixel: paisaje en pixel art con el cielo del momento. Calcula la altura y el azimut reales
del sol para la latitud y longitud de core-desktop, así que la luz sigue la hora, el ocaso y la estación
(en invierno el sol va más bajo y anochece antes). De noche, luna y estrellas. Originales, sin licencias.

Para gastar lo mínimo solo pinta cuando la imagen cambiaría (altura en grados enteros, posición del sol en
saltos de 6 píxeles; de noche nunca), y numpy y pillow solo se cargan entonces.
Se pinta a 480x270 y se amplía x4 sin suavizado (1920x1080). Con pixelImage puesto, usa esa imagen tal cual.

Uso: tools/walls.py           imprime la ruta del fondo de ahora (lo pinta si hace falta)
     tools/walls.py --apply   además lo pone en el escritorio si cambió (lo usa el timer core-pixel)
     tools/walls.py --test    comprueba el cálculo del sol
"""
import json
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
# forest planta pinos en las capas cercanas, snow pone nieve en las cumbres y city levanta edificios delante.
SCENES = {
    "dusk": (60, [(0.58, 0.9, "#7a4a6a"), (0.66, 1.3, "#5a3a5a"), (0.78, 1.7, "#3a2440")], None, False),
    "night": (140, [(0.6, 1.0, "#4a5a7a"), (0.7, 1.4, "#34405e"), (0.82, 1.9, "#222a40")], None, False),
    "sea": (60, [(0.62, 0.5, "#4a6a7a")], "#2a5a7a", False),
    "dune": (60, [(0.64, 0.45, "#d08a52"), (0.74, 0.6, "#b06a40"), (0.86, 0.5, "#8a4a32")], None, False),
    "mono": (60, [(0.62, 1.0, "#5a5a5a"), (0.74, 1.4, "#404040"), (0.86, 1.8, "#262626")], None, True),
    "forest": (80, [(0.6, 1.0, "#5a6a62"), (0.7, 1.3, "#3e5044"), (0.83, 1.1, "#24342a")], None, False),
    "snow": (160, [(0.5, 1.3, "#8a9ab8"), (0.62, 1.7, "#5a6a8a"), (0.8, 1.4, "#2e3850")], None, False),
    "city": (40, [(0.6, 0.8, "#55607a")], None, False),
}
WINDOW = "#ffd27a"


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


def moon_phase(t):
    """Fase de la luna en octavos (0 nueva, 4 llena), contada desde la luna nueva del 6 de enero de 2000."""
    return round((t - 947182440) / 86400 % 29.530589 / 29.530589 * 8) % 8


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
    # La fase solo cuenta cuando se ve la luna; así de día no se repinta al cambiar.
    return e, sun, moon_phase(t) if not sun and e <= -6 else None


def mix(a, b, t, np):
    return (a * (1 - t) + b * t).astype(np.uint8)


def render(scene, e, sun, phase=4, seed=3):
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
    # Estrellas de brillo variado; las más brillantes, en cruz.
    white = rgb("#ffffff")
    for i in range(round(stars * min(max((-e - 6) / 10, 0), 1))):
        x, y = rng.integers(2, W - 2), rng.integers(2, int(H * 0.55))
        c = mix(sky[0], white, rng.uniform(0.25, 1), np)
        img[y, x] = c
        if i % 25 == 0:
            img[y - 1:y + 2, x] = img[y, x - 1:x + 2] = mix(sky[0], white, 0.45, np)
            img[y, x] = white
    if sun:
        lo, hi, k = lerp_stops([(s, rgb(c)) for s, c in SUN], e)
        body = (sun[0], sun[1], round(26 - 8 * min(max(e, 0), 30) / 30), lo * (1 - k) + hi * k)
    elif e <= -6 and phase != 0:  # la luna nueva no se ve
        body = (MOON[0] * W, MOON[1] * H, MOON[2], rgb(MOON[3]))
    else:
        body = None
    if body:
        cx, cy, r, bc = body
        d = np.hypot(xx - cx, yy - cy)
        lit = np.ones((H, W), bool)
        if not sun and phase is not None:
            # Fase: el terminador es una elipse; creciente iluminada por la derecha, menguante por la izquierda.
            u, v = (xx - cx) / r, np.clip((yy - cy) / r, -1, 1)
            side = u if phase <= 4 else -u
            lit = side > np.sqrt(1 - v ** 2) * math.cos(2 * math.pi * phase / 8)
        # Halo según la parte iluminada: pleno con sol o luna llena, casi nada con un creciente fino.
        glow = 0.5 if sun or phase is None else 0.25 * (1 - math.cos(2 * math.pi * phase / 8))
        if glow < 0.1:  # un creciente fino no tiene halo: solo quedarían puntos sueltos
            glow = 0
        img[(d > r) & (d < r * 1.8) & (dither < (1 - (d - r) / (r * 0.8)) * glow)] = bc
        img[(d <= r)] = mix(sky[1], bc, 0.08, np)  # cara oscura: luz cenicienta, apenas
        img[(d <= r) & lit] = bc
        if not sun:
            # Mares de la luna: manchas algo más oscuras en la parte iluminada.
            for mx, my, mr in ((-0.25, -0.3, 0.3), (0.3, 0.15, 0.22)):
                img[(np.hypot(xx - cx - mx * r, yy - cy - my * r) < mr * r) & lit & (d <= r)] = mix(bc, sky[1], 0.12, np)
    # Nubes: bandas alargadas de ruido, tramadas en el borde; toman el color del horizonte y algo de luz.
    cloud = np.zeros((H, W))
    for cyf, hgt in ((0.17, 6), (0.32, 8)):
        o = rng.uniform(0, 1, 4)
        wav = (np.sin(2 * np.pi * (0.8 * xx / W + o[0])) + 0.6 * np.sin(2 * np.pi * (2.3 * xx / W + o[1]))
               + 0.3 * np.sin(2 * np.pi * (6.1 * xx / W + o[2]))) / 1.9
        bend = 4 * np.sin(2 * np.pi * (1.5 * xx / W + o[3]))
        cloud = np.maximum(cloud, np.exp(-((yy - cyf * H - bend) / hgt) ** 2) * (0.25 + 0.9 * wav))
    # Las nubes se abren alrededor del reloj del modo pixel, centrado arriba, para no pelear con la hora.
    cloud *= np.where(yy < 0.3 * H, np.clip((np.abs(xx - W / 2) - 0.2 * W) / (0.08 * W), 0, 1), 1)
    edge = cloud > 0.42 + 0.3 * dither
    core = cloud > 0.75 + 0.2 * dither
    img[edge] = mix(sky[1], sky[-1], 0.55, np)
    img[core] = mix(sky[-1], white, 0.22 * light, np)
    # El terreno toma la luz del momento y, cuanto más lejos, más color del horizonte (perspectiva aérea).
    haze = sky[-1]
    n = len(layers)
    shade = [mix(rgb(c) * light, haze, 0.45 * (n - 1 - i) / (n - 1) if n > 1 else 0.3, np) for i, (_, _, c) in enumerate(layers)]
    ridges = [(ridge(rng, h, rough), c, i < n - 1) for i, ((h, rough, _), c) in enumerate(zip(layers, shade))]

    def land(ry, c, misty):
        d = yy - ry[None, :]
        img[d >= 0] = c
        # Bruma tramada al pie de las capas lejanas, que separa una sierra de la siguiente.
        if misty:
            img[(d >= 0) & (dither < np.clip(d / 60, 0, 1) * 0.85)] = mix(c, haze, 0.35, np)
        # Filo iluminado por el cielo del horizonte.
        img[(d >= 0) & (d < 1)] = mix(c, haze, 0.5, np)

    # Con mar, la tierra es una costa lejana: se pinta antes y el mar la corta en el horizonte.
    for ry, c, misty in ridges if sea is not None else []:
        land(ry, c, misty)
    if sea is not None:
        top = int(horizon * H)
        # Más claro al fondo, donde refleja el cielo, y más oscuro en la orilla; con trama entre los dos.
        k = (yy[top:] - top) / (H - top)
        far, near = mix(rgb(sea) * light, haze, 0.45, np), mix(rgb(sea) * light, haze, 0.1, np)
        img[top:] = np.where((dither[top:] > k)[..., None], far, near)
        for _ in range(160):  # olas: rayas cortas más claras, más largas cerca
            y = int(rng.integers(top + 2, H))
            w = int(2 + 10 * (y - top) / (H - top) * rng.uniform())
            x0 = int(rng.integers(0, W - w))
            img[y, x0:x0 + w] = mix(img[y, x0].astype(float), haze, 0.5, np)
        if body:
            # Reflejo del astro: rayas horizontales que se ensanchan hacia la orilla.
            for y in range(top + 2, H, 3):
                w = int(r * (0.4 + 1.6 * (y - top) / (H - top)) * rng.uniform(0.6, 1))
                x0 = int(cx) - w // 2 + rng.integers(-3, 4)
                img[y, max(0, x0):min(W, x0 + w)] = bc
    def pine(x, base, h, col):
        # Copa por pisos: cada 5 filas se ensancha y vuelve a estrecharse un poco.
        for dy in range(h):
            half = int(dy * 0.28 + (dy % 5) * 0.4)
            img[base - h + dy, max(0, x - half):min(W, x + half + 1)] = col
        img[base:min(H, base + 2), x] = col

    def skyline(heights, col, wins, lit_p, step):
        x = int(rng.integers(-6, 0))
        while x < W:
            w, h = int(rng.integers(10, 28)), int(rng.integers(*heights))
            x0, y0 = max(0, x), H - h
            img[y0:, x0:x + w] = col
            if rng.uniform() < 0.3:  # remate escalonado
                img[y0 - 5:y0, x0 + 3:max(x0 + 3, x + w - 3)] = col
            if h > heights[1] * 0.8 and rng.uniform() < 0.5:  # antena, con luz roja de noche
                ax = x + w // 2
                if 0 <= ax < W:
                    img[y0 - 12:y0, ax] = col
                    if lit_p > 0.1:
                        img[y0 - 13, ax] = rgb("#ff4a4a")
            for wy in range(y0 + 3, H - 3, step + 2):
                for wx in range(x + 2, x + w - 2, step + 1):
                    if wx >= 0:
                        img[wy:wy + step, wx:min(W, wx + step)] = WIN if rng.uniform() < lit_p else wins
            x += w + int(rng.integers(0, 3))

    snowc = mix(rgb("#f2f4ff") * max(light, 0.35), haze, 0.25, np)
    for i, (ry, c, misty) in enumerate(ridges if sea is None else []):
        land(ry, c, misty)
        if scene == "snow" and misty:
            # Nieve en los picos que pasan de media altura: más gruesa cuanto más alto, siguiendo la cresta.
            depth = np.clip((ry.min() + 0.5 * (ry.max() - ry.min()) - ry) * 0.8, 0, None)[None, :]
            d = yy - ry[None, :]
            img[(d >= 0) & (d < depth + 4 * (dither - 0.5))] = mix(snowc, haze, 0.2 * (n - 2 - i), np)
        if scene == "forest" and i > 0:
            big = i == n - 1
            for x in range(int(rng.integers(0, 4)), W, 1):
                if rng.uniform() < (0.22 if big else 0.3):
                    base = int(ry[x]) + int(rng.integers(3, 10))
                    pine(x, min(base, H - 1), int(rng.integers(12, 30) if big else rng.integers(6, 14)), c)
    if scene == "city":
        lit_p = 0.4 * min(max((2 - e) / 8, 0), 1)
        WIN = rgb(WINDOW) * 0.85
        far = mix(rgb("#3a4260") * light, haze, 0.45, np)
        skyline((70, 150), far, mix(far, haze, 0.15, np), lit_p * 0.6, 1)
        WIN = rgb(WINDOW)
        near = (rgb("#20242f") * max(light, 0.3)).astype(np.uint8)
        skyline((35, 105), near, mix(near, haze, 0.12, np), lit_p, 2)
    if mono:
        img[:] = img.mean(axis=2, keepdims=True).astype(np.uint8)
    return Image.fromarray(img).resize((W * SCALE, H * SCALE), Image.NEAREST)


def ridge(rng, height, rough):
    import numpy as np
    x = np.arange(W) / W
    y = np.zeros(W)
    for k in range(1, 13):
        y += np.sin(2 * np.pi * (k * rough * x + rng.uniform())) * rng.uniform(0.3, 1) / k ** 1.3
    return (height - 0.07 * rough * y) * H


def settings():
    conf = {}
    if CONF.exists():
        for line in CONF.read_text().splitlines():
            k, _, v = line.partition("=")
            conf[k] = v
    scene = conf.get("pixelWall") if conf.get("pixelWall") in SCENES else "dusk"
    image = conf.get("pixelImage")
    image = Path(image) if image and Path(image).is_file() else None
    return scene, float(conf.get("latitude") or 40.42), float(conf.get("longitude") or -3.70), conf.get("mode"), image


def set_wallpaper(path):
    js = ("desktops().forEach(function (d) { d.wallpaperPlugin = 'org.kde.image';"
          " d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];"
          f" d.writeConfig('Image', {json.dumps(f'file://{path}')}); d.writeConfig('FillMode', 2); print(d.readConfig('Image')) }})")
    # qdbus6 sale con 0 aunque plasmashell aún no tenga escritorios: solo vale si todos leen ya la ruta nueva.
    out = subprocess.run(["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", js],
                         capture_output=True, text=True, check=False).stdout.splitlines()
    return bool(out) and all(line == f"file://{path}" for line in out)


def test():
    # Granada, solsticio de invierno a mediodía solar (~12:14 UTC): altura 90 - 37.19 - 23.44 ≈ 29.4°, al sur.
    e, az = sun_position(37.19, -3.61, 1797855240)
    assert abs(e - 29.4) < 1 and abs(az - 180) < 3, (e, az)
    # Mismo sitio en el solsticio de verano: ≈ 76.3°.
    e, _ = sun_position(37.19, -3.61, 1782044040)
    assert abs(e - 76.3) < 1, e
    # Medianoche: noche cerrada, sin sol y sin repintar entre dos medianoches seguidas.
    assert state("dusk", 37.19, -3.61, 1797807600) == state("dusk", 37.19, -3.61, 1797807600 + 3600)
    assert state("dusk", 37.19, -3.61, 1797807600)[:2] == (-18, None)
    # Luna llena del 13 de enero de 2025 (22:27 UTC) y luna nueva del 29 de enero.
    assert moon_phase(1736807220) == 4 and moon_phase(1738153080) == 0, (moon_phase(1736807220), moon_phase(1738153080))
    print("ok")


def main():
    if "--test" in sys.argv:
        return test()
    scene, lat, lon, mode, image = settings()
    if "--apply" in sys.argv and mode != "pixel":
        return
    if image:
        if "--apply" in sys.argv:
            set_wallpaper(image)
        print(image)
        return
    e, sun, phase = state(scene, lat, lon, time.time())
    path = OUT / (f"{scene}_{e}_{sun[0]}_{sun[1]}.png" if sun else f"{scene}_{e}_m{phase}.png" if phase is not None else f"{scene}_{e}.png")
    if not path.exists():
        OUT.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".tmp")
        render(scene, e, sun, phase).save(tmp, "PNG")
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
