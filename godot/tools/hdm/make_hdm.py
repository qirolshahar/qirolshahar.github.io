"""HDM05 (CC BY-SA 3.0) clips for Qirol Shahar, retargeted onto the game's Rocketbox skeleton.
Writes <out>.meta.dat / <out>.f32.dat; tools/hdm_moves.gd turns them into mo/hdm_moves.res.
Needs numpy and scipy; HDM05_DIR = the unpacked HDM05_cut_amc folder (from the HDM05 site's "cuts" ASF/AMC zip);
sk.json = the hero skeleton's rest (tools/hdm/skdump.gd writes it).
  python3 tools/hdm/make_hdm.py /tmp/hdm  &&  godot --headless --path . --script res://tools/hdm_moves.gd -- /tmp/hdm"""
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build import *

def slerp_frames(Q, H, n_out):
    n = len(Q); Qo = np.zeros((n_out,) + Q.shape[1:], np.float32); Ho = np.zeros((n_out, 3), np.float32)
    for k in range(n_out):
        x = k * (n - 1) / (n_out - 1); i = min(int(x), n - 2); t = x - i
        for b in range(Q.shape[1]):
            a = Rot.from_quat(Q[i, b]); c = Rot.from_quat(Q[i + 1, b])
            Qo[k, b] = (a * Rot.from_rotvec(t * (a.inv() * c).as_rotvec())).as_quat()
        Ho[k] = H[i] * (1 - t) + H[i + 1] * t
    return Qo, Ho

def walk_loop(actor, idx, s_lo=30, cls='walk4StepsRstart'):
    Q, R0, _ = clip(actor, cls, idx)
    n = len(Q)
    best = None
    for L in range(26, 44):
        for s in range(s_lo, n - L - 2):
            d = np.mean(1 - np.abs(np.sum(Q[s, 1:] * Q[s + L, 1:], -1)))
            # the hips' height and sway should match too
            d += 1e-4 * np.sum((R0[s, 2] - R0[s + L, 2]) ** 2)
            if best is None or d < best[0]:
                best = (d, s, L)
    d, s, L = best
    q = Q[s:s + L + 1].copy(); r = R0[s:s + L + 1].copy()
    # walk on the spot: take the steady travel away, keep the sway and bob
    t = np.arange(L + 1)
    vel = (r[-1] - r[0]) / L
    r[:, :2] -= np.outer(t, vel[:2])
    # close the loop: spread the end's mismatch over the cycle
    for b in range(q.shape[1]):
        e = (Rot.from_quat(q[0, b]) * Rot.from_quat(q[-1, b]).inv()).as_rotvec()
        for k in range(L + 1):
            q[k, b] = (Rot.from_rotvec(e * k / L) * Rot.from_quat(q[k, b])).as_quat()
    r[:, 2] -= np.linspace(0, r[-1, 2] - r[0, 2], L + 1)
    q, r = q[:-1], r[:-1]
    qq, hh = norm_clip(q, r, ref=0, h_from=list(range(L)), floor_frames=list(range(L)))
    hh[:, :2] -= hh[:, :2].mean(0)
    return qq, hh, d, s, L, np.linalg.norm(vel[:2]) * 30 / 100

clips = []
# sitting down on a chair and getting up again (actor bd, takes 2)
Q, R0, _ = clip('bd', 'sitDownChair', 2, f0=24)
n = len(Q); sQ, sH = norm_clip(Q, R0, ref=n - 1, h_from=list(range(n - 10, n)), floor_frames=[0]); sH[:, 2] -= sH[0, 2]
clips.append(('Sit down', sQ, sH, {}))
Q, R0, _ = clip('bd', 'standUpSitChair', 2)
m = len(Q); uQ, uH = norm_clip(Q, R0, ref=0, h_from=list(range(0, 10)), floor_frames=[m - 1]); uH[:, 2] -= uH[-1, 2]
uQ, uH = uQ[24:], uH[24:] - uH[24] * [1, 1, 0]
clips.append(('Stand up', uQ, uH, {}))
# a jump (actor bd, "jumpDown" take 1: knees bend, push off, the body in the air, the landing taken in the knees)
Q, R0, _ = clip('bd', 'jumpDown', 1)
jQ, jH = norm_clip(Q, R0, ref=0, floor_frames=[0])
stand0 = jH[0, 2]
# crouch and push-off: frames 6..20, played a little quicker (0.34 s) so the take-off meets the game's push
a, b = 6, 21
cq, ch = slerp_frames(jQ[a:b], jH[a:b], 11); ch[:, 2] -= stand0
clips.append(('Jump start', cq, ch, {}))
# in the air: from just before take-off to just before the feet meet the ground; the body rides on the game's own arc
aq, ah = jQ[16:39].copy(), jH[16:39].copy(); ah[:, 2] = ch[-1, 2]
# its travel over the ground is the game's to make: keep only the hips' sway about a steady line
ah[:, :2] -= np.outer(np.arange(len(ah)), (ah[-1, :2] - ah[0, :2]) / (len(ah) - 1))
clips.append(('Jump (in air)', aq, ah, {}))
# the landing: from touch-down to standing again, measured from the standing at its end
lq, lh = jQ[39:63].copy(), jH[39:63].copy(); lh[:, 2] -= jH[-1, 2]
clips.append(('Jump land', lq, lh, {}))
# a walk (actor bd, a steady stride cut from the middle of "walk4StepsRstart" take 3, closed into a loop)
wq, wh, d, s0, L, v = walk_loop('bd', 3)
clips.append(('WalkC', wq, wh, {'loop': True, 'speed': float(v)}))
for c in clips:
    print(c[0], len(c[1]), 'hip z', ' '.join(str(int(round(z))) for z in c[2][:, 2]))
save(sys.argv[1] if len(sys.argv) > 1 else 'hdm', clips)

