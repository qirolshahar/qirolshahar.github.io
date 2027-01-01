"""Six square pictures (tools/cars/pano.gd) -> one picture all round (longitude atan2(x, -z), latitude asin y): python3 pano.py DIR OUTDIR [name ...]"""
import sys, glob, os, numpy as np, cv2
src, out = sys.argv[1:3]; W, H = 2048, 1024
lo, la = np.meshgrid((np.arange(W) + .5) / W * 2 * np.pi - np.pi, np.pi / 2 - (np.arange(H) + .5) / H * np.pi)
d = np.stack([np.cos(la) * np.sin(lo), np.sin(la), -np.cos(la) * np.cos(lo)], -1)
F = dict(px=((1, 0, 0), (0, 1, 0)), nx=((-1, 0, 0), (0, 1, 0)), pz=((0, 0, 1), (0, 1, 0)), nz=((0, 0, -1), (0, 1, 0)), py=((0, 1, 0), (0, 0, -1)), ny=((0, -1, 0), (0, 0, 1)))
for name in sys.argv[3:] or sorted({os.path.basename(f)[:-7] for f in glob.glob(src + '/*_px.png')}):
    res = np.zeros((H, W, 3), 'f4'); best = np.full((H, W), -1.)
    for k, (f, up) in F.items():
        f = np.array(f, float); up = np.array(up, float); r = np.cross(f, up); a = cv2.imread(f'{src}/{name}_{k}.png').astype('f4'); n = a.shape[0]
        t = d @ f; m = (t > best) & (t > .3); q = np.maximum(t, .3); x = (d @ r) / q; y = (d @ up) / q
        g = cv2.remap(cv2.GaussianBlur(a, (0, 0), .6), ((x + 1) / 2 * n - .5).astype('f4'), ((1 - y) / 2 * n - .5).astype('f4'), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE); res[m] = g[m]; best[m] = t[m]
    # the road right under one's feet is an even grey: no painted line may wrap round every bumper
    low = np.clip((-la - .30) / .30, 0, 1)[..., None]; road = np.median(res[int(H * .66):int(H * .86)].reshape(-1, 3), 0); res = res * (1 - low) + (.25 * cv2.GaussianBlur(res, (0, 0), 60) + .75 * road) * low
    cv2.imwrite(f'{out}/street_{name}.webp', res.clip(0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 86]); print(name, res.mean((0, 1)).round())
