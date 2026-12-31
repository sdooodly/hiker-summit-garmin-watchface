"""Regenerates the 1-bit fonts, the hiker sprite and the launcher icon.

Usage: python3 tools/make_assets.py BarlowCondensed-Bold.ttf
Needs Pillow. Barlow is under the SIL Open Font License 1.1. The time and seconds are
seven-segment digits drawn here.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'resources')
TTF = sys.argv[1]
SS = 8  # supersampling

DIGITS = '0123456789'
LETTERS = 'ABCDEFGJLMNOPRSTUVY'  # enough for the month names
# name: characters, cap height in px, horizontal stretch, letter gap in px
FONTS = {
    'steps': (DIGITS + '-', 17, 1.0, 1),
    'steps_small': (DIGITS, 14, 1.0, 1),
    'date': (DIGITS + LETTERS + ' ', 16, 1.0, 1),
    'stat': (DIGITS + '%-', 13, 1.0, 1),
}


def glyph(font, ch, cap, stretch):
    """Returns the 1-bit glyph, cropped to its width, in a box `cap` px high."""
    x0, y0, x1, y1 = font.getbbox(ch)
    zero = font.getbbox('0')
    img = Image.new('L', (max(x1, 1) + SS * 4, zero[3] + SS * 8), 0)
    ImageDraw.Draw(img).text((0, 0), ch, font=font, fill=255)
    img = img.crop((x0, zero[1], x1, zero[3]))
    w = max(1, round((x1 - x0) * stretch / SS))
    img = img.resize((w, cap), Image.BOX)
    return img.point(lambda v: 255 if v >= 128 else 0)


def make_font(name, chars, cap, stretch, gap):
    size = 10
    while True:  # find the size whose zero is exactly cap * SS high
        font = ImageFont.truetype(TTF, size)
        box = font.getbbox('0')
        if box[3] - box[1] >= cap * SS:
            break
        size += 1
    glyphs = []
    for ch in chars:
        if ch == ' ':
            glyphs.append((ch, None, max(3, cap // 3)))
        else:
            g = glyph(font, ch, cap, stretch)
            glyphs.append((ch, g, g.width + gap))
    write_font(name, glyphs, cap, gap)


def write_font(name, glyphs, cap, gap):
    # Tabular digits, so the time does not shift as it changes.
    widest = max(a for c, g, a in glyphs if c in DIGITS)
    width = sum((g.width if g else 0) + 1 for _, g, _ in glyphs) + 1
    sheet = Image.new('L', (width, cap + 2), 0)
    lines = []
    x = 1
    for ch, g, adv in glyphs:
        w = g.width if g else 0
        off = 0
        if ch in DIGITS:
            off = (widest - gap - w) // 2
            adv = widest
        if g:
            sheet.paste(g, (x, 1))
        lines.append(f'char id={ord(ch)} x={x if g else 0} y={1 if g else 0} width={w} '
                     f'height={cap if g else 0} xoffset={off} yoffset=0 xadvance={adv} page=0 chnl=15')
        x += w + 1
    sheet.save(os.path.join(ROOT, 'fonts', name + '.png'))
    head = [
        f'info face="{name}" size={cap} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
        'smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f'common lineHeight={cap} base={cap} scaleW={sheet.width} scaleH={sheet.height} pages=1 '
        'packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0',
        f'page id=0 file="{name}.png"',
        f'chars count={len(lines)}',
    ]
    with open(os.path.join(ROOT, 'fonts', name + '.fnt'), 'w', newline='\n') as f:
        f.write('\n'.join(head + lines) + '\n')


# Which segments each digit lights (1 is drawn separately): top, upper left, upper right, middle,
# lower left, lower right, bottom.
SEGMENTS = {'0': 'abcefg', '1': '', '2': 'acdeg', '3': 'acdfg', '4': 'bcdf',
            '5': 'abdfg', '6': 'abdefg', '7': 'acf', '8': 'abcdefg', '9': 'abcdfg', '-': 'd'}


def make_segments(name, w, h, t, gap, split):
    """Seven-segment digits, w x h px, strokes t px thick, split px between segments."""
    k, m = t / 2, h / 2
    s = split / 2 * 1.0
    x0, x1, y0, y1 = k, w - k, k, h - k

    def bar(x, y, z):  # horizontal, from x to z
        return [(x + s, y), (x + s + k, y - k), (z - s - k, y - k), (z - s, y), (z - s - k, y + k), (x + s + k, y + k)]

    def post(x, y, z):  # vertical, from y to z
        return [(x, y + s), (x + k, y + s + k), (x + k, z - s - k), (x, z - s), (x - k, z - s - k), (x - k, y + s + k)]

    shapes = {'a': bar(x0, y0, x1), 'd': bar(x0, m, x1), 'g': bar(x0, y1, x1),
              'b': post(x0, y0, m), 'c': post(x1, y0, m), 'e': post(x0, m, y1), 'f': post(x1, m, y1)}
    glyphs = []
    for ch in DIGITS + '-':
        big = Image.new('L', (w * SS, h * SS), 0)
        d = ImageDraw.Draw(big)
        parts = [shapes[seg] for seg in SEGMENTS[ch]]
        if ch == '1':
            # A real display lights only the right side, which leaves a hole in
            # the time. A flag, stem and foot fill the digit's space instead.
            mid = (w - t) // 2 + k
            inset = w // 8
            parts = [[(inset, 0), (mid + k, 0), (mid + k, t), (inset, t)],
                     [(mid - k, 0), (mid + k, 0), (mid + k, h), (mid - k, h)],
                     [(inset, h - t), (w - inset, h - t), (w - inset, h), (inset, h)]]
        for part in parts:
            d.polygon([(px * SS, py * SS - (py > 0)) for px, py in part], fill=255)
        img = big.resize((w, h), Image.BOX).point(lambda v: 255 if v >= 128 else 0)
        glyphs.append((ch, img, w + gap))
    write_font(name, glyphs, h, gap)


HIKER = [
    '......####......',
    '.....######.....',
    '.....######.....',
    '......####...#..',
    '.......##....#..',
    '.####.#####..#..',
    '.####.######.#..',
    '.####.########..',
    '.####.#####.##..',
    '.####.#####..#..',
    '.####.#####..#..',
    '......#####..#..',
    '......######.#..',
    '.....###.###.#..',
    '.....##...##.#..',
    '....###...##.#..',
    '....##....##.#..',
    '...###....##.#..',
    '..###.....####..',
]


def make_hiker():
    """White hiker with a 2 px black halo, so it reads on sky and snow."""
    w, h = len(HIKER[0]) + 4, len(HIKER) + 4
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    on = [(x + 2, y + 2) for y, row in enumerate(HIKER) for x, c in enumerate(row) if c == '#']
    for x, y in on:
        for dx in range(-2, 3):
            for dy in range(-2, 3):
                if abs(dx) + abs(dy) < 4:
                    img.putpixel((x + dx, y + dy), (0, 0, 0, 255))
    for p in on:
        img.putpixel(p, (255, 255, 255, 255))
    img.save(os.path.join(ROOT, 'drawables', 'hiker.png'))


def make_icon(size=62):
    img = Image.new('1', (size, size), 0)
    d = ImageDraw.Draw(img)
    d.ellipse((38, 5, 55, 22), fill=1)
    d.polygon([(2, 56), (14, 40), (20, 43), (33, 20), (42, 35), (47, 33), (60, 56)], fill=1)
    d.rectangle((32, 7, 33, 21), fill=1)
    d.polygon([(32, 7), (22, 11), (32, 15)], fill=1)
    img.convert('RGB').save(os.path.join(ROOT, 'drawables', 'launcher_icon.png'))


for font_name, spec in FONTS.items():
    make_font(font_name, *spec)
make_segments('time', 24, 38, 5, 4, 1)
make_segments('seconds', 12, 17, 3, 3, 0)
make_hiker()
make_icon()
