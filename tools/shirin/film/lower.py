# the fields' land goes under the district's plateau (h 1.4 at most), so that no field shows through its lawns
import json, math, sys, numpy as np, shapely
from shapely.geometry import Polygon, box
M = sys.argv[1]; r = json.load(open(M + '/road.json'))['land']; raw = np.fromfile(M + '/land.dat', '<f4'); n = r['nx'] * r['nz']; print('floats', len(raw), 'net', n)
H = raw[:n].reshape(r['nz'], r['nx']); X, Z = np.meshgrid(r['x'] + np.arange(r['nx']) * r['step'], r['z'] + np.arange(r['nz']) * r['step'])
DB = np.array([180., 700.]) / math.hypot(180, 700); NB = np.array([DB[1], -DB[0]]); O = np.array([(67.01045 - 66.966) * 85707.86 - 342.8, -6769.3 - ((39.653 - 39.70178) * 110990 + 52.)])
e = np.stack([X - 342.8, -(Z + 6769.3)], -1) - O; U = e @ NB + 900; V = e @ DB - 250
bank = np.interp(U, [-560, -420, -300, -50, 420, 560, 700, 950, 1200, 1450, 1700], [95, 80, 38, 0, 0, 2, 4, 14, 56, 110, 156])
in_ = ((U > -575) & (U < 545) & (V > bank + 6) & (V < 1235)) | ((U >= 545) & (U < 1716) & (V > bank + 20) & (V < 812)); h = H + 66
print('inside', in_.sum(), 'heights', np.percentile(h[in_], [0, 5, 25, 50, 75, 95, 100]).round(1), 'above 2.3:', int((h[in_] > 2.3).sum()))
H[in_] = np.minimum(H[in_], -66 + 1.4)
if len(sys.argv) > 2: raw.tofile(M + '/land.dat'); print('written')
