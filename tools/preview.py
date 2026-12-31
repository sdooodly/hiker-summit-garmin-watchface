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


F = {n: Font(n) for n in ('time', 'seconds', 'steps', 'steps_small', 'date', 'stat')}


def ridge_y(x):
    for (a, b), (c, e) in zip(RIDGE, RIDGE[1:]):
        if x <= c:
            return b + int((e - b) * (x - a) / (c - a))


def face(steps, goal=10000, time='1008', sec='45', batt=82, hr='64', date='31 DEC'):
    done = steps >= goal
    trail = int(min(1, steps / goal) * 88)
    img = Image.new('1', (176, 176), 0)
    d = ImageDraw.Draw(img)
    # Battery
    d.rectangle((25, 13, 48, 25), outline=1, width=2)
    d.rectangle((49, 17, 51, 21), fill=1)
    w = (16 * batt + 50) // 100
    if w:
        d.rectangle((29, 17, 28 + w, 21), fill=1)
    F['stat'].draw(d, 56, 13, f'{batt}%', 1)
    # Scene
    d.line(RIDGE, fill=1, width=2)
    d.rectangle((0, 91, 175, 92), fill=1)
    snow = Image.new('1', (176, 176), 0)
    ImageDraw.Draw(snow).polygon(RIDGE + [(176, 92), (0, 92)], fill=1)
    fill = 176 if done else trail
    d.bitmap((0, 0), snow.crop((0, 0, max(fill, 1), 93)) if fill else Image.new('1', (1, 1)), fill=1)
    x = 66 if done else max(14, min(76, trail))
    if done:
        d.rectangle((87, 29, 88, 45), fill=1)
        d.polygon([(88, 29), (78, 33), (88, 38)], fill=1)
    hiker = Image.open(os.path.join(RES, 'drawables', 'hiker.png'))
    img.paste(hiker.convert('1'), (x - hiker.width // 2, ridge_y(x) - hiker.height + 3),
              hiker.getchannel('A').convert('1'))
    # Time, seconds, heart rate, date
    F['time'].draw(d, 6, 102, time[:2], 1)
    d.rectangle((62, 112, 65, 116), fill=1)
    d.rectangle((62, 125, 65, 129), fill=1)
    F['time'].draw(d, 70, 102, time[2:], 1)
    F['seconds'].draw(d, 129, 102, sec, 1)
    d.polygon([(134, 139), (129, 133), (129, 130), (131, 128), (133, 128), (134, 130),
               (135, 128), (137, 128), (139, 130), (139, 133)], fill=1)
    F['stat'].draw(d, 143, 126, hr, 1)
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
    shots = [face(0, time='0630', sec='00', batt=100, hr='--', date='01 JAN'), face(2100), face(7400, time='1652'),
             face(9900, time='2359', batt=5, hr='182'), face(10000, time='1937', sec='28'),
             face(23456, time='2000', batt=100, hr='101', date='30 MAR')]
    sheet = Image.new('RGB', (3 * 186 + 10, 2 * 186 + 10), (42, 45, 42))
    for i, shot in enumerate(shots):
        sheet.paste(shot, (10 + i % 3 * 186, 10 + i // 3 * 186))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(sys.argv[1])
