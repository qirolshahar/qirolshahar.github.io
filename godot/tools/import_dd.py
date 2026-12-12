"""Builds the "dd" engine set and a few car sounds from the packs the owner gave (Drive & Destroy SFX Lite by
Rasterloom; Vehicles Engines SFX Free Lite; free arcade racing sounds - all free for use in games, not to be
redistributed on their own). The four sedan loops (idle, low, mid, high) are already seamless: each of the six game
layers takes the nearest one and shifts it to the layer's rpm by circular resampling, so it stays seamless.
Usage: python3 tools/import_dd.py DD_DIR VEHICLES_WAV_DIR
"""
import os, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sfx as M
from import_engine import load, resample

SR = M.SR
BASE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sfx")
NATIVE = {"idle": 850.0, "low": 1800.0, "mid": 3300.0, "high": 5600.0}   # the rpm each recording stands for


def engine(dd):
    M.OUT = os.path.join(BASE, "engines", "dd")
    os.makedirs(M.OUT, exist_ok=True)
    rng = np.random.default_rng(11)
    for r in M.ENGINE_RPMS:
        k = min(NATIVE, key=lambda q: abs(np.log(NATIVE[q] / r)))
        x, sr = load(os.path.join(dd, "DD_engine_sedan_%s_01.wav" % k))
        y = resample(x, sr, r / NATIVE[k])
        y -= y.mean()
        f = M.freqs(len(y))
        on = M.shape_circular(y, M.highpass_resp(f, 30, 2) * M.lowpass_resp(f, 7000, 2))
        M.write_loop("engine_on_%d" % r, on, 0.24)
        off = M.shape_circular(y, M.highpass_resp(f, 30, 2) * M.lowpass_resp(f, 600 + r * 0.12, 2))
        wob = 1 + 0.08 * M.shape_circular(rng.standard_normal(len(off)), M.lowpass_resp(f, 12, 2)) / 0.05
        M.write_loop("engine_off_%d" % r, off * np.clip(wob, 0.6, 1.4), 0.17)
        print("dd", r, "from", k, "x%.3f" % (r / NATIVE[k]))


def one(src, name, peak=0.89, lp=None):
    x, sr = load(src)
    y = resample(x, sr, 1.0)
    if lp:
        f = M.freqs(len(y))
        y = M.shape_circular(y, M.lowpass_resp(f, lp, 2))
    n = int(SR * 0.01)
    y[-n:] *= np.linspace(1, 0, n)
    M.OUT = BASE
    M.write_wav(name, y, peak)
    print(name, "%.2fs" % (len(y) / SR))


def skid_loop(srcs):
    """a steady tyre-scrub loop from the recorded skids: their middles joined with crossfades, the end into the start"""
    parts = []
    for s in srcs:
        x, sr = load(s)
        y = resample(x, sr, 1.0)
        a, b = int(len(y) * 0.15), int(len(y) * 0.8)
        seg = y[a:b]
        parts.append(seg / (np.sqrt(np.mean(seg * seg)) + 1e-9))
    fd = int(SR * 0.15)
    out = parts[0]
    for p in parts[1:]:
        w = np.linspace(0, 1, fd)
        out = np.concatenate([out[:-fd], out[-fd:] * np.sqrt(1 - w) + p[:fd] * np.sqrt(w), p[fd:]])
    w = np.linspace(0, 1, fd)
    head = out[:fd] * np.sqrt(w) + out[-fd:] * np.sqrt(1 - w)
    out = np.concatenate([head, out[fd:-fd]])
    f = M.freqs(len(out))
    out = M.shape_circular(out, M.highpass_resp(f, 120, 2) * M.lowpass_resp(f, 3200, 2))   # the scrub, not the whistle
    M.OUT = BASE
    M.write_loop("skid", out, 0.2)
    print("skid loop %.2fs" % (len(out) / SR))


def main():
    dd, veh = sys.argv[1], sys.argv[2]
    engine(dd)
    skid_loop([os.path.join(veh, "Tires_Crashes/tire_skid/tire_skid_01.wav"),
               os.path.join(veh, "Tires_Crashes/tire_skid/tire_skid_02.wav")])
    one(os.path.join(dd, "DD_engine_sedan_start_01.wav"), "engine_start")
    one(os.path.join(dd, "DD_gear_shift_01.wav"), "gear")
    one(os.path.join(dd, "DD_brake_squeal_01.wav"), "brake_squeal_0", 0.7, lp=4000)
    one(os.path.join(dd, "DD_skid_short_01.wav"), "brake_squeal_1", 0.7, lp=4000)
    one(os.path.join(dd, "DD_horn_sedan_01.wav"), "horn_car")
    one(os.path.join(veh, "Horns_Doors/door_close/door_close_01.wav"), "door_close")
    one(os.path.join(veh, "Engines/shut_off/shut_off_01.wav"), "engine_off")


if __name__ == "__main__":
    main()
