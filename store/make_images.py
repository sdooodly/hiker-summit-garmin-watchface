"""Draws the Connect IQ store images. Usage: python3 store/make_images.py BarlowCondensed-Bold.ttf

The watch screens come from tools/preview.py, which matches Garmin's simulator pixel
for pixel. Heart rate and other readings are sample data.
"""
import math
import os
import sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'tools'))
import preview as p

TTF = sys.argv[1]
GREEN, CREAM, DARK = (31, 92, 74), (244, 241, 230), (17, 24, 22)
CALM = p.day(1, 62, [(8, 14, 3), (20, 22, 3)])
WALK = p.day(2, 66, [(6, 30, 2.5), (17, 58, 3.5), (25, 18, 2)])
RUN = p.day(4, 70, [(5, 20, 2), (20, 90, 3)])
SHOTS = {
    '1-goal-reached': dict(steps=10432, time='1837', sec='24', batt=76, hr='84', rates=WALK, body='41', date='14 JUN'),
    '2-on-the-way': dict(steps=6280, time='1452', sec='07', batt=81, hr='72', rates=WALK, body='58', date='14 JUN'),
    '3-morning': dict(steps=1240, time='0815', sec='36', batt=88, hr='63', rates=CALM, body='92', date='14 JUN'),
    '4-after-a-run': dict(steps=8350, time='0702', sec='51', batt=64, hr='128', rates=RUN, body='66', date='15 JUN'),
}


def font(size):
    return ImageFont.truetype(TTF, size)


def screen(shot, scale, frame):
    img = p.face(**shot)
    px = img.load()
    for y in range(176):
        for x in range(176):
            if px[x, y] == (42, 45, 42):
                px[x, y] = frame
    return img.resize((176 * scale, 176 * scale), Image.NEAREST)


def screenshots():
    for name, shot in SHOTS.items():
        size = 176 * 3
        img = Image.new('RGB', (size + 72, size + 72), (42, 45, 42))
        img.paste(screen(shot, 3, (42, 45, 42)), (36, 36))
        img.save(os.path.join(HERE, f'screenshot-{name}.png'), optimize=True)


def scene(d, x0, ground, w, h, color):
    """The mountain with its flag, for the icon."""
    pts = [(0, .30), (.12, .40), (.20, .42), (.32, .42), (.46, .74), (.56, 1), (.68, .70), (.78, .52), (.88, .34), (1, .16)]
    poly = [(x0 + a * w, ground - b * h) for a, b in pts]
    d.polygon(poly + [(x0 + w, ground), (x0, ground)], fill=color)
    fx, fy = x0 + .56 * w, ground - h
    return fx, fy


def icon():
    s = 4
    img = Image.new('RGB', (500 * s, 500 * s), GREEN)
    d = ImageDraw.Draw(img)
    fx, fy = scene(d, 40 * s, 400 * s, 420 * s, 200 * s, CREAM)
    d.rectangle((fx - 5 * s, fy - 110 * s, fx + 5 * s, fy + 10 * s), fill=CREAM)
    d.polygon([(fx, fy - 110 * s), (fx + 92 * s, fy - 78 * s), (fx, fy - 46 * s)], fill=(242, 169, 59))
    img = img.resize((500, 500), Image.LANCZOS)
    # The pixel hiker from the watch face, on the slope
    h = Image.open(os.path.join(p.RES, 'drawables', 'hiker.png'))
    k = 6
    h = h.resize((h.width * k, h.height * k), Image.NEAREST)
    white = h.convert('L').point(lambda v: 255 if v > 128 else 0)
    at = (106, 189)
    img.paste(CREAM, at, white)
    img.save(os.path.join(HERE, 'icon-500.png'), optimize=True)


def hero():
    img = Image.new('RGB', (1440, 720), GREEN)
    d = ImageDraw.Draw(img)
    # Watch screen in a plain dark bezel
    d.rounded_rectangle((84, 56, 692, 664), 120, fill=DARK)
    img.paste(screen(SHOTS['1-goal-reached'], 3, DARK), (124, 96))
    d.text((764, 186), 'HIKER SUMMIT', font=font(114), fill=CREAM)
    for i, line in enumerate(('Your heart rate draws the mountain.', 'Your steps climb it.')):
        d.text((767, 342 + i * 56), line, font=font(44), fill=CREAM)
    d.text((767, 494), 'For Instinct 2X Solar', font=font(36), fill=(242, 169, 59))
    img.save(os.path.join(HERE, 'hero-1440x720.png'), optimize=True)


screenshots()
icon()
hero()
