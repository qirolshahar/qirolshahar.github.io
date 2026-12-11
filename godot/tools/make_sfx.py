#!/usr/bin/env python3
"""Makes the desktop game's vehicle and impact sounds (godot/sfx/*.wav) from physical models, with numpy only.

  python3 tools/make_sfx.py            (run from godot/)

Engine: a four-cylinder's firing pulses (with each cylinder a little different and every firing a little uneven)
through an exhaust's resonances, made at six engine speeds, on and off the throttle. The game crossfades the two
nearest speeds and only nudges the pitch a little, so the engine never sounds sped up like a tape.
Loops are filtered round the loop (in the frequency domain), so they join without a click.
Tyres, wind and scraping are shaped noise; crashes, body hits and brake squeal are made from damped vibration modes,
crunching noise, glass tinkles and a short street echo. Fixed seeds: running it again gives the same files.
"""
import os
import struct
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sfx")
ENGINE_RPMS = [800, 1500, 2500, 3500, 4800, 6200]


def write_wav(name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) + 1e-9
    x = x / m * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVE")
        f.write(b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data" + struct.pack("<I", len(data)) + data)


def write_loop(name, x, rms):
    """Loops keep a set loudness (so layers crossfade evenly) instead of being peak-normalised."""
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.sqrt(np.mean(x * x)) + 1e-9) * rms
    x = np.tanh(x * 1.1) / 1.1                      # soft limit the rare peaks
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVE")
        f.write(b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data" + struct.pack("<I", len(data)) + data)


def freqs(n):
    return np.fft.rfftfreq(n, 1.0 / SR)


def peak(f, f0, q, g):
    """a resonance of gain g at f0 (Lorentzian, bandwidth f0/q)"""
    bw = f0 / q
    return g / (1.0 + ((f - f0) / (bw / 2.0)) ** 2)


def lowpass_resp(f, fc, order=2):
    return 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def highpass_resp(f, fc, order=2):
    r = (f / fc) ** order
    return r / np.sqrt(1.0 + r * r)


def shape_circular(x, resp):
    """filter a loop round itself: the end flows into the start"""
    return np.fft.irfft(np.fft.rfft(x) * resp, len(x))


def shape(x, resp_fn, pad=0.3):
    """filter a one-shot (zero padded so nothing wraps)"""
    n = len(x) + int(SR * pad)
    X = np.fft.rfft(x, n)
    return np.fft.irfft(X * resp_fn(freqs(n)), n)[: len(x)]


def colored_loop(rng, secs, resp_fn, n=None):
    n = n or int(round(SR * secs))
    return shape_circular(rng.standard_normal(n), resp_fn(freqs(n)))


# ------------------------------------------------------------------------------------------------ engine
def engine_loop(rpm, on_load, seed):
    rng = np.random.default_rng(seed)
    fc = rpm / 120.0                                 # whole engine cycles (two turns of the crank) a second
    cycles = max(2, int(round(1.25 * fc)))
    n = int(round(cycles * SR / fc))
    true_rpm = cycles * SR / n * 120.0
    fires = cycles * 4
    x = np.zeros(n)
    tau = np.interp(rpm, [800, 6200], [0.0045, 0.0016])   # each pulse is shorter at high revs
    plen = int(SR * tau * 7)
    t = np.arange(plen) / SR
    cyl = np.array([1.0, 0.86, 0.95, 0.8]) * (1 + 0.04 * rng.standard_normal(4))
    for j in range(fires):
        pos = j * n / fires + rng.normal(0, SR * 0.00012)
        a = cyl[j % 4] * (1 + (0.09 if on_load else 0.16) * rng.standard_normal())
        if not on_load:
            a *= 0.45
        # the exhaust valve opening: a sharp push of gas, rough with turbulence
        burst = (np.sqrt(t / tau) * np.exp(-t / tau)) * (0.55 + 0.45 * rng.standard_normal(plen) * (1.0 if on_load else 0.6))
        thump = np.sin(2 * np.pi * (rpm / 30.0) * 0.5 * t) * np.exp(-t / (tau * 2.5)) * 0.6
        p = a * (burst + thump)
        idx = (int(pos) + np.arange(plen)) % n
        np.add.at(x, idx, p)
    f = freqs(n)
    # the exhaust: a few pipe resonances, a muffler that takes off the top
    h = (peak(f, 85, 2.5, 1.0) + peak(f, 170, 3.5, 0.8) + peak(f, 380, 4.0, 0.45)
         + peak(f, 780, 3.5, 0.28) + peak(f, 1650, 2.5, 0.08) + 0.012)
    h *= lowpass_resp(f, (1200 + rpm * 0.35) if on_load else (700 + rpm * 0.2), 2) * highpass_resp(f, 28, 2)
    if on_load:
        h *= 1.0 + 0.35 * peak(f, 1900, 1.5, 1.0)  # rasp when the throttle is open
    y = shape_circular(x, h)
    # intake and valve gear: a soft hiss that rises with revs, a faint ticking at the cycle rate
    hiss = colored_loop(rng, 0, lambda ff: peak(ff, 900 + rpm * 0.25, 1.2, 1.0) * lowpass_resp(ff, 4000), n=n)
    y = y / (np.sqrt(np.mean(y * y)) + 1e-9)
    y += hiss / (np.sqrt(np.mean(hiss * hiss)) + 1e-9) * ((0.07 if on_load else 0.04) * (0.5 + rpm / 6200.0))
    # a whine from the timing gear and alternator, a whole number of cycles in the loop
    k = round(rpm / 60.0 * 9 * n / SR)
    y += 0.03 * np.sin(2 * np.pi * k * np.arange(n) / n) * (rpm / 6200.0)
    if not on_load and rpm >= 3500:
        # off the throttle at high revs: an occasional crackle in the exhaust
        for _ in range(int(cycles * 0.25)):
            p0 = rng.integers(0, n)
            cl = int(SR * 0.006)
            tt = np.arange(cl) / SR
            pop = rng.standard_normal(cl) * np.exp(-tt / 0.0015) * 3.0
            idx = (p0 + np.arange(cl)) % n
            y[idx] += shape_circular(np.resize(pop, cl), lowpass_resp(freqs(cl), 3000))
    return y, true_rpm


# ------------------------------------------------------------------------------------------------ tyres, wind, scrape
def skid_loop(seed):
    rng = np.random.default_rng(seed)
    secs = 2.0

    def resp(f):
        r = (peak(f, 1180, 30, 1.0) + peak(f, 1260, 26, 0.6) + peak(f, 2360, 30, 0.45) + peak(f, 2530, 25, 0.25)
             + peak(f, 3540, 28, 0.16) + 0.012 * highpass_resp(f, 1500) * lowpass_resp(f, 7000))
        return r
    y = colored_loop(rng, secs, resp)
    n = len(y)
    t = np.arange(n) / SR
    # the squeal shudders a little as the rubber grips and lets go
    wob = 0.8 + 0.2 * np.sin(2 * np.pi * 9 * t / 1) * np.sin(2 * np.pi * 3 * t + 0.7)
    rough = colored_loop(rng, secs, lambda f: peak(f, 600, 0.8, 1.0) * lowpass_resp(f, 3000))
    y = y / np.std(y) * wob + rough / np.std(rough) * 0.35
    return y


def road_loop(seed):
    rng = np.random.default_rng(seed)
    y = colored_loop(rng, 3.0, lambda f: (peak(f, 140, 0.9, 1.0) + peak(f, 650, 1.2, 0.7) + peak(f, 1100, 2.0, 0.25))
                     * lowpass_resp(f, 2500, 2) * highpass_resp(f, 35))
    return y


def wind_loop(seed):
    rng = np.random.default_rng(seed)
    n = SR * 4
    a = colored_loop(rng, 4.0, lambda f: lowpass_resp(f, 450, 2) * highpass_resp(f, 40))
    b = colored_loop(rng, 4.0, lambda f: peak(f, 900, 1.5, 1.0) * lowpass_resp(f, 3000))
    t = np.arange(n) / n
    gust = 0.75 + 0.25 * np.sin(2 * np.pi * 2 * t) * np.sin(2 * np.pi * 3 * t + 1.3)
    return (a / np.std(a) + 0.35 * b / np.std(b)) * gust


def scrape_loop(seed):
    rng = np.random.default_rng(seed)
    secs = 1.5
    n = int(SR * secs)
    noise = colored_loop(rng, secs, lambda f: (peak(f, 2300, 2, 1.0) + peak(f, 4200, 3, 0.6) + peak(f, 900, 2, 0.4))
                         * lowpass_resp(f, 7000))
    # stick and slip: the metal catches and jumps
    clicks = np.zeros(n)
    for _ in range(90):
        clicks[rng.integers(0, n)] += rng.uniform(0.5, 1.5)
    ring = shape_circular(clicks, peak(freqs(n), 1450, 25, 1.0) + peak(freqs(n), 3100, 30, 0.6) + peak(freqs(n), 620, 20, 0.5))
    return noise / np.std(noise) + ring / (np.std(ring) + 1e-9) * 0.7


# ------------------------------------------------------------------------------------------------ one-shots
def env(n, attack, decay):
    t = np.arange(n) / SR
    return np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-t / decay)


def modes(rng, n, count, flo, fhi, dlo, dhi, drop=0.0):
    t = np.arange(n) / SR
    y = np.zeros(n)
    for _ in range(count):
        f0 = np.exp(rng.uniform(np.log(flo), np.log(fhi)))
        d = rng.uniform(dlo, dhi)
        ph = rng.uniform(0, 2 * np.pi)
        fr = f0 * (1 - drop * (1 - np.exp(-t / 0.15)))
        y += rng.uniform(0.3, 1.0) * np.sin(2 * np.pi * np.cumsum(fr) / SR + ph) * np.exp(-t / d) / np.sqrt(f0 / flo)
    return y


def street_echo(y, amount=0.18, secs=0.7, seed=0):
    """a short echo off the buildings: noise that dies away, darker as it goes"""
    rng = np.random.default_rng(seed)
    n = int(SR * secs)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t / 0.16)
    ir[: int(SR * 0.012)] = 0.0
    ir = shape(ir, lambda f: lowpass_resp(f, 2500), pad=0.05)
    m = len(y) + n
    wet = np.fft.irfft(np.fft.rfft(y, m) * np.fft.rfft(ir, m), m)
    out = np.zeros(m)
    out[: len(y)] += y
    wet = wet / (np.max(np.abs(wet)) + 1e-9) * np.max(np.abs(y)) * amount
    return out + wet


def crunch(rng, n, length, density, lp):
    """crumpling sheet metal and plastic: a run of tiny cracks that thins out"""
    t = np.arange(n) / SR
    y = np.zeros(n)
    count = int(density * length)
    for _ in range(count):
        at = int(rng.exponential(length / 3.0) * SR)
        if at >= n - 400:
            continue
        cl = int(SR * rng.uniform(0.001, 0.006))
        tt = np.arange(cl) / SR
        y[at: at + cl] += rng.standard_normal(cl) * np.exp(-tt / (cl / SR / 3)) * rng.uniform(0.3, 1.0) * np.exp(-at / SR / length)
    return shape(y, lambda f: lowpass_resp(f, lp) * highpass_resp(f, 150))


def glass(rng, n, amount):
    t = np.arange(n) / SR
    y = np.zeros(n)
    for _ in range(int(140 * amount)):
        at = int((rng.exponential(0.12) + 0.005) * SR)
        if at >= n - 3000:
            continue
        f0 = rng.uniform(2500, 9000)
        d = rng.uniform(0.012, 0.06)
        ln = int(d * 6 * SR)
        tt = np.arange(ln) / SR
        seg = np.sin(2 * np.pi * f0 * tt + rng.uniform(0, 6.28)) * np.exp(-tt / d) * rng.uniform(0.2, 1.0)
        end = min(n, at + ln)
        y[at:end] += seg[: end - at]
    burst = rng.standard_normal(n) * env(n, 0.001, 0.05)
    y += shape(burst, lambda f: highpass_resp(f, 3500)) * 0.8
    return y * amount


def crash(seed, heavy, with_glass):
    rng = np.random.default_rng(seed)
    secs = 1.8 if heavy else 0.8
    n = int(SR * secs)
    t = np.arange(n) / SR
    thump_f = rng.uniform(45, 60) if heavy else rng.uniform(70, 95)
    thump = np.sin(2 * np.pi * thump_f * t * (1 - 0.25 * (1 - np.exp(-t / 0.08)))) * env(n, 0.002, 0.18 if heavy else 0.07)
    metal = modes(rng, n, 18 if heavy else 8, 220, 4800, 0.04 if heavy else 0.02, 0.32 if heavy else 0.12, drop=0.03)
    cr = crunch(rng, n, 0.32 if heavy else 0.08, 1400 if heavy else 600, 6000)
    hit = rng.standard_normal(n) * env(n, 0.0005, 0.012)
    hit = shape(hit, lambda f: lowpass_resp(f, 3000))
    y = (thump * 1.4 + metal / (np.std(metal[: int(SR * 0.3)]) + 1e-9) * 0.22 + cr / (np.max(np.abs(cr)) + 1e-9) * 0.9
         + hit / (np.max(np.abs(hit)) + 1e-9) * 0.8)
    if with_glass:
        g = glass(rng, n, 1.0)
        y += g / (np.max(np.abs(g)) + 1e-9) * 0.55
    if heavy:
        # bits falling off and rattling down afterwards
        for _ in range(10):
            at = int(rng.uniform(0.25, 1.2) * SR)
            ln = int(SR * 0.08)
            if at + ln < n:
                y[at: at + ln] += modes(rng, ln, 3, 900, 5000, 0.01, 0.04) * rng.uniform(0.05, 0.15)
    return street_echo(y, 0.22 if heavy else 0.12, seed=seed)


def body_hit(seed):
    rng = np.random.default_rng(seed)
    n = int(SR * 0.6)
    t = np.arange(n) / SR
    f0 = rng.uniform(85, 120)
    thud = np.sin(2 * np.pi * f0 * t * (1 - 0.3 * (1 - np.exp(-t / 0.04)))) * env(n, 0.003, 0.06)
    soft = shape(rng.standard_normal(n) * env(n, 0.002, 0.03), lambda f: lowpass_resp(f, 700, 2))
    knock = modes(rng, n, 4, 400, 1500, 0.02, 0.08)            # the car's panel taking the blow
    cloth = shape(rng.standard_normal(n) * env(n, 0.01, 0.09), lambda f: peak(f, 2500, 1.0, 1.0))
    y = (thud * 1.2 + soft / (np.max(np.abs(soft)) + 1e-9) * 1.0 + knock / (np.max(np.abs(knock)) + 1e-9) * 0.35
         + cloth / (np.max(np.abs(cloth)) + 1e-9) * 0.12)
    # the person landing on the road a moment later
    at = int(SR * rng.uniform(0.22, 0.32))
    ln = int(SR * 0.15)
    land = shape(rng.standard_normal(ln) * env(ln, 0.002, 0.025), lambda f: lowpass_resp(f, 900, 2))
    y[at: at + ln] += land / (np.max(np.abs(land)) + 1e-9) * 0.45
    return street_echo(y, 0.08, secs=0.4, seed=seed)


def brake_squeal(seed):
    rng = np.random.default_rng(seed)
    secs = rng.uniform(0.7, 1.0)
    n = int(SR * secs)
    t = np.arange(n) / SR
    f0 = rng.uniform(3300, 4300)
    fr = f0 * (1 + 0.006 * np.sin(2 * np.pi * rng.uniform(5, 8) * t)) * (1 + 0.03 * t / secs)
    ph = 2 * np.pi * np.cumsum(fr) / SR
    tone = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph)
    e = np.minimum(t / 0.12, 1.0) * np.minimum((secs - t) / 0.18, 1.0)
    e = np.clip(e, 0, 1) * (0.7 + 0.3 * np.sin(2 * np.pi * 11 * t) ** 2)
    hiss = shape(rng.standard_normal(n), lambda f: peak(f, 1500, 1.0, 1.0) * lowpass_resp(f, 5000)) * 0.15
    return tone * e + hiss * np.clip(e, 0, 1)


def gear_clunk(seed):
    rng = np.random.default_rng(seed)
    n = int(SR * 0.12)
    y = modes(rng, n, 5, 300, 2500, 0.006, 0.03) + shape(rng.standard_normal(n) * env(n, 0.0005, 0.006), lambda f: lowpass_resp(f, 2500))
    return y


def bump(seed):
    rng = np.random.default_rng(seed)
    n = int(SR * 0.45)
    t = np.arange(n) / SR
    y = np.sin(2 * np.pi * rng.uniform(40, 55) * t) * env(n, 0.004, 0.09)
    y += modes(rng, n, 6, 250, 2500, 0.015, 0.07) * 0.25        # the suspension and loose things inside
    return y


def main():
    os.makedirs(OUT, exist_ok=True)
    report = []
    for i, rpm in enumerate(ENGINE_RPMS):
        for on in (True, False):
            y, real = engine_loop(rpm, on, 100 + i * 2 + (0 if on else 1))
            nm = "engine_%s_%d" % ("on" if on else "off", rpm)
            write_loop(nm, y, 0.2 if on else 0.16)
            report.append("%s %.1f rpm %.2fs" % (nm, real, len(y) / SR))
    write_loop("skid", skid_loop(7), 0.22)
    write_loop("road", road_loop(8), 0.2)
    write_loop("wind", wind_loop(9), 0.2)
    write_loop("scrape", scrape_loop(10), 0.2)
    for k in range(3):
        write_wav("crash_light_%d" % k, crash(20 + k, False, False))
        write_wav("crash_heavy_%d" % k, crash(30 + k, True, k != 1))
        write_wav("body_hit_%d" % k, body_hit(40 + k))
    for k in range(2):
        write_wav("brake_squeal_%d" % k, brake_squeal(50 + k), peak=0.6)
    write_wav("gear", gear_clunk(60), peak=0.5)
    write_wav("bump", bump(61), peak=0.8)
    print("\n".join(report))


if __name__ == "__main__":
    main()
