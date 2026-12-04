#!/usr/bin/env python3
"""Tema de iconos Core: carpetas, lugares y papelera en contorno de píxeles, como los iconos de Core Bar.

Hereda de breeze-dark y solo sustituye los iconos grandes (32 px o más): a 16 y 22 px siguen los de Breeze,
que ya son de línea. Rejilla de 32x32; los colores salen del esquema (ColorScheme-Text y -Background),
así que un esquema claro los invierte solo.
Uso: tools/icons.py [carpeta]   (por defecto, modules/look/files/icons/Core)
"""
import sys
from pathlib import Path

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "modules/look/files/icons/Core"
N = 32
BREEZE = Path("/usr/share/icons/breeze-dark")
SMALL = (16, 22, 24)  # tamaños donde se enlazan los de Breeze: el tema más cercano gana aunque no tenga el tamaño

# Glifos del centro de la carpeta. "#" encendido.
GLYPHS = {
    "user-home": [
        "....###....",
        "..##...##..",
        "##.......##",
        ".#.......#.",
        ".#..###..#.",
        ".#..#.#..#.",
        ".#########.",
    ],
    "user-desktop": [
        "###########",
        "#.........#",
        "#.........#",
        "#.........#",
        "###########",
        ".....#.....",
        "...#####...",
    ],
    "folder-documents": [
        "#########",
        ".........",
        "#######..",
        ".........",
        "#########",
        ".........",
        "#####....",
    ],
    "folder-download": [
        "....#....",
        "....#....",
        "..#.#.#..",
        "...###...",
        "....#....",
        ".........",
        "#########",
    ],
    "folder-music": [
        "...######",
        "...#....#",
        "...######",
        "...#....#",
        ".###..###",
        "####.####",
        ".##...##.",
    ],
    "folder-pictures": [
        "###########",
        "#......##.#",
        "#......##.#",
        "#...#.....#",
        "#..###.#..#",
        "#.#######.#",
        "###########",
    ],
    "folder-videos": [
        "###########",
        "#...#.....#",
        "#...##....#",
        "#...###...#",
        "#...##....#",
        "#...#.....#",
        "###########",
    ],
    "folder-templates": [
        "#.#.#.#.#",
        ".........",
        "#.......#",
        ".........",
        "#.......#",
        ".........",
        "#.#.#.#.#",
    ],
    "folder-publicshare": [
        "......###",
        "......#.#",
        "###.#####",
        "#.##.....",
        "###.#####",
        "......#.#",
        "......###",
    ],
}

# Otros nombres que usan las aplicaciones para el mismo icono.
ALIASES = {
    "folder": ["folder-open", "folder-grey", "stock_folder", "inode-directory"],
    "user-home": ["folder-home"],
    "user-desktop": ["folder-desktop", "desktop"],
    "folder-download": ["folder-downloads"],
    "folder-music": ["folder-sound"],
    "folder-pictures": ["folder-picture", "folder-images", "folder-image"],
    "folder-videos": ["folder-video"],
    "folder-publicshare": ["folder-public"],
    "user-trash": ["folder-trash"],
}


def blank():
    return [[" "] * N for _ in range(N)]


def box(g, x0, y0, x1, y1, fill=True):
    """Rectángulo de contorno con las esquinas recortadas un píxel; "." es el relleno."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            edge = x in (x0, x1) or y in (y0, y1)
            corner = x in (x0, x1) and y in (y0, y1)
            if corner:
                continue
            if edge:
                g[y][x] = "#"
            elif fill:
                g[y][x] = "."


def folder():
    g = blank()
    box(g, 2, 5, 13, 9)
    box(g, 2, 8, 29, 27)
    for x in range(3, 13):  # la pestaña se funde con el cuerpo
        g[8][x] = "."
    g[8][2] = "#"
    for x in range(4, 28):  # filete bajo la pestaña, como los paneles del HUD
        g[11][x] = "#" if x % 2 == 0 else "."
    return g


def stamp(g, art, cy=19):
    oy, ox = cy - len(art) // 2, (N - len(art[0])) // 2
    for r, row in enumerate(art):
        for c, ch in enumerate(row):
            if ch == "#":
                g[oy + r][ox + c] = "#"
    return g


def trash(full):
    g = blank()
    box(g, 12, 3, 19, 6, fill=False)
    for y in (5, 6):
        for x in range(13, 19):
            g[y][x] = " "
    box(g, 6, 6, 25, 9)
    box(g, 8, 9, 23, 28)
    g[9][8] = g[9][23] = "#"
    for x in (12, 16, 20):
        for y in range(12, 26):
            g[y][x] = "#"
    if full:  # trama entre las lamas, como las sombras del modo pixel
        for y in range(12, 26):
            for x in range(10, 22):
                if x not in (12, 16, 20) and (x + y) % 2 == 0:
                    g[y][x] = "#"
    return g


def svg(g):
    rects = {"#": [], ".": []}
    for y, row in enumerate(g):
        x = 0
        while x < N:  # une los píxeles seguidos de una fila en un solo rect
            ch = row[x]
            if ch in rects:
                e = x
                while e + 1 < N and row[e + 1] == ch:
                    e += 1
                rects[ch].append(f'<rect x="{x}" y="{y}" width="{e - x + 1}" height="1"/>')
                x = e
            x += 1
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {N} {N}" width="{N}" height="{N}" shape-rendering="crispEdges">\n'
        '<style id="current-color-scheme">.ColorScheme-Text{color:#e6e6e6}.ColorScheme-Background{color:#000000}</style>\n'
        f'<g class="ColorScheme-Background" fill="currentColor" fill-opacity="0.9">{"".join(rects["."])}</g>\n'
        f'<g class="ColorScheme-Text" fill="currentColor">{"".join(rects["#"])}</g>\n'
        "</svg>\n"
    )


def main():
    icons = {"folder": folder(), "user-trash": trash(False), "user-trash-full": trash(True)}
    for name, art in GLYPHS.items():
        assert all(len(r) == len(art[0]) for r in art), name
        icons[name] = stamp(folder(), art)
    for ctx in ("places", "mimetypes"):
        (OUT / ctx / "scalable").mkdir(parents=True, exist_ok=True)
    for name, g in icons.items():
        (OUT / "places/scalable" / f"{name}.svg").write_text(svg(g))
        for alias in ALIASES.get(name, []):
            ctx = "mimetypes" if alias.startswith("inode-") else "places"
            link = OUT / ctx / "scalable" / f"{alias}.svg"
            link.unlink(missing_ok=True)
            link.symlink_to(f"../../places/scalable/{name}.svg" if ctx == "mimetypes" else f"{name}.svg")
    dirs = ["places/scalable", "mimetypes/scalable"]
    for size in SMALL:
        for name in icons:
            for n in [name] + ALIASES.get(name, []):
                ctx = "mimetypes" if n.startswith("inode-") else "places"
                src = BREEZE / ctx / str(size) / f"{n}.svg"
                if src.exists():
                    d = OUT / ctx / str(size)
                    d.mkdir(parents=True, exist_ok=True)
                    (d / src.name).unlink(missing_ok=True)
                    (d / src.name).symlink_to(src)
                    if f"{ctx}/{size}" not in dirs:
                        dirs.append(f"{ctx}/{size}")
    theme = ("[Icon Theme]\nName=Core\nComment=Carpetas y lugares en contorno de píxeles\nInherits=breeze-dark,hicolor\n"
             f"Directories={','.join(dirs)}\n")
    for d in dirs:
        ctx, size = d.split("/")
        kind = "Size=64\nMinSize=32\nMaxSize=512\nType=Scalable" if size == "scalable" else f"Size={size}\nType=Fixed"
        theme += f"\n[{d}]\n{kind}\nContext={ {"places": "Places", "mimetypes": "MimeTypes"}[ctx]}\n"
    (OUT / "index.theme").write_text(theme)
    print(f"{len(icons)} iconos en {OUT}")


main()
