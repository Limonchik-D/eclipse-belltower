"""Надпись на двери лестницы, выцарапанная гвоздём: белые царапины на чёрном, маска для manga_scratches.gdshader.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow. Запуск: python game/tools/draw_door_scratches.py
Левая половина картинки ложится на левую створку, правая — на правую.
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "assets" / "textures" / "stair_door_scratches.png"
LEAF = (704, 512)
LINES = [["ЗАКРОЙ", "ОГОНЬ."], ["ОН ИДЁТ", "НА СВЕТ"]]
LETTER_HEIGHT = 168
# Буквы узкие: надпись должна уместиться слева от фонаря игрока
LETTER_WIDTH = 66
LETTER_STEP = 94
# Пробел и точка уже буквы
NARROW_STEP = 50
LINE_TOPS = (66, 292)
SUPERSAMPLE = 2

# Буквы из прямых штрихов: гвоздём по дубу дугу не провести. Координаты 0..1, y вниз
GLYPHS = {
    "А": [[(0, 1), (0.5, 0), (1, 1)], [(0.2, 0.64), (0.82, 0.62)]],
    "В": [[(0, 0), (0, 1)], [(0, 0), (0.75, 0.1), (0.78, 0.38), (0, 0.48)], [(0, 0.48), (0.95, 0.6), (0.92, 0.9), (0, 1)]],
    "Г": [[(0, 1), (0, 0), (0.9, 0)]],
    "Д": [[(0.18, 0.82), (0.5, 0), (0.84, 0.82)], [(-0.05, 1.08), (-0.02, 0.82), (1.05, 0.82), (1.06, 1.08)]],
    "Е": [[(0.9, 0), (0, 0), (0, 1), (0.95, 1)], [(0, 0.5), (0.72, 0.48)]],
    "Ё": [[(0.9, 0), (0, 0), (0, 1), (0.95, 1)], [(0, 0.5), (0.72, 0.48)], [(0.2, -0.2), (0.27, -0.12)], [(0.62, -0.21), (0.69, -0.13)]],
    "З": [[(0.05, 0.12), (0.5, 0), (0.88, 0.2), (0.38, 0.47)], [(0.38, 0.47), (0.95, 0.68), (0.62, 1), (0, 0.9)]],
    "И": [[(0, 0), (0, 1), (0.95, 0), (0.95, 1)]],
    "Й": [[(0, 0), (0, 1), (0.95, 0), (0.95, 1)], [(0.28, -0.2), (0.48, -0.11), (0.7, -0.22)]],
    "К": [[(0, 0), (0, 1)], [(0.88, 0), (0.05, 0.52), (0.95, 1)]],
    "Н": [[(0, 0), (0, 1)], [(0.95, 0), (0.95, 1)], [(0, 0.5), (0.95, 0.47)]],
    "О": [[(0.45, 0), (0.02, 0.36), (0.12, 0.82), (0.52, 1), (0.94, 0.68), (0.88, 0.2), (0.42, 0)]],
    "Р": [[(0, 1), (0, 0), (0.88, 0.14), (0.84, 0.46), (0, 0.56)]],
    "С": [[(0.92, 0.14), (0.45, 0), (0.02, 0.38), (0.12, 0.84), (0.52, 1), (0.95, 0.86)]],
    "Т": [[(0, 0.02), (1, 0)], [(0.5, 0), (0.5, 1)]],
    "Ь": [[(0, 0), (0, 1), (0.85, 0.9), (0.88, 0.6), (0, 0.5)]],
    ".": [[(0.05, 0.95), (0.13, 1.02)]],
}

random.seed(11)


def scratch(draw, points, width):
    """Один проход гвоздя: рука дрожит, нажим к концу слабеет, линия вылетает за угол буквы."""
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        over = random.uniform(0.0, 0.05)
        x1, y1 = x1 + (x1 - x0) * over, y1 + (y1 - y0) * over
        steps = 14
        previous = None
        for i in range(steps + 1):
            t = i / steps
            x = x0 + (x1 - x0) * t + random.uniform(-1.6, 1.6)
            y = y0 + (y1 - y0) * t + random.uniform(-1.6, 1.6)
            if previous:
                w = max(2, round(width * (1.0 - 0.45 * t) * random.uniform(0.8, 1.15)))
                draw.line([previous, (x, y)], fill=255, width=w)
                draw.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
            previous = (x, y)


image = Image.new("L", (LEAF[0] * 2 * SUPERSAMPLE, LEAF[1] * SUPERSAMPLE), 0)
draw = ImageDraw.Draw(image)
for leaf, lines in enumerate(LINES):
    for text, top in zip(lines, LINE_TOPS):
        steps = [NARROW_STEP if char in " ." else LETTER_STEP for char in text]
        cursor = leaf * LEAF[0] + (LEAF[0] - sum(steps) + LETTER_STEP - LETTER_WIDTH) / 2
        for char, step in zip(text, steps):
            left, cursor = cursor, cursor + step
            if char == " ":
                continue
            dx, dy = random.uniform(-7, 7), random.uniform(-9, 9)
            slant, scale = random.uniform(-0.07, 0.07), random.uniform(0.93, 1.06)
            for stroke in GLYPHS[char]:
                points = [((left + dx + (x + slant * (1 - y)) * LETTER_WIDTH) * SUPERSAMPLE,
                           (top + dy + y * LETTER_HEIGHT * scale) * SUPERSAMPLE) for x, y in stroke]
                # Глубокая борозда и два лёгких прохода рядом
                scratch(draw, points, 21 * SUPERSAMPLE)
                for _ in range(2):
                    ox, oy = random.uniform(-9, 9) * SUPERSAMPLE, random.uniform(-7, 7) * SUPERSAMPLE
                    scratch(draw, [(x + ox, y + oy) for x, y in points], 5 * SUPERSAMPLE)
image = image.filter(ImageFilter.GaussianBlur(1.0)).resize((LEAF[0] * 2, LEAF[1]), Image.LANCZOS)
OUT.parent.mkdir(parents=True, exist_ok=True)
image.save(OUT, optimize=True)
print(OUT.name, image.size)
