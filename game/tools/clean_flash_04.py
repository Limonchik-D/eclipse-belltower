"""Кадр-вспышка ранения: из assets_raw/textures/flash_04_wound_crimson.jpeg в PNG без паразитного цвета.

Офлайн-инструмент, в рантайм не входит: python game/tools/clean_flash_04.py
JPEG размазывает цвет. Здесь каждый пиксель либо строго серый (R == G == B), либо тёмно-алый (высокий R, G == B).
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets_raw/textures/flash_04_wound_crimson.jpeg"
OUT = ROOT / "game/assets/textures/flash_04_wound_crimson.png"
SIZE = (1920, 1080)
CHROMA = 46            # насколько красный выше остальных, чтобы пиксель считался кровью
SHADE = 0.07           # доля зелёного и синего в крови
PEAK = 168             # самая светлая кровь

image = Image.open(SOURCE).convert("RGB").resize(SIZE, Image.LANCZOS)
rgb = np.asarray(image).astype(np.float32)
chroma = rgb[..., 0] - rgb[..., 1:].max(axis=-1)
mask = Image.fromarray(((chroma > CHROMA) * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(3))
blood = np.asarray(mask) > 127
grey = np.asarray(image.convert("L")).astype(np.float32)
# Кайма JPEG вокруг крови: розовое без маски ушло бы в серую дымку, там оставляем тушь
grey = np.where(~blood & (chroma > CHROMA * 0.4), grey * 0.35, grey)
red = np.clip(rgb[..., 0] / 255.0, 0.35, 1.0) * PEAK
out = np.repeat(grey[..., None], 3, axis=2)
out[blood] = np.stack([red, red * SHADE, red * SHADE], axis=-1)[blood]
out = np.clip(np.round(out), 0, 255).astype(np.uint8)
Image.fromarray(out).save(OUT, optimize=True)
grey_ok = (out[..., 0] == out[..., 1]) & (out[..., 1] == out[..., 2])
print("FLASH_04", out.shape, "алых %.2f%%" % (100.0 * (~grey_ok).mean()), "G==B везде:", bool((out[..., 1] == out[..., 2]).all()))
