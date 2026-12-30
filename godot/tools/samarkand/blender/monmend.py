"""monmend.py l_mon.webp : thin cracks between the pieces of the monuments' light, where nothing was worked out (black in the sun's
and the sky's light at once), take the light of what is round them. Run once after light.py."""
import sys, numpy as np, cv2
from PIL import Image
p = sys.argv[1]; I = np.asarray(Image.open(p).convert('RGB')).copy(); H = I.shape[1]
for k in range(I.shape[0] // H):
    a = I[k * H:(k + 1) * H]; hole = ((a[..., 0] < 32) & (a[..., 1] < 44)).astype(np.uint8)
    # a crack may run into the dark beside the wall: what is thin is looked at by itself
    e = np.ones((25, 25), np.uint8); hole &= 1 - cv2.dilate(cv2.erode(hole, e), np.ones((27, 27), np.uint8))
    c, lab, st, _ = cv2.connectedComponentsWithStats(hole, connectivity=8); bad = np.zeros_like(hole)
    # only what lies in the light: a crack in a bright wall, not the dark between the pieces or under the ground
    for i in range(1, c):
        x, y, w, h, area = st[i]
        if area > 4000 or w * h > 30000: continue
        X, Y = max(x - 3, 0), max(y - 3, 0); m = (lab[Y:y + h + 3, X:x + w + 3] == i).astype(np.uint8); rim = (cv2.dilate(m, np.ones((5, 5), np.uint8)) > 0) & (a[Y:y + h + 3, X:x + w + 3, 1] >= 60)
        if rim.sum() and np.median(a[Y:y + h + 3, X:x + w + 3, 0][rim]) > 70 and np.median(a[Y:y + h + 3, X:x + w + 3, 1][rim]) > 80: bad[Y:y + h + 3, X:x + w + 3] |= m
    bad = cv2.dilate(bad, np.ones((3, 3), np.uint8)); I[k * H:(k + 1) * H] = cv2.inpaint(a, bad, 3, cv2.INPAINT_TELEA); print('sheet', k, 'mended', int(bad.sum()))
Image.fromarray(I).save(p, quality=95, method=4)
