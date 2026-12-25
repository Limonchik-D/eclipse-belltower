"""Выцарапанные надписи: дверь лестницы и улика «Стража» на Северной эмпоре. Белые царапины на чёрном, маска для manga_scratches.gdshader.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow. Запуск: python game/tools/draw_door_scratches.py
У двери левая половина картинки ложится на левую створку, правая — на правую.
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

TEXTURES = Path(__file__).resolve().parents[1] / "assets" / "textures"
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
    "Ж": [[(0.5, 0), (0.5, 1)], [(0, 0.02), (0.5, 0.5), (0.98, 0)], [(-0.02, 1), (0.5, 0.5), (1.02, 1)]],
    "Л": [[(-0.02, 1), (0.42, 0), (0.95, 0), (0.95, 1)]],
    "М": [[(0, 1), (0.08, 0), (0.5, 0.62), (0.94, 0), (1, 1)]],
    "О": [[(0.45, 0), (0.02, 0.36), (0.12, 0.82), (0.52, 1), (0.94, 0.68), (0.88, 0.2), (0.42, 0)]],
    "Р": [[(0, 1), (0, 0), (0.88, 0.14), (0.84, 0.46), (0, 0.56)]],
    "С": [[(0.92, 0.14), (0.45, 0), (0.02, 0.38), (0.12, 0.84), (0.52, 1), (0.95, 0.86)]],
    "Т": [[(0, 0.02), (1, 0)], [(0.5, 0), (0.5, 1)]],
    "П": [[(0, 1), (0, 0), (0.95, 0), (0.95, 1)]],
    "У": [[(0, 0), (0.5, 0.56)], [(0.98, 0), (0.18, 1)]],
    "Ы": [[(0, 0), (0, 1), (0.52, 0.9), (0.54, 0.6), (0, 0.5)], [(0.98, 0), (0.98, 1)]],
    "Я": [[(0.92, 1), (0.92, 0), (0.12, 0.12), (0.14, 0.44), (0.92, 0.54)], [(0.5, 0.52), (0, 1)]],
    ",": [[(0.14, 0.92), (0.02, 1.2)]],
    "Ь": [[(0, 0), (0, 1), (0.85, 0.9), (0.88, 0.6), (0, 0.5)]],
    ".": [[(0.05, 0.95), (0.13, 1.02)]],
}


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


def engrave(name, seed, panel, panels, tops, letter, step, narrow, nail, light):
    """panels — столбцы строк, каждый на своей части картинки размером panel. letter — ширина и высота буквы, nail и light — толщина борозд."""
    random.seed(seed)
    width, height = letter
    image = Image.new("L", (panel[0] * len(panels) * SUPERSAMPLE, panel[1] * SUPERSAMPLE), 0)
    draw = ImageDraw.Draw(image)
    wobble = height / 168
    for number, lines in enumerate(panels):
        for text, top in zip(lines, tops):
            # Пробел и знаки препинания уже букв
            steps = [narrow if char in " .," else step for char in text]
            cursor = number * panel[0] + (panel[0] - sum(steps) + step - width) / 2
            for char, char_step in zip(text, steps):
                left, cursor = cursor, cursor + char_step
                if char == " ":
                    continue
                dx, dy = random.uniform(-7, 7) * wobble, random.uniform(-9, 9) * wobble
                slant, scale = random.uniform(-0.07, 0.07), random.uniform(0.93, 1.06)
                for stroke in GLYPHS[char]:
                    points = [((left + dx + (x + slant * (1 - y)) * width) * SUPERSAMPLE, (top + dy + y * height * scale) * SUPERSAMPLE) for x, y in stroke]
                    # Глубокая борозда и два лёгких прохода рядом
                    scratch(draw, points, nail * SUPERSAMPLE)
                    for _ in range(2):
                        ox, oy = random.uniform(-9, 9) * wobble * SUPERSAMPLE, random.uniform(-7, 7) * wobble * SUPERSAMPLE
                        scratch(draw, [(x + ox, y + oy) for x, y in points], light * SUPERSAMPLE)
    image = image.filter(ImageFilter.GaussianBlur(1.0)).resize((panel[0] * len(panels), panel[1]), Image.LANCZOS)
    image.save(TEXTURES / f"{name}.png", optimize=True)
    print(name, image.size)


# Буквы узкие: надпись должна уместиться слева от фонаря игрока
engrave("stair_door_scratches", 11, (704, 512), [["ЗАКРОЙ", "ОГОНЬ."], ["ОН ИДЁТ", "НА СВЕТ"]], (66, 292), (66, 168), 94, 50, 21, 5)
engrave("clue_guard_scratches", 5, (1024, 560), [["СТРАЖ СМОТРИТ", "ТУДА ЖЕ, КУДА", "ТЯНУЛСЯ ПОСЛЕДНИЙ", "НЕСЛОМЛЕННЫЙ."]], (40, 168, 296, 424), (38, 92), 58, 34, 10, 3)
