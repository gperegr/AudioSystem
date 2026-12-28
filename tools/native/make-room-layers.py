#!/usr/bin/env python3
"""Separates what is seen through the windows from the painted rooms.

Writes, next to each room picture, <room>-outside.webp (the view without mullions, so that it can move
behind them) and <room>-glass.png (where there is glass). Pane positions come from assets/rooms/scenes.js.

Usage: python3 tools/native/make-room-layers.py <native/assets/rooms>
"""
import re, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

WIDTH, HEIGHT, MARGIN = 2304, 720, 48


def pane_groups():
    source = (Path(__file__).parents[2] / "assets/rooms/scenes.js").read_text()
    numbers = lambda text: [[int(n) for n in pair.split(",")] for pair in re.findall(r"\[(\d+(?:,\d+)+)\]", text)]
    rows = numbers(re.search(r"loftRows=(.*?);", source).group(1))
    scene = lambda name: re.search(name + r":\{image.*?panes:\[(.*?)\n        \]", source, re.S).group(1)
    groups = {name: [numbers(line) for line in scene(name).strip().splitlines()] for name in ("studio", "listening", "loft")}
    groups["loft"] = [[[l, t, r, b] for l, r in columns for t, b in rows] for columns in groups["loft"]]
    return groups


def fill(values, known, axis):
    """Continues the view behind the frames: each side is mirrored into the gap and they cross-fade."""
    values = np.moveaxis(values, axis, 0)
    known = np.moveaxis(known, axis, 0)
    result = values.copy()
    length = len(values)
    for i in range(values.shape[1]):
        at = np.nonzero(known[:, i])[0]
        if not len(at):
            continue
        place = np.arange(length)
        after = at[np.minimum(np.searchsorted(at, place), len(at) - 1)]
        before = at[np.maximum(np.searchsorted(at, place, "right") - 1, 0)]
        share = np.clip((place - before) / np.maximum(after - before, 1), 0, 1)
        share = np.where(place < at[0], 1.0, np.where(place > at[-1], 0.0, share))[:, None]
        left = values[np.clip(2 * before - place, 0, length - 1), i]
        right = values[np.clip(2 * after - place, 0, length - 1), i]
        result[:, i] = np.where(known[:, i][:, None], values[:, i], left * (1 - share) + right * share)
    return np.moveaxis(result, 0, axis)


def main(folder):
    for room, groups in pane_groups().items():
        picture = np.asarray(Image.open(folder / f"{room}-wide.webp").convert("RGB")).astype(np.float32)
        glass = Image.new("L", (WIDTH, HEIGHT))
        draw = ImageDraw.Draw(glass)
        outside = np.tile(picture[60:300].mean((0, 1)), (HEIGHT, WIDTH, 1)).astype(np.float32)
        for panes in groups:
            for left, top, right, bottom in panes:
                draw.rectangle([left, top, right - 1, bottom - 1], fill=255)
            boxes = np.array(panes)
            left, top = np.maximum(boxes[:, :2].min(0) - MARGIN, 0)
            right, bottom = np.minimum(boxes[:, 2:].max(0) + MARGIN, [WIDTH, HEIGHT])
            known = np.zeros((bottom - top, right - left), bool)
            for l, t, r, b in panes: # Two pixels in from the frame, free of its shadow.
                known[t + 2 - top:b - 2 - top, l + 2 - left:r - 2 - left] = True
            part = fill(picture[top:bottom, left:right], known, 1)
            outside[top:bottom, left:right] = fill(part, np.repeat(known.any(1)[:, None], right - left, 1), 0)
        Image.fromarray(outside.round().astype(np.uint8)).save(folder / f"{room}-outside.webp", quality=92)
        glass.filter(ImageFilter.GaussianBlur(0.6)).save(folder / f"{room}-glass.png")
        print(room, [len(group) for group in groups])


main(Path(sys.argv[1]))
