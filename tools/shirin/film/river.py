"""How far each place by the Qoradaryo is from the water's edge (+ on land, - in the water, 40 m each way), for its banks and shallows.
python river.py SHIRIN.glb OUT.webp      picture: bridge frame, x -5900..3000, y 0..1250, 4 m a point"""
import sys, numpy as np, cv2, bridge_frame as bf
X0, Y0, W, H, U = -5900., 0., 2225, 313, 4.
m = np.zeros((H * 4, W * 4), np.uint8)
for nm, mat, V, n, t in bf.read(sys.argv[1]):
    if mat == 'suv_qoradaryo': [cv2.fillConvexPoly(m, np.round((q[:, :2] - [X0, Y0]) * 4 / U * 16).astype(np.int32), 255, shift=4) for q in V[t]]
for nm, mat, V, n, t in bf.read(sys.argv[1]):
    if mat in ('qum', 'shagal'): [cv2.fillConvexPoly(m, np.round((q[:, :2] - [X0, Y0]) * 4 / U * 16).astype(np.int32), 0, shift=4) for q in V[t]]
m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)); d = (cv2.distanceTransform(255 - m, 2, 5) - cv2.distanceTransform(m, 2, 5)); d = cv2.resize(d, (W, H), interpolation=cv2.INTER_AREA)
from PIL import Image
Image.fromarray(np.clip(127.5 + d / 40 * 127.5, 0, 255).astype(np.uint8)).save(sys.argv[2], lossless=True); print('river', (m > 0).mean().round(3), d.min(), d.max())
