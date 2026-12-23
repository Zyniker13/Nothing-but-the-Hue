#!/usr/bin/env python3
"""Draws the app icon: a table of paint chips with all but one ruled out.

Needs Pillow. The colors are Ridgway's, read from the shared book.
"""
import json
import pathlib

from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
BOOK = ROOT / "Packages/ColorBook/Sources/ColorBook/Resources/ridgway-1912.json"
OUT = ROOT / "App/Assets.xcassets/AppIcon.appiconset"
CHIPS = [
    "jay-blue", "coral-red", "absinthe-green",
    "amber-yellow", "peacock-blue", "mummy-brown",
    "grass-green", "dahlia-purple", "apricot-orange",
]
KEPT = 4


def rgb(text):
    return tuple(int(text[i : i + 2], 16) for i in (1, 3, 5))


def draw(size):
    scale = 4 if size < 512 else 2
    n = size * scale
    table = (223, 223, 223)
    image = Image.new("RGB", (n, n), table)
    pen = ImageDraw.Draw(image)
    book = {e["id"]: e for e in json.loads(BOOK.read_text())["entries"]}
    colors = [rgb(book[name]["srgb"]) for name in CHIPS]
    pitch, side = n * 0.29, n * 0.23
    order = [i for i in range(9) if i != KEPT] + [KEPT]
    for i in order:
        x = n / 2 + (i % 3 - 1) * pitch
        y = n / 2 + (i // 3 - 1) * pitch
        half = side / 2 * (1.62 if i == KEPT else 1)
        frame = half * 0.16
        color = colors[i]
        if i == KEPT:
            shadow = Image.new("L", (n // 4, n // 4), 0)
            low = [v / 4 for v in (x - half, y - half + n * 0.012, x + half, y + half + n * 0.012)]
            ImageDraw.Draw(shadow).rectangle(low, fill=110)
            shadow = shadow.filter(ImageFilter.GaussianBlur(n / 4 * 0.014)).resize((n, n))
            image.paste((0, 0, 0), mask=shadow)
            pen.rectangle([x - half, y - half, x + half, y + half], fill="white")
        else:
            pen.rectangle([x - half, y - half, x + half, y + half], fill=(238, 238, 238))
            color = tuple(round(c * 0.38 + t * 0.62) for c, t in zip(color, table))
        pen.rectangle([x - half + frame, y - half + frame, x + half - frame, y + half - frame], fill=color)
    return image.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    draw(1024).save(OUT / "icon-1024.png")
    for size in sorted({s * k for s in (16, 32, 128, 256, 512) for k in (1, 2)}):
        draw(size).save(OUT / f"mac-{size}.png")
