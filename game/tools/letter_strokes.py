"""Штрихи букв из шрифта: латиница из Spectral, китайский и японский из Noto Serif SC и JP. Нужны генераторам надписей.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow.
Буква рисуется шрифтом, истончается до средней линии и распадается на ломаные. По ним гвоздь, уголь или перо проходят так же,
как по русским буквам из GLYPHS: от шрифта остаётся только строение знака, а не его контур.
"""
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONTS = Path(__file__).resolve().parents[1] / "assets" / "fonts"
FILES = {"en": "Spectral-Regular.ttf", "zh_CN": "NotoSerifSC-Regular.otf", "ja": "NotoSerifJP-Regular.otf"}
LANGUAGES = list(FILES)
RASTER = 200
# Засечки и наплывы на концах штрихов короче этой доли буквы — не штрихи
SPUR = {"en": 0.20, "zh_CN": 0.075, "ja": 0.075}
# Латиница Spectral широкая: гвоздём режут узко, как в русских надписях
NARROW = {"en": 0.62, "zh_CN": 1.0, "ja": 1.0}
NEAR = [(-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1)]


def thin(ink):
    """Истончение Чжана — Суэня: от буквы остаётся линия в один пиксель."""
    ink = np.pad(ink, 1).astype(np.uint8)
    while True:
        changed = False
        for step in (0, 1):
            p = [np.roll(ink, (-dy, -dx), (0, 1)) for dy, dx in NEAR]
            total = sum(p)
            turns = sum((p[i] == 0) & (p[(i + 1) % 8] == 1) for i in range(8))
            first, second = ((0, 2, 4), (2, 4, 6)) if step == 0 else ((0, 2, 6), (0, 4, 6))
            gone = (ink == 1) & (total >= 2) & (total <= 6) & (turns == 1)
            for trio in (first, second):
                gone &= p[trio[0]] * p[trio[1]] * p[trio[2]] == 0
            if gone.any():
                ink[gone] = 0
                changed = True
        if not changed:
            return ink


def trace(line):
    """Ломаные между концами и развилками."""
    dots = {(int(y), int(x)) for y, x in zip(*np.nonzero(line))}

    def near(dot):
        found = [(dot[0] + dy, dot[1] + dx) for dy, dx in NEAR if (dot[0] + dy, dot[1] + dx) in dots]
        # Диагональ рядом с прямым соседом — тот же ход, а не развилка
        straight = [n for n in found if n[0] == dot[0] or n[1] == dot[1]]
        return straight + [n for n in found if n not in straight and not any(abs(n[0] - s[0]) + abs(n[1] - s[1]) == 1 for s in straight)]

    links = {dot: near(dot) for dot in dots}
    nodes = {dot for dot in dots if len(links[dot]) != 2}
    used, paths = set(), []
    for start in sorted(nodes) + sorted(dots):
        if start not in nodes and any(frozenset((start, n)) in used for n in links[start]):
            continue
        for step in links[start]:
            if frozenset((start, step)) in used:
                continue
            path = [start, step]
            used.add(frozenset((start, step)))
            while path[-1] not in nodes and path[-1] != start:
                following = [n for n in links[path[-1]] if frozenset((path[-1], n)) not in used]
                if not following:
                    break
                used.add(frozenset((path[-1], following[0])))
                path.append(following[0])
            paths.append(path)
    return paths, {dot: len(links[dot]) for dot in dots}


def simplify(path, slack):
    """Дуглас — Пекер: рука ведёт прямыми, дугу гвоздём не провести."""
    if len(path) < 3:
        return path
    dots = np.array(path, dtype=float)
    a, b = dots[0], dots[-1]
    along = b - a
    length = np.hypot(*along)
    off = np.hypot(*(dots - a).T) if length == 0 else np.abs(along[0] * (dots[:, 1] - a[1]) - along[1] * (dots[:, 0] - a[0])) / length
    far = int(off.argmax())
    if off[far] <= slack:
        return [path[0], path[-1]]
    return simplify(path[: far + 1], slack)[:-1] + simplify(path[far:], slack)


@lru_cache(None)
def letter(char, language):
    """Ломаные знака и его ширина, в долях высоты: y 0 — верх прописной буквы или иероглифа, 1 — низ."""
    font = ImageFont.truetype(str(FONTS / FILES[language]), RASTER)
    # Прописная латинская и иероглиф занимают разную долю кегля
    top, bottom = font.getbbox("H" if language == "en" else "国")[1::2]
    height = bottom - top
    narrow = NARROW[language]
    image = Image.new("L", (int(font.getlength(char)) + 80, RASTER * 2), 0)
    ImageDraw.Draw(image).text((40, 0), char, fill=255, font=font)
    paths, degree = trace(thin(np.asarray(image) > 110))
    # Точка истончается до одного пикселя, ломаной у неё нет
    strokes = [[((x - 41) / height * narrow, (y - 1 - top) / height), ((x - 38) / height * narrow + 0.03, (y - 1 - top) / height + 0.05)] for (y, x), links in degree.items() if links == 0]
    for path in paths:
        is_spur = min(degree[path[0]], degree[path[-1]]) == 1 and max(degree[path[0]], degree[path[-1]]) > 2
        if len(path) < SPUR[language] * height and is_spur:
            continue
        # -1: thin добавил рамку в один пиксель
        strokes.append([((x - 41) / height * narrow, (y - 1 - top) / height) for y, x in simplify(path, height * 0.022)])
    return strokes, font.getlength(char) / height * narrow


def line_of(text, language, gap):
    """Штрихи целой строки и её ширина в долях высоты. gap — просвет между буквами."""
    strokes, cursor = [], 0.0
    for char in text:
        found, advance = letter(char, language)
        strokes.append([[(x + cursor, y) for x, y in stroke] for stroke in found])
        cursor += advance + (gap * 2.4 if char == " " else gap)
    return strokes, cursor - gap
