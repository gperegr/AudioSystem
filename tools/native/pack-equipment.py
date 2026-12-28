#!/usr/bin/env python3
"""Packs the frames of export-equipment.cjs into one WebP atlas and one JSON file per device.

Every control position was captured as a full picture. Comparing it with the resting picture gives the
exact areas that the control changes, so knobs, switches, labels and lights all keep their real look.

Usage: python3 tools/native/pack-equipment.py <export-dir> <native/assets/equipment>
"""
import json, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image

CELL, WIDTH, ALIGN = 8, 2048, 16  # Aligned pictures stay comparable when the engine shrinks the atlas.


def regions(mask):
    """Bounding boxes of connected changed cells, merged when they touch."""
    h, w = mask.shape
    grid = np.zeros(((h + CELL - 1) // CELL, (w + CELL - 1) // CELL), bool)
    ys, xs = np.nonzero(mask)
    grid[ys // CELL, xs // CELL] = True
    seen, boxes = np.zeros_like(grid), []
    for y, x in zip(*np.nonzero(grid)):
        if seen[y, x]:
            continue
        stack, seen[y, x] = [(y, x)], True
        top, left, bottom, right = y, x, y, x
        while stack:
            cy, cx = stack.pop()
            top, bottom, left, right = min(top, cy), max(bottom, cy), min(left, cx), max(right, cx)
            for ny in range(max(0, cy - 2), min(grid.shape[0], cy + 3)):
                for nx in range(max(0, cx - 2), min(grid.shape[1], cx + 3)):
                    if grid[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        boxes.append([left * CELL, top * CELL, min(w, (right + 1) * CELL), min(h, (bottom + 1) * CELL)])
    merged = True
    while merged:
        merged = False
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                if a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]:
                    boxes[i] = [min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3])]
                    del boxes[j]
                    merged = True
                    break
            if merged:
                break
    return boxes


def pack(job):
    source, target = job
    device = json.loads((source / 'device.json').read_text())
    load = lambda name: np.asarray(Image.open(source / f'{name}.png').convert('RGBA'))
    bases = {'on': load('on')}
    if (source / 'off.png').exists():
        bases['off'] = load('off')
    alpha = np.maximum.reduce([base[..., 3] for base in bases.values()])
    ys, xs = np.nonzero(alpha > 2)
    crop = [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]
    pictures, cache = [], {}

    def store(pixels):
        key = (pixels.shape, pixels.tobytes())
        if key not in cache:
            cache[key] = len(pictures)
            pictures.append(pixels)
        return cache[key]

    body = {name: store(base[crop[1]:crop[3], crop[0]:crop[2]]) for name, base in bases.items()}
    groups = {}
    for frame in device['frames']:
        groups.setdefault((frame['power'], frame['path']), []).append(frame)
    layers = []
    for (power, path), frames in groups.items():
        base, images = bases[power].astype(np.int16), {}
        mask = np.zeros(base.shape[:2], bool)
        for frame in frames:
            images[frame['file']] = pixels = load(frame['file'])
            mask |= np.abs(pixels.astype(np.int16) - base).max(axis=2) > 6
        for box in regions(mask):
            l, t, r, b = box
            values = [[frame['value'], store(images[frame['file']][t:b, l:r])] for frame in frames]
            if len({index for _, index in values}) > 1:
                layers.append({'power': power, 'path': path, 'rect': [(l / device['scale']) - device['margin'], (t / device['scale']) - device['margin']], 'frames': values})
    # Shelf packing, tallest first.
    order = sorted(range(len(pictures)), key=lambda i: -pictures[i].shape[0])
    width = max(WIDTH, max(p.shape[1] for p in pictures) + 2)
    places, x, y, shelf = {}, 0, 0, 0
    for i in order:
        h, w = pictures[i].shape[:2]
        if x + w + 2 > width:
            x, y, shelf = 0, -(-(y + shelf + 2) // ALIGN) * ALIGN, 0
        places[i] = [x, y, w, h]
        x, shelf = -(-(x + w + 2) // ALIGN) * ALIGN, max(shelf, h)
    atlas = np.zeros((y + shelf, max(p[0] + p[2] for p in places.values()), 4), np.uint8)
    for i, (px, py, w, h) in places.items():
        atlas[py:py + h, px:px + w] = pictures[i]
    Image.fromarray(atlas).save(target / f"{device['type']}.webp", quality=92, method=4, exact=False)
    result = {key: device[key] for key in ('type', 'size', 'initial', 'ports', 'audio', 'controls', 'needles', 'texts', 'leds', 'pair', 'parts')}
    result.update(scale=device['scale'], body=body, layers=layers, atlas=[places[i] for i in range(len(pictures))],
                  origin=[crop[0] / device['scale'] - device['margin'], crop[1] / device['scale'] - device['margin']])
    (target / f"{device['type']}.json").write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':')))
    return device['type'], atlas.shape


if __name__ == '__main__':
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    jobs = [(path.parent, target) for path in sorted(source.glob('*/device.json'))]
    with ProcessPoolExecutor(3) as pool:
        for name, shape in pool.map(pack, jobs):
            print(name, shape)
