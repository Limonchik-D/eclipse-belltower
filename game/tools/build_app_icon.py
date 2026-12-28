"""Иконка игры: из картинки режиссёра assets_raw/ui/app_icon_src.jpeg в app_icon.png и app_icon.ico.

Офлайн-инструмент, в рантайм не входит. Нужен Pillow: python game/tools/build_app_icon.py
Картинка не перерисовывается: только монохром, уменьшение и лёгкая резкость.
"""
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets_raw/ui/app_icon_src.jpeg"
OUT = ROOT / "game/assets/ui"
SIZES = (16, 32, 48, 64, 128, 256)
# На мелких слоях уголки рамки сливаются в шум: кадр подрезан, фонарь и корона крупнее
SMALL = (16, 32)
SMALL_CROP = 0.08


def layer(source: Image.Image, size: int) -> Image.Image:
    if size in SMALL:
        edge = round(source.width * SMALL_CROP)
        source = source.crop((edge, edge, source.width - edge, source.height - edge))
    return source.resize((size, size), Image.Resampling.LANCZOS).filter(ImageFilter.UnsharpMask(radius=0.6, percent=60, threshold=2))


if __name__ == "__main__":
    grey = Image.open(SOURCE).convert("L")
    layers = [layer(grey, size) for size in SIZES]
    layers[-1].save(OUT / "app_icon.png")
    colour = [image.convert("RGBA") for image in layers]
    colour[-1].save(OUT / "app_icon.ico", sizes=[(size, size) for size in SIZES], append_images=colour[:-1])
    print("app_icon.png, app_icon.ico:", ", ".join(str(size) for size in SIZES))
