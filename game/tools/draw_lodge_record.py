"""Картинка карточки «Запись сторожа» (Акт V): пыльный лист из тетради сторожки, строки пером.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow. Запуск: python game/tools/draw_lodge_record.py
Буквы — те же штрихи, что у царапин в draw_door_scratches.py, но тоньше и с наклоном.
"""
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from draw_door_scratches import GLYPHS, TEXTURES
from draw_novice_note import SCALE, SIZE, field

LINES = ["АРКУ ЗАПЕР", "НАМЕРТВО.", "КЛЮЧ СБРОСИЛ", "В КОЛОДЕЦ.", "", "НИКТО", "НЕ ВЫЙДЕТ."]
# Букв, которых не было на двери
LETTERS = GLYPHS | {
    "Ю": [[(0.02, 0), (0.02, 1)], [(0.02, 0.5), (0.36, 0.5)], [(0.68, 0.02), (0.38, 0.28), (0.38, 0.74), (0.68, 0.99), (0.99, 0.72), (0.99, 0.26), (0.68, 0.02)]],
    "Ц": [[(0.04, 0), (0.04, 0.95), (0.84, 0.95), (0.84, 0)], [(0.84, 0.95), (1.02, 0.95), (1.00, 1.18)]],
}


def sheet_outline(pen):
    """Лист из тетради: у корешка край ровный, наружный обтрёпан."""
    corners = [(96, 92), (858, 78), (880, 1206), (108, 1214)]
    points = []
    for side, ((x0, y0), (x1, y1)) in enumerate(zip(corners, corners[1:] + corners[:1])):
        rough = 2 if side == 3 else 6
        for k in range(30):
            t = k / 30
            points.append((x0 + (x1 - x0) * t + pen.uniform(-rough, rough), y0 + (y1 - y0) * t + pen.uniform(-rough, rough)))
    return points


def main():
    pen, rng = random.Random(31), np.random.default_rng(31)
    ys, xs = np.mgrid[0:SIZE[1], 0:SIZE[0]].astype(np.float32)
    # Столешница: тёмный дуб с длинными волокнами
    grain = np.sin(xs * 0.19 + 5.0 * field(rng, 4)) > 0.90
    page = np.where(grain & (field(rng, 30) > 0.42), 78.0, 9.0)
    outline = sheet_outline(pen)
    mask = Image.new("L", SIZE, 0)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    inside = np.asarray(mask) > 127
    # Бумага: пыль, пятна сырости с тёмной кромкой, тень у корешка штрихом
    paper = 222 + 26 * (field(rng, 70) - 0.5)
    damp = field(rng, 4)
    paper = np.where(damp > 0.68, paper - 26, paper)
    paper = np.where(np.abs(damp - 0.68) < 0.006, 150.0, paper)
    paper = np.where((xs < 190 + 60 * (field(rng, 7) - 0.5)) & ((xs + ys * 1.3) % 11 < 3.2), 116.0, paper)
    page = np.where(inside, paper, page)
    picture = Image.fromarray(np.clip(page, 0, 255).astype(np.uint8))
    rule = ImageDraw.Draw(picture)
    for row in range(len(LINES)):
        y = 312 + row * 138
        rule.line([(186, y + pen.uniform(-2, 2)), (836, y - 5 + pen.uniform(-2, 2))], fill=172, width=2)
    # Перо: тонкие нажимистые штрихи, чернила местами выцвели
    ink = Image.new("L", (SIZE[0] * SCALE, SIZE[1] * SCALE), 0)
    draw = ImageDraw.Draw(ink)
    for row, line in enumerate(LINES):
        width, gap = 36, 52
        x = 200 + pen.uniform(-4, 6)
        for n, letter in enumerate(line):
            y = 218 + row * 138 - n * 0.5 + pen.uniform(-3, 3)
            for stroke in LETTERS[letter] if letter != " " else []:
                spots = [((x + u * width + (1.0 - v) * 15 + pen.uniform(-2, 2)) * SCALE, (y + v * 86 + pen.uniform(-2, 2)) * SCALE) for u, v in stroke]
                draw.line(spots, fill=255, width=pen.randint(5, 8) * SCALE, joint="curve")
                draw.line([(a + 2 * SCALE, b + SCALE) for a, b in spots], fill=255, width=4 * SCALE, joint="curve")
            x += gap
    pressed = np.asarray(ink.resize(SIZE, Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.7)), dtype=np.float32) / 255.0
    page = np.asarray(picture, dtype=np.float32)
    page = np.where(inside & (pressed * (0.70 + 0.5 * field(rng, 50)) > 0.40), 18.0, page)
    picture = Image.fromarray(np.clip(page, 0, 255).astype(np.uint8))
    ImageDraw.Draw(picture).line(outline + outline[:1], fill=0, width=6)
    picture.save(TEXTURES / "lodge_record.png")
    print("RECORD", picture.size, picture.mode)


if __name__ == "__main__":
    main()
