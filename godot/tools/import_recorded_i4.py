"""Offline audio prep for the Gentra's recorded I4 stand-in, not a Gentra recording.
Run with python import_recorded_i4.py DIRECTORY. DIRECTORY contains WAVs decoded
to mono with ffmpeg from the CC0 author-published previews listed in ASSET-CREDITS.
Needs NumPy and SciPy; the game does not need Python, the originals, or internet.
"""
from pathlib import Path
import struct
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfiltfilt, correlate
from scipy.io import wavfile

RATE = 32000
OUT = Path(__file__).resolve().parents[1] / "sfx/engines/recorded_i4"

# Frequency guides describe the captured firing order, not invented harmonics.
# Whole recordings stay external; only the prepared loops are bundled.
MINI = ("269771", 0.12, 2.19, [29.6])
RENAULT = "141240"
IDLE = (RENAULT, 0.15, 2.79, [26.2])
LOW_ON = (RENAULT, 31.12, 31.64, [36, 38, 45, 68, 76, 64])
LOW_OFF = (RENAULT, 9.85, 10.66, [56, 48, 42, 37, 32])
MID_ON = ("162510", 0.10, 4.57, [85.5])
MID_OFF = ("162517", 0.10, 3.85, [80.8])
RPM3500_ON = (RENAULT, 12.70, 13.04, [61, 78, 91, 107, 111, 112])
RPM3500_OFF = (RENAULT, 16.79, 17.32, [120, 115, 107, 102, 96, 91])
RPM4800 = (RENAULT, 13.19, 14.29, [130, 139, 145, 158, 160, 147])
RPM6200 = (RENAULT, 42.55, 43.51, [176, 180, 186, 191, 198, 202, 201])
SOURCES = {
    800: (IDLE, MINI), 1500: (LOW_ON, LOW_OFF), 2500: (MID_ON, MID_OFF),
    3500: (RPM3500_ON, RPM3500_OFF), 4800: (RPM4800, RPM4800), 6200: (RPM6200, RPM6200),
}


def build(src, rpm, coasting, inputs):
    clip, start, end, hz = src
    sr, x = wavfile.read(inputs / (clip + ".wav"))
    x = x.astype(np.float64) / np.iinfo(x.dtype).max
    if x.ndim == 2:
        x = x.mean(axis=1)
    x = x[round(start * sr):round(end * sr)]
    # Gentle filter before resampling prevents some of the high frequency alias
    # when a source take is pitched up. No sine, noise or generated exhaust.
    high = min(5800 if not coasting else 1450 + rpm * 0.18, sr * 0.38)
    x = sosfiltfilt(butter(3, [22, high], "bandpass", fs=sr, output="sos"), x)
    time = np.arange(len(x)) / sr
    order = np.interp(time, np.linspace(0., time[-1], len(hz)), hz)
    adapted = np.cumsum(order / (rpm / 30.)) / sr
    seg = np.interp(np.arange(0., adapted[-1], 1. / RATE), adapted, x)
    # Match the start against a nearby end, then blend over engine cycles.
    # Clamp the fade so the shortest ramp retains enough recorded body.
    period = round(RATE / (rpm / 120.))
    span = min(period * 2, max(256, len(seg) // 5))
    search = min(period * 2, len(seg) - span * 2 - 2)
    head = seg[:span]
    tail = seg[-(span + search):]
    window_energy = np.convolve(tail * tail, np.ones(span), mode="valid")
    corr = correlate(tail, head, mode="valid", method="fft") / np.sqrt(window_energy + 1e-12)
    adjust = int(np.argmax(corr))
    join = len(seg) - (span + search) + adjust
    weight = np.sin(np.linspace(0.0, np.pi * 0.5, span)) ** 2
    clip = np.concatenate([seg[:span] * weight + seg[join:join+span] * (1.0 - weight), seg[span:join]])
    if len(clip) < round(RATE * 0.68):
        clip = np.tile(clip, int(np.ceil(RATE * 0.68 / len(clip))))
    clip -= clip.mean()
    rms = np.sqrt(np.square(clip).mean())
    clip *= (0.14 if coasting else 0.17) / max(rms, 1e-8)
    clip = np.tanh(clip)
    return np.round(clip * 32767.0).astype("<i2")


def write_loop(path, clip):
    # RIFF 'smpl' gives Godot imported WAVs a forward loop even without a sidecar.
    fmt = struct.pack("<HHIIHH", 1, 1, RATE, RATE * 2, 2, 16)
    smpl = struct.pack("<15I", 0, 0, round(1e9 / RATE), 60, 0, 0, 0, 1, 0,
                       0, 0, 0, len(clip) - 1, 0, 0)
    def chunk(tag, buf):
        return tag + struct.pack("<I", len(buf)) + buf
    body = b"WAVE" + chunk(b"fmt ", fmt) + chunk(b"smpl", smpl) + chunk(b"data", clip.tobytes())
    path.write_bytes(b"RIFF" + struct.pack("<I", len(body)) + body)
    with wave.open(str(path)) as w:
        assert w.getframerate() == RATE and w.getnframes() == len(clip)


def main():
    inputs = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for rpm, pair in SOURCES.items():
        for kind, src in zip(("on", "off"), pair):
            clip = build(src, rpm, kind == "off", inputs)
            path = OUT / f"engine_{kind}_{rpm}.wav"
            write_loop(path, clip)
            print(path.name, src[0], round(len(clip) / RATE, 2), "seconds")


if __name__ == "__main__":
    main()
