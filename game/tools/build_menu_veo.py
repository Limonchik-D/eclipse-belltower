"""Главное меню: кадры поворота головы Звонаря из ролика Veo.

Запуск из корня репозитория: python game/tools/build_menu_veo.py
Нужны ffmpeg в PATH, Pillow и numpy. Ролик лежит вне Git: assets_raw/menu/menu_veo.mp4.

В ролике голова идёт слева направо, но замирает по краям и подолгу смотрит прямо. Кадры берутся через равные доли
поворота, а не времени: тогда голова идёт за курсором ровно. Кадр «прямо» стоит точно посередине ряда.
"""
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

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
    around = part.filter(ImageFilter.MedianFilter(15))
    tone, dark = np.asarray(part), np.asarray(around)
    frame.paste(Image.fromarray(np.where(dark < 14, np.minimum(tone, dark), tone)), VOID[:2])
    return frame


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
        for name, number in zip(names, picked):
            ink(clean_void(frames[number - 1])).save(OUT / name, optimize=True)
    write_sprite_frames(names)
    print(f"Готово: {len(names)} кадров {SIZE[0]}x{SIZE[1]} L8, кадры ролика {picked}")


if __name__ == "__main__":
    main()
