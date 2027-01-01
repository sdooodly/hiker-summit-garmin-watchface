"""Draws the face outside Garmin's simulator, from the project's own fonts and art.

It mirrors the coordinates in HikerSummitView.mc by hand, so it is a quick look
at the layout, not a test of the watch code. Usage: python3 tools/preview.py out.png
"""
import math
import os
import random
import re
import sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
RES = os.path.join(ROOT, 'resources')
MX, MY, MR = 144, 31, 30  # the round window, as the simulator reports it


class Font:
    def __init__(self, name):
        self.sheet = Image.open(os.path.join(RES, 'fonts', name + '.png')).convert('1')
        self.c = {}
        for line in open(os.path.join(RES, 'fonts', name + '.fnt')):
            if line.startswith('char id'):
                v = {k: int(n) for k, n in re.findall(r'(\w+)=(-?\d+)', line)}
                self.c[chr(v['id'])] = v

    def width(self, s):
        return sum(self.c[ch]['xadvance'] for ch in s)

    def draw(self, d, x, y, s, color, center=False):
        if center:
            x -= self.width(s) // 2
        for ch in s:
            g = self.c[ch]
            if g['width']:
                box = (g['x'], g['y'], g['x'] + g['width'], g['y'] + g['height'])
                d.bitmap((x + g['xoffset'], y + g['yoffset']), self.sheet.crop(box), fill=color)
            x += g['xadvance']


F = {n: Font(n) for n in ('time', 'seconds', 'steps', 'steps_small', 'date', 'stat')}


def ridge(rates):
    """rates: 28 averages, oldest first, or None for the plain mountain."""
    if not rates:
        return [58 + ((18 - i) if i < 18 else (i - 18) * 3 // 2) * 28 // 18 for i in range(28)]
    low, span = min(rates), max(30, max(rates) - min(rates))
    return [86 - (r - low) * 28 // span for r in rates]


def day(seed, base, bumps):
    rnd = random.Random(seed)
    return [round(base + rnd.uniform(-3, 3) + sum(h * math.exp(-((i - c) / w) ** 2) for c, h, w in bumps))
            for i in range(28)]


def face(steps, goal=10000, time='1008', sec='45', batt=82, hr='64', date='31 DEC', rates=None, body='72'):
    done = steps >= goal
    R = ridge(rates)

    def at(x):
        i = min(x // 4, 27)
        return R[27] if i == 27 else R[i] + int((R[i + 1] - R[i]) * (x - i * 4) / 4)

    trail = int(min(1, steps / goal) * 108)
    img = Image.new('1', (176, 176), 0)
    d = ImageDraw.Draw(img)
    # Battery
    d.rectangle((25, 13, 48, 25), outline=1, width=2)
    d.rectangle((49, 17, 51, 21), fill=1)
    w = (16 * batt + 50) // 100
    if w:
        d.rectangle((29, 17, 28 + w, 21), fill=1)
    F['stat'].draw(d, 56, 13, f'{batt}%', 1)
    # Mountain
    pts = [(i * 4, y) for i, y in enumerate(R)] + [(113, 93)]
    d.line(pts, fill=1, width=2)
    snow = Image.new('1', (176, 176), 0)
    ImageDraw.Draw(snow).polygon(pts + [(0, 93)], fill=1)
    fill = 114 if done else trail
    if fill:
        d.bitmap((0, 0), snow.crop((0, 0, fill, 94)), fill=1)
    x = max(12, min(92, trail))
    if done:
        fx = max(12, min(96, R.index(min(R)) * 4))
        fy = at(fx) - 17
        d.rectangle((fx - 1, fy, fx, fy + 18), fill=1)
        d.polygon([(fx, fy), (fx - 10, fy + 4), (fx, fy + 9)], fill=1)
        x = fx - 21 if fx > 40 else fx + 17
    hiker = Image.open(os.path.join(RES, 'drawables', 'hiker.png'))
    img.paste(hiker.convert('1'), (x - hiker.width // 2, at(x) - hiker.height + 3),
              hiker.getchannel('A').convert('1'))
    # Heart rate now
    F['seconds'].draw(d, 129 if len(hr) < 3 else 117, 78, hr, 1)
    d.polygon([(166 + a, b) for a, b in ((0, 93), (-5, 87), (-5, 84), (-3, 82), (-1, 82), (0, 84),
                                         (1, 82), (3, 82), (5, 84), (5, 87))], fill=1)
    # Time, seconds, Body Battery, date
    F['time'].draw(d, 6, 102, time[:2], 1)
    d.rectangle((62, 112, 65, 116), fill=1)
    d.rectangle((62, 125, 65, 129), fill=1)
    F['time'].draw(d, 70, 102, time[2:], 1)
    F['seconds'].draw(d, 129, 102, sec, 1)
    F['seconds'].draw(d, 129, 123, body, 1)
    if len(body) < 3:
        d.ellipse((164, 124, 168, 128), fill=1)
        for box in ((163, 130, 169, 134), (164, 135, 165, 139), (167, 135, 168, 139)):
            d.rectangle(box, fill=1)
    F['date'].draw(d, 88, 147, date, 1, True)
    # Bezel of the round window, then the moon
    d.ellipse((MX - 31, MY - 31, MX + 31, MY + 31), fill=0)
    d.ellipse((MX - MR, MY - MR, MX + MR, MY + MR), fill=1)
    if done:
        d.rectangle((MX - 5, MY - 23, MX - 4, MY - 8), fill=0)
        d.polygon([(MX - 4, MY - 23), (MX + 9, MY - 18), (MX - 4, MY - 13)], fill=0)
    else:
        for ox, oy in ((-4, -16), (4, -19)):
            d.ellipse((MX + ox - 2, MY + oy - 4, MX + ox + 2, MY + oy + 4), fill=0)
            d.rectangle((MX + ox - 2, MY + oy + 6, MX + ox + 2, MY + oy + 8), fill=0)
    f, top = ('stat', 0) if steps > 99999 else ('steps_small', -1) if steps > 9999 else ('steps', -2)
    F[f].draw(d, MX, MY + top, str(steps), 0, True)
    # Cut corners of the screen
    out = Image.new('RGB', (176, 176), (42, 45, 42))
    mask = Image.new('1', (176, 176), 0)
    m = ImageDraw.Draw(mask)
    m.polygon([(36, 0), (140, 0), (175, 36), (175, 140), (140, 175), (36, 175), (0, 140), (0, 36)], fill=1)
    m.ellipse((MX - 44, MY - 44, MX + 44, MY + 44), fill=0)  # frame, as measured in the simulator
    m.ellipse((MX - 31, MY - 31, MX + 31, MY + 31), fill=1)
    out.paste(img.convert('RGB'), (0, 0), mask)
    return out


if __name__ == '__main__':
    calm = day(1, 62, [(8, 14, 3), (20, 22, 3)])
    walk = day(2, 66, [(6, 30, 2.5), (17, 58, 3.5), (25, 18, 2)])
    run = day(4, 70, [(5, 20, 2), (22, 90, 3)])
    shots = [face(0, time='0630', sec='00', batt=100, hr='--', date='01 JAN', body='100'),
             face(2100, rates=calm), face(7400, time='0212', rates=walk, hr='78', body='31'),
             face(9900, time='2359', batt=5, hr='182', rates=run, body='05'),
             face(10000, time='1111', sec='11', rates=walk, body='48'),
             face(23456, time='2000', batt=100, hr='101', date='30 MAR', rates=run, body='--')]
    sheet = Image.new('RGB', (3 * 186 + 10, 2 * 186 + 10), (42, 45, 42))
    for i, shot in enumerate(shots):
        sheet.paste(shot, (10 + i % 3 * 186, 10 + i // 3 * 186))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(sys.argv[1])
