"""Builds one engine set's loops (sfx/engines/SET/engine_on_*.wav, engine_off_*.wav) from steady-rpm recordings.

The recordings are one file per rpm (name-N.wav with N*1000 rpm), as in Stunt Rally 3's data/sounds/engines
(CC-BY 4.0, by CryHam, recorded from engine-sim). Each game layer takes the nearest recording, shifts it to the
layer's exact rpm by resampling, keeps a seamless loop, and makes a softer off-throttle copy (less top end, a little
uneven). Usage: python3 tools/import_engine.py SRC_DIR SET_NAME [SET_NAME ...]   (the game maps car models to sets in
scripts/soundscape.gd, ENGINE_OF)
"""
import os, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sfx as M   # SR, ENGINE_RPMS, write_loop, filters

SR = M.SR


def load(path):
    w = wave.open(path)
    x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768.0
    if w.getnchannels() == 2:
        x = x.reshape(-1, 2).mean(1)
    return x, w.getframerate()


def resample(x, sr_in, ratio):
    """returns x at SR, played `ratio` times faster (ratio<1 lowers the pitch)"""
    n_out = int(round(len(x) * SR / sr_in / ratio))
    X = np.fft.rfft(x)
    k = n_out // 2 + 1
    Y = np.zeros(k, complex)
    m = min(k, len(X))
    Y[:m] = X[:m]
    return np.fft.irfft(Y, n_out) * n_out / len(x)


def make_loop(y, secs=2.0, fade=0.12):
    """a seamless loop from the steady middle of the recording: its end fades into the audio just before its start"""
    f = int(SR * fade)
    n = min(int(SR * secs), len(y) - f - int(SR * 0.4))
    s = (len(y) - n + f) // 2
    seg = y[s: s + n].copy()
    w = np.linspace(0, 1, f)
    seg[-f:] = seg[-f:] * (1 - w) + y[s - f: s] * w    # same engine, steady rpm: a plain crossfade keeps the level
    return seg - seg.mean()


def import_set(src, name):
    M.OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sfx", "engines", name)
    os.makedirs(M.OUT, exist_ok=True)
    recs = {}
    for fn in os.listdir(src):
        if fn.startswith(name + "-") and fn.endswith(".wav"):
            try:
                k = int(fn[len(name) + 1:-4])
            except ValueError:
                continue
            if k > 0:
                recs[k * 1000] = os.path.join(src, fn)
    rng = np.random.default_rng(7)
    for r in M.ENGINE_RPMS:
        r0 = min(recs, key=lambda q: abs(np.log(q / r)))
        x, sr = load(recs[r0])
        y = resample(x, sr, r / r0)
        loop = make_loop(y)
        f = M.freqs(len(loop))
        on = M.shape_circular(loop, M.highpass_resp(f, 30, 2))
        M.write_loop("engine_on_%d" % r, on, 0.24)
        # off throttle: the same engine with the top end gone and a slight unevenness
        off = M.shape_circular(loop, M.highpass_resp(f, 30, 2) * M.lowpass_resp(f, 700 + r * 0.12, 2))
        wob = 1 + 0.08 * M.shape_circular(rng.standard_normal(len(off)), M.lowpass_resp(f, 12, 2)) / 0.05
        M.write_loop("engine_off_%d" % r, off * np.clip(wob, 0.6, 1.4), 0.17)
        print(name, r, "from", os.path.basename(recs[r0]), "x%.3f" % (r / r0))


def main():
    for name in sys.argv[2:]:
        import_set(sys.argv[1], name)


if __name__ == "__main__":
    main()
