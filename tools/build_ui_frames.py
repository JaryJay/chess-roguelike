"""Draws the buttons, panels and switches in assets/ui/frames, and the replay
icons in assets/ui/replay.

They are nine-patch textures with cut corners and an inlaid line, like the
diamonds on the board tiles.

    pip install pillow
    python3 tools/build_ui_frames.py
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets/ui/frames"
SCALE = 8  # Drawn larger, then shrunk to smooth the edges
SIZE = 96
LINE_WIDTH = 3.5

PANEL = "#23274a"
BUTTON = "#363c69"
BUTTON_LIT = "#4a518a"
LINE = "#cdbfbd"
CREAM = "#f9f2ec"
ROSE = "#ba8b93"
GOLD = "#eebc84"


def scaled(points):
    return [(x * SCALE, y * SCALE) for x, y in points]


def cut_corners(inset, cut):
    """A square with its corners cut off"""
    # Keeps the diagonal edges parallel at every inset
    cut -= inset * 0.586
    a, b = inset, SIZE - inset
    mask = Image.new("L", (SIZE * SCALE, SIZE * SCALE))
    points = [(a + cut, a), (b - cut, a), (b, a + cut), (b, b - cut), (b - cut, b), (a + cut, b), (a, b - cut), (a, a + cut)]
    ImageDraw.Draw(mask).polygon(scaled(points), fill=255)
    return mask


def paint(image, mask, color):
    layer = Image.new("RGBA", image.size, color)
    layer.putalpha(mask)
    image.alpha_composite(layer)


def save(image, name, opacity=1.0):
    image = image.resize((image.width // SCALE, image.height // SCALE), Image.LANCZOS)
    image.putalpha(image.getchannel("A").point(lambda a: int(a * opacity)))
    image.save(OUT / f"{name}.png", optimize=True)


def frame(name, fill, line, cut=14, inset=5, line_width=LINE_WIDTH, diamond=0, opacity=1.0):
    image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE))
    if fill:
        paint(image, cut_corners(0, cut), fill)
    paint(image, ImageChops.subtract(cut_corners(inset, cut), cut_corners(inset + line_width, cut)), line)
    if diamond:
        draw = ImageDraw.Draw(image)
        near = cut / 2 + inset * 0.707
        for x in (near, SIZE - near):
            for y in (near, SIZE - near):
                # The larger one leaves a gap between the line and the diamond
                for size, color in ((diamond + 3, fill), (diamond, GOLD)):
                    draw.polygon(scaled([(x, y - size), (x + size, y), (x, y + size), (x - size, y)]), fill=color)
    save(image, name, opacity)


def bubble_tail():
    image = Image.new("RGBA", (48 * SCALE, 28 * SCALE))
    ImageDraw.Draw(image).polygon(scaled([(6, 28), (24, 4), (42, 28)]), fill=CREAM)
    save(image, "bubble_tail")


def switch(name, outline, track, knob, knob_x):
    image = Image.new("RGBA", (72 * SCALE, 40 * SCALE))
    draw = ImageDraw.Draw(image)
    for inset, color in ((0, outline), (4, track)):
        box = [inset * SCALE, inset * SCALE, (72 - inset) * SCALE - 1, (40 - inset) * SCALE - 1]
        draw.rounded_rectangle(box, (20 - inset) * SCALE, fill=color)
    draw.ellipse(scaled([(knob_x - 12, 8), (knob_x + 12, 32)]), fill=knob)
    save(image, name)


def replay_arrow(name, bar, flip):
    image = Image.new("RGBA", (64 * SCALE, 64 * SCALE))
    draw = ImageDraw.Draw(image)
    left = 10 if bar else 18
    draw.polygon(scaled([(left, 10), (left + 34, 32), (left, 54)]), fill=CREAM)
    if bar:
        draw.rectangle(scaled([(46, 10), (54, 54)]), fill=CREAM)
    if flip:
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    save(image, f"../replay/{name}")


def share_icon():
    """Three dots joined by two lines"""
    image = Image.new("RGBA", (64 * SCALE, 64 * SCALE))
    draw = ImageDraw.Draw(image)
    left, top, bottom = (16, 32), (47, 14), (47, 50)
    for dot in (top, bottom):
        draw.line(scaled([left, dot]), fill=CREAM, width=6 * SCALE)
    for x, y in (left, top, bottom):
        draw.ellipse(scaled([(x - 10, y - 10), (x + 10, y + 10)]), fill=CREAM)
    save(image, "../replay/share")


OUT.mkdir(exist_ok=True)
(OUT.parent / "replay").mkdir(exist_ok=True)
frame("panel", PANEL, LINE, cut=20, inset=8, diamond=6)
frame("portrait", PANEL, LINE, cut=20, diamond=5)
frame("nameplate", BUTTON, LINE)
frame("bubble", CREAM, ROSE, cut=20, inset=7)
frame("button", BUTTON, LINE)
frame("button_pressed", BUTTON_LIT, "#ffffff")
frame("button_selected", BUTTON_LIT, GOLD, line_width=5)
frame("button_disabled", "#2c3052", "#7d7f98", opacity=0.6)
frame("button_focus", None, GOLD, line_width=5)
frame("primary", CREAM, ROSE)
frame("primary_pressed", "#e6d6d0", "#8d5f69")
bubble_tail()
switch("switch_on", PANEL, "#48a093", CREAM, 52)
switch("switch_off", "#7d7f98", "#22264a", "#8c90b4", 20)
replay_arrow("first", bar=True, flip=True)
replay_arrow("back", bar=False, flip=True)
replay_arrow("forward", bar=False, flip=False)
replay_arrow("last", bar=True, flip=False)
share_icon()
