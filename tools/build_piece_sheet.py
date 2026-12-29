"""Builds assets/pieces_sprite_sheet.png from the black pieces in tools/piece_art.webp.

The drawn art has smudges that show up when the game recolors it for the white
pieces, so every piece is repainted with exactly four tones.

To add a piece, put its black version in the art, add its box to PIECES, and run:
    pip install pillow numpy scipy
    python3 tools/build_piece_sheet.py
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "tools/piece_art.webp"
SHEET = ROOT / "assets/pieces_sprite_sheet.png"
TEXTURES = ROOT / "frontend/pieces/textures"

# Name: (left, top, right, bottom) in the art. The order is the order in the sheet.
PIECES = {
    "king": (486, 28, 720, 454),
    "queen": (1240, 110, 1547, 447),
    "berserker": (486, 503, 721, 834),
    "bishop": (502, 861, 704, 1218),
    "knight": (1259, 899, 1495, 1217),
    "rook": (484, 1282, 717, 1602),
    "pawn": (1300, 1664, 1485, 1940),
    "berolina": (521, 1651, 684, 1941),
    "jester": (1237, 490, 1541, 834),
    "wall": (1252, 1264, 1524, 1602),
}

# Outline, shading, body, highlight. white_piece.tres has its gradient stops at their brightnesses.
TONES = np.array([(8, 12, 37), (32, 34, 73), (59, 65, 115), (97, 104, 159)], float)
LEVELS = TONES.mean(1)
# Brightnesses that separate the tones in the art
SPLITS = [(LEVELS[0] + LEVELS[1]) / 2, (LEVELS[1] + LEVELS[2]) / 2 + 3, (LEVELS[2] + LEVELS[3]) / 2]
# The wall was drawn with lighter shading than the rest
SPLIT_OVERRIDES = {"wall": [SPLITS[0], SPLITS[1] + 3, SPLITS[2]]}

COLUMNS = 5
CELL = (340, 460)
BOTTOM_MARGIN = 16
PADDING = 2
# All textures are padded to this height so the pieces stand on the same line
TEXTURE_HEIGHT = 440
# The particles use the top left pixel of the sheet
PARTICLE_COLOR = (249, 245, 239, 255)
PARTICLE_SWATCH = (0, 0, 24, 24)


def find_tones(brightness, alpha, splits):
    """Returns the index of the tone each pixel belongs to."""
    smooth = ndimage.median_filter(brightness, 3)
    guess = np.digitize(smooth, splits)
    guess[alpha < 200] = 0

    # Blending between two tones looks like a thin line of the tones in between,
    # so a tone only counts where it covers a real area
    tones = np.full(guess.shape, -1)
    for i in range(len(TONES)):
        mask = guess == i
        core = ndimage.binary_erosion(mask, np.ones((3, 3)), border_value=1 if i == 0 else 0)
        labels, count = ndimage.label(core)
        if count:
            sizes = ndimage.sum(core, labels, range(1, count + 1))
            core = np.isin(labels, 1 + np.flatnonzero(sizes >= (25 if i else 1)))
        nearby = ndimage.binary_dilation(core, np.ones((3, 3))) & mask
        tones[ndimage.binary_propagation(core, mask=nearby)] = i

    # The rest get the closest tone in brightness that's within 3px
    distances = np.array([
        ndimage.distance_transform_edt(tones != i) if (tones == i).any() else np.full(guess.shape, 1e9)
        for i in range(len(TONES))
    ])
    cost = np.abs(smooth - LEVELS[:, None, None]) + np.where(distances <= 2.9, 0, 1000 + distances * 50)
    unknown = tones < 0
    tones[unknown] = cost.argmin(0)[unknown]
    return tones


def paint(brightness, tones):
    """Fills each tone with its color, keeping the art's own antialiasing along the edges."""
    levels, distances = [], []
    for i in range(len(TONES)):
        mask = tones == i
        # How bright this tone is drawn nearby, since it varies across the art
        inside = ndimage.binary_erosion(mask, np.ones((3, 3))).astype(float)
        weight = ndimage.gaussian_filter(inside, 3)
        level = ndimage.gaussian_filter(inside * brightness, 3) / np.maximum(weight, 1e-6)
        levels.append(np.where(weight > 1e-3, level, LEVELS[i]))
        distances.append(ndimage.distance_transform_edt(~mask) if mask.any() else np.full(mask.shape, 1e9))
    levels, distances = np.array(levels), np.array(distances)

    np.put_along_axis(distances, tones[None], np.inf, 0)
    neighbors = distances.argmin(0)
    own = np.take_along_axis(levels, tones[None], 0)[0]
    other = np.take_along_axis(levels, neighbors[None], 0)[0]
    contrast = np.where(np.abs(other - own) < 8, np.inf, other - own)
    blend = (brightness - own) / contrast
    # Drops the smudges, which are much fainter than the blending
    blend = np.clip((blend - 0.1) / 0.8, 0, 1)
    blend[distances.min(0) > 2.3] = 0
    return TONES[tones] + (TONES[neighbors] - TONES[tones]) * blend[..., None]


def clean(sprite, splits):
    rgb, alpha = sprite[..., :3], sprite[..., 3]
    brightness = np.where(alpha > 200, rgb.mean(-1), LEVELS[0])
    painted = paint(brightness, find_tones(brightness, alpha, splits))

    gold = ndimage.binary_opening((rgb[..., 0] > rgb[..., 2] + 30) & (alpha > 128), iterations=2)
    gold = ndimage.gaussian_filter(gold.astype(float), 0.65)[..., None]
    painted = painted * (1 - gold) + rgb * gold

    cleaned = np.concatenate([painted, alpha[..., None]], -1)
    cleaned[alpha < 4] = 0
    return Image.fromarray(cleaned.round().clip(0, 255).astype("uint8"))


def write_texture(name, x, y, width, height):
    path = TEXTURES / f"{name}.tres"
    if path.exists():
        header = path.read_text().split("\n", 1)[0]
        sheet = re.search(r"^\[ext_resource .+\]$", path.read_text(), re.M)[0]
    else:
        header = '[gd_resource type="AtlasTexture" format=3]'
        sheet = '[ext_resource type="Texture2D" path="res://assets/pieces_sprite_sheet.png" id="1_sheet"]'
    top = TEXTURE_HEIGHT - height
    path.write_text(
        f'{header}\n\n{sheet}\n\n[resource]\natlas = ExtResource("1_sheet")\n'
        f"region = Rect2({x}, {y}, {width}, {height})\nmargin = Rect2(0, {top}, 0, {top})\n"
    )


def main():
    art = np.array(Image.open(ART).convert("RGBA")).astype(float)
    rows = -(-len(PIECES) // COLUMNS)
    sheet = Image.new("RGBA", (CELL[0] * COLUMNS, CELL[1] * rows))
    for i, (name, (left, top, right, bottom)) in enumerate(PIECES.items()):
        sprite = art[top - PADDING : bottom + PADDING, left - PADDING : right + PADDING]
        cleaned = clean(sprite, SPLIT_OVERRIDES.get(name, SPLITS))
        width, height = cleaned.size
        x = i % COLUMNS * CELL[0] + (CELL[0] - width) // 2
        y = i // COLUMNS * CELL[1] + CELL[1] - BOTTOM_MARGIN - height
        sheet.paste(cleaned, (x, y))
        write_texture(name, x, y, width, height)
    sheet.paste(PARTICLE_COLOR, PARTICLE_SWATCH)
    sheet.save(SHEET, optimize=True)


if __name__ == "__main__":
    main()
