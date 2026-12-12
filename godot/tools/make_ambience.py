#!/usr/bin/env python3
"""Turns the real ambience recordings (see assets/ASSET-CREDITS.md) into seamless loops for the game.

usage: python3 tools/make_ambience.py SRC_DIR OUT_DIR
Each recording is decoded with ffmpeg, its end is crossfaded into its start (so the loop has no seam),
levelled to the same loudness and written as Ogg Vorbis, 44.1 kHz mono.
"""
import os, subprocess, sys
import numpy as np

SR = 44100
# name in the source folder -> (output name, seconds kept, crossfade seconds, target rms dBFS)
JOBS = {
    "forest": ("amb_birds", 27.0, 3.0, -26.0),
    "crickets": ("amb_crickets", 60.0, 4.0, -26.0),
    "cafe": ("amb_cafe", 60.0, 4.0, -24.0),
    "rain": ("amb_rain", 60.0, 4.0, -22.0),
    "thunderstorm": ("amb_storm", 90.0, 5.0, -22.0),
}


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def loop(x, keep, fade):
    n = min(len(x), int(keep * SR))
    x = x[:n]
    f = int(fade * SR)
    head, body, tail = x[:f], x[f:n - f], x[n - f:]
    t = np.linspace(0.0, 1.0, f, dtype=np.float32)
    # equal-power crossfade: the tail fades out while the head fades in, and the mix becomes the loop's start
    mixed = tail * np.cos(t * np.pi / 2) + head * np.sin(t * np.pi / 2)
    return np.concatenate([mixed, body])


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for name, (oname, keep, fade, rms_db) in JOBS.items():
        x = loop(decode(os.path.join(src, name + ".ogg")), keep, fade)
        x -= x.mean()
        rms = float(np.sqrt(np.mean(x * x))) + 1e-9
        x *= 10 ** (rms_db / 20) / rms
        x = np.clip(x, -0.98, 0.98)
        dst = os.path.join(out, oname + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "4", dst], input=x.astype(np.float32).tobytes(), check=True)
        print(dst, round(len(x) / SR, 1), "s")


main()
