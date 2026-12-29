# Shirin at its real place (Dec 29): the core frame is the real bridge's own.  s across (east-south-east, to the right
# of the bridge going north), t along the bridge (north-north-east), origin where the bridge crosses the M37.
# Blender local coords: east = +x, north = +y, origin 39.71399/66.97000 = game (342.8, -6769.3).
import math, numpy as np
import frames as R                                  # the river frame (v2): R.w, R.to_st, R.bank_hi, R.bank_lo
OX, OZ = 342.8, -6769.3
def g2b(x, z): return (x - OX, OZ - z)
def b2g(e, n): return (OX + e, OZ - n)
PS_G = ((67.01045 - 66.966) * 85707.86, (39.653 - 39.70178) * 110990 + 52.0)   # bridge over the M37, game (Google +52 m: OSM)
O = np.array(g2b(*PS_G))
DB = np.array([180.0, 700.0]); DB /= np.linalg.norm(DB)                  # along the bridge (Blender e, n)
NB = np.array([DB[1], -DB[0]])                                          # to its right
ANGC = math.atan2(NB[1], NB[0])
def w(s, t): p = O + s * NB + t * DB; return (float(p[0]), float(p[1]))
def to_st(x, y): d = np.array([x, y]) - O; return (float(d @ NB), float(d @ DB))
def st2g(s, t): return b2g(*w(s, t))
def g2st(x, z): return to_st(*g2b(x, z))
def river_st(s, t): return R.to_st(*w(s, t))
def north_of_river(s, t, m=0.0):
    rs, rt = river_st(s, t); return rt > R.bank_hi(rs) + m
def south_of_river(s, t, m=0.0):
    rs, rt = river_st(s, t); return rt < R.bank_lo(rs) - m
def bank_t(s, which='hi'):
    """t (core) of the river's north (hi) / south (lo) bank on the line of constant s"""
    f = R.bank_hi if which == 'hi' else R.bank_lo
    prev = None
    for t in np.arange(-400, 900, 2.0):
        rs, rt = river_st(s, t)
        v = rt - f(rs)
        if prev is not None and prev < 0 <= v: return float(t)
        prev = v
    return None
# V14 (ChatGPT's model) on the core frame: its main street (x -205) on the bridge's line, its south end (y -250)
# where the deck comes down to the ground
AX, AY, T_EDGE = -205.0, -167.0, 583.0
def v14_to_st(x, y): return x - AX, y - AY + T_EDGE
def st_to_v14(s, t): return s + AX, t - T_EDGE + AY
def v14w(x, y): return w(*v14_to_st(x, y))
Z = 2.4
BW = 29.8
BT0, BT1 = -330.0, 500.0                      # the deck: from the south (near the railway) to Shirin's street
_knots_t = [BT0, -220.0, -80.0, 0.0, 70.0, 130.0, 250.0, 320.0, BT1]
_knots_z = [0.3, 4.5, 9.0, 9.8, 11.4, 12.0, 12.0, 11.0, Z + 0.05]
_tt = np.arange(BT0 - 20, BT1 + 21, 2.0)
_zz = np.interp(_tt, _knots_t, _knots_z)
_zz = np.convolve(np.pad(_zz, 12, mode='edge'), np.ones(25) / 25, 'valid')
def bridge_z(t): return float(np.interp(t, _tt, _zz))
# the district (the lens between the Qoradaryo and the canal road), game coords of its north edge and its ends
LENS_N = [(2981.0, -7078.0), (5699.0, -6118.0)]
LENS_X = (2980.0, 5700.0)
def in_lens(x, z, m=0.0):
    (x0, z0), (x1, z1) = LENS_N
    if not (LENS_X[0] + m <= x <= LENS_X[1] - m): return False
    zn = z0 + (z1 - z0) * (x - x0) / (x1 - x0)
    s, t = g2st(x, z)
    return z > zn + m and north_of_river(s, t, 25.0 + m)
