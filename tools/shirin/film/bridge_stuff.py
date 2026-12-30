"""The photographed materials of the bridge as one sheet (CC0, Poly Haven): each toned to what the thing is in this light.
python bridge_stuff.py DIR_WITH_JPGS OUTDIR"""
import sys, numpy as np
from PIL import Image
P, D = sys.argv[1] + '/', sys.argv[2] + '/'
L = [('concrete_wall_008', (.42, .405, .37), .8), ('wood_textured_concrete', (.34, .32, .285), .8), ('concrete_floor_worn_001', (.37, .36, .335), 1.0), ('rectangular_paving', (.37, .315, .26), .9), ('japanese_cedar_planks', (.30, .155, .070), .9),
     ('wood_planks_grey', (.235, .195, .155), 1.0), ('dry_river_pebbles', (.31, .275, .225), .9), ('rock_wall_10', (.27, .24, .20), .8), ('gravelly_sand', (.42, .345, .25), .9), ('asphalt_02', (.115, .115, .114), .9), ('asphalt_04', (.150, .148, .145), 1.1)]
A, N = [], []
for n, c, k in L:
    a = (np.asarray(Image.open(P + n + '_diff.jpg').convert('RGB').resize((1024, 1024), 3)).astype(float) / 255) ** 2.2; l = a @ [.2126, .7152, .0722]; d = (l / l.mean()) ** k; h = a / np.maximum(l, 1e-4)[..., None]; h = np.clip(h / np.median(h, axis=(0, 1)).clip(.02), .6, 1.6)
    A.append((np.clip(np.array(c) * d[..., None] * (1 + .5 * (h - 1)), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)); N.append(np.asarray(Image.open(P + n + '_nor_gl.jpg').convert('RGB').resize((512, 512), 1)))
Image.fromarray(np.vstack(A)).save(D + 'stuff.webp', quality=88, method=4); Image.fromarray(np.vstack(N)).save(D + 'stuffn.webp', quality=90, method=4)
