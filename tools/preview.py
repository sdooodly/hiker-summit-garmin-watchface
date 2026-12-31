"""Draws the face outside Garmin's simulator, from the project's own fonts and art.

It mirrors the coordinates in HikerSummitView.mc by hand, so it is a quick look
at the layout, not a test of the watch code. Usage: python3 tools/preview.py out.png
"""
import os
import re
import sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
RES = os.path.join(ROOT, 'resources')
VIEW = open(os.path.join(ROOT, 'source', 'HikerSummitView.mc')).read()
RIDGE = list(zip(*[[int(n) for n in re.search(r'_ridge%s as Array<Number> = \[(.*?)\]' % a, VIEW).group(1).split(',')]
                   for a in 'XY']))
MX, MY, MR = 144, 32, 29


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


F = {n: Font(n) for n in ('time', 'steps', 'steps_small', 'date', 'stat')}


def readings(d, c, time, batt, hr):
    F['time'].draw(d, 88, 109, time, c, True)
    d.rectangle((30, 155, 53, 167), outline=c, width=2)
    d.rectangle((54, 159, 56, 163), fill=c)
    w = (16 * batt + 50) // 100
    if w:
        d.rectangle((34, 159, 33 + w, 163), fill=c)
    F['stat'].draw(d, 60, 155, f'{batt}%' if batt < 100 else '100', c)
    d.polygon([(108, 169), (100, 160), (100, 156), (103, 153), (106, 153), (108, 156),
               (110, 153), (113, 153), (116, 156), (116, 160)], fill=c)
    F['stat'].draw(d, 120, 155, hr, c)


def ridge_y(x):
    for (a, b), (c, e) in zip(RIDGE, RIDGE[1:]):
        if x <= c:
            return b + int((e - b) * (x - a) / (c - a))


def face(steps, goal=10000, time='10:08', batt=82, hr='64', day='THU', date='31 DEC'):
    done = steps >= goal
    trail = int(min(1, steps / goal) * 90)
    fill = 176 if done else trail
    img = Image.new('1', (176, 176), 0)
    d = ImageDraw.Draw(img)
    d.line(RIDGE, fill=1, width=2)
    readings(d, 1, time, batt, hr)
    snow = Image.new('1', (176, 176), 0)
    s = ImageDraw.Draw(snow)
    s.polygon(RIDGE + [(176, 176), (0, 176)], fill=1)
    readings(s, 0, time, batt, hr)
    img.paste(snow.crop((0, 0, fill, 176)), (0, 0))
    F['date'].draw(d, 27, 11, day, 1)
    F['date'].draw(d, 13, 30, date, 1)
    x = 72 if done else max(14, min(80, trail))
    if done:
        d.rectangle((89, 28, 90, 49), fill=1)
        d.polygon([(90, 28), (78, 33), (90, 39)], fill=1)
    hiker = Image.open(os.path.join(RES, 'drawables', 'hiker.png'))
    img.paste(hiker.convert('1'), (x - hiker.width // 2, ridge_y(x) - hiker.height + 3),
              hiker.getchannel('A').convert('1'))
    # Bezel of the round window, then the moon
    d.ellipse((MX - 31, MY - 31, MX + 31, MY + 31), fill=0)
    d.ellipse((MX - MR, MY - MR, MX + MR, MY + MR), fill=1)
    d.ellipse((155, 50, 159, 54), fill=0)
    d.ellipse((130, 51, 134, 55), fill=0)
    if done:
        d.rectangle((MX - 5, MY - 26, MX - 4, MY - 11), fill=0)
        d.polygon([(MX - 4, MY - 26), (MX + 9, MY - 21), (MX - 4, MY - 16)], fill=0)
    else:
        for ox, oy in ((-4, -19), (4, -22)):
            d.ellipse((MX + ox - 2, MY + oy - 4, MX + ox + 2, MY + oy + 4), fill=0)
            d.rectangle((MX + ox - 2, MY + oy + 6, MX + ox + 2, MY + oy + 8), fill=0)
    f, top = ('stat', -4) if steps > 99999 else ('steps_small', -4) if steps > 9999 else ('steps', -6)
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
    shots = [face(0, time='6:30', batt=100, hr='--'), face(2100), face(7400), face(9900, time='23:59', batt=5, hr='182'),
             face(10000), face(23456, time='20:00', batt=100, hr='101', day='WED', date='30 MAR')]
    sheet = Image.new('RGB', (3 * 186 + 10, 2 * 186 + 10), (42, 45, 42))
    for i, shot in enumerate(shots):
        sheet.paste(shot, (10 + i % 3 * 186, 10 + i // 3 * 186))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(sys.argv[1])
