#!/usr/bin/env python3
"""Packs the frames of export-equipment.cjs into one WebP atlas and one JSON file per device.

Every control position was captured as a full picture. Comparing it with the resting picture gives the
exact areas that the control changes, such as displays and lights. Knobs, keys and sockets come out of the
pictures and are modelled by the app; here they get their finish, and the lettering its type, size and ink.

Usage: python3 tools/native/pack-equipment.py <export-dir> <native/assets/equipment> [type ...]
"""
import json, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageFont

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


# Finish of the knobs, of the keys and switches, and colour of the lamps. The first match wins.
FINISHES = [
    (('receiver', 'preAurenne220', 'preClassic', 'benchMeterVintage'), ('aluminium', 'ivory', 'ffb347')),
    (('powerAurenne220', 'signalGeneratorVintage'), ('graphite', 'aluminium', 'ffb347')),
    (('powerAmp',), ('graphite', 'graphite', '6fd6ff')),
    (('streamIntegrated', 'signalGenerator', 'benchMeter'), ('graphite', 'graphite', '7dffb0')),
    (('integratedUtility',), ('bakelite', 'green', 'ffc766')),
    (('turntableLinear',), ('graphite', 'ivory', 'ffb347')),
    (('turntableVintage', 'turntableDirect', 'tapeDeck'), ('aluminium', 'aluminium', 'ffb347')),
    (('turntable', 'turntableAutomatic', 'turntableBelt'), ('aluminium', 'graphite', '7dffb0')),
    (('integratedSilver', 'rcaMatrixVintage', 'rcaSwitchVintage', 'speakerSwitchVintage'), ('brass', 'brass', 'ffb347')),
    (('headphoneAmp', 'spkActiveMonitor'), ('ivory', 'ivory', 'ffb347')),
    (('eqVintage', 'mixerVintage', 'powerVintage', 'crossoverVintage'), ('bakelite', 'bakelite', 'ffb347')),
    (('preControl', 'preReference'), ('aluminium', 'aluminium', '7fdcff')),
    (('prePrecision',), ('graphite', 'aluminium', '7dffb0')),
    (('cdPlayer', 'rcaSwitch'), ('graphite', 'aluminium', '9fe8ff')),
    (('integratedBlue', 'powerBias', 'powerValve'), ('graphite', 'graphite', '6fd6ff')),
    (('integratedCompact',), ('graphite', 'aluminium', '7dffb0')),
    (('',), ('graphite', 'graphite', '7dffb0')),
]
SOCKETS = {'rca-l': 'f2f2ee', 'rca-r': 'd8262b', 'rca': 'd8262b', 'p10': 'e8920c', 'p2': '1fa66a'}
# One type family for each kind of manufacturer; the app loads the same files.
FACES = {'Equipment Modern': 'Figtree-SemiBold', 'Equipment Studio': 'SairaSemiCondensed-SemiBold', 'Equipment Vintage': 'Jost-SemiBold'}
FONTS = Path(__file__).resolve().parents[2] / 'native/assets/fonts'
SPACING, SMALLEST = .055, 6.0
CONDENSED = ('receiver', 'preClassic', 'turntableBelt', 'integratedBlue', 'preReference', 'powerBias', 'powerValve', 'preAurenne220', 'powerAurenne220')
WORDS = {'aurenne220.bassTurn': ['200 Hz', '400 Hz'], 'aurenne220.trebleTurn': ['2.5 kHz', '5 kHz'], 'aurenne220.monitor': ['SOURCE', 'TAPE 1', 'TAPE 2']}


def dress(device):
    knobs, keys, lamp = next(finish for types, finish in FINISHES if types == ('',) or device['type'] in types)
    for item in device['hardware']:
        if item.get('icon') == 'usb' and item['control'] < 0:  # The browser only finds this control when it may use the microphone.
            if device['type'].startswith('audioInterface') and item['shape'] == 'key':
                item['control'] = len(device['controls'])
                device['controls'].append({'kind': 'cycle', 'path': 'playing', 'values': [False, True], 'label': 'Iniciar ou parar a captura do computador', 'rect': item['rect']})
        if item['shape'] == 'jack':
            item.update(finish='brass' if knobs in ('bakelite', 'brass', 'ivory') else 'aluminium', tint=SOCKETS[item.pop('socket')])
        else:
            # Power switches stay dark on every front.
            dark = item['shape'] == 'rocker'
            item.update(finish='graphite' if dark else knobs if item['shape'] == 'knob' else keys, tint=lamp)
            if item['shape'] == 'slide' and device['controls'][item['control']]['path'] != 'powered':
                item['finish'] = 'aluminium'  # Its position is all that shows the choice.


def text_width(face, text, size):
    font = FONT_CACHE.setdefault(face, None) or ImageFont.truetype(str(next(FONTS.glob(f'{face}.[ot]tf'))), 200)
    FONT_CACHE[face] = font
    return (font.getlength(text) / 200 + SPACING * (len(text) - 1)) * size


FONT_CACHE = {}


def luminance(rgb):
    linear = [(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in rgb]
    return .2126 * linear[0] + .7152 * linear[1] + .0722 * linear[2]


def ink_for(label, ground):
    """Dark ink on light fronts and light ink on dark ones; red keeps its meaning."""
    from colorsys import hls_to_rgb, rgb_to_hls
    numbers = [float(part) for part in label['color'].split('(')[1].rstrip(')').replace(',', ' ').replace('srgb', '').split()[:3]]
    own = [n if 'srgb' in label['color'] else n / 255 for n in numbers]
    hue, _, saturation = rgb_to_hls(*own)
    light = luminance(ground)
    if saturation > .6 and (hue < .05 or hue > .95):
        return (.62, .10, .08) if light > .18 else (1.0, .50, .46)
    if light > .18:
        ground_hue, _, ground_saturation = rgb_to_hls(*ground)
        return hls_to_rgb(ground_hue, .075, min(.45, ground_saturation))
    return (.70, .76, .79) if label['model'] else (.90, .925, .935)


def logo_box(device, picture):
    """Where the manufacturer's name is really painted inside its badge."""
    if not device.get('badge'):
        return None
    scale, margin = device['scale'], device['margin']
    x, y, w, h = device['badge']
    left, top = int((x - 4 + margin) * scale), int((y - 6 + margin) * scale)
    area = picture[top:int((y + h + 8 + margin) * scale), left:int((x + w + 60 + margin) * scale), :3].astype(np.int16)
    mask = np.abs(area - np.median(area, axis=1, keepdims=True)).max(axis=2) > 34
    mask[:, int((w + 8) * scale):] = False

    def widest(hits, gap):  # The largest run, apart from dividers and other artwork.
        runs, first = [], hits[0]
        for a, b in zip(hits, [*hits[1:], 10 ** 6]):
            if b - a > gap:
                runs.append((first, a))
                first = b
        return max(runs, key=lambda run: run[1] - run[0])
    columns = np.nonzero(mask.sum(axis=0) > 3)[0]
    if not len(columns):
        return [x, y, x + w, y + h]
    first, last = widest(columns, 6 * scale)
    rows = np.nonzero(mask[:, first:last + 1].sum(axis=1) > 3)[0]
    if not len(rows):
        return [x, y, x + w, y + h]
    high, low = widest(rows, scale)
    place = lambda pixel, start: (pixel + start) / scale - margin
    return [place(first, left), place(high, top), place(last, left), place(low, top)]


def letter(device, picture, caps=None):
    """Sets every label again: larger type where it fits, one family per manufacturer and enough contrast."""
    scale, margin = device['scale'], device['margin']
    width, height = device['size']
    pieces, row = [], lambda label: (round(label['rect'][1] / 3), label['size'], label['family'])
    first, caps = caps is None, caps or {}
    for label in device['labels']:
        x, y, w, h = label['rect']
        if label['lines'] > 1:  # Wrapped by the narrow box of the browser edition.
            words = label['text'].split(' · ')
            for i, word in enumerate(words):
                pieces.append({**label, 'text': word, 'rect': [x, y + h * i / len(words), w, h / len(words)], 'left': True})
        else:
            pieces.append(dict(label))
            if label['text'].startswith('OPEN REEL'):  # Clears the screw above it.
                pieces[-1].update(rect=[x + 10, y, w, h], left=True)
    solids = [item['rect'] for item in device['hardware']] + [port['rect'] for port in device['ports'] if port['type'] == 'wire']
    middle = lambda rect: rect[0] + rect[2] / 2
    # Pairs of sockets share the label centred between them.
    centres = [middle(rect) for rect in solids] + [(middle(a) + middle(b)) / 2 for a in solids for b in solids if a is not b and abs(a[1] - b[1]) < 2 and abs(middle(a) - middle(b)) < 60]
    result, small, fitted = [], [], {}
    marks = 5 if device['type'].startswith('audioInterface') else 1  # Room for the scale around the knobs.
    taken = [[x - 1, y - marks, x + w + 1, y + h + 1] for x, y, w, h in solids]
    logo = logo_box(device, picture)
    taken += [[l[0] - 1, l[1] - 1, l[0] + l[2] + 1, l[1] + l[3] + 1] for l in (led['rect'] for led in device['leds'] if led['key'] != 'level')]
    if logo:
        taken.append(logo)
        for piece in pieces:
            if piece['model']:  # Beside the name of the manufacturer instead of under it.
                piece['rect'] = [logo[2] + 6, logo[3] - 6.2, 1, 6]
    boxes = [[p['rect'][0], p['rect'][1], p['rect'][0] + p['rect'][2], p['rect'][1] + p['rect'][3]] for p in pieces]
    order = sorted(range(len(pieces)), key=lambda i: -pieces[i]['size'])
    for i in order:
        label = pieces[i]
        x, y, w, h = label['rect']
        face = 'SairaSemiCondensed-SemiBold' if device['type'] in CONDENSED else FACES.get(label['family'], 'Figtree-SemiBold')
        if '→' in label['text']:
            face = 'Inter-SemiBold'
        size = label['size']
        goal = 7.0 if label['model'] else 8.2 if size <= 6 else 8.8 if size <= 7 else 9.4 if size <= 8 else size * 1.06
        if face.startswith('Jost'):
            goal *= 1.04
        if device['type'].endswith('Aurenne220') or label['text'].startswith(('−20 −10', 'VU ·')):  # Already drawn at the size that fits.
            goal = size
        words = WORDS.get(label.get('path'), ['OFF', 'ON']) if label.get('path') else [label['text']]
        centre, align = x + w / 2, 'left' if label.get('left') or label['model'] else 'centre'
        if align == 'centre' and not label.get('path') and not device['type'].endswith('Aurenne220') and not (w < 90 and any(abs(centre - c) < 5 for c in centres)) and not (w < 60 and any(j != i and abs(centre - (boxes[j][0] + boxes[j][2]) / 2) < 3 for j in range(len(pieces)))):
            align = 'left' if centre < width * .4 else 'right' if centre > width * .6 else 'centre'
        others = taken + [boxes[j] for j in order if j != i and boxes[j]]
        best = None
        goal = min(goal, caps.get(row(label), goal))
        if device['type'] == 'preAurenne220' and not label['model']:  # Its panel was laid out with this face.
            span = max(text_width(face, word, goal) for word in words)
            best = [centre - span / 2, y + h / 2 - goal * .38, centre + span / 2, y + h / 2 + goal * .38]
        while best is None:
            span, tall = max(text_width(face, word, goal) for word in words), goal * .76
            left = x if align == 'left' else x + w - span if align == 'right' else centre - span / 2
            tries = [(left, y + h / 2 - tall / 2 + shift) for shift in (0, .8, -.8, 1.6, -1.6, 2.4, -2.4, 3.2, -3.2)]
            if label['model']:
                tries += [(logo[0] - 6 - span, logo[3] - tall), ((logo[0] + logo[2] - span) / 2, logo[3] + 2)]
            for left, top in tries:
                box = [left, top, left + span, top + tall]
                if left >= 3 and box[2] <= width - 3 and top >= 1 and box[3] <= height - 2 and not any(box[0] < o[2] + 2.4 and o[0] < box[2] + 2.4 and box[1] < o[3] + .5 and o[1] < box[3] + .5 for o in others):
                    best = box
                    break
            else:
                goal -= .2
                if goal < SMALLEST:
                    goal, best = max(SMALLEST, size), box
        fitted[row(label)] = min(goal, fitted.get(row(label), goal))
        if goal < SMALLEST and not label['model']:
            small.append((label['text'], round(goal, 1)))
        boxes[i] = best
        area = [int((v + margin) * scale) for v in best]
        ground = np.median(picture[max(0, area[1]):area[3], max(0, area[0]):area[2], :3].reshape(-1, 3), axis=0) / 255
        ink = ink_for(label, ground)
        a, b = sorted([luminance(ink), luminance(ground)], reverse=True)
        if (a + .05) / (b + .05) < 4.5:
            small.append((label['text'], 'contrast', round((a + .05) / (b + .05), 1)))
        result.append({**({'grille': label['grille']} if label.get('grille') else {}), **({'path': label['path'], 'words': words} if label.get('path') else {}), 'text': label['text'], 'at': [round((best[0] + best[2]) / 2 if label.get('path') else best[0], 2), round((best[1] + best[3]) / 2, 2)], 'size': round(goal, 2), 'face': face,
                       'ink': '%02x%02x%02x' % tuple(round(c * 255) for c in ink)})
    if first:  # Labels in one row share the size of the one with the least room.
        return letter(device, picture, fitted)
    if small:
        print(device['type'], 'check', small)
    return result


def top_of(device):
    """Height of the cabinet, when the app models what stands on it."""
    return device['cover']['hinge'][1] if device.get('cover') else {'powerValve': 184, 'streamIntegrated': 27, 'floorDiamond': 80, 'shelfTop': 70}.get(device['type'])


def chassis(device, picture):
    """Outline of the front panel and colour of its edges, for the sides of the cabinet that the app models."""
    kind, scale, margin = device['type'], device['scale'], device['margin']
    if device['size'][0] < 200 or kind.startswith(('furniture', 'cdCollection', 'hp', 'adapter', 'headphone')) and not kind.startswith('headphoneAmp') or 'Lamp' in kind or kind.startswith(('spk', 'floor', 'shelf', 'sub')):
        return None
    w, h = (int(v * scale) for v in device['size'])
    front = picture[margin * scale:margin * scale + h, margin * scale:margin * scale + w]
    solid = front[..., 3] > 250
    if top_of(device):  # Nothing over it belongs to the cabinet.
        solid[:int(top_of(device) * scale)] = False
    rows = np.nonzero(solid.mean(axis=1) > .8)[0]
    columns = np.nonzero(solid[rows.min():rows.max() + 1].mean(axis=0) > (.9 if device.get('cover') else .5))[0]
    top, bottom, left, right = rows.min(), rows.max() + 1, columns.min(), columns.max() + 1
    edge = np.concatenate([front[top + 6:bottom - 6, left + 4:left + 10, :3].reshape(-1, 3), front[top + 6:bottom - 6, right - 10:right - 4, :3].reshape(-1, 3), front[top + 4:top + 10, left + 6:right - 6, :3].reshape(-1, 3)])
    color = np.median(edge, axis=0) * .85
    result = {'rect': [round(float(v) / scale, 1) for v in (left, top, right - left, bottom - top)], 'color': '%02x%02x%02x' % tuple(int(c) for c in color)}
    result['boxes'] = outline(front[..., 3], [left, top, right, bottom], scale)
    return result


def outline(alpha, box, scale):
    """Boxes [x, y, width, height, corners] of a front, whose upper or lower part can be narrower. Corners go clockwise from the top left."""
    left, top, right, bottom = box
    solid = alpha > 235  # Shadows painted around the front are lighter.
    ends = [(np.nonzero(row)[0].min(), np.nonzero(row)[0].max() + 1) if row.any() else (left, right) for row in solid[top:bottom]]
    count = len(ends)

    def step(rows):
        """First row of the wider part, when it starts at once and not in a curve."""
        for i in range(8, count // 2):
            near, far = rows[i - 3], rows[i]
            if near[0] - far[0] > 5 * scale and far[1] - near[1] > 5 * scale and near[0] - rows[max(0, i - 8)][0] < 2:
                return i
        return 0

    above, below = step(ends), step(ends[::-1])
    wide = ends[count // 2]
    parts = [[wide[0], top + max(0, above - 2), wide[1], bottom - max(0, below - 2)] if above or below else [left, top, right, bottom]]
    if above:
        parts.append([ends[above // 2][0], top, ends[above // 2][1], top + above + 6])
    if below:
        parts.append([ends[-below // 2][0], bottom - below - 6, ends[-below // 2][1], bottom])
    result = []
    for l, t, r, b in parts:
        corners = []
        side = min(60 * scale, (b - t) // 2, (r - l) // 2)
        y, x = np.mgrid[:side, :side] + .5
        for flip_x, flip_y in ((0, 0), (1, 0), (1, 1), (0, 1)):
            window = solid[t:b, l:r]
            window = window[:, ::-1] if flip_x else window
            window = (window[::-1] if flip_y else window)[:side, :side]
            misses = [np.count_nonzero(((x > radius) | (y > radius) | (np.hypot(x - radius, y - radius) < radius)) != window) for radius in np.arange(0, side, .5)]
            corners.append(round(float(np.argmin(misses)) * .5 / scale, 1))
        if corners[0] > corners[3] + 1 and corners[0] >= 7:  # A thick edge painted under the front hides its lower corners.
            corners[2:] = corners[1::-1]
        result.append([round(float(v) / scale, 1) for v in (l, t, r - l, b - t)] + [corners])
    return result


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
            edges, (w, h) = [v / device['scale'] - device['margin'] for v in box], device['size']
            if edges[2] <= 0 or edges[3] <= 0 or edges[0] >= w or edges[1] >= h:
                continue  # Light around the device, which the app casts by itself.
            values = [[frame['value'], -1 if not np.any(np.abs(images[frame['file']][t:b, l:r].astype(np.int16) - base[t:b, l:r]) > 6) else store(images[frame['file']][t:b, l:r])] for frame in frames]
            if len({index for _, index in values}) > 1:
                layers.append({'power': power, 'path': path, 'rect': [(l / device['scale']) - device['margin'], (t / device['scale']) - device['margin']], 'frames': values})
    pieces = {piece['name']: {'rect': piece['rect'], 'frames': [store(load(name)) for name in piece['files']]} for piece in device.get('pieces', [])}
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
    dress(device)
    lettering = letter(device, bases['on'])
    result = {key: device[key] for key in ('type', 'size', 'initial', 'ports', 'audio', 'controls', 'needles', 'texts', 'leds', 'pair', 'parts', 'hardware')}
    result.update(lettering=lettering, scale=device['scale'], body=body, layers=layers, atlas=[places[i] for i in range(len(pictures))],
                  origin=[crop[0] / device['scale'] - device['margin'], crop[1] / device['scale'] - device['margin']])
    if pieces:
        result['pieces'] = pieces
    for key in ('mechanism', 'cover', 'areas'):
        if device.get(key):
            result[key] = device[key]
    if side := chassis(device, bases['on']):
        result['chassis'] = side
    if top_of(device):
        result['top'] = top_of(device)
    (target / f"{device['type']}.json").write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':')))
    return device['type'], atlas.shape


if __name__ == '__main__':
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    jobs = [(path.parent, target) for path in sorted(source.glob('*/device.json')) if not sys.argv[3:] or path.parent.name in sys.argv[3:]]
    with ProcessPoolExecutor(3) as pool:
        for name, shape in pool.map(pack, jobs):
            print(name, shape)
