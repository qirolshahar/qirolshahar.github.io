#!/usr/bin/env python3
"""Draws the ring-road billboard posters (Godot v61): 2048x768 printed vinyl faces for made-up local firms.
Usage: python3 make_billboards.py OUT_DIR   (writes bb_0.webp ... bb_6.webp)"""
import math, random, sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 2048, 768
F = '/usr/share/fonts/opentype/inter/'


def font(name, size):
    return ImageFont.truetype(F + name, size)


def grad(c0, c1, vertical=False):
    im = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(im)
    n = H if vertical else W
    for i in range(n):
        t = i / (n - 1)
        c = tuple(int(c0[k] + (c1[k] - c0[k]) * t) for k in range(3))
        if vertical:
            d.line([(0, i), (W, i)], fill=c)
        else:
            d.line([(i, 0), (i, H)], fill=c)
    return im


def text(d, xy, s, f, fill, stroke=0, sfill=(0, 0, 0), anchor='la'):
    d.text(xy, s, font=f, fill=fill, stroke_width=stroke, stroke_fill=sfill, anchor=anchor)


def shadow_text(im, xy, s, f, fill, anchor='la', off=10, blur=8, alpha=150):
    sh = Image.new('RGBA', im.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((xy[0] + off, xy[1] + off), s, font=f, fill=(0, 0, 0, alpha), anchor=anchor)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    im.paste(sh, (0, 0), sh)
    ImageDraw.Draw(im).text(xy, s, font=f, fill=fill, anchor=anchor)


def finish(im, path):
    # a little vinyl grain and a darker edge, so it reads as a printed sheet in daylight
    rnd = random.Random(7)
    px = im.load()
    for _ in range(60000):
        x, y = rnd.randrange(W), rnd.randrange(H)
        r, g, b = px[x, y]
        v = rnd.randint(-10, 10)
        px[x, y] = (max(0, min(255, r + v)), max(0, min(255, g + v)), max(0, min(255, b + v)))
    vig = Image.new('L', (W, H), 0)
    vd = ImageDraw.Draw(vig)
    for i in range(40):
        vd.rectangle([i, i, W - 1 - i, H - 1 - i], outline=int(70 * (1 - i / 40)))
    im = Image.composite(Image.new('RGB', (W, H), (0, 0, 0)), im, vig)
    im.save(path, 'WEBP', quality=88)


def crown(d, cx, cy, s, col, gem):
    pts = [(cx - s, cy + s * 0.5), (cx - s, cy - s * 0.3), (cx - s * 0.5, cy + s * 0.05), (cx, cy - s * 0.6),
           (cx + s * 0.5, cy + s * 0.05), (cx + s, cy - s * 0.3), (cx + s, cy + s * 0.5)]
    d.polygon(pts, fill=col)
    d.rectangle([cx - s, cy + s * 0.55, cx + s, cy + s * 0.8], fill=col)
    for gx, gy in [(cx - s, cy - s * 0.38), (cx, cy - s * 0.7), (cx + s, cy - s * 0.38)]:
        d.ellipse([gx - s * 0.12, gy - s * 0.12, gx + s * 0.12, gy + s * 0.12], fill=col)
    for gx in (cx - s * 0.5, cx, cx + s * 0.5):
        d.ellipse([gx - s * 0.09, cy + s * 0.25, gx + s * 0.09, cy + s * 0.43], fill=gem)


def skyline(d, y, col, rnd):
    x = 0
    while x < W:
        w = rnd.randint(60, 150)
        h = rnd.randint(60, 260)
        d.rectangle([x, y - h, x + w, H], fill=col)
        x += w + rnd.randint(0, 12)


def poster0(p):  # QIROL SHAHAR / XUSH KELIBSIZ!
    im = grad((120, 8, 16), (196, 28, 36))
    d = ImageDraw.Draw(im)
    skyline(d, H, (92, 6, 14), random.Random(3))
    crown(d, 330, 330, 190, (246, 196, 52), (40, 150, 210))
    shadow_text(im, (600, 180), 'QIROL SHAHAR', font('InterDisplay-Black.otf', 172), (255, 255, 255))
    d = ImageDraw.Draw(im)
    text(d, (650, 430), 'XUSH KELIBSIZ!', font('InterDisplay-ExtraBold.otf', 150), (246, 196, 52))
    d.rectangle([650, 620, 1880, 634], fill=(246, 196, 52))
    finish(im, p)


def poster1(p):  # SAMARQAND NONI / issiq, har kuni
    im = grad((250, 214, 150), (226, 140, 40))
    d = ImageDraw.Draw(im)
    cx, cy, r = 1700, 430, 270
    d.ellipse([cx - r - 20, cy - r - 10, cx + r + 20, cy + r + 30], fill=(120, 60, 16))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(204, 126, 46))
    d.ellipse([cx - r * 0.55, cy - r * 0.55, cx + r * 0.55, cy + r * 0.55], fill=(236, 196, 120))
    rnd = random.Random(5)
    for ring in (0.18, 0.32, 0.46):
        for k in range(int(ring * 60)):
            a = k / int(ring * 60) * math.tau
            x, y = cx + math.cos(a) * r * ring, cy + math.sin(a) * r * ring
            d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(150, 84, 30))
    for k in range(3):  # steam
        x0 = cx - 120 + k * 120
        pts = [(x0 + math.sin(t / 8) * 22, cy - r - 20 - t * 3) for t in range(30)]
        d.line(pts, fill=(255, 255, 255), width=14)
    shadow_text(im, (110, 150), 'SAMARQAND', font('InterDisplay-Black.otf', 165), (110, 46, 10), off=6, alpha=90)
    d = ImageDraw.Draw(im)
    text(d, (110, 330), 'NONI', font('InterDisplay-Black.otf', 165), (110, 46, 10))
    text(d, (116, 570), 'issiq, har kuni', font('InterDisplay-SemiBoldItalic.otf', 110), (255, 248, 230))
    finish(im, p)


def poster2(p):  # TEZKOR TAKSI / 1050
    im = Image.new('RGB', (W, H), (250, 204, 20))
    d = ImageDraw.Draw(im)
    sq = 64
    for i in range(W // sq + 1):
        for j in range(2):
            if (i + j) % 2 == 0:
                d.rectangle([i * sq, H - 2 * sq + j * sq, i * sq + sq, H - sq + j * sq], fill=(20, 20, 20))
    # a taxi from the side: body, cabin, wheels, roof sign
    bx, by = 1300, 300
    d.rounded_rectangle([bx, by + 120, bx + 640, by + 280], 50, fill=(30, 30, 30))
    d.polygon([(bx + 130, by + 125), (bx + 220, by + 20), (bx + 470, by + 20), (bx + 560, by + 125)], fill=(30, 30, 30))
    d.polygon([(bx + 160, by + 120), (bx + 235, by + 40), (bx + 330, by + 40), (bx + 330, by + 120)], fill=(170, 210, 235))
    d.polygon([(bx + 350, by + 120), (bx + 350, by + 40), (bx + 455, by + 40), (bx + 530, by + 120)], fill=(170, 210, 235))
    d.rectangle([bx + 270, by - 30, bx + 420, by + 20], fill=(250, 204, 20), outline=(30, 30, 30), width=8)
    for wx in (bx + 140, bx + 500):
        d.ellipse([wx - 75, by + 205, wx + 75, by + 355], fill=(15, 15, 15))
        d.ellipse([wx - 35, by + 245, wx + 35, by + 315], fill=(180, 180, 180))
    text(d, (110, 110), 'TEZKOR TAKSI', font('InterDisplay-Black.otf', 170), (20, 20, 20))
    text(d, (110, 300), '1050', font('InterDisplay-Black.otf', 300), (200, 20, 20), stroke=10, sfill=(20, 20, 20))
    finish(im, p)


def poster3(p):  # QIROL MOTORS / yangi modellar
    im = grad((6, 16, 48), (22, 60, 140))
    d = ImageDraw.Draw(im)
    for k in range(9):  # speed streaks
        y = 470 + k * 26
        d.line([(980 - k * 40, y), (2048, y - 60)], fill=(80 + k * 10, 140 + k * 8, 230), width=5)
    # a sleek coupe silhouette in silver
    pts = [(1080, 560), (1150, 470), (1380, 420), (1520, 330), (1760, 320), (1900, 410), (1990, 440), (2000, 540), (1980, 565)]
    d.polygon(pts, fill=(196, 204, 214))
    d.polygon([(1430, 420), (1540, 345), (1740, 340), (1840, 415)], fill=(40, 60, 90))
    for wx in (1260, 1830):
        d.ellipse([wx - 85, 480, wx + 85, 650], fill=(18, 18, 22))
        d.ellipse([wx - 45, 520, wx + 45, 610], fill=(150, 160, 175))
    crown(d, 200, 230, 90, (230, 236, 245), (210, 40, 50))
    shadow_text(im, (330, 150), 'QIROL MOTORS', font('InterDisplay-Black.otf', 160), (255, 255, 255))
    d = ImageDraw.Draw(im)
    text(d, (340, 340), 'yangi modellar', font('InterDisplay-MediumItalic.otf', 110), (160, 200, 255))
    text(d, (340, 500), 'avtosalonda', font('InterDisplay-Bold.otf', 70), (255, 255, 255))
    finish(im, p)


def poster4(p):  # OSH MARKAZI / 2 km
    im = grad((10, 70, 34), (30, 120, 60))
    d = ImageDraw.Draw(im)
    # a plate of plov: dish, rice mound, carrots, meat
    cx, cy = 560, 450
    d.ellipse([cx - 380, cy - 130, cx + 380, cy + 190], fill=(240, 240, 236))
    d.ellipse([cx - 330, cy - 100, cx + 330, cy + 150], fill=(30, 90, 170))
    d.ellipse([cx - 280, cy - 170, cx + 280, cy + 110], fill=(236, 200, 120))
    rnd = random.Random(9)
    for _ in range(260):
        a = rnd.random() * math.tau
        rr = rnd.random() ** 0.5
        x, y = cx + math.cos(a) * 250 * rr, cy - 30 + math.sin(a) * 120 * rr
        c = (232, 120, 30) if rnd.random() < 0.35 else (250, 236, 200)
        d.line([(x, y), (x + rnd.randint(-14, 14), y + rnd.randint(-4, 4))], fill=c, width=6)
    for k in range(5):
        x, y = cx - 150 + k * 75, cy - 120 + (k % 2) * 30
        d.rounded_rectangle([x, y, x + 70, y + 46], 12, fill=(120, 60, 30))
    text(d, (1060, 110), 'OSH', font('InterDisplay-Black.otf', 200), (255, 255, 255))
    text(d, (1060, 310), 'MARKAZI', font('InterDisplay-Black.otf', 140), (255, 230, 120))
    # an arrow and the distance
    d.polygon([(1080, 560), (1520, 560), (1520, 510), (1640, 600), (1520, 690), (1520, 640), (1080, 640)], fill=(255, 255, 255))
    text(d, (1680, 545), '2 km', font('InterDisplay-Black.otf', 110), (255, 255, 255))
    finish(im, p)


def poster5(p):  # SHAHAR RADIOSI / 101.5 FM
    im = grad((40, 4, 60), (120, 30, 150))
    d = ImageDraw.Draw(im)
    cx, cy = 1660, 400
    for k in range(7):
        r = 70 + k * 60
        d.arc([cx - r, cy - r, cx + r, cy + r], -50, 50, fill=(240, 160, 255), width=16)
        d.arc([cx - r, cy - r, cx + r, cy + r], 130, 230, fill=(240, 160, 255), width=16)
    d.ellipse([cx - 60, cy - 60, cx + 60, cy + 60], fill=(255, 255, 255))
    text(d, (110, 120), 'SHAHAR', font('InterDisplay-Black.otf', 170), (255, 255, 255))
    text(d, (110, 300), 'RADIOSI', font('InterDisplay-Black.otf', 170), (255, 255, 255))
    text(d, (116, 500), '101.5 FM', font('InterDisplay-ExtraBold.otf', 170), (255, 210, 60))
    finish(im, p)


def poster6(p):  # MOVIY GUMBAZ / mehmonxona
    im = grad((4, 40, 70), (10, 110, 150), vertical=True)
    d = ImageDraw.Draw(im)
    rnd = random.Random(11)
    for _ in range(80):
        x, y = rnd.randrange(W), rnd.randrange(H // 2)
        s = rnd.randint(2, 5)
        d.ellipse([x - s, y - s, x + s, y + s], fill=(230, 245, 255))
    # a ribbed blue dome on a drum, with a gold finial
    cx, base = 1600, 640
    d.rectangle([cx - 260, base - 150, cx + 260, base + 130], fill=(230, 222, 200))
    for k in range(7):
        x = cx - 210 + k * 70
        d.rounded_rectangle([x, base - 120, x + 40, base + 60], 20, fill=(70, 110, 150))
    d.pieslice([cx - 280, base - 470, cx + 280, base - 30], 180, 360, fill=(20, 110, 200))
    for k in range(-3, 4):
        d.line([(cx + k * 40, base - 250), (cx + k * 80, base - 140)], fill=(80, 170, 240), width=10)
    d.line([(cx, base - 250), (cx, base - 330)], fill=(240, 200, 70), width=14)
    d.ellipse([cx - 24, base - 360, cx + 24, base - 312], fill=(240, 200, 70))
    text(d, (110, 140), 'MOVIY GUMBAZ', font('InterDisplay-Black.otf', 160), (255, 255, 255))
    text(d, (116, 340), 'mehmonxona', font('InterDisplay-SemiBoldItalic.otf', 120), (130, 220, 255))
    text(d, (116, 530), '★ ★ ★ ★', font('InterDisplay-Bold.otf', 90), (240, 200, 70))
    finish(im, p)


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for i, f in enumerate([poster0, poster1, poster2, poster3, poster4, poster5, poster6]):
        f(os.path.join(out, 'bb_%d.webp' % i))
