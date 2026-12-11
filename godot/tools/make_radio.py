#!/usr/bin/env python3
"""The car radio's music, made from scratch so the game owns it outright (no samples, no outside recordings).

Three stations, one loop each:
  lazgi.ogg   - "Lazgi ritmi": a quick 6/8 doira rhythm, a plucked dutor-like melody in a hijaz-flavoured scale
  kechki.ogg  - "Kechki shahar": slow lo-fi chords on an electric piano, soft drums, a little vinyl hiss
  yol.ogg     - "Katta yo'l": a driving synth track, pulsing bass and arpeggios

Usage: python3 tools/make_radio.py  (writes radio/*.ogg; needs numpy and ffmpeg)
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "radio")
rng = np.random.default_rng(11)


def midi(n):
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


def env_ad(n, a, d):
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / d)
    return e


def pluck(freq, dur, bright=1.0):
    """a plucked string: harmonics that die away faster the higher they are, a little out of tune with each other"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = np.zeros(n)
    for h in range(1, 14):
        f = freq * h * (1.0 + 0.0004 * h * h)
        if f > SR * 0.45:
            break
        amp = (1.0 / h) * (0.9 if h % 2 else 0.6) * (bright ** (h - 1) if bright < 1 else 1)
        s += amp * np.sin(2 * np.pi * f * t + rng.random() * 6.28) * np.exp(-t * (2.2 + h * 1.6))
    s *= np.minimum(t / 0.003, 1.0)
    return s


def epiano(freq, dur):
    """a soft electric piano: a two-operator FM bell that settles into a sine"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    mod = np.sin(2 * np.pi * freq * t) * 1.6 * np.exp(-t * 3.0)
    s = np.sin(2 * np.pi * freq * t + mod) * np.exp(-t * 0.9)
    s += 0.25 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t * 2.5)
    s *= np.minimum(t / 0.008, 1.0)
    return s


def saw(freq, dur, cutoff=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = np.zeros(n)
    for h in range(1, 18):
        if freq * h > SR * 0.4:
            break
        s += np.sin(2 * np.pi * freq * h * t) / h * (cutoff ** (h - 1))
    return s * 0.6


def kick(dur=0.35):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 50 + 90 * np.exp(-t * 30)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 9)


def snare(dur=0.25, tone=190):
    n = int(dur * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    noise = np.convolve(noise, [1, -0.6], mode="same")
    return (noise * 0.5 * np.exp(-t * 18) + 0.5 * np.sin(2 * np.pi * tone * t) * np.exp(-t * 25))


def hat(dur=0.06):
    n = int(dur * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    noise = noise - np.convolve(noise, np.ones(4) / 4, mode="same")
    return noise * np.exp(-t * 70) * 0.5


def doira(kind):
    """the frame drum: a deep 'dum' in the middle of the skin, a dry 'tak' at the rim, a jingle of the rings"""
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    if kind == "dum":
        f = 95 + 40 * np.exp(-t * 25)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)
    else:
        noise = rng.standard_normal(n)
        noise = noise - np.convolve(noise, np.ones(3) / 3, mode="same")
        s = noise * np.exp(-t * 45) * 0.8 + np.sin(2 * np.pi * 620 * t) * np.exp(-t * 40) * 0.4
    rings = rng.standard_normal(n)
    rings = rings - np.convolve(rings, np.ones(2) / 2, mode="same")
    s += rings * np.exp(-t * 14) * 0.18 * (np.sin(2 * np.pi * 7 * t) * 0.5 + 0.5)
    return s


def mix_in(buf, s, at, gain=1.0, pan=0.0):
    i = int(at * SR)
    if i >= buf.shape[0]:
        return
    j = min(i + len(s), buf.shape[0])
    l = np.cos((pan + 1) * np.pi / 4)
    r = np.sin((pan + 1) * np.pi / 4)
    buf[i:j, 0] += s[: j - i] * gain * l
    buf[i:j, 1] += s[: j - i] * gain * r


def reverb(buf, wet=0.18):
    out = buf.copy()
    for d, g in [(0.029, 0.5), (0.037, 0.45), (0.053, 0.4), (0.071, 0.33), (0.097, 0.25), (0.131, 0.2)]:
        k = int(d * SR)
        out[k:, 0] += buf[:-k, 1] * g * wet
        out[k:, 1] += buf[:-k, 0] * g * wet
    return out


def finish(buf, name, fade=0.02):
    buf = reverb(buf)
    buf /= np.max(np.abs(buf)) + 1e-9
    buf = np.tanh(buf * 1.3) / np.tanh(1.3) * 0.9
    n = int(fade * SR)
    # loop-friendly edges
    buf[:n] *= np.linspace(0, 1, n)[:, None]
    buf[-n:] *= np.linspace(1, 0, n)[:, None]
    os.makedirs(OUT, exist_ok=True)
    wav = os.path.join(OUT, name + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((buf * 32767).astype(np.int16).tobytes())
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    os.remove(wav)
    print(name, round(len(buf) / SR, 1), "s", os.path.getsize(ogg) // 1024, "KB")


def lazgi():
    bpm = 132.0                      # dotted-quarter beats; six eighths to the bar
    e8 = 60.0 / bpm / 3.0
    bars = 64
    buf = np.zeros((int(bars * 6 * e8 * SR) + SR, 2))
    # D hijaz: D Eb F# G A Bb C D
    scale = [62, 63, 66, 67, 69, 70, 72, 74, 75, 78, 79, 81]
    pattern = ["dum", None, "tak", "tak", None, "tak"]
    phrase = [[7, 6, 5, 4, 5, 6], [7, 8, 7, 6, 5, 4], [4, 5, 4, 3, 2, 1], [2, 3, 2, 1, 0, None],
              [4, 4, 5, 6, 7, 7], [8, 9, 8, 7, 6, 5], [6, 5, 4, 3, 2, 3], [1, 2, 1, 0, None, None]]
    for b in range(bars):
        t0 = b * 6 * e8
        for k, p in enumerate(pattern):
            if p and not (b % 8 == 7 and k == 5):
                mix_in(buf, doira(p), t0 + k * e8, 0.55 if p == "dum" else 0.35, pan=-0.2 if p == "tak" else 0.0)
        if b % 8 == 7:
            for k in range(3):
                mix_in(buf, doira("tak"), t0 + (4 + k * 0.66) * e8, 0.3, 0.2)
        # bass drone on the first and fourth eighth
        root = 38 if (b // 2) % 4 != 3 else 43
        for k in (0, 3):
            mix_in(buf, pluck(midi(root), e8 * 3, 0.6), t0 + k * e8, 0.45)
        # the tune comes in after four bars of drum
        if b >= 4:
            ph = phrase[(b - 4) % len(phrase)]
            for k, d in enumerate(ph):
                if d is None:
                    continue
                n = scale[d] + (12 if (b // 16) % 2 == 1 and b >= 20 else 0)
                mix_in(buf, pluck(midi(n), e8 * 2.2), t0 + k * e8, 0.42, pan=0.25)
                # a quick grace note now and then, as a dutor player would
                if k == 0 and b % 2 == 0:
                    mix_in(buf, pluck(midi(n + 1), e8 * 0.4), t0 - e8 * 0.18, 0.18, pan=0.25)
            # a second instrument answering an octave down every other bar
            if b % 2 == 1:
                for k, d in enumerate(ph[:3]):
                    if d is not None:
                        mix_in(buf, pluck(midi(scale[d] - 12), e8 * 3), t0 + (3 + k) * e8, 0.22, pan=-0.35)
    return buf


def kechki():
    bpm = 84.0
    q = 60.0 / bpm
    bars = 24
    buf = np.zeros((int(bars * 4 * q * SR) + SR, 2))
    chords = [[57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 65], [52, 55, 59, 62]]   # Am7 Fmaj7 G7 Em7
    mel = [76, 74, 72, 71, 72, 74, 76, 79, 77, 76, 74, 72, 71, 69, 71, 72]
    for b in range(bars):
        t0 = b * 4 * q
        ch = chords[b % 4]
        for k, n in enumerate(ch):
            mix_in(buf, epiano(midi(n), q * 3.5), t0 + k * 0.012, 0.2, pan=-0.3 + k * 0.2)
        mix_in(buf, epiano(midi(ch[0] - 24), q * 2.0), t0, 0.35)
        mix_in(buf, epiano(midi(ch[0] - 24), q * 1.5), t0 + q * 2.5, 0.25)
        swing = q * 0.08
        for k in range(4):
            if k in (0, 2):
                mix_in(buf, kick(), t0 + k * q, 0.55)
            else:
                mix_in(buf, snare(tone=170), t0 + k * q, 0.28)
            mix_in(buf, hat(), t0 + k * q, 0.12, 0.3)
            mix_in(buf, hat(), t0 + k * q + q / 2 + swing, 0.08, 0.3)
        if b >= 4 and b % 8 < 6:
            for k in range(2):
                n = mel[((b - 4) * 2 + k) % len(mel)]
                mix_in(buf, epiano(midi(n), q * 1.6), t0 + k * 2 * q + (q if k else 0) * 0.5, 0.22, 0.35)
    hiss = rng.standard_normal(buf.shape) * 0.004
    crackle = (rng.random(buf.shape) > 0.9996) * rng.standard_normal(buf.shape) * 0.15
    buf += hiss + crackle
    return buf


def yol():
    bpm = 118.0
    s16 = 60.0 / bpm / 4.0
    bars = 32
    buf = np.zeros((int(bars * 16 * s16 * SR) + SR, 2))
    roots = [45, 45, 41, 43, 45, 45, 48, 43]
    arp = [0, 7, 12, 15, 12, 7, 3, 7]
    lead = [69, 72, 76, 74, 72, 71, 72, 69]
    for b in range(bars):
        t0 = b * 16 * s16
        r = roots[b % len(roots)]
        for k in range(16):
            t = t0 + k * s16
            if k % 4 == 0:
                mix_in(buf, kick(), t, 0.7)
            if k % 8 == 4 and b >= 2:
                mix_in(buf, snare(), t, 0.35)
            if b >= 1:
                mix_in(buf, hat(), t, 0.1 if k % 2 else 0.06, 0.25)
            # the pulsing bass on every sixteenth, ducked after each kick
            mix_in(buf, saw(midi(r - 12), s16 * 0.9, 0.55) * np.exp(-np.arange(int(s16 * 0.9 * SR)) / SR * 9), t,
                   0.16 if k % 4 else 0.08)
            if b >= 4:
                mix_in(buf, saw(midi(r + 12 + arp[k % 8]), s16 * 0.8, 0.35) * env_ad(int(s16 * 0.8 * SR), 0.002, 0.08), t,
                       0.08, pan=0.4 if k % 2 else -0.4)
        if b >= 8 and b % 4 < 3:
            for k in range(4):
                n = lead[(b * 4 + k) % len(lead)] + (0 if (b // 8) % 2 else 0)
                mix_in(buf, saw(midi(n), s16 * 3.6, 0.5) * env_ad(int(s16 * 3.6 * SR), 0.02, 0.4), t0 + k * 4 * s16, 0.11)
    return buf


if __name__ == "__main__":
    which = sys.argv[1:] or ["lazgi", "kechki", "yol"]
    for nm in which:
        finish(globals()[nm](), nm)
