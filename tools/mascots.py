#!/usr/bin/env python3
"""Genera los GIF de las mascotas de Core HUD: la vasija (hueco de Claude), el fantasma de opencode y el libro de Codex.

Pixel art en una rejilla de 48x44 ampliada x3 (144x132: se ve nítido a tamaño real y ocupa poca RAM),
fondo transparente. Un GIF por cada nombre que usa la lógica de la mascota en el HUD.
Uso: tools/mascots.py clay|ghost|codex [carpeta]   (por defecto, images/<personaje> del plasmoide)
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

W, H, SCALE = 48, 44, 3
CHAR = sys.argv[1] if len(sys.argv) > 1 else ""
if CHAR not in ("clay", "ghost", "codex"):
    sys.exit("uso: mascots.py clay|ghost|codex [carpeta]")
OUT = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parent.parent / \
    "modules/widgets/files/plasmoids/org.nico.corehud/contents/images" / CHAR

# Paleta indexada: el 0 es transparente.
COLORS = ["#000000", "#e8e8e8", "#a8a8a8", "#111111", "#f5f5f5", "#2a2a2a", "#5ec8e5", "#6fdc8c",
          "#ff5c5c", "#ffd166", "#3d7cc9", "#8a5a3c", "#c77dff", "#ff9f43", "#7c6cf0", "#4a3fa8", "#dd775b", "#a9533b", "#f4b49c"]
CLEAR, BODY, SHADE, INK, PAPER, DARK, CYAN, GREEN, RED, YELLOW, BLUE, BROWN, PURPLE, ORANGE, COVER, SPINE, \
    CLAY, KILN, GLAZE = range(len(COLORS))
MAIN = {"codex": COVER, "clay": CLAY}.get(CHAR, BODY)
PALETTE = [c for h in COLORS for c in bytes.fromhex(h[1:])]

GLYPHS = {  # 3x5
    "z": ["111", "001", "010", "100", "111"],
    "!": ["010", "010", "010", "000", "010"],
    "?": ["111", "001", "011", "000", "010"],
    "B": ["110", "101", "110", "101", "110"],
    "O": ["111", "101", "101", "101", "111"],
}


def px(d, x, y, c):
    d.point((x, y), fill=c)


def rect(d, x0, y0, x1, y1, c):
    d.rectangle([x0, y0, x1, y1], fill=c)


def text(d, s, x, y, c):
    for k, ch in enumerate(s):
        for r, row in enumerate(GLYPHS[ch]):
            for col, bit in enumerate(row):
                if bit == "1":
                    px(d, x + k * 4 + col, y + r, c)


def book(d, x, y, h, phase, color):
    """Libro (códice) con lomo dorado, cantos de página, etiqueta para la cara y patitas."""
    rect(d, x, y, x + 2, y + h - 3, SPINE)
    rect(d, x, y + 2, x + 2, y + 2, YELLOW)
    rect(d, x, y + h - 6, x + 2, y + h - 6, YELLOW)
    rect(d, x + 3, y, x + 15, y + h - 3, color)
    rect(d, x + 16, y + 1, x + 17, y + h - 4, PAPER)
    for r in range(y + 2, y + h - 4, 2):
        px(d, x + 17, r, SHADE)
    rect(d, x + 4, y + 3, x + 15, min(y + 14, y + h - 5), PAPER)
    for k, fx in enumerate((x + 4, x + 11)):
        lift = (phase + k) % 2
        rect(d, fx, y + h - 2, fx + 2, y + h - 1 - lift, SPINE)


def jar(d, x, y, h, phase, color):
    """Vasija de barro: boca con borde, cuello, panza con franja esmaltada, sombra y patitas."""
    rect(d, x + 3, y, x + 14, y + 1, KILN)
    rect(d, x + 5, y + 2, x + 12, y + 3, color)
    rect(d, x + 2, y + 4, x + 15, y + 4, color)
    rect(d, x, y + 5, x + 17, y + h - 5, color)
    rect(d, x + 2, y + h - 4, x + 15, y + h - 4, color)
    rect(d, x + 17, y + 5, x + 17, y + h - 5, KILN)
    rect(d, x + 4, y + h - 3, x + 13, y + h - 3, KILN)
    band = y + h - 7
    for c in range(18):
        px(d, x + c, band, GLAZE if (c + phase) % 3 else KILN)
    for k, fx in enumerate((x + 4, x + 11)):
        lift = (phase + k) % 2
        rect(d, fx, y + h - 2, fx + 2, y + h - 1 - lift, KILN)


def mascot(d, x=15, y=12, phase=0, eyes="open", look=(0, 0), arms=("down", "down"), squash=0, color=BODY,
           mouth=None, brows=None, glasses=False):
    """Personaje de 18x19 con la esquina superior izquierda en (x, y): fantasma o libro."""
    h = 19 - squash
    y += squash
    if color == BODY:
        color = MAIN
    if CHAR == "codex":
        book(d, x, y, h, phase, color)
    elif CHAR == "clay":
        jar(d, x, y, h, phase, color)
    else:
        ghost(d, x, y, h, phase, color)
    arms_and_face(d, x, y, eyes, look, arms, color, mouth, brows, glasses)


def ghost(d, x, y, h, phase, color):
    rect(d, x + 4, y, x + 13, y, color)
    rect(d, x + 2, y + 1, x + 15, y + 1, color)
    rect(d, x + 1, y + 2, x + 16, y + 2, color)
    rect(d, x, y + 3, x + 17, y + h - 4, color)
    rect(d, x + 17, y + 3, x + 17, y + h - 4, SHADE)
    for c in range(18):  # falda ondulada
        length = 3 if ((c + phase) // 3) % 2 == 0 else 1
        rect(d, x + c, y + h - 3, x + c, y + h - 4 + length, SHADE if c == 17 else color)


def arms_and_face(d, x, y, eyes, look, arms, color, mouth, brows, glasses):
    for side, arm in zip((-1, 1), arms):
        ax = x - 2 if side < 0 else x + 18
        if arm == "down":
            rect(d, ax, y + 9, ax + 1, y + 10, color)
        elif arm == "up":
            rect(d, ax, y + 6, ax + 1, y + 7, color)
            rect(d, ax + side, y + 4, ax + 1 + side, y + 5, color)
        elif arm == "mid":
            rect(d, ax, y + 7, ax + 1, y + 8, color)
            rect(d, ax + side, y + 7, ax + 1 + side, y + 8, color)
        elif arm == "front":
            rect(d, ax - 3 * side if side > 0 else ax + 3, y + 12, ax - 2 * side if side > 0 else ax + 4, y + 13, color)
    lx, ly = look
    for ex in (x + 5 + lx, x + 11 + lx):
        ey = y + 6 + ly
        if eyes == "open":
            rect(d, ex, ey, ex + 1, ey + 2, INK)
        elif eyes == "wide":
            rect(d, ex, ey - 1, ex + 2, ey + 2, INK)
            px(d, ex + 2, ey - 1, PAPER)
        elif eyes == "closed":
            rect(d, ex, ey + 2, ex + 2, ey + 2, INK)
        elif eyes == "half":
            rect(d, ex, ey + 1, ex + 1, ey + 2, INK)
        elif eyes == "happy":
            px(d, ex, ey + 1, INK); px(d, ex + 1, ey, INK); px(d, ex + 2, ey + 1, INK)
        elif eyes == "x":
            for k in range(3):
                px(d, ex + k, ey + k, RED); px(d, ex + 2 - k, ey + k, RED)
        elif eyes == "square":
            rect(d, ex, ey, ex + 2, ey + 2, INK)
            px(d, ex + 1, ey + 1, CYAN)
        elif eyes == "spiral":
            rect(d, ex, ey, ex + 2, ey + 2, PURPLE)
            px(d, ex + 1, ey + 1, YELLOW)
    if brows == "angry":
        px(d, x + 4 + lx, y + 4, INK); px(d, x + 5 + lx, y + 5, INK)
        px(d, x + 13 + lx, y + 4, INK); px(d, x + 12 + lx, y + 5, INK)
    elif brows == "worried":
        px(d, x + 4 + lx, y + 5, INK); px(d, x + 5 + lx, y + 4, INK)
        px(d, x + 13 + lx, y + 5, INK); px(d, x + 12 + lx, y + 4, INK)
    if glasses:
        rect(d, x + 4, y + 6, x + 14, y + 8, INK)
        px(d, x + 5, y + 6, PAPER); px(d, x + 11, y + 6, PAPER)
    if mouth == "o":
        rect(d, x + 8, y + 11, x + 9, y + 12, INK)
    elif mouth == "big":
        rect(d, x + 7, y + 10, x + 10, y + 14, INK)
        rect(d, x + 8, y + 13, x + 9, y + 13, RED)
    elif mouth == "smile":
        px(d, x + 7, y + 11, INK); rect(d, x + 8, y + 12, x + 9, y + 12, INK); px(d, x + 10, y + 11, INK)


BOB = [0, 0, 1, 1]


def frames(n, draw):
    out = []
    for i in range(n):
        im = Image.new("P", (W, H), CLEAR)
        im.putpalette(PALETTE)
        draw(ImageDraw.Draw(im), i)
        out.append(im.resize((W * SCALE, H * SCALE), Image.NEAREST))
    return out


ANIMS = {}


def anim(name, n, ms):
    def reg(fn):
        ANIMS[name] = (n, ms, fn)
        return fn
    return reg


@anim("idle", 4, 300)
def _(d, i):
    mascot(d, y=12 + BOB[i], phase=i, eyes="closed" if i == 3 else "open")


@anim("asleep-nightcap", 8, 500)
def _(d, i):
    y = 13 + (i // 4)
    mascot(d, y=y, phase=i // 2, eyes="closed")
    rect(d, 17, y - 2, 30, y, BLUE)  # gorro
    rect(d, 21, y - 4, 31, y - 3, BLUE)
    rect(d, 28, y - 5, 33, y - 5, BLUE)
    rect(d, 34, y - 5, 35, y - 4, PAPER)
    rect(d, 16, y, 31, y, PAPER)
    for k in range(2):
        t = (i + k * 4) % 8
        text(d, "z", 36 + t // 2, 10 - t, SHADE)


@anim("thinking", 8, 400)
def _(d, i):
    mascot(d, y=13 + BOB[i % 4], phase=i // 2, look=(1, -1))
    rect(d, 32, 3, 44, 8, PAPER)
    px(d, 33, 9, PAPER); px(d, 32, 10, PAPER)
    for k in range(i % 4):
        rect(d, 34 + k * 3, 5, 35 + k * 3, 6, DARK)


@anim("typing", 8, 250)
def _(d, i):
    mascot(d, y=11, phase=i, look=(0, 1), arms=("down", "down"))
    rect(d, 12, 27, 35, 30, DARK)  # teclado
    for k in range(6):
        px(d, 14 + k * 3, 28, SHADE)
    hit = i % 2
    rect(d, 15 + hit * 2, 25 - hit, 17 + hit * 2, 26 - hit, BODY)
    rect(d, 29 - hit * 2, 26 - (1 - hit), 31 - hit * 2, 27 - (1 - hit), BODY)
    rect(d, 14, 2, 33, 7, PAPER)
    rect(d, 16, 4, 16 + min(i, 7) * 2, 5, DARK)


def writing(d, i, glasses=False):
    mascot(d, x=11, y=12 + BOB[i % 4], phase=i, look=(1, 1), arms=("down", "mid"), glasses=glasses)
    rect(d, 33, 17, 44, 31, PAPER)
    for k in range(min(i // 2 + 1, 4)):
        w = 8 if k < i // 2 else 2 + (i % 2) * 3
        rect(d, 35, 19 + k * 3, 35 + w, 19 + k * 3, DARK)
    line = min(i // 2, 3)
    w = 8 if line < i // 2 else 2 + (i % 2) * 3
    rect(d, 35 + w + 1, 16 + line * 3, 36 + w + 1, 18 + line * 3, YELLOW)
    px(d, 35 + w, 19 + line * 3, DARK)


@anim("writing", 8, 250)
def _(d, i):
    writing(d, i)


@anim("writing-sunglasses", 8, 250)
def _(d, i):
    writing(d, i, glasses=True)


@anim("reading", 4, 600)
def _(d, i):
    mascot(d, y=11, phase=i, look=(-1 if i % 2 == 0 else 1, 2))
    rect(d, 14, 24, 22, 31, PAPER)
    rect(d, 25, 24, 33, 31, PAPER)
    rect(d, 23, 24, 24, 31, BLUE)
    for k in range(3):
        rect(d, 15, 26 + k * 2, 21, 26 + k * 2, DARK)
        rect(d, 26, 26 + k * 2, 32 if k < 2 else 29, 26 + k * 2, DARK)


@anim("searching-code", 8, 200)
def _(d, i):
    pos = [0, 2, 4, 6, 8, 6, 4, 2][i]
    mascot(d, y=12 + BOB[i % 4], phase=i, look=(pos // 3 - 1, 1))
    mx, my = 13 + pos * 2, 25
    for a in range(12):
        ang = a * math.pi / 6
        px(d, mx + round(3 * math.cos(ang)), my + round(3 * math.sin(ang)), DARK)
    rect(d, mx - 1, my - 1, mx + 1, my + 1, CYAN)
    rect(d, mx + 3, my + 3, mx + 5, my + 5, BROWN)


@anim("searching-web", 8, 250)
def _(d, i):
    mascot(d, x=10, y=12 + BOB[i % 4], phase=i, look=(1, 0), arms=("down", "mid"))
    cx, cy, r = 38, 21, 6
    for yy in range(-r, r + 1):
        for xx in range(-r, r + 1):
            if xx * xx + yy * yy <= r * r:
                px(d, cx + xx, cy + yy, CYAN)
    for yy in range(-r, r + 1):
        px(d, cx + ((i * 2) % (2 * r + 1)) - r, cy + yy, BLUE)
        px(d, cx, cy + yy, BLUE)
    rect(d, cx - r, cy, cx + r, cy, BLUE)


def terminal(d, i, glasses=False):
    mascot(d, y=8 + BOB[i % 4], phase=i, look=(0, 1), glasses=glasses)
    rect(d, 11, 27, 37, 35, PAPER)
    rect(d, 11, 27, 37, 27, DARK)
    px(d, 13, 30, DARK); px(d, 14, 31, DARK); px(d, 13, 32, DARK)
    rect(d, 16, 31, 16 + (i % 8) * 2, 31, GREEN)
    if i % 2 == 0:
        rect(d, 17 + (i % 8) * 2, 30, 17 + (i % 8) * 2, 32, DARK)


@anim("running-commands", 8, 200)
def _(d, i):
    terminal(d, i)


@anim("running-commands-sunglasses", 8, 200)
def _(d, i):
    terminal(d, i, glasses=True)


@anim("gag-buffering", 6, 300)
def _(d, i):
    mascot(d, x=11, y=12, phase=i // 2, eyes="half", arms=("down", "mid"))
    x, y = 35, 14
    rect(d, x, y, x + 8, y, BROWN); rect(d, x, y + 14, x + 8, y + 14, BROWN)
    top, bottom = 5 - i, i
    for k in range(6):
        w = 3 - abs(k - 2.5) // 1
        rect(d, x + 4 - w, y + 1 + k, x + 4 + w, y + 1 + k, PAPER)
        rect(d, x + 4 - w, y + 13 - k, x + 4 + w, y + 13 - k, PAPER)
    for k in range(top):
        rect(d, x + 3, y + 5 - k, x + 5, y + 5 - k, YELLOW)
    for k in range(bottom):
        rect(d, x + 2, y + 13 - k, x + 6, y + 13 - k, YELLOW)
    px(d, x + 4, y + 7 + (i % 3), YELLOW)


@anim("committing", 8, 250)
def _(d, i):
    mascot(d, x=10, y=12 + BOB[i % 4], phase=i, look=(1, 0), arms=("down", "up"))
    n = i // 2 + 1
    for k in range(n):
        cy = 33 - k * 7
        rect(d, 37, cy - 1, 39, cy + 1, GREEN)
        if k:
            rect(d, 38, cy + 2, 38, cy + 6, GREEN)
    if n >= 3:
        rect(d, 41, 23, 41, 26, ORANGE); rect(d, 40, 21, 42, 22, ORANGE); px(d, 39, 26, ORANGE)


@anim("gag-deploy", 10, 150)
def _(d, i):
    mascot(d, x=8, y=13, phase=i, eyes="wide", arms=("down", "up"), look=(1, -1))
    rx, ry = 36, 30 - i * 3
    rect(d, rx, ry, rx + 3, ry + 7, PAPER)
    rect(d, rx + 1, ry - 2, rx + 2, ry - 1, PAPER)
    px(d, rx + 1, ry + 2, CYAN)
    rect(d, rx - 1, ry + 6, rx - 1, ry + 8, RED); rect(d, rx + 4, ry + 6, rx + 4, ry + 8, RED)
    rect(d, rx + 1, ry + 8, rx + 2, ry + 9 + (i % 2), ORANGE)
    px(d, rx + 1 + (i % 2), ry + 10 + (i % 2), YELLOW)


@anim("testing", 8, 250)
def _(d, i):
    mascot(d, x=10, y=12 + BOB[i % 4], phase=i, look=(1, 0), arms=("down", "mid"))
    for k in range(3):
        y = 15 + k * 7
        rect(d, 34, y, 38, y + 4, PAPER)
        rect(d, 35, y + 1, 37, y + 3, DARK)
        rect(d, 40, y + 2, 44, y + 2, SHADE)
        if i // 2 > k:
            px(d, 35, y + 2, GREEN); px(d, 36, y + 3, GREEN); px(d, 37, y + 2, GREEN); px(d, 38, y + 1, GREEN)


@anim("server-running", 6, 250)
def _(d, i):
    mascot(d, x=9, y=12 + BOB[i % 4], phase=i, look=(1, 0), arms=("down", "mid"))
    rect(d, 33, 11, 44, 33, DARK)
    for k in range(3):
        y = 13 + k * 7
        rect(d, 34, y, 43, y + 5, INK)
        rect(d, 36, y + 2, 39, y + 2, SHADE)
        px(d, 41, y + 2, GREEN if (i + k) % 3 else YELLOW)
        px(d, 42, y + 2, GREEN if (i + k) % 2 else CLEAR)


@anim("directing-helpers", 8, 250)
def _(d, i):
    mascot(d, y=10, phase=i, arms=("up" if i % 4 < 2 else "down", "down" if i % 4 < 2 else "up"))
    for k, sx in enumerate((3, 37)):
        sy = 30 + (1 if (i + k * 2) % 4 < 2 else 0)
        rect(d, sx + 1, sy, sx + 6, sy, MAIN)
        rect(d, sx, sy + 1, sx + 7, sy + 7, MAIN)
        for c in range(8):
            if (c + i) % 3:
                px(d, sx + c, sy + 8, MAIN)
        px(d, sx + 2, sy + 3, INK); px(d, sx + 5, sy + 3, INK)


@anim("plan-progress", 8, 250)
def _(d, i):
    mascot(d, y=14 + BOB[i % 4], phase=i, look=(0, -1))
    rect(d, 10, 4, 37, 9, PAPER)
    rect(d, 11, 5, 36, 8, DARK)
    rect(d, 12, 6, 12 + (i + 1) * 3, 7, CYAN)
    for k in range(1, 4):
        px(d, 11 + k * 6, 9, DARK)


@anim("using-tool", 6, 200)
def _(d, i):
    mascot(d, x=10, y=12 + BOB[i % 4], phase=i, look=(1, 0), arms=("down", "up"))
    up = i % 2 == 0
    if up:
        rect(d, 34, 10, 35, 22, SHADE)
        rect(d, 32, 8, 37, 10, SHADE); px(d, 34, 8, CLEAR); px(d, 35, 8, CLEAR)
    else:
        for k in range(10):
            rect(d, 33 + k, 20 - k, 34 + k, 21 - k, SHADE)
        rect(d, 42, 8, 45, 11, SHADE); px(d, 44, 8, CLEAR)
    if not up:
        px(d, 40, 22, YELLOW); px(d, 42, 21, YELLOW)


@anim("waiting-for-you", 3, 700)
def _(d, i):
    mascot(d, y=13 + (i % 2), phase=i, eyes="wide")
    if i != 2:
        text(d, "!", 22, 3, YELLOW)


@anim("gag-prompt", 6, 300)
def _(d, i):
    mascot(d, y=13 + BOB[i % 4], phase=i, look=(-1 if i < 3 else 1, -1))
    text(d, "?", 10 if i < 3 else 34, 4, YELLOW)


@anim("done", 10, 140)
def _(d, i):
    jump = [0, -2, -3, -2, 0, 0, -2, -3, -2, 0][i]
    mascot(d, y=14 + jump, phase=i, eyes="happy", arms=("up", "up"), mouth="smile")
    if i >= 2:
        for k, (sx, sy) in enumerate([(6, 8), (40, 10), (9, 28), (39, 30)]):
            if (i + k) % 2:
                px(d, sx, sy, YELLOW); px(d, sx - 1, sy, YELLOW); px(d, sx + 1, sy, YELLOW)
                px(d, sx, sy - 1, YELLOW); px(d, sx, sy + 1, YELLOW)
    for k in range(min(i, 6)):
        cx, cy = [(20, 6), (21, 7), (22, 8), (23, 7), (24, 6), (25, 5)][k]
        rect(d, cx, cy, cx, cy + 1, GREEN)


@anim("error", 6, 160)
def _(d, i):
    mascot(d, x=15 + [-1, 1, -1, 1, 0, 0][i], y=13, phase=i, eyes="x", mouth="o")
    text(d, "!", 22, 4, RED)


@anim("gag-hallucinate", 8, 150)
def _(d, i):
    mascot(d, y=12 + BOB[i % 4], phase=i, eyes="spiral", color=[MAIN, PURPLE, CYAN, YELLOW][i % 4])
    for k in range(6):
        ang = (i * 0.6 + k * math.pi / 3)
        px(d, 24 + round(17 * math.cos(ang)), 21 + round(14 * math.sin(ang)), [PURPLE, CYAN, YELLOW, GREEN][k % 4])


def compact(d, i, arrows):
    s = [0, 2, 4, 6, 6, 4, 2, 0][i]
    mascot(d, y=12, phase=i, squash=s, eyes="closed" if s >= 4 else "open", arms=("mid", "mid"))
    if arrows:
        for ax in (10, 37):
            rect(d, ax, 6 + s, ax, 10 + s, CYAN)
            px(d, ax - 1, 9 + s, CYAN); px(d, ax + 1, 9 + s, CYAN)


@anim("compacting", 8, 200)
def _(d, i):
    compact(d, i, False)


@anim("gag-context", 8, 200)
def _(d, i):
    compact(d, i, True)


@anim("context-nearly-full", 4, 400)
def _(d, i):
    mascot(d, y=12 + BOB[i], phase=i, brows="worried")
    rect(d, 34, 14 + i * 2, 35, 15 + i * 2, CYAN)
    px(d, 34, 13 + i * 2, CYAN)


@anim("gag-tokens", 6, 250)
def _(d, i):
    mascot(d, y=14, phase=i, eyes="wide", arms=("up", "up"))
    for k, cx in enumerate((8, 20, 30, 40)):
        cy = ((i * 4 + k * 9) % 40) + 1
        rect(d, cx, cy, cx + 2, cy + 2, YELLOW)
        px(d, cx + 1, cy + 1, ORANGE)


@anim("gag-dance", 8, 180)
def _(d, i):
    dx = [-2, -1, 0, 1, 2, 1, 0, -1][i]
    arms = ("up", "down") if i < 4 else ("down", "up")
    mascot(d, x=15 + dx, y=12 + BOB[i % 4], phase=i, eyes="happy", arms=arms)
    for k, (nx, ny) in enumerate([(6, 10), (40, 14)]):
        y = ny - ((i + k * 3) % 4)
        rect(d, nx, y, nx, y + 4, PURPLE); rect(d, nx - 2, y + 3, nx - 1, y + 4, PURPLE); rect(d, nx, y, nx + 2, y, PURPLE)


def greeting(d, i, crown=False):
    mascot(d, y=13, phase=i, eyes="happy", arms=("down", "up" if i % 2 == 0 else "mid"), mouth="smile")
    if crown:
        rect(d, 19, 9, 30, 11, YELLOW)
        for cx in (19, 24, 29):
            rect(d, cx, 7, cx + 1, 8, YELLOW)
        px(d, 24, 10, RED)


@anim("greeting", 8, 200)
def _(d, i):
    greeting(d, i)


@anim("greeting-crown", 8, 200)
def _(d, i):
    greeting(d, i, crown=True)


@anim("gag-coffee", 8, 300)
def _(d, i):
    sip = i in (4, 5)
    mascot(d, y=12, phase=i // 2, eyes="happy" if sip else "open", look=(0, 1), arms=("down", "front"))
    my = 24 - (2 if sip else 0)
    rect(d, 27, my, 33, my + 7, PAPER)
    rect(d, 28, my + 1, 32, my + 2, BROWN)
    rect(d, 34, my + 2, 35, my + 5, PAPER)
    for k in range(2):
        sy = my - 2 - ((i + k * 2) % 4)
        px(d, 29 + k * 2 + (i + k) % 2, sy, SHADE)


@anim("gag-robot", 8, 200)
def _(d, i):
    dx = [0, 0, 2, 2, 0, 0, -2, -2][i]
    mascot(d, x=15 + dx, y=14, phase=0, eyes="square", arms=("mid", "mid"))
    rect(d, 24 + dx, 9, 24 + dx, 13, SHADE)
    rect(d, 23 + dx, 7, 25 + dx, 8, RED if i % 2 else YELLOW)


@anim("gag-nap", 8, 500)
def _(d, i):
    mascot(d, y=13 + (i // 4), phase=i // 2, eyes="closed")
    for k in range(2):
        t = (i + k * 4) % 8
        text(d, "z", 34 + t // 2, 10 - t, SHADE)


@anim("walking", 16, 120)
def _(d, i):
    mascot(d, x=3 + i * 2, y=12 + BOB[i % 4], phase=i * 2, look=(1, 0))


@anim("peseta", 6, 200)
def _(d, i):
    mascot(d, x=15 + (i % 2), y=12, phase=i, eyes="open", brows="angry", mouth="big",
          color=RED if i % 2 else BODY, arms=("up", "up"))
    text(d, "BOO", 18, 2, RED if i % 2 == 0 else YELLOW)


PARTICLES = [(math.cos(k * 2 * math.pi / 20) * (1 + (k % 3) * 0.4), math.sin(k * 2 * math.pi / 20) * (1 + (k % 3) * 0.4))
             for k in range(20)]


@anim("explode", 23, 200)
def _(d, i):
    if i < 4:
        mascot(d, x=15 + (1 if i % 2 else -1), y=12, phase=i, eyes="wide", mouth="o", color=BODY if i % 2 else ORANGE)
    elif i < 18:
        t = i - 3
        for k, (vx, vy) in enumerate(PARTICLES):
            if t > 10 and (k + t) % 3 == 0:
                continue
            c = [BODY, ORANGE, YELLOW, RED][(k + t) % 4] if t < 6 else SHADE
            x, y = 24 + round(vx * t * 1.6), 21 + round(vy * t * 1.4)
            rect(d, x, y, x + (1 if t < 5 else 0), y + (1 if t < 5 else 0), c)
    else:
        im_rows = (i - 17) * 4
        mascot(d, y=12, eyes="closed" if i < 22 else "open")
        rect(d, 0, 12 + im_rows, W - 1, H - 1, CLEAR)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (n, ms, fn) in ANIMS.items():
        fs = frames(n, fn)
        fs[0].save(OUT / f"{name}.gif", save_all=True, append_images=fs[1:], duration=ms, loop=0,
                   transparency=CLEAR, disposal=2, optimize=False)
    print(f"{len(ANIMS)} GIF en {OUT}")


if __name__ == "__main__":
    main()
