#!/usr/bin/env python3
"""Paints what the windows of each room show at night, as <room>-night.webp.

The loft and the studio look over a city: buildings stand where the daytime picture has them, in planes that
fade into the haze, and each has its own windows, tenants and lamps. The listening room looks over olive
groves, so its view is the daytime one under the moon, with a few farmhouses on the hills.

Usage: python3 tools/native/make-night-views.py <native/assets/rooms>
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

WIDTH, TOP, BOTTOM = 2304, 30, 400  # Rows of the room picture that a city view covers.
SCALE = 3
WARM = np.array([[255, 176, 92], [255, 196, 120], [255, 210, 150], [255, 160, 74], [255, 222, 178]], np.float32) / 255
OFFICE = np.array([[255, 236, 204], [232, 240, 255], [214, 230, 255], [255, 226, 184]], np.float32) / 255

# Left, right and top of the buildings that stand out in the daytime pictures, and their character.
LANDMARKS = {
    'loft': [
        (606, 623, 280, 'office'), (692, 709, 280, 'office'), (646, 666, 315, 'home'), (386, 406, 317, 'office'), (438, 451, 316, 'home'), (561, 581, 315, 'home'),
        (326, 338, 321, 'home'), (526, 536, 319, 'office'), (256, 266, 317, 'home'), (128, 133, 318, 'home'),
        (958, 968, 315, 'home'), (1000, 1011, 312, 'home'), (1032, 1044, 300, 'office'), (1065, 1077, 287, 'crown'), (1092, 1098, 300, 'home'), (1137, 1155, 290, 'crown'),
        (1160, 1168, 310, 'home'), (1185, 1192, 312, 'office'), (1210, 1220, 296, 'home'), (1227, 1246, 297, 'office'), (1260, 1279, 248, 'tower'), (1284, 1294, 308, 'home'),
        (1320, 1347, 313, 'office'), (1362, 1372, 310, 'home'), (1395, 1406, 306, 'crown'), (1430, 1442, 304, 'home'),
        (1826, 1843, 315, 'office'), (1873, 1890, 312, 'home'), (1922, 1941, 278, 'office'), (1964, 1976, 317, 'home'), (1981, 1997, 316, 'office'), (2089, 2108, 308, 'home'),
        (2129, 2155, 280, 'office'), (2175, 2195, 310, 'crown'), (2215, 2236, 280, 'office')],
    'studio': [
        (514, 553, 318, 'home'), (554, 573, 337, 'home'), (891, 921, 328, 'office'), (1011, 1033, 333, 'home'), (1198, 1213, 334, 'home'), (1220, 1242, 311, 'office'),
        (1276, 1309, 332, 'home'), (1329, 1361, 278, 'glass'), (1374, 1398, 304, 'glass'), (1406, 1435, 323, 'office'), (1593, 1627, 324, 'home'), (1630, 1653, 343, 'office'),
        (1726, 1760, 343, 'home'), (1841, 1870, 343, 'home')],
}


def blur(image, radius):
    """Wide blurs are done on a smaller picture."""
    step = max(1, int(radius / 3))
    height, width = image.shape[:2]
    planes = []
    for plane in np.moveaxis(image, 2, 0):
        small = Image.fromarray(plane.astype(np.float32)).resize((max(1, width // step), max(1, height // step)), Image.BOX)
        planes.append(np.asarray(gauss(small, radius / step).resize((width, height), Image.BICUBIC)))
    return np.stack(planes, 2)


def gauss(picture, radius):
    values = np.asarray(picture, np.float32)
    reach = max(1, int(radius * 3))
    kernel = np.exp(-.5 * (np.arange(-reach, reach + 1) / radius) ** 2).astype(np.float32)
    kernel /= kernel.sum()
    for axis in (0, 1):
        padded = np.pad(values, [(reach, reach) if i == axis else (0, 0) for i in (0, 1)], 'edge')
        values = sum(weight * np.take(padded, np.arange(values.shape[axis]) + i, axis) for i, weight in enumerate(kernel))
    return Image.fromarray(values)


def clouds(rng, height, width):
    total = np.zeros((height, width), np.float32)
    for octave, share in ((1, .42), (2, .26), (4, .17), (8, .1), (16, .05)):
        grid = Image.fromarray(rng.random((6 * octave + 2, 9 * octave + 2)).astype(np.float32))
        total += share * np.asarray(grid.resize((width, height), Image.BICUBIC))
    return total


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


class City:
    def __init__(self, room):
        self.room, self.rng = room, np.random.default_rng({'loft': 11, 'studio': 23}[room])
        self.height, self.width = (BOTTOM - TOP) * SCALE, WIDTH * SCALE
        self.body = np.zeros((self.height, self.width, 3), np.float32)
        self.light = np.zeros_like(self.body)

    def box(self, left, top, right, bottom):
        x0, x1 = sorted((round(left * SCALE), round(right * SCALE)))
        y0, y1 = round((top - TOP) * SCALE), round((bottom - TOP) * SCALE)
        return slice(max(0, y0), max(0, min(self.height, y1))), slice(max(0, x0), max(0, min(self.width, x1)))

    def sky(self):
        y = np.linspace(TOP, BOTTOM, self.height, dtype=np.float32)[:, None, None]
        zenith, middle, horizon = (np.array(c, np.float32) / 255 for c in ((7, 11, 26), (17, 25, 50), (66, 56, 64)))
        self.body[:] = zenith + (middle - zenith) * smooth(30, 250, y) + (horizon - middle) * smooth(215, 365, y) ** 1.5
        # Clouds lit from below by the city.
        cover = smooth(.46, .78, clouds(self.rng, self.height, self.width))[..., None]
        self.body += cover * np.array([20, 17, 21], np.float32) / 255 * (.2 + .75 * smooth(60, 300, y))
        for _ in range(170):
            x, sy = self.rng.integers(2, self.width - 2), int(self.rng.random() ** 1.6 * self.height * .52)
            self.light[sy, x] += (1 - cover[sy, x]) * self.rng.uniform(.10, .5) * np.array([.86, .92, 1])

    def haze(self, bottom, amount, tint=(74, 58, 58)):
        """City air between two planes: thicker near the ground."""
        y = np.linspace(TOP, BOTTOM, self.height, dtype=np.float32)[:, None, None]
        share = amount * smooth(bottom - 95, bottom, y)
        self.body += (np.array(tint, np.float32) / 255 - self.body) * share
        self.light *= 1 - share * .75

    def silhouette(self, left, top, right, tone):
        rows, columns = self.box(left, top, right, BOTTOM)
        fall = np.linspace(1.0, .8, max(1, rows.stop - rows.start), dtype=np.float32)[:, None, None]
        across = np.linspace(1.14, .84, max(1, columns.stop - columns.start), dtype=np.float32)[None, :, None]
        self.body[rows, columns] = np.array(tone, np.float32) / 255 * fall * across
        self.light[rows, columns] = 0

    def windows(self, left, top, right, bottom, pitch, size, lit, kind, power):
        """One facade. Homes light single rooms; offices light runs of a floor; stairwells stay lit."""
        rng = self.rng
        columns = int((right - left - .8) / pitch[0])
        floors = int((bottom - top - 1.2) / pitch[1])
        if columns < 1 or floors < 1:
            return
        edge = left + (right - left - columns * pitch[0]) / 2 + (pitch[0] - size[0]) / 2
        palette = OFFICE if kind in ('office', 'glass') else WARM
        house = palette[rng.integers(len(palette))]
        stairs = rng.integers(columns) if kind == 'home' and columns > 3 and rng.random() < .4 else -1
        for floor in range(floors):
            row = np.zeros(columns, np.float32)
            if kind in ('office', 'glass'):
                draw = rng.random()
                if draw < lit * .55:  # Cleaners or a late shift: most of the floor.
                    row[:] = rng.uniform(.5, .85) * (rng.random(columns) > .14)
                elif draw < lit * 1.9:
                    start, run = rng.integers(columns), rng.integers(1, max(2, columns // 2) + 1)
                    row[start:start + run] = rng.uniform(.45, .95)
            else:
                on = rng.random(columns) < lit
                row[on] = rng.uniform(.3, 1.0, on.sum())
                if stairs >= 0:
                    row[stairs] = .42
            for column in np.nonzero(row)[0]:
                y, x = top + 1.6 + floor * pitch[1], edge + column * pitch[0]
                rows, across = self.box(x, y, x + size[0], y + size[1])
                area = self.light[rows, across]
                if not area.size:
                    continue
                tint = house if kind != 'home' or rng.random() < .35 else palette[rng.integers(len(palette))]
                if kind == 'home' and rng.random() < .05:
                    tint = np.array([.52, .68, 1.0], np.float32)  # Television.
                shade = np.linspace(1.0, .72, area.shape[0], dtype=np.float32)[:, None, None]
                area[:] = tint * row[column] * power * shade
                if size[0] > 2 and area.shape[1] > 5:  # Near windows show a bar and curtains.
                    area[:, area.shape[1] // 2] *= .35
                    if rng.random() < .5:
                        area[:, :area.shape[1] // 4] *= .55
                        area[:, -(area.shape[1] // 4):] *= .55

    def beacon(self, x, y, size=.8):
        rows, columns = self.box(x - size, y - size, x + size, y + size)
        self.light[rows, columns] = np.array([1.0, .16, .10], np.float32) * 1.1

    def floodlight(self, left, top, right, bottom, tint, power):
        """Lamps at the foot of a crown, fading upwards."""
        rows, columns = self.box(left, top, right, bottom)
        rise = np.linspace(.25, 1.0, max(1, rows.stop - rows.start), dtype=np.float32)[:, None, None] ** 1.5
        ribs = (.72 + .28 * (np.arange(columns.stop - columns.start) % 4 < 2))[None, :, None]
        self.light[rows, columns] = np.maximum(self.light[rows, columns] * .4, np.array(tint, np.float32) * rise * ribs * power)

    def far_plane(self, ground, lowest, highest, tone):
        x = -6.0
        while x < WIDTH:
            wide = self.rng.uniform(5, 15)
            top = ground - lowest - (highest - lowest) * self.rng.random() ** 2.2
            self.silhouette(x, top, x + wide, tone)
            self.windows(x, top, x + wide, ground, (1.7, 2.3), (.67, .67), self.rng.uniform(.03, .16), 'home', .5)
            x += wide * self.rng.uniform(.75, 1.25)

    def filler(self, ground, lowest, highest, count):
        """Ordinary buildings that fill the streets around the landmarks."""
        for x, tall in sorted(zip(self.rng.uniform(-10, WIDTH, count), lowest + (highest - lowest) * self.rng.random(count) ** 2), key=lambda item: -item[1]):
            wide = self.rng.uniform(9, 24)
            self.silhouette(x, ground - tall, x + wide, (23, 28, 45))
            self.windows(x, ground - tall, x + wide, ground, (1.9, 2.7), (1, 1), self.rng.uniform(.08, .34), 'office' if self.rng.random() < .25 else 'home', .7)

    def landmarks(self, ground):
        for left, right, top, kind in sorted(LANDMARKS[self.room], key=lambda item: -item[2]):
            wide, middle = right - left, (left + right) / 2
            tone = (19, 25, 42) if kind != 'glass' else (21, 32, 54)
            if kind in ('tower', 'crown'):  # Setbacks and a spire.
                steps = ((0, .34), (.14, .16), (.28, .06), (.40, 0)) if kind == 'tower' else ((0, .16), (.2, .05), (.34, 0))
                tall = ground - top
                for inset, drop in reversed(steps):
                    self.silhouette(left + wide * inset, top + tall * drop, right - wide * inset, tone)
                body = top + tall * (.17 if kind == 'tower' else .12)
                self.windows(left + wide * .14, body, right - wide * .14, ground, (1.9, 2.6), (1, 1.34), .34, 'home', 1.15)
                self.floodlight(left + wide * steps[-1][0], top, right - wide * steps[-1][0], top + tall * .06, (1.0, .84, .60), .75)
                self.floodlight(left + wide * steps[-2][0], top + tall * .06, right - wide * steps[-2][0], body, (1.0, .80, .54), .62)
                spire = 22 if kind == 'tower' else 7
                self.silhouette(middle - .5, top - spire, middle + .5, (40, 40, 52))
                self.beacon(middle, top - spire, .7)
            else:
                self.silhouette(left, top, right, tone)
                if self.rng.random() < .6:  # Machine room.
                    self.silhouette(left + wide * .25, top - 2.4, right - wide * .3, tone)
                lit = {'office': .34, 'glass': .36, 'home': .32}[kind]
                pitch, size = ((2.1, 2.9), (1.34, 1.34)) if kind != 'home' else ((2.2, 2.9), (1, 1.34))
                self.windows(left, top, right, ground, pitch, size, lit, kind, 1.15)
                if ground - top > 80 or kind == 'glass':
                    self.beacon(left + 1.2, top - .8, .6)
                    self.beacon(right - 1.2, top - .8, .6)

    def near_plane(self, highest, lowest, tone, lit):
        """Rooftops across the street, with tanks, parapets and rooms large enough to look into."""
        x = -20.0
        while x < WIDTH:
            wide, top = self.rng.uniform(26, 74), self.rng.uniform(highest, lowest)
            shade = self.rng.uniform(.8, 1.15)
            color = tuple(c * shade for c in tone)
            self.silhouette(x, top, x + wide, color)
            for _ in range(self.rng.integers(0, 3)):
                at = x + self.rng.uniform(4, wide - 8)
                if self.room == 'loft' and self.rng.random() < .55:
                    self.silhouette(at, top - 8.5, at + 5.5, color)
                    self.silhouette(at + .6, top - 10, at + 4.9, color)
                    rows, columns = self.box(at + 1.2, top - 3, at + 4.3, top)
                    self.body[rows, columns] = self.body[rows, columns] * .4 + np.array([50, 44, 50], np.float32) / 255 * .6
                else:
                    self.silhouette(at, top - self.rng.uniform(2, 5), at + self.rng.uniform(4, 9), color)
            self.windows(x + 1.5, top + 2.5, x + wide - 1.5, BOTTOM, (4.7, 6.7), (2.34, 3.34), lit * self.rng.uniform(.5, 1.5), 'home', .95)
            x += wide * self.rng.uniform(.92, 1.1)

    def lamps(self, y, spread, count, power):
        """Street lamps: small, and always partly hidden, so they read as sparkle."""
        for _ in range(count):
            x, at = self.rng.integers(3, self.width - 3), round((y + self.rng.normal() * spread - TOP) * SCALE)
            if 2 < at < self.height - 2:
                tint = np.array([1.0, .66, .32] if self.rng.random() < .72 else [.95, .95, 1.0], np.float32)
                self.light[at:at + 2, x:x + 2] = tint * self.rng.uniform(.4, 1.0) * power

    def hills(self, ground):
        x = np.arange(self.width) / SCALE
        ridge = ground - 36 - 7 * np.sin(x / 151 + .6) - 5 * np.sin(x / 67 + 2) - 2 * np.sin(x / 23)
        y = np.arange(self.height)[:, None] / SCALE + TOP
        inside = smooth(-.6, .6, y - ridge[None])[..., None]
        self.body += (np.array([22, 26, 43], np.float32) / 255 - self.body) * inside
        self.light *= 1 - inside
        for _ in range(26):  # Settlements gather along roads.
            cx = self.rng.uniform(0, WIDTH)
            cy = np.interp(cx, x, ridge) + self.rng.uniform(7, 24)
            for _ in range(self.rng.integers(4, 15)):
                px, py = int((cx + self.rng.normal() * 13) * SCALE), int((cy + self.rng.normal() * 1.6 - TOP) * SCALE)
                if 0 < px < self.width - 1 and 0 < py < self.height - 1:
                    self.light[py, px] = WARM[self.rng.integers(len(WARM))] * self.rng.uniform(.3, .8)

    def finish(self):
        light = self.light
        glow = blur(light, 3.5) * .9 + blur(light, 12) * .7 + blur(light, 45) * .5
        picture = self.body + light + glow * np.array([1.0, .93, .86], np.float32)
        return 1 - np.exp(-picture * 1.12)


def city(room):
    view = City(room)
    view.sky()
    if room == 'loft':
        view.far_plane(368, 12, 46, (31, 34, 52))
        view.haze(372, .42)
        view.filler(372, 14, 46, 190)
        view.haze(374, .22)
        view.landmarks(372)
        view.haze(376, .40)
        view.lamps(352, 5, 260, .8)
        view.near_plane(345, 360, (17, 17, 25), .24)
    else:
        view.hills(378)
        view.haze(380, .30, (58, 56, 72))
        view.far_plane(378, 6, 24, (27, 32, 50))
        view.lamps(366, 5, 330, .7)
        view.haze(382, .34, (66, 58, 66))
        view.filler(384, 14, 36, 130)
        view.haze(386, .2, (66, 58, 66))
        view.landmarks(384)
        view.haze(388, .22, (70, 58, 62))
        view.near_plane(364, 374, (15, 18, 28), .26)
        view.lamps(377, 4, 160, .9)
    return view.finish()


def grove(folder):
    """The daytime view under a moon that stands where the sun was setting."""
    rng = np.random.default_rng(5)
    source = Image.open(folder / 'listening-outside.webp').convert('RGB')
    size = (WIDTH * 2, 720 * 2)
    day = np.asarray(source.resize(size, Image.LANCZOS), np.float32) / 255
    grey = day @ np.array([.25, .6, .15], np.float32)
    y = np.linspace(0, 720, size[1], dtype=np.float32)[:, None]
    # The sky is bright and smooth; leaves and hills are neither.
    soft = np.asarray(gauss(Image.fromarray(grey).resize((size[0] // 4, size[1] // 4)), 1.5).resize(size, Image.BICUBIC))
    rough = np.asarray(gauss(Image.fromarray(np.abs(grey - soft)).resize((size[0] // 4, size[1] // 4)), 2.0).resize(size, Image.BICUBIC))
    sky = smooth(.70, .82, grey) * smooth(330, 285, y)
    clear = sky * smooth(.045, .018, rough)
    land = np.clip(grey, 0, 1) ** 1.75
    picture = land[..., None] * np.array([.27, .36, .52], np.float32) * (1 - .25 * smooth(380, 510, y))[..., None] + np.array([.012, .02, .042], np.float32)
    night_sky = np.array([.035, .058, .125], np.float32) + np.array([.085, .115, .17], np.float32) * (smooth(20, 300, y) ** 1.4)[..., None] + (np.clip(grey - .86, 0, 1) * .35)[..., None] * np.array([.5, .6, .8], np.float32)
    picture += (night_sky - picture) * sky[..., None]
    light = np.zeros_like(picture)
    for _ in range(1500):
        sy, sx = int(rng.random() ** 1.2 * 270 * 2), rng.integers(2, size[0] - 2)
        if clear[sy, sx] > .8:
            power = rng.random() ** 3
            light[sy:sy + (2 if power > .55 else 1), sx:sx + (2 if power > .55 else 1)] = np.array([.85, .92, 1.0]) * (.22 + .75 * power)
    # Farmhouses: a few windows each, on slopes that face the house.
    for left, right in ((330, 634), (1671, 2290)):
        for cx, cy, rooms in zip(rng.uniform(left, right, 9), rng.uniform(268, 318, 9), rng.integers(1, 5, 9)):
            row, column = int(cy * 2), int(cx * 2)
            if sky[row, column] > .1 or grey[row - 8:row + 8, column - 10:column + 10].std() > .10:
                continue
            for i in range(rooms):
                px, py = column + i * 6 + (i > 1) * 5, row + (i % 3 == 2) * 3
                light[py:py + 2, px:px + 2] = WARM[rng.integers(len(WARM))] * rng.uniform(.6, 1.0)
    glow = blur(light, 3) * .8 + blur(light, 11) * 1.1
    return np.clip(picture + light + glow, 0, 1)


def main(folder):
    for room in ('loft', 'studio', 'listening'):
        picture = grove(folder) if room == 'listening' else city(room)
        noise = np.random.default_rng(1).random(picture.shape[:2])[..., None] - .5  # Keeps the dark sky free of bands.
        Image.fromarray(np.clip(picture * 255 + noise + .5, 0, 255).astype(np.uint8)).save(folder / f'{room}-night.webp', quality=93, method=4)
        print(room, picture.shape)


main(Path(sys.argv[1]))
