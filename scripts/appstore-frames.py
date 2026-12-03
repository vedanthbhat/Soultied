#!/usr/bin/env python3
"""The App Store's Christmas screenshots: each raw 6.9-inch screenshot (1320 x 2868) set on a snowy pine night, with
the heart in its Santa hat and a caption in the pixel font above it. The output is the same size, ready to upload.

    python3 scripts/appstore-frames.py <raw folder> <out folder>

The raw folder holds 01-home.png, 02-tied.png ... as .github/workflows/native-ios.yml takes them; a raw screenshot
without a caption below is skipped. Needs Pillow.
"""
import os
import re
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
W, H = 1320, 2868

# (headline, the line under it), by the raw screenshot's name without its number
CAPTIONS = {
    'home': ('Your own little place, for two', 'A cosy room for two, wherever you are'),
    'tied': ('New: climb it together', 'Tied: a tower for two, on one red thread'),
    'watch': ('Movie night, miles apart', 'Netflix, Prime and YouTube, in sync'),
    'letters': ('One little letter a day', 'Tap your answers, then see if you matched'),
    'play': ('Games for two', 'Air hockey, Ludo, chess, doodles and more'),
    'wall': ('Your wall of us', 'Photos and doodles, pinned up for you both'),
    'us': ('Far apart, close anyway', 'Their time, the miles, the days together'),
    'mood': ('Say how you feel', 'One tap and their phone buzzes'),
}

NIGHT_TOP, NIGHT_BOTTOM = (19, 38, 34), (14, 26, 23)
SNOW = (232, 239, 233)
CREAM = (255, 249, 240)
SOFT = (196, 216, 202)
FONT = os.path.join(ROOT, 'public/fonts/PixelifySans-Variable.ttf')


def font(size, weight):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def heart_in_hat(scale):
    """public/icon-christmas.svg without its green and its snow, drawn `scale` times bigger"""
    svg = open(os.path.join(ROOT, 'public/icon-christmas.svg')).read()
    im = Image.new('RGBA', (24 * scale, 24 * scale), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for x, y, w, h, fill in re.findall(r'<rect (?:x="(\d+)" y="(\d+)" )?width="(\d+)" height="(\d+)" fill="(#\w+)"', svg):
        if not x or fill.lower() in ('#1e3d2f', '#e8efe9'):
            continue
        x, y, w, h = int(x), int(y), int(w), int(h)
        d.rectangle([x * scale, y * scale, (x + w) * scale - 1, (y + h) * scale - 1], fill=fill)
    return im.crop(im.getbbox())


def backdrop(clear):
    """the night, with snow everywhere except behind the caption (`clear`: left, top, right, bottom)"""
    im = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(NIGHT_TOP, NIGHT_BOTTOM)))
    # snow on a 12 px grid: the same flakes every time (a little hash, no randomness)
    p = 12
    for i in range(170):
        x = ((i * 2654435761 + 97) % 4294967296) % (W // p) * p
        y = ((i * 2246822519 + 13) % 4294967296) % (H // p) * p
        s = p * 2 if i % 7 == 0 else p
        if clear[0] - s < x < clear[2] and clear[1] - s < y < clear[3]:
            continue
        d.rectangle([x, y, x + s - 1, y + s - 1], fill=SNOW if i % 3 else (150, 176, 160))
    return im


def wrap(d, text, f, width):
    words, lines, line = text.split(), [], ''
    for w in words:
        t = (line + ' ' + w).strip()
        if d.textlength(t, font=f) <= width or not line:
            line = t
        else:
            lines.append(line)
            line = w
    lines.append(line)
    return lines


def frame(raw, headline, sub):
    probe = ImageDraw.Draw(Image.new('RGB', (1, 1)))
    fh, fs = font(104, 700), font(52, 500)
    heads = wrap(probe, headline, fh, W - 160)
    subs = wrap(probe, sub, fs, W - 200)
    heart = heart_in_hat(9)
    # the caption block: the heart in its hat, the headline, the line under it
    y0 = 92
    y = y0 + heart.height + 36
    bottom = y + 118 * len(heads) + 6 + 66 * len(subs)
    widest = max([probe.textlength(t, font=fh) for t in heads] + [probe.textlength(t, font=fs) for t in subs])
    im = backdrop(((W - widest) / 2 - 40, y0 - 30, (W + widest) / 2 + 40, bottom + 10))
    d = ImageDraw.Draw(im)
    im.paste(heart, ((W - heart.width) // 2, y0), heart)
    for line in heads:
        d.text((W // 2, y), line, font=fh, fill=CREAM, anchor='ma')
        y += 118
    y += 6
    for line in subs:
        d.text((W // 2, y), line, font=fs, fill=SOFT, anchor='ma')
        y += 66
    # the phone: the whole screenshot with rounded corners, a dark rim and a soft shadow, above the bottom edge
    top = y + 56
    ph = H - top - 96
    pw = round(raw.width * ph / raw.height)
    shot = raw.convert('RGB').resize((pw, ph), Image.LANCZOS)
    r = round(pw * 0.092)
    mask = Image.new('L', (pw, ph), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, pw - 1, ph - 1], radius=r, fill=255)
    x0 = (W - pw) // 2
    shadow = Image.new('L', (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle([x0 - 10, top + 18, x0 + pw + 10, top + ph + 40], radius=r + 12, fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))
    im.paste((5, 10, 9), (0, 0), shadow)
    rim = 14
    ImageDraw.Draw(im).rounded_rectangle([x0 - rim, top - rim, x0 + pw + rim - 1, top + ph + rim - 1], radius=r + rim, fill=(8, 14, 12))
    im.paste(shot, (x0, top), mask)
    return im


def main(src, out):
    os.makedirs(out, exist_ok=True)
    for name in sorted(os.listdir(src)):
        m = re.match(r'(\d+)-([a-z-]+)\.png$', name)
        if not m or m.group(2) not in CAPTIONS:
            continue
        headline, sub = CAPTIONS[m.group(2)]
        frame(Image.open(os.path.join(src, name)), headline, sub).save(os.path.join(out, name), optimize=True)
        print('framed', name)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
