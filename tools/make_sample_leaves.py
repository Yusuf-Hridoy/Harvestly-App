"""Draws the four sample leaf photos used by Leaf check.

Harvestly ships four pictures so that a tester always gets the same leaf
check result: a plain leaf, one with brown spots, a yellow one, and one
eaten by insects. They are drawn here rather than downloaded, so nothing in
the repository came from someone else's camera.

Run it from the repository root:

    python tools/make_sample_leaves.py

It needs Pillow (`python -m pip install Pillow`) and writes four 800 x 800
PNGs into assets/samples/. The colours below belong to this script alone;
the app's own colours all live in lib/app/app_colors.dart.
"""

import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

SIZE = 800
OUT = os.path.join("assets", "samples")

BACKGROUND = (20, 24, 18)
BACKGROUND_EDGE = (12, 15, 11)
STALK = (86, 102, 54)

GREEN_LIGHT = (124, 182, 84)
GREEN_DARK = (58, 108, 46)
VEIN = (176, 214, 140)

YELLOW_LIGHT = (214, 206, 92)
YELLOW_DARK = (158, 148, 58)
YELLOW_VEIN = (232, 226, 150)

SPOT_DARK = (96, 62, 32)
SPOT_RING = (150, 110, 56)


def leaf_outline(cx, cy, length, width):
    """The points of a leaf pointing up, base at the bottom.

    The half width follows a sine curve, so the leaf is widest in the
    middle and comes to a point at both ends.
    """
    right = []
    left = []
    steps = 160
    for step in range(steps + 1):
        t = step / steps
        y = cy + length / 2 - t * length
        half = width / 2 * math.sin(math.pi * t) ** 0.75
        right.append((cx + half, y))
        left.append((cx - half, y))
    return right + list(reversed(left))


def shade(draw, points, light, dark):
    """Fills the leaf, then darkens its left side a little."""
    draw.polygon(points, fill=light)
    half = len(points) // 2
    left_half = points[half:] + [points[0]]
    draw.polygon(left_half, fill=dark)


def veins(draw, cx, cy, length, width, colour):
    """One midrib and eight side veins."""
    top = cy - length / 2 + 24
    bottom = cy + length / 2 - 24
    draw.line([(cx, top), (cx, bottom)], fill=colour, width=7)

    for step in range(1, 9):
        t = step / 9
        y = bottom - t * (bottom - top)
        half = width / 2 * math.sin(math.pi * t) ** 0.75
        drop = 46 * (1 - t) + 16
        draw.line([(cx, y), (cx + half * 0.82, y - drop)], fill=colour, width=4)
        draw.line([(cx, y), (cx - half * 0.82, y - drop)], fill=colour, width=4)


def background(draw):
    draw.rectangle([0, 0, SIZE, SIZE], fill=BACKGROUND)
    # A darker edge, so the leaf sits in the middle of the picture.
    for inset in range(0, 90, 2):
        mix = inset / 90
        colour = tuple(
            int(BACKGROUND_EDGE[i] + (BACKGROUND[i] - BACKGROUND_EDGE[i]) * mix)
            for i in range(3)
        )
        draw.rectangle(
            [inset, inset, SIZE - inset, SIZE - inset], outline=colour, width=2
        )


def stalk(draw, cx, cy, length):
    draw.line(
        [(cx, cy + length / 2 - 10), (cx, cy + length / 2 + 90)],
        fill=STALK,
        width=14,
    )


def base_leaf(yellow=False):
    """A whole picture with one leaf on it, green or yellow."""
    image = Image.new("RGB", (SIZE, SIZE), BACKGROUND)
    draw = ImageDraw.Draw(image)
    background(draw)

    cx, cy = SIZE / 2, SIZE / 2 - 20
    length, width = 560, 320
    stalk(draw, cx, cy, length)

    points = leaf_outline(cx, cy, length, width)
    light = YELLOW_LIGHT if yellow else GREEN_LIGHT
    dark = YELLOW_DARK if yellow else GREEN_DARK
    shade(draw, points, light, dark)
    veins(draw, cx, cy, length, width, YELLOW_VEIN if yellow else VEIN)
    return image, draw, (cx, cy, length, width)


def inside_leaf(cx, cy, length, width, t, across):
    """A point on the leaf, `t` up it and `across` from its midrib."""
    y = cy + length / 2 - t * length
    half = width / 2 * math.sin(math.pi * t) ** 0.75
    return cx + across * half, y


def make_healthy():
    image, _, _ = base_leaf()
    return image


def make_spot():
    image, draw, (cx, cy, length, width) = base_leaf()
    random.seed(11)
    for _ in range(14):
        t = random.uniform(0.12, 0.82)
        across = random.uniform(-0.72, 0.72)
        x, y = inside_leaf(cx, cy, length, width, t, across)
        size = random.uniform(16, 34)
        draw.ellipse(
            [x - size, y - size * 0.86, x + size, y + size * 0.86],
            fill=SPOT_DARK,
            outline=SPOT_RING,
            width=5,
        )
    return image


def make_yellow():
    image, draw, (cx, cy, length, width) = base_leaf(yellow=True)
    random.seed(23)
    # A few greener patches left, so it reads as a leaf turning yellow.
    for _ in range(7):
        t = random.uniform(0.15, 0.8)
        across = random.uniform(-0.6, 0.6)
        x, y = inside_leaf(cx, cy, length, width, t, across)
        size = random.uniform(40, 80)
        draw.ellipse(
            [x - size, y - size * 0.7, x + size, y + size * 0.7],
            fill=(150, 170, 72),
        )
    veins(draw, cx, cy, length, width, YELLOW_VEIN)
    return image


def make_pests():
    image, draw, (cx, cy, length, width) = base_leaf()
    random.seed(37)
    # Holes are drawn in the background colour, so they look eaten through.
    for _ in range(11):
        t = random.uniform(0.15, 0.85)
        across = random.uniform(-0.75, 0.75)
        x, y = inside_leaf(cx, cy, length, width, t, across)
        size = random.uniform(22, 52)
        draw.ellipse(
            [x - size, y - size * 0.8, x + size, y + size * 0.8],
            fill=BACKGROUND,
            outline=(74, 96, 44),
            width=6,
        )
    # Two nibbled bites out of the edge.
    for t, across in ((0.62, 1.0), (0.3, -1.0)):
        x, y = inside_leaf(cx, cy, length, width, t, across)
        draw.ellipse([x - 58, y - 48, x + 58, y + 48], fill=BACKGROUND)
    return image


def main():
    os.makedirs(OUT, exist_ok=True)
    pictures = {
        "leaf_healthy.png": make_healthy,
        "leaf_spot.png": make_spot,
        "leaf_yellow.png": make_yellow,
        "leaf_pests.png": make_pests,
    }
    for name, make in pictures.items():
        image = make().filter(ImageFilter.SMOOTH)
        path = os.path.join(OUT, name)
        image.save(path, "PNG")
        print(f"wrote {path}")


if __name__ == "__main__":
    main()
