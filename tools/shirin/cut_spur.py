# The road to Shirin begins where the streets of the strip end (v146: beyond the bridge over the railway on Motrid street,
# before that at the town's border): what lies before that place is a street of the city now.
#   python3 cut_spur.py OLD_ROAD.json NET.json NET.bin END_X,END_Z OUT_ROAD.json
# The first half kilometre comes down evenly from the height of the street to the old road's.
import json, sys, numpy as np
old, nj, nb, end, out = sys.argv[1:6]
R = json.load(open(old)); n = json.load(open(nj)); N = n['north']; L = n['land']; raw = open(nb, 'rb').read(); a = n['area']; c = L['nx'] * L['nz']
SH = np.frombuffer(raw, '<f4', N['nx'] * N['nz'], c * 4 + 2 * int(a[2] - a[0]) * int(a[3] - a[1])).reshape(N['nz'], N['nx'])
def hy(x, z):
    u = (x - N['x0']) / N['step']; v = (z - N['z0']) / N['step']; i, j = int(u), int(v); u -= i; v -= j
    return SH[j, i] + (SH[j, i+1] - SH[j, i]) * u + (SH[j+1, i] - SH[j, i]) * v if u + v < 1 else SH[j+1, i+1] + (SH[j+1, i] - SH[j+1, i+1]) * (1 - u) + (SH[j, i+1] - SH[j+1, i+1]) * (1 - v)
ex, ez = map(float, end.split(',')); P = np.array(R['spur']['line'], float).reshape(-1, 3); at = R['at']
d = np.hypot(P[:, 0] + at[0] - ex, P[:, 2] + at[2] - ez); k = int(d.argmin()); print('cut', k, 'of', len(P), 'nearest', d[k].round(2))
Q = P[k:].copy(); m = min(len(Q), 60)
# sideways it leaves from the middle of the street, within sixty metres it is on its old line
w = 1 - np.linspace(0, 1, m) ** 2 * (3 - 2 * np.linspace(0, 1, m)); off = np.array([ex - at[0] - Q[0, 0], ez - at[2] - Q[0, 2]]); Q[:m, 0] += off[0] * w; Q[:m, 2] += off[1] * w
y0 = hy(ex, ez) - at[1]; B = 620; t = np.clip(np.arange(len(Q)) / B, 0, 1); t = t * t * (3 - 2 * t); Q[:, 1] = Q[:, 1] * t + (y0 + (Q[0, 1] - Q[0, 1])) * (1 - t)
s = np.hypot(np.diff(Q[:, 0]), np.diff(Q[:, 2])); print('from', y0.round(2), 'to', P[k + B, 1].round(2), 'steepest %', (np.abs(np.diff(Q[:, 1]) / s)[:B + 20].max() * 100).round(1))
R['spur']['line'] = [round(float(v), 3) for v in Q.ravel()]; R['spur']['half'] = R['spur']['half'][k:]
# how sharply it bends, the sun on it (all open) and its length go with it, or the police and whoever drives by them look at the wrong place
R['spur']['k'] = R['spur']['k'][k:]; R['spur']['shade'] = [1.0] * (((len(Q) + 1) // 2 + 1) * 5); R['spur']['len'] = round(float(s.sum()), 2)
R['ground_end'] -= k; R['deck'] = [v - k for v in R['deck']]; R['ramp'] = [v - k for v in R['ramp']]; R['cut'] = R.get('cut', 0) + k; R['fresh'] = B
json.dump(R, open(out, 'w'), separators=(',', ':'))
