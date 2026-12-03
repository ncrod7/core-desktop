#!/usr/bin/env python3
"""Genera la galería de fondos del modo glass: degradados de malla (manchas de color gaussianas sobre
un fondo oscuro), viñeta y grano fino para que no haya bandas. Originales, sin licencias de terceros.

Uso: tools/walls.py [carpeta]   (por defecto, modules/widgets/files/modes/glass)
Necesita python-numpy y python-pillow.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H = 2560, 1440
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "modules/widgets/files/modes/glass"

# nombre: (fondo, [(x, y, radio, color, fuerza)…]) con x, y y radio relativos al ancho.
WALLS = {
    "aurora": ("#0d0e15", [(0.18, 0.15, 0.42, "#5b3fa8", 0.9), (0.85, 0.95, 0.45, "#0f6b80", 0.85),
                           (0.95, 0.05, 0.22, "#7a2a6a", 0.6), (0.5, 0.55, 0.3, "#1e2a6b", 0.4)]),
    "dusk": ("#120c14", [(0.12, 0.9, 0.45, "#c2410c", 0.75), (0.55, 0.75, 0.38, "#9d174d", 0.7),
                         (0.9, 0.15, 0.4, "#312e81", 0.85), (0.35, 0.1, 0.25, "#4c1d95", 0.5)]),
    "ocean": ("#060b14", [(0.2, 0.2, 0.45, "#0e4f8a", 0.85), (0.8, 0.7, 0.45, "#0891b2", 0.6),
                          (0.55, 1.0, 0.3, "#155e75", 0.7), (1.0, 0.0, 0.25, "#1e3a8a", 0.6)]),
    "moss": ("#090d0a", [(0.15, 0.85, 0.45, "#166534", 0.75), (0.75, 0.2, 0.42, "#3f6212", 0.6),
                         (0.95, 0.9, 0.3, "#0f766e", 0.7), (0.45, 0.45, 0.25, "#1a2e05", 0.5)]),
    "ember": ("#0c0807", [(0.8, 0.85, 0.42, "#b91c1c", 0.7), (0.65, 0.6, 0.3, "#d97706", 0.55),
                          (0.1, 0.1, 0.35, "#431407", 0.8), (0.95, 0.2, 0.2, "#7c2d12", 0.5)]),
    "mono": ("#0b0b0c", [(0.2, 0.2, 0.45, "#3a3a40", 0.8), (0.85, 0.85, 0.45, "#26262b", 0.9),
                         (0.7, 0.15, 0.25, "#4a4a52", 0.5)]),
}


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float32) / 255


def render(base, blobs, seed):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    x /= W
    y /= W
    # Coordenadas deformadas con ondas lentas: las manchas fluyen como una aurora en vez de ser círculos.
    rng = np.random.default_rng(seed)
    p = rng.uniform(0, 2 * np.pi, 4)
    x, y = (x + 0.07 * np.sin(2 * np.pi * (1.3 * y + 0.4 * x) + p[0]) + 0.03 * np.sin(2 * np.pi * 3.1 * y + p[1]),
            y + 0.05 * np.sin(2 * np.pi * (1.1 * x - 0.3 * y) + p[2]) + 0.02 * np.sin(2 * np.pi * 2.7 * x + p[3]))
    img = np.broadcast_to(rgb(base), (H, W, 3)).copy()
    for bx, by, r, c, k in blobs:
        g = np.exp(-((x - bx) ** 2 + (y - by * H / W) ** 2) / (2 * (r / 1.7) ** 2))[..., None] * k
        img = img * (1 - g) + rgb(c) * g
    # Cintas de luz finas: dan detalle nítido que el cristal de las tarjetas desenfoca (sobre un degradado liso no se notaría).
    for j in range(3):
        c = rgb(blobs[j % len(blobs)][3]) * 0.55 + 0.45
        a, amp, f, ph = rng.uniform(0.15, 0.42), rng.uniform(0.03, 0.09), rng.uniform(0.6, 1.4), rng.uniform(0, 2 * np.pi)
        w = 0.0025 + 0.006 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.8 * x + ph))
        g = np.exp(-(y - a - amp * np.sin(2 * np.pi * f * x + ph)) ** 2 / (2 * w ** 2))[..., None]
        g *= (0.18 + 0.22 * (0.5 + 0.5 * np.sin(2 * np.pi * 1.7 * x + ph * 2)))[..., None]
        img = img + (c - img) * g
    # Viñeta suave y grano de ±1.5/255: rompe las bandas del degradado de 8 bits.
    d = np.sqrt((x - 0.5) ** 2 + (y - 0.5 * H / W) ** 2)
    img *= (1 - 0.35 * np.clip(d / 0.75, 0, 1) ** 2)[..., None]
    img += rng.normal(0, 1.5 / 255, (H, W, 1))
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))


OUT.mkdir(parents=True, exist_ok=True)
for i, (name, (base, blobs)) in enumerate(WALLS.items()):
    render(base, blobs, i).save(OUT / f"{name}.jpg", quality=88, optimize=True)
    print(OUT / f"{name}.jpg")
