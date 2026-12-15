"""Builds the city panorama the sky shows in reflections, from the six faces that `godot -- --bakepano=dir` saves.
Run: python3 tools/make_city_pano.py DIR textures/env/city_refl.jpg
Equirectangular, longitude = atan2(x, -z), latitude = asin(y), the same mapping the sky shader samples with."""
import sys
import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
W, H = 2048, 1024
F = {"px": ((1, 0, 0), (0, 1, 0)), "nx": ((-1, 0, 0), (0, 1, 0)), "pz": ((0, 0, 1), (0, 1, 0)),
     "nz": ((0, 0, -1), (0, 1, 0)), "py": ((0, 1, 0), (0, 0, -1)), "ny": ((0, -1, 0), (0, 0, 1))}
lon = (np.arange(W) + 0.5) / W * 2 * np.pi - np.pi
lat = np.pi / 2 - (np.arange(H) + 0.5) / H * np.pi
lo, la = np.meshgrid(lon, lat)
d = np.stack([np.cos(la) * np.sin(lo), np.sin(la), -np.cos(la) * np.cos(lo)], -1)
res = np.zeros((H, W, 3), np.float32)
best = np.full((H, W), -1.0)
for k, (f, up) in F.items():
    f = np.array(f, float); up = np.array(up, float)
    r = np.cross(f, up); r /= np.linalg.norm(r)
    u = np.cross(r, f)
    img = np.asarray(Image.open(f"{src}/face_{k}.png").convert("RGB"), np.float32)
    n = img.shape[0]
    t = d @ f
    m = (t > best) & (t > 0)
    x = (d @ r)[m] / t[m]
    y = (d @ u)[m] / t[m]
    i = np.clip(((x + 1) / 2 * n).astype(int), 0, n - 1)
    j = np.clip(((1 - y) / 2 * n).astype(int), 0, n - 1)
    res[m] = img[j, i]
    best[m] = t[m]
Image.fromarray(res.clip(0, 255).astype(np.uint8)).save(out, quality=88)
print("pano", out, res.mean(axis=(0, 1)))
