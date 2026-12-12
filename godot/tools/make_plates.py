"""Uzbek number plates (region | A 123 BC | flag + UZ) drawn as PNGs for the cars. Run: python3 tools/make_plates.py"""
import random
from PIL import Image, ImageDraw, ImageFont
FONT = '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'
random.seed(7)
L = 'ABDEKMNOPRSTXYZ'
REG = ['01', '10', '20', '25', '30', '40', '50', '60', '70', '75', '80', '85', '90', '95']
S = 2
for k, reg in enumerate(REG):
    W, H = 520 * S, 112 * S
    im = Image.new('RGB', (W, H), 'white')
    d = ImageDraw.Draw(im)
    d.rectangle([5 * S, 5 * S, W - 5 * S, H - 5 * S], outline='#111', width=7 * S)
    d.line([98 * S, 8 * S, 98 * S, 104 * S], fill='#111', width=4 * S)
    d.line([428 * S, 8 * S, 428 * S, 104 * S], fill='#111', width=4 * S)

    def text(t, cx, maxw, size=86):
        f = ImageFont.truetype(FONT, size * S)
        bb = d.textbbox((0, 0), t, font=f)
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        layer = Image.new('L', (tw + 20, th + 20), 0)
        ImageDraw.Draw(layer).text((10 - bb[0], 10 - bb[1]), t, font=f, fill=255)
        nw = min(tw, maxw * S)
        layer = layer.resize((nw + 20, th + 20))
        im.paste('black', (int(cx * S - (nw + 20) / 2), int(59 * S - (th + 20) / 2)), layer)
    text(reg, 52, 76)
    num = random.choice(L) + ' ' + ''.join(random.choice('0123456789') for _ in range(3)) + ' ' + random.choice(L) + random.choice(L)
    text(num, 263, 315)
    fx, fy, fw, fh = 442 * S, 18 * S, 62 * S, 40 * S
    d.rectangle([fx, fy, fx + fw, fy + fh // 3], fill='#1eb5e0')
    d.rectangle([fx, fy + fh // 3, fx + fw, fy + 2 * fh // 3], fill='white')
    d.rectangle([fx, fy + 2 * fh // 3, fx + fw, fy + fh], fill='#2fae3c')
    d.rectangle([fx, fy + fh // 3 - S, fx + fw, fy + fh // 3 + S], fill='#d0262c')
    d.rectangle([fx, fy + 2 * fh // 3 - S, fx + fw, fy + 2 * fh // 3 + S], fill='#d0262c')
    d.ellipse([fx + 4 * S, fy + 2 * S, fx + 13 * S, fy + 11 * S], fill='white')
    d.ellipse([fx + 7 * S, fy + 2 * S, fx + 15 * S, fy + 10 * S], fill='#1eb5e0')
    f = ImageFont.truetype(FONT, 34 * S)
    bb = d.textbbox((0, 0), 'UZ', font=f)
    d.text((fx + fw / 2 - (bb[2] - bb[0]) / 2 - bb[0], 86 * S - (bb[3] - bb[1]) / 2 - bb[1]), 'UZ', font=f, fill='#1d4fb0')
    im = im.resize((512, 112), Image.LANCZOS)
    im.save('textures/plates/plate_%02d.png' % k, optimize=True)
print('ok')
