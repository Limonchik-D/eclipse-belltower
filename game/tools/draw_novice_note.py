"""Картинка карточки «Записка Послушника» (Акт V): лоскут холста на мокром камне, строки углём.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow. Запуск: python game/tools/draw_novice_note.py
Буквы — те же штрихи, что у царапин в draw_door_scratches.py. Для остальных языков их даёт letter_strokes.py.
"""
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from draw_door_scratches import GLYPHS, TEXTURES
from letter_strokes import line_of

SIZE = (960, 1280)
SCALE = 2
LINES = ["ДОРОГА", "СВОБОДНА.", "БЕРЕГИ", "СВОЙ СВЕТ."]
TRANSLATED = {
    "en": ["THE ROAD", "IS CLEAR.", "GUARD", "YOUR LIGHT."],
    "zh_CN": ["路已畅通。", "守好", "你的光。"],
    "ja": ["道は開いた。", "その灯を", "守れ。"],
}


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


def written(lines, language, pen, box, height, gap):
    """Строки на другом языке: ломаные букв в пикселях листа, по центру box = (слева, сверху, справа, снизу)."""
    rows = [line_of(line, language, gap) for line in lines]
    height = min([height] + [(box[2] - box[0]) / width for _, width in rows])
    pitch = (box[3] - box[1]) / len(rows)
    for row, (letters, width) in enumerate(rows):
        x = (box[0] + box[2] - width * height) / 2 + pen.uniform(-10, 10)
        y = box[1] + pitch * (row + 0.5) - height / 2
        for strokes in letters:
            y += pen.uniform(-3, 2)
            for stroke in strokes:
                yield [(x + u * height, y + v * height) for u, v in stroke]


def main(language=""):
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
    for stroke in written(TRANSLATED[language], language, pen, (180, 230, 796, 1060), 138, 0.10) if language else []:
        for _ in range(3):
            spots = [((x + pen.uniform(-3, 3)) * SCALE, (y + pen.uniform(-3, 3)) * SCALE) for x, y in stroke]
            draw.line(spots, fill=255, width=pen.randint(6, 9) * SCALE, joint="curve")
    for row, line in enumerate([] if language else LINES):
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
    name = f"novice_note_{language}" if language else "novice_note"
    picture.save(TEXTURES / f"{name}.png")
    print(name, picture.size, picture.mode)


if __name__ == "__main__":
    for tongue in ["", *TRANSLATED]:
        main(tongue)
