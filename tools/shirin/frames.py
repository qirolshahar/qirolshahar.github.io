import json, math, numpy as np
R = json.load(open('/home/user/sc/river2.json'))
ANG = math.radians(R['ang'])
CA, SA = math.cos(ANG), math.sin(ANG)
ST = np.array(R['stations'])
S_, LO_, HI_ = ST[:, 0], ST[:, 1], ST[:, 2]
MPP = 156543.03392 * math.cos(math.radians(39.71399)) / 2 ** 14


def w(s, t):
    return (s * CA - t * SA, s * SA + t * CA)


def to_st(x, y):
    return (x * CA + y * SA, -x * SA + y * CA)


def px(pxx, pyy):
    """pixel in east OSM screenshot (centre 39.71399/66.97) -> local metres"""
    return ((pxx - 895) * MPP, (434 - pyy) * MPP)


def smooth(a, n):
    k = np.ones(n) / n
    p = np.pad(a, (n // 2, n - 1 - n // 2), mode='edge')
    return np.convolve(p, k, mode='valid')


HI_S = smooth(np.maximum.accumulate(HI_) * 0 + HI_, 15)  # ~600 m window
LO_S = smooth(LO_, 7)


def bank_hi(s):
    return float(np.interp(s, S_, HI_))


def bank_lo(s):
    return float(np.interp(s, S_, LO_))


def ref_u(s):
    return float(np.interp(s, S_, HI_S)) + 34.0


def P(s, u):
    """district coords: s along river, u inland from embankment ref"""
    return w(s, ref_u(s) + u)


Z = 2.4
ring_px = [(350, 680), (500, 610), (660, 548), (793, 510), (927, 473), (1000, 481), (1107, 525), (1333, 610), (1440, 640), (1700, 700)]
_rp = [to_st(*px(*p)) for p in ring_px]
T_RING = float(np.interp(0.0, [a for a, b in _rp], [b for a, b in _rp]))
RU0 = ref_u(0.0)
T_RAB = RU0 + 180.0          # roundabout centre on Shirin side
BT1 = T_RAB - 42.0           # bridge lands at the roundabout
BT0 = min(BT1 - 780.0, T_RING - 115.0)  # 780 m bridge + approach over the ring road
_knots_t = [BT0, T_RING - 45, T_RING + 45, bank_lo(0) - 20, RU0 + 10, RU0 + 32, BT1]
_knots_z = [0.25, 8.6, 9.6, 12.0, 12.0, 9.8, Z + 0.05]
_tt = np.arange(BT0 - 20, BT1 + 21, 2.0)
_zz = np.interp(_tt, _knots_t, _knots_z)
_zz = smooth(_zz, 25)
def bridge_z(t):
    return float(np.interp(t, _tt, _zz))

BR_S = 0.0
