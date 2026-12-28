"""Выцарапанные надписи: дверь лестницы, улика «Стража» на Северной эмпоре, плита у фонаря, эпитафии колумбария и статуи, табличка у портала Башни, клеймо каменщика на крыше. Белые царапины на чёрном, маска для manga_scratches.gdshader.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и Pillow. Запуск: python game/tools/draw_door_scratches.py
Русская надпись — «name.png», остальные языки рядом: «name_en.png», «name_zh_CN.png», «name_ja.png». Клеймо каменщика не переводится.
У двери левая половина картинки ложится на левую створку, правая — на правую.
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from letter_strokes import LANGUAGES, line_of

TEXTURES = Path(__file__).resolve().parents[1] / "assets" / "textures"
SUPERSAMPLE = 2

# Буквы из прямых штрихов: гвоздём по дубу дугу не провести. Координаты 0..1, y вниз
GLYPHS = {
    "А": [[(0, 1), (0.5, 0), (1, 1)], [(0.2, 0.64), (0.82, 0.62)]],
    "В": [[(0, 0), (0, 1)], [(0, 0), (0.75, 0.1), (0.78, 0.38), (0, 0.48)], [(0, 0.48), (0.95, 0.6), (0.92, 0.9), (0, 1)]],
    "Г": [[(0, 1), (0, 0), (0.9, 0)]],
    "Д": [[(0.18, 0.82), (0.5, 0), (0.84, 0.82)], [(-0.05, 1.08), (-0.02, 0.82), (1.05, 0.82), (1.06, 1.08)]],
    # Широкое Д с ножками: мелкую надпись читают издалека, острое Д там похоже на А
    "д": [[(0.1, 0.76), (0.3, 0), (0.82, 0), (0.84, 0.76)], [(-0.1, 1.12), (-0.08, 0.76), (1.06, 0.76), (1.08, 1.12)]],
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
    "Б": [[(0.88, 0), (0, 0), (0, 1), (0.9, 0.93), (0.9, 0.56), (0, 0.48)]],
    "Х": [[(0, 0), (1, 1)], [(0.96, 0), (0.02, 1)]],
    "Ш": [[(0, 0), (0, 1), (1, 1), (1, 0)], [(0.5, 0.05), (0.5, 1)]],
    "-": [[(0.05, 0.52), (0.95, 0.48)]],
    "Ь": [[(0, 0), (0, 1), (0.85, 0.9), (0.88, 0.6), (0, 0.5)]],
    "Ч": [[(0, 0), (0.06, 0.48), (0.9, 0.44)], [(0.92, 0), (0.92, 1)]],
    ".": [[(0.05, 0.95), (0.13, 1.02)]],
    # Латиница клейма каменщика: резец по камню, поэтому с засечками
    "D": [[(0, 0), (0, 1)], [(-0.1, 0), (0.55, 0.02), (0.95, 0.3), (0.95, 0.7), (0.55, 0.98), (-0.1, 1)]],
    "M": [[(-0.02, 1), (0.08, 0), (0.5, 0.7), (0.92, 0), (1.02, 1)], [(-0.12, 1), (0.1, 1)], [(0.9, 1), (1.14, 1)]],
    "X": [[(0, 0), (1, 1)], [(0.96, 0), (0.02, 1)]],
    "V": [[(0, 0), (0.5, 1), (1, 0)]],
    "I": [[(0.5, 0), (0.5, 1)], [(0.3, 0), (0.7, 0)], [(0.3, 1), (0.7, 1)]],
    "·": [[(0.0, 0.5), (0.2, 0.44)], [(0.02, 0.56), (0.2, 0.5)]],
}

# Клеймо: гербовый щит, в нём молот каменщика и зубило крест-накрест. Точки — в пикселях картинки
MASON_MARK = [
    [(194, 60), (574, 60), (574, 300), (520, 420), (384, 540), (248, 420), (194, 300), (194, 60)],
    [(222, 88), (546, 88), (546, 296), (498, 402), (384, 502), (270, 402), (222, 296), (222, 88)],
    # Рукоять и боёк молота
    [(292, 424), (450, 196)], [(306, 434), (464, 206)],
    [(394, 134), (520, 222), (490, 266), (364, 178), (394, 134)],
    # Зубило
    [(476, 424), (330, 214)], [(462, 434), (316, 224)], [(302, 200), (344, 188), (322, 232), (302, 200)], [(484, 412), (456, 440)],
]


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


def engrave(name, seed, panel, panels, tops, letter, step, narrow, nail, light, picture=()):
    """panels — столбцы строк, каждый на своей части картинки размером panel. letter — ширина и высота буквы, nail и light — толщина борозд, picture — рисунок под буквами."""
    random.seed(seed)
    width, height = letter
    image = Image.new("L", (panel[0] * len(panels) * SUPERSAMPLE, panel[1] * SUPERSAMPLE), 0)
    draw = ImageDraw.Draw(image)
    wobble = height / 168
    for number, lines in enumerate(panels):
        for text, top in zip(lines, tops):
            # Пробел и знаки препинания уже букв
            steps = [narrow if char in " .,·" else step for char in text]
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
    for stroke in picture:
        scratch(draw, [(x * SUPERSAMPLE, y * SUPERSAMPLE) for x, y in stroke], nail * SUPERSAMPLE)
    save(image, name)


def save(image, name):
    image = image.filter(ImageFilter.GaussianBlur(1.0)).resize((image.width // SUPERSAMPLE, image.height // SUPERSAMPLE), Image.LANCZOS)
    image.save(TEXTURES / f"{name}.png", optimize=True)
    print(name, image.size)


def engrave_translated(name, language, seed, panel, panels, height, nail, light):
    """То же самое на другом языке. Штрихи берутся из шрифта, строки стоят по центру и ровно делят высоту панели."""
    random.seed(seed)
    image = Image.new("L", (panel[0] * len(panels) * SUPERSAMPLE, panel[1] * SUPERSAMPLE), 0)
    draw = ImageDraw.Draw(image)
    gap = 0.10 if language == "en" else 0.05
    for number, texts in enumerate(panels):
        lines = [line_of(text, language, gap) for text in texts]
        size = min([height, panel[1] * 0.80 / len(texts)] + [panel[0] * 0.92 / width for _, width in lines])
        pitch = panel[1] / len(texts)
        for row, (letters, width) in enumerate(lines):
            left = number * panel[0] + (panel[0] - width * size) / 2
            top = pitch * (row + 0.5) - size / 2
            wobble = size / 168
            for strokes in letters:
                dx, dy = random.uniform(-6, 6) * wobble, random.uniform(-8, 8) * wobble
                slant = random.uniform(-0.05, 0.05)
                for stroke in strokes:
                    points = [((left + dx + (x + slant * (1 - y)) * size) * SUPERSAMPLE, (top + dy + y * size) * SUPERSAMPLE) for x, y in stroke]
                    scratch(draw, points, nail * SUPERSAMPLE)
                    ox, oy = random.uniform(-5, 5) * wobble * SUPERSAMPLE, random.uniform(-4, 4) * wobble * SUPERSAMPLE
                    scratch(draw, [(x + ox, y + oy) for x, y in points], light * SUPERSAMPLE)
    save(image, f"{name}_{language}")


# Надписи на остальных языках: панель, высота буквы, толщина борозд и строки. Слова — те же, что в translations.csv
TRANSLATED = {
    "stair_door_scratches": ((704, 512), 176, (17, 4), {
        "en": [["HIDE", "THE FIRE."], ["HE COMES", "TO LIGHT"]], "zh_CN": [["掩住", "火光。"], ["他循光", "而来"]], "ja": [["火を", "隠せ。"], ["奴は光に", "寄る"]]}),
    "clue_guard_scratches": ((1024, 560), 108, (9, 3), {
        "en": [["THE GUARD LOOKS", "WHERE THE LAST", "UNBROKEN ONE", "WAS REACHING."]], "zh_CN": [["守卫所望之处，", "正是最后一个", "不屈之人", "伸手的方向。"]],
        "ja": [["番人が見つめるのは、", "最後まで折れなかった者が", "手を伸ばした先。"]]}),
    "crypt_plinth_scratches": ((1024, 704), 160, (13, 4), {
        "en": [["DON'T WAIT", "TO BE CALLED.", "WALK OUT", "YOURSELF."]], "zh_CN": [["别等人来唤。", "自己走出去。"]], "ja": [["呼ばれるのを", "待つな。", "自分で出ていけ。"]]}),
    "crypt_epitaph_scratches": ((768, 1152), 116, (10, 3), {
        "en": [["HE WALKS ABOVE", "AGAIN. THE GRATE", "SHOOK - WE BLEW", "OUT THE FLAME.", "BROTHER MATHIS", "WAS TOO SLOW."]],
        "zh_CN": [["他又在上面", "走动。铁栅", "一颤，我们", "吹灭了火。", "马蒂斯兄弟", "没来得及。"]],
        "ja": [["上をまた", "歩いている。", "格子が震え、", "火を吹き", "消した。", "修道士", "マティスは", "間に合わ", "なかった。"]]}),
    "statue_epitaph_scratches": ((1024, 640), 150, (12, 4), {
        "en": [["SHE WAS THE LAST", "TO CLOSE", "HER EYES"]], "zh_CN": [["她最后一个", "闭上双眼"]], "ja": [["最後に", "目を閉じた"]]}),
    "tower_plaque_scratches": ((1024, 736), 156, (13, 4), {
        "en": [["THREE LEVERS", "EARLIEST", "TO LATEST"]], "zh_CN": [["三根拉杆", "从最早", "到最晚"]], "ja": [["三つのレバー", "早い年から", "遅い年へ"]]}),
}


if __name__ == "__main__":
    # Буквы узкие: надпись должна уместиться слева от фонаря игрока
    engrave("stair_door_scratches", 11, (704, 512), [["ЗАКРОЙ", "ОГОНЬ."], ["ОН ИДЁТ", "НА СВЕТ"]], (66, 292), (66, 168), 94, 50, 21, 5)
    engrave("clue_guard_scratches", 5, (1024, 560), [["СТРАЖ СМОТРИТ", "ТУДА ЖЕ, КУДА", "ТЯНУЛСЯ ПОСЛЕДНИЙ", "НЕСЛОМЛЕННЫЙ."]], (40, 168, 296, 424), (38, 92), 58, 34, 10, 3)
    engrave("crypt_plinth_scratches", 21, (1024, 704), [["НЕ ЖдИ,", "ПОКА ПОЗОВУТ.", "ВЫХОдИ САМ."]], (52, 276, 500), (47, 150), 80, 42, 14, 4)
    engrave("crypt_epitaph_scratches", 33, (768, 1152), [["СВЕРХУ СНОВА", "ХОдИТ. РЕШЁТКА", "ЗАдРОЖАЛА -", "МЫ ЗАдУЛИ", "ОГОНЬ. БРАТ", "МАТИС", "НЕ УСПЕЛ."]], (40, 200, 360, 520, 680, 840, 1000), (33, 108), 56, 30, 10, 3)
    engrave("statue_epitaph_scratches", 48, (1024, 640), [["ОНА ЗАКРЫЛА", "ГЛАЗА", "ПОСЛЕдНЕЙ"]], (44, 244, 444), (52, 142), 82, 44, 13, 4)
    engrave("tower_plaque_scratches", 57, (1024, 736), [["ТРИ РЫЧАГА", "ОТ РАННЕГО", "К ПОЗдНЕМУ"]], (56, 288, 520), (62, 152), 92, 46, 14, 4)
    engrave("mason_mark_scratches", 26, (768, 768), [["D.M. · MMXXVI"]], (610,), (46, 104), 66, 32, 11, 3, MASON_MARK)
    for title, (size, tall, (deep, faint), texts) in TRANSLATED.items():
        for tongue in LANGUAGES:
            engrave_translated(title, tongue, 70, size, texts[tongue], tall, deep, faint)
