"""Builds assets/relic_sprite_sheet.png from tools/relic_art.webp,
and a texture for each relic in frontend/relics/textures.

To add a relic, put it in the art, add a rough box around it to RELICS, and run:
    pip install pillow
    python3 tools/build_relic_sheet.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "tools/relic_art.webp"
SHEET = ROOT / "assets/relic_sprite_sheet.png"
TEXTURES = ROOT / "frontend/relics/textures"

# Name: (left, top, right, bottom) in the art. The order is the order in the sheet.
RELICS = {
    "pocket_watch": (60, 160, 520, 720),
    "crozier": (530, 160, 990, 720),
    "four_leaf_clover": (1000, 160, 1440, 720),
    "seven_league_boots": (1450, 160, 1960, 720),
    "laurel_wreath": (90, 800, 690, 1340),
    "janus_mask": (720, 800, 1280, 1340),
    "therapy_couch": (1290, 800, 1920, 1340),
}

COLUMNS = 4
CELL = 384
MARGIN = 8


def write_texture(name, x, y):
    (TEXTURES / f"{name}.tres").write_text(
        '[gd_resource type="AtlasTexture" format=3]\n\n'
        '[ext_resource type="Texture2D" path="res://assets/relic_sprite_sheet.png" id="1_sheet"]\n\n'
        f'[resource]\natlas = ExtResource("1_sheet")\nregion = Rect2({x}, {y}, {CELL}, {CELL})\n'
    )


def main():
    art = Image.open(ART).convert("RGBA")
    rows = -(-len(RELICS) // COLUMNS)
    sheet = Image.new("RGBA", (CELL * COLUMNS, CELL * rows))
    for i, (name, box) in enumerate(RELICS.items()):
        relic = art.crop(box)
        # Ignores nearly invisible specks around the art
        relic = relic.crop(relic.getchannel("A").point(lambda a: 255 if a > 16 else 0).getbbox())
        scale = (CELL - 2 * MARGIN) / max(relic.size)
        relic = relic.resize([round(side * scale) for side in relic.size], Image.LANCZOS)
        x = i % COLUMNS * CELL + (CELL - relic.width) // 2
        y = i // COLUMNS * CELL + (CELL - relic.height) // 2
        sheet.paste(relic, (x, y))
        write_texture(name, i % COLUMNS * CELL, i // COLUMNS * CELL)
    sheet.save(SHEET, optimize=True)


if __name__ == "__main__":
    main()
