# the river east of the airport, traced off Google's satellite view (z15, 3.996 m/px, centre 39.71/67.013 at px 732,411)
import json, numpy as np
import frames as R
def img2g(x, y): return (3809.7 + (x - 677.3) * 3.996, -5414.1 + 52.0 + (y - 639.3) * 3.996)   # (+52: Google -> OSM, M37 match)
OX, OZ = 342.8, -6769.3
tr = [(440, 515, 545), (480, 525, 555), (520, 535, 562), (560, 545, 572), (600, 555, 587), (640, 565, 601), (680, 575, 613), (720, 582, 618), (760, 585, 621), (800, 586, 622),
      (850, 588, 626), (900, 592, 630), (950, 602, 642), (1000, 625, 668), (1050, 645, 688), (1100, 663, 704), (1150, 680, 720),
      (1200, 699, 740), (1250, 714, 751), (1300, 729, 762), (1350, 740, 771), (1400, 750, 779), (1450, 760, 786)]
pts = []
for x, yn, ys in tr:
    for y, k in ((yn, 'hi'), (ys, 'lo')):
        gx, gz = img2g(x, y); e, n = gx - OX, OZ - gz
        s, t = R.to_st(e, n); pts.append((k, s, t))
hi = sorted([(s, t) for k, s, t in pts if k == 'hi']); lo = sorted([(s, t) for k, s, t in pts if k == 'lo'])
ss = np.arange(-2163.2, 7000, 40.0)
S_, LO_, HI_ = R.S_, R.LO_, R.HI_
st = []
S_JOIN0, S_JOIN1 = 2350.0, 2640.0
for s in ss:
    lv = float(np.interp(s, [p[0] for p in lo], [p[1] for p in lo])); hv = float(np.interp(s, [p[0] for p in hi], [p[1] for p in hi]))
    if s <= S_[-1]:
        l0, h0 = float(np.interp(s, S_, LO_)), float(np.interp(s, S_, HI_))
        u = float(np.clip((s - S_JOIN0) / (S_JOIN1 - S_JOIN0), 0, 1)); u = u * u * (3 - 2 * u)
        lv, hv = l0 + (lv - l0) * u, h0 + (hv - h0) * u
    st.append([float(s), lv, hv])
json.dump({'ang': -21.8, 'stations': st, 'join': [S_JOIN0, S_JOIN1]}, open('/home/user/sc/river2.json', 'w'))
for k, s, t in pts[::4]: print(k, round(s), round(t), 'v2', round(R.bank_lo(s)) if k == 'lo' else round(R.bank_hi(s)))
