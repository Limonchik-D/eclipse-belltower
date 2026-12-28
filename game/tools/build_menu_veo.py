"""Главное меню: кадры поворота головы Звонаря из ролика Veo.

Запуск из корня репозитория: python game/tools/build_menu_veo.py
Нужны ffmpeg в PATH, Pillow и numpy. Ролик лежит вне Git: assets_raw/menu/menu_veo.mp4.

В ролике голова идёт слева направо, но замирает по краям и подолгу смотрит прямо. Кадры берутся через равные доли
поворота, а не времени: тогда голова идёт за курсором ровно. Кадр «прямо» стоит точно посередине ряда.
Дождь ролика стирается: на стоящем кадре он замер бы в воздухе. Живой дождь рисует menu_rain.gdshader.
"""
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
VIDEO = ROOT / "assets_raw/menu/menu_veo.mp4"
OUT = ROOT / "game/assets/ui/menu"

SIZE = (1280, 720)
# Кадры ролика, с единицы: голова до упора влево, прямо, до упора вправо
LEFT, FRONT, RIGHT = 28, 126, 234
# Кадров на каждую сторону, всего вдвое больше и ещё один
SIDE = 15
# Голова и капюшон в кадре: по этому месту меряется поворот
HEAD = (500, 130, 790, 370)
# Чернота под капюшоном: ролик роняет туда искру, а лица у Звонаря нет
VOID = (570, 250, 712, 352)
# Небо в проёмах: большая арка и две щели по бокам. Только здесь стирается дождь, штриховка камня остаётся
SKY = [
    [(418, 720), (418, 290), (430, 236), (452, 184), (486, 132), (530, 88), (584, 58), (636, 40), (690, 58), (742, 88), (786, 130), (822, 182),
     (846, 236), (860, 290), (860, 720)],
    [(206, 720), (206, 230), (232, 150), (232, 720)],
    [(1048, 720), (1048, 150), (1076, 230), (1076, 720)],
]
# Струя уже этого, пикселей, ярче неба на столько и не короче. По обе стороны от неё одно и то же небо: тон от и до, разница краёв
STREAK, STREAK_TONE, STREAK_LENGTH = 9, 7, 7
SKY_TONE, SKY_STEP = (8.0, 62.0), 12
# И через несколько кадров её на этом месте уже нет, а звено цепи и кайма капюшона остаются
SOONER_LATER = (-5, -4, -3, -2, 2, 3, 4, 5)
# Столько ровного неба должно быть вокруг струи: на сутане его нет. Половина стороны окна и доля
OPEN_REACH, OPEN_SHARE = 13, 0.42
# Цепь фонаря качается: крайние места её верха и низа по X, высота низа и половина ширины звена. Ниже — сам фонарь: верх купола и правый край
CHAIN_TOP, CHAIN_FOOT, CHAIN_END, CHAIN_HALF, LANTERN_TOP, LANTERN_EDGE = (424, 480), (400, 484), 335, 14, 384, 512
# Маска неба: где за Звонарём видно ночь, там шейдер льёт живой дождь. Все кадры лежат на одном листе, в ряд по столько
MATTE_SIZE, MATTE_COLUMNS = (320, 180), 6
# Откуда небо растекается по кадру: верх арки, оба её бока и щели
MATTE_SEEDS = [(637, 80), (520, 150), (750, 150), (846, 330), (512, 250), (218, 300), (1062, 300)]
# Ворот сутаны: тёмные складки под капюшоном тоном не отличить от неба, но неба тут не бывает ни на одном кадре
COLLAR = (548, 296, 735, 720)
# Тон ролика, который станет чёрной тушью и белой бумагой, и крутизна между ними
BLACK, WHITE, CONTRAST = 20.0, 205.0, 0.55


def read_frames(folder: Path) -> list[Image.Image]:
    subprocess.run(["ffmpeg", "-v", "error", "-i", str(VIDEO), "-vf", f"scale={SIZE[0]}:{SIZE[1]}:flags=lanczos,format=gray",
                    str(folder / "%04d.png")], check=True)
    return [Image.open(path).convert("L") for path in sorted(folder.glob("*.png"))]


def turn_path(frames: list[Image.Image]) -> np.ndarray:
    """Пройденный головой путь к каждому кадру. Медиана по соседям убирает дождь, вычет — дрожь стоящей головы."""
    small = np.stack([np.asarray(frame.crop(HEAD).resize((145, 120), Image.Resampling.BOX), dtype=np.float32) for frame in frames])
    calm = np.stack([np.median(small[max(0, i - 3):i + 4], axis=0) for i in range(len(small))])
    moved = np.abs(np.diff(calm, axis=0)).mean(axis=(1, 2))
    moved = np.maximum(moved - np.percentile(moved, 15), 0.0)
    return np.concatenate([[0.0], np.cumsum(moved)])


def pick(path: np.ndarray, first: int, last: int, count: int) -> list[int]:
    """count + 1 номер от first до last через равные доли поворота."""
    marks = np.linspace(path[first - 1], path[last - 1], count + 1)
    return [first + int(np.abs(path[first - 1:last] - mark).argmin()) for mark in marks]


def clean_void(frame: Image.Image) -> Image.Image:
    """Гасит искру: светлое пятнышко, вокруг которого сплошная чернота."""
    part = frame.crop(VOID)
    around = part.filter(ImageFilter.MedianFilter(31))
    tone, dark = np.asarray(part), np.asarray(around)
    frame.paste(Image.fromarray(np.where(dark < 14, np.minimum(tone, dark), tone)), VOID[:2])
    return frame


def spread(tone: np.ndarray, size: int, pick_tone: np.ufunc) -> np.ndarray:
    """Самый тёмный или самый светлый сосед в строке, не дальше size // 2."""
    out = tone.copy()
    for shift in range(1, size // 2 + 1):
        out[:, shift:] = pick_tone(out[:, shift:], tone[:, :-shift])
        out[:, :-shift] = pick_tone(out[:, :-shift], tone[:, shift:])
    return out


def sky_mask() -> np.ndarray:
    mask = Image.new("L", SIZE, 0)
    for outline in SKY:
        ImageDraw.Draw(mask).polygon(outline, fill=255)
    return np.asarray(mask) > 0


def lantern_mask(thin: np.ndarray) -> np.ndarray:
    """Где в этом кадре висит цепь с фонарём. Цепь — прямая, на которой больше всего узкого и светлого."""
    rows = np.arange(CHAIN_END)
    sums = np.cumsum(np.pad(thin[:CHAIN_END].astype(np.int32), ((0, 0), (1, 0))), axis=1)
    best, line = -1, rows
    for top in range(*CHAIN_TOP, 2):
        for foot in range(*CHAIN_FOOT, 2):
            xs = np.round(top + (foot - top) * rows / CHAIN_END).astype(int)
            score = (sums[rows, xs + 9] - sums[rows, xs - 9]).sum()
            if score > best:
                best, line = score, xs
    mask = np.zeros(thin.shape, dtype=bool)
    mask[:CHAIN_END] = np.abs(np.arange(thin.shape[1])[None, :] - line[:, None]) < CHAIN_HALF
    mask[CHAIN_END:LANTERN_TOP, :line[-1] + CHAIN_HALF * 2] = True
    mask[LANTERN_TOP:, :LANTERN_EDGE] = True
    return mask


def clean_rain(frames: list[Image.Image], number: int, sky: np.ndarray) -> Image.Image:
    """Стирает струи на кадре number: узкое, светлое, мимолётное, и вокруг открытое небо."""
    tone = np.asarray(frames[number - 1]).astype(np.int16)
    calm = spread(spread(tone, STREAK, np.minimum), STREAK, np.maximum)
    around = [frames[min(max(number - 1 + shift, 0), len(frames) - 1)] for shift in SOONER_LATER]
    usual = np.median(np.stack([np.asarray(frame) for frame in around]), axis=0)
    side = STREAK // 2 + 1
    before, after = np.roll(calm, side, axis=1), np.roll(calm, -side, axis=1)
    low, high = np.minimum(before, after), np.maximum(before, after)
    streak = (tone - calm > STREAK_TONE) & (tone - usual > STREAK_TONE) & (low > SKY_TONE[0]) & (high < SKY_TONE[1]) & (high - low < SKY_STEP)
    smooth = (usual > SKY_TONE[0]) & (usual < SKY_TONE[1]) & (np.abs(np.gradient(usual, axis=1)) < 3.0) & (np.abs(np.gradient(usual, axis=0)) < 3.0)
    share = np.asarray(Image.fromarray(np.uint8(smooth) * 255).filter(ImageFilter.BoxBlur(OPEN_REACH)), dtype=np.float32) / 255.0
    open_sky = sky & (share > OPEN_SHARE) & ~lantern_mask(tone - calm > 25)
    # Короткие крошки — рисунок ткани, а не дождь: остаётся только то, что тянется по вертикали
    tall = np.asarray(Image.fromarray(np.uint8(streak & open_sky) * 255).filter(ImageFilter.MaxFilter(3))) > 0
    long = np.lib.stride_tricks.sliding_window_view(np.pad(tall, ((STREAK_LENGTH - 1, STREAK_LENGTH - 1), (0, 0))), STREAK_LENGTH, axis=0).all(axis=-1)
    keep = np.lib.stride_tricks.sliding_window_view(long, STREAK_LENGTH, axis=0).any(axis=-1)
    wide = np.asarray(Image.fromarray(np.uint8(keep & tall) * 255).filter(ImageFilter.MaxFilter(3))) > 0
    return Image.fromarray(np.uint8(np.where(wide & open_sky & (calm < SKY_TONE[1]), calm, tone)))


def sky_matte(frame: Image.Image, sky: np.ndarray) -> Image.Image:
    """Небо растекается от MATTE_SEEDS до светлой каймы сутаны. Чернота под капюшоном за каймой, туда оно не доходит."""
    half = (SIZE[0] // 2, SIZE[1] // 2)
    calm = np.asarray(frame.filter(ImageFilter.MedianFilter(3)))
    is_open = (calm > SKY_TONE[0]) & (calm < SKY_TONE[1]) & sky
    is_open[COLLAR[1]:COLLAR[3], COLLAR[0]:COLLAR[2]] = False
    is_open = np.asarray(Image.fromarray(np.uint8(is_open) * 255).filter(ImageFilter.MinFilter(3)).resize(half, Image.Resampling.BOX)) > 250
    seen = np.zeros_like(is_open)
    for x, y in MATTE_SEEDS:
        seen[y // 2 - 4:y // 2 + 5, x // 2 - 4:x // 2 + 5] = True
    seen &= is_open
    count = 0
    while count != (count := int(seen.sum())):
        for _ in range(8):
            grown = seen.copy()
            grown[1:] |= seen[:-1]
            grown[:-1] |= seen[1:]
            grown[:, 1:] |= seen[:, :-1]
            grown[:, :-1] |= seen[:, 1:]
            seen = grown & is_open
    matte = Image.fromarray(np.uint8(seen) * 255).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(3))
    return matte.resize(MATTE_SIZE, Image.Resampling.BOX)


def ink(frame: Image.Image) -> Image.Image:
    """Серый рисунок в тушь: глубокая чернота, чистая бумага, полутон только на штрихе."""
    tone = np.asarray(frame.filter(ImageFilter.UnsharpMask(1.2, 90, 2)), dtype=np.float32)
    tone = np.clip((tone - BLACK) / (WHITE - BLACK), 0.0, 1.0)
    curve = tone * tone * (3.0 - 2.0 * tone)
    return Image.fromarray(np.uint8(np.round((tone + (curve - tone) * CONTRAST) * 255.0)))


def write_sprite_frames(names: list[str]) -> None:
    lines = ['[gd_resource type="SpriteFrames" format=3]', ""]
    lines += [f'[ext_resource type="Texture2D" path="res://assets/ui/menu/{name}" id="{i}"]' for i, name in enumerate(names, 1)]
    cells = ", ".join('{\n"duration": 1.0,\n"texture": ExtResource("%d")\n}' % i for i in range(1, len(names) + 1))
    lines += ["", "[resource]", "animations = [{", f'"frames": [{cells}],', '"loop": false,', '"name": &"default",', '"speed": 1.0', "}]", ""]
    (OUT / "menu_veo.tres").write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main() -> None:
    with tempfile.TemporaryDirectory() as folder:
        frames = read_frames(Path(folder))
        path = turn_path(frames)
        # Кадр FRONT замыкает левую половину и открывает правую
        picked = pick(path, LEFT, FRONT, SIDE) + pick(path, FRONT, RIGHT, SIDE)[1:]
        names = [f"menu_veo_{i:02d}.png" for i in range(1, len(picked) + 1)]
        sky = sky_mask()
        rows = -(-len(names) // MATTE_COLUMNS)
        mattes = Image.new("L", (MATTE_SIZE[0] * MATTE_COLUMNS, MATTE_SIZE[1] * rows), 0)
        for i, (name, number) in enumerate(zip(names, picked)):
            clean = clean_void(clean_rain(frames, number, sky))
            mattes.paste(sky_matte(clean, sky), (i % MATTE_COLUMNS * MATTE_SIZE[0], i // MATTE_COLUMNS * MATTE_SIZE[1]))
            ink(clean).save(OUT / name, optimize=True)
        mattes.save(OUT / "menu_sky_matte.png", optimize=True)
    write_sprite_frames(names)
    print(f"Готово: {len(names)} кадров {SIZE[0]}x{SIZE[1]} L8, кадры ролика {picked}")


if __name__ == "__main__":
    main()
