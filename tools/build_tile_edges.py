"""Draws what sets the board apart from the background:

- assets/tile_ledges.png, the front faces of tiles with nothing below them
- assets/tile_aura.png, the glow behind every tile, which shows around the edges

    pip install pillow
    python3 tools/build_tile_edges.py
"""
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets"
WIDTH = 140  # Same as a tile in tile_sprite_sheet.png
HEIGHT = 36
GAP = 12
LIP = 5

# Lip, top and bottom of the face
LIGHT = ("#e6dcd6", "#a3969f", "#6f6680")
DARK = ("#4d5488", "#1c1f3b", "#0e1022")
AURA = "#8f9cf0"


def ledge(lip, top, bottom):
    image = Image.new("RGBA", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(image)
    top, bottom = ImageColor.getrgb(top), ImageColor.getrgb(bottom)
    for y in range(HEIGHT):
        t = y / (HEIGHT - 1)
        draw.line([(0, y), (WIDTH, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    draw.rectangle([0, 0, WIDTH, LIP - 1], fill=lip)
    return image


sheet = Image.new("RGBA", (WIDTH, HEIGHT * 2 + GAP))
sheet.paste(ledge(*LIGHT), (0, 0))
sheet.paste(ledge(*DARK), (0, HEIGHT + GAP))
sheet.save(OUT / "tile_ledges.png")

# Twice as wide as a tile
mask = Image.new("L", (256, 256))
ImageDraw.Draw(mask).rounded_rectangle([56, 56, 199, 199], 16, fill=255)
aura = Image.new("RGBA", mask.size, AURA)
aura.putalpha(mask.filter(ImageFilter.GaussianBlur(17)))
aura.save(OUT / "tile_aura.png")
