"""Картинка карточки «Записка Послушника» (Акт V): лоскут холста на мокром камне, строки углём.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow. Запуск: python game/tools/draw_novice_note.py
Буквы — те же штрихи, что у царапин в draw_door_scratches.py.
"""
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from draw_door_scratches import GLYPHS, TEXTURES

SIZE = (960, 1280)
SCALE = 2
LINES = ["ДОРОГА", "СВОБОДНА.", "БЕРЕГИ", "СВОЙ СВЕТ."]


def field(rng, cells):
    """Плавный шум 0..1 на весь лист."""
    small = Image.fromarray((rng.random((cells * 4 // 3, cells)) * 255).astype(np.uint8))
    return np.asarray(small.resize(SIZE, Image.BICUBIC), dtype=np.float32) / 255.0


def torn_edge(pen):
    """Рваный контур лоскута."""
    corners = [(120, 150), (846, 118), (872, 1120), (92, 1168)]
    points = []
    for (x0, y0), (x1, y1) in zip(corners, corners[1:] + corners[:1]):
        for k in range(26):
            t = k / 26
            points.append((x0 + (x1 - x0) * t + pen.uniform(-13, 13), y0 + (y1 - y0) * t + pen.uniform(-13, 13)))
    return points


def main():
    pen, rng = random.Random(12), np.random.default_rng(12)
    ys, xs = np.mgrid[0:SIZE[1], 0:SIZE[0]].astype(np.float32)
    # Мокрый камень: почти чёрный, со штриховкой
    hatch = ((xs + ys * 0.8 + 9 * field(rng, 9)) % 13 < 2.2) & (field(rng, 6) > 0.52)
    page = np.where(hatch, 96.0, 10.0)
    outline = torn_edge(pen)
    mask = Image.new("L", SIZE, 0)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    inside = np.asarray(mask) > 127
    # Холст: переплетение нитей и мокрые складки штрихом
    weave = 226 + 12 * np.sin(xs * 1.25) + 12 * np.sin(ys * 1.25) + 26 * (field(rng, 60) - 0.5)
    fold = np.abs(field(rng, 5) - 0.5)
    shade = (fold < 0.011) & ((xs - ys) % 9 < 4)
    page = np.where(inside, np.where(shade, 120.0, weave), page)
    # Уголь: каждый штрих проведён трижды и осыпается по нитям
    ink = Image.new("L", (SIZE[0] * SCALE, SIZE[1] * SCALE), 0)
    draw = ImageDraw.Draw(ink)
    for row, line in enumerate(LINES):
        width, gap = 52, 70
        x = 486 - gap * len(line) / 2 + pen.uniform(-12, 12)
        for n, letter in enumerate(line):
            y = 270 + row * 205 + n * pen.uniform(-3, 1.5)
            for stroke in GLYPHS.get(letter, []):
                for _ in range(3):
                    spots = [((x + u * width + pen.uniform(-4, 4)) * SCALE, (y + v * 118 + pen.uniform(-4, 4)) * SCALE) for u, v in stroke]
                    draw.line(spots, fill=255, width=pen.randint(7, 11) * SCALE, joint="curve")
            x += gap
    coal = np.asarray(ink.resize(SIZE, Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.0)), dtype=np.float32) / 255.0
    crumble = 0.62 + 0.75 * field(rng, 240) - 0.16 * (np.sin(xs * 1.25) + np.sin(ys * 1.25))
    page = np.where(inside & (coal * crumble > 0.42), 16.0, page)
    picture = Image.fromarray(np.clip(page, 0, 255).astype(np.uint8))
    edge = ImageDraw.Draw(picture)
    edge.line(outline + outline[:1], fill=0, width=7)
    # Нити по краю
    for x, y in outline[::3]:
        edge.line([(x, y), (x + pen.uniform(-30, 30), y + pen.uniform(-24, 34))], fill=200, width=2)
    picture.save(TEXTURES / "novice_note.png")
    print("NOTE", picture.size, picture.mode)


if __name__ == "__main__":
    main()
