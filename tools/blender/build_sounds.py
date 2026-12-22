"""Synthesises every sound effect and the music-box theme. All output is original (CC0).

Usage: blender -b -P tools/blender/build_sounds.py   (uses Blender's bundled numpy)
The melody is Franz Xaver Gruber's "Stille Nacht" (1818), public domain.
"""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds"
SR = 44100
rng = np.random.default_rng(1818)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def white(sec):
    return rng.standard_normal(int(sec * SR))


def band(x, lo, hi, order=4):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / np.sqrt(1 + (f / hi) ** (2 * order))
    if lo > 0:
        g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def env(n, attack, decay):
    k = np.arange(n) / SR
    return np.minimum(1, k / max(attack, 1e-5)) * np.exp(-k / decay)


def add(a, b, at=0.0, g=1.0):
    i = int(at * SR)
    if i + len(b) > len(a):
        a = np.pad(a, (0, i + len(b) - len(a)))
    a[i:i + len(b)] += b * g
    return a


def room(x, size=0.35, wet=0.3, lo=120, hi=5200):
    ir = band(white(size), lo, hi, 2) * np.exp(-t(size) / (size / 5))
    n = len(x) + len(ir)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    y /= np.abs(y).max() + 1e-9
    return np.pad(x, (0, n - len(x))) + y * wet * np.abs(x).max()


def clack(freqs, decay, sec=0.12, noise=0.6, hi=9000):
    k = t(sec)
    y = sum(np.sin(2 * np.pi * f * k + i) * np.exp(-k / (decay * (1 - i * 0.1))) / (1 + 0.3 * i) for i, f in enumerate(freqs))
    return y / len(freqs) + noise * band(white(sec), 900, hi) * env(len(k), 0.0004, decay * 0.4)


def thump(f0, f1, decay, sec=0.5):
    k = t(sec)
    f = f1 + (f0 - f1) * np.exp(-k / 0.03)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(k), 0.001, decay)


def save(name, y, peak=0.9, fade=0.01, loop=False):
    y = np.asarray(y, float)
    if loop:
        n = int(1.0 * SR)
        w = np.linspace(0, 1, n)
        y[:n] = y[:n] * np.sqrt(w) + y[-n:] * np.sqrt(1 - w)
        y = y[:-n]
    else:
        n = int(fade * SR)
        y[-n:] *= np.linspace(1, 0, n)
    y = np.tanh(y / (np.abs(y).max() + 1e-9) * 1.25) / np.tanh(1.25) * peak
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((y * 32767).astype("<i2").tobytes())
    print("SND", name, round(len(y) / SR, 2))


def guns():
    for i in range(3):
        y = band(white(0.28), 220, 2600 + 300 * i) * env(int(0.28 * SR), 0.0006, 0.021)
        y = add(y, thump(170, 62, 0.035, 0.2), 0, 1.0)
        y = add(y, band(white(0.02), 1500, 9000) * env(int(0.02 * SR), 0.0002, 0.003), 0, 0.5)
        y = add(y, clack([2100, 3350, 4720], 0.012), 0.018 + 0.002 * i, 0.32)
        y = add(y, clack([1500, 2800, 3900], 0.015), 0.052, 0.42)
        save("shot_quiet_%d" % i, room(y, 0.4, 0.22), 0.85)
        y = band(white(0.5), 60, 7500, 2) * env(int(0.5 * SR), 0.0002, 0.05) * 1.6
        y = add(y, thump(210, 48, 0.09, 0.5), 0, 2.0)
        y = add(y, band(white(0.012), 2500, 15000) * env(int(0.012 * SR), 0.0001, 0.0018), 0, 2.4)
        save("shot_loud_%d" % i, room(np.tanh(y * 1.6), 0.9, 0.42), 0.98)
    save("dry", clack([1700, 2600, 5200], 0.009, 0.09), 0.5)
    y = add(clack([900, 1700, 2900], 0.02, 0.2), band(white(0.13), 700, 3800) * np.hanning(int(0.13 * SR)), 0.03, 0.25)
    save("mag_out", room(y, 0.25, 0.15), 0.6)
    y = add(band(white(0.1), 600, 3000) * np.hanning(int(0.1 * SR)) * 0.25, clack([620, 1450, 2500], 0.028, 0.2), 0.09, 1)
    save("mag_in", room(y, 0.25, 0.15), 0.75)
    y = add(clack([1900, 3100, 4400], 0.014, 0.12), clack([1200, 2300, 3700], 0.025, 0.2), 0.12, 1.2)
    save("bolt", room(y, 0.25, 0.15), 0.75)
    for i in range(3):
        y = np.zeros(int(0.5 * SR))
        at = 0
        for k in range(5):
            y = add(y, clack([5200 + 300 * i, 7900, 9800], 0.03 / (1 + k * 0.4), 0.1, 0.1), at, 0.7 ** k)
            at += 0.12 * 0.62 ** k
        save("shell_%d" % i, y, 0.3)
        y = band(white(0.12), 700, 6500) * env(int(0.12 * SR), 0.0003, 0.012)
        save("impact_%d" % i, room(add(y, thump(260, 110, 0.02, 0.1), 0, 0.8), 0.3, 0.2), 0.7)
        y = band(white(0.12), 120, 1300) * env(int(0.12 * SR), 0.001, 0.025)
        save("hit_%d" % i, add(y, thump(140, 60, 0.03, 0.15), 0, 1.1), 0.75)


def steps():
    for i in range(4):
        y = thump(118 + 9 * i, 66, 0.038, 0.2) + np.pad(band(white(0.09), 200, 1500) * env(int(0.09 * SR), 0.001, 0.02), (0, int(0.2 * SR) - int(0.09 * SR))) * 0.5
        y = add(y, clack([310 + 25 * i, 540], 0.02, 0.1, 0.1), 0.035, 0.3)
        save("step_wood_%d" % i, room(y, 0.3, 0.16), 0.55)
        y = band(white(0.17), 90, 850) * env(int(0.17 * SR), 0.006, 0.035)
        save("step_carpet_%d" % i, y, 0.32)
        y = add(band(white(0.12), 400, 3600) * env(int(0.12 * SR), 0.001, 0.016), thump(150, 90, 0.02, 0.1), 0, 0.7)
        save("step_tile_%d" % i, room(y, 0.4, 0.25), 0.5)
        n = int(0.3 * SR)
        g = np.abs(band(rng.standard_normal(n), 0, 60)) ** 1.5
        y = band(rng.standard_normal(n), 900, 7000) * g * np.hanning(n)
        save("step_snow_%d" % i, y, 0.42)


def creak(sec, f, wob):
    k = t(sec)
    rate = f * (1 + 0.35 * np.sin(2 * np.pi * wob * k + 1) + 0.2 * band(white(sec), 0, 5) * 8)
    pulses = np.maximum(0, np.sin(2 * np.pi * np.cumsum(rate) / SR)) ** 14
    y = band(pulses - pulses.mean(), 250, 2600)
    y = y + 0.4 * band(y * white(sec), 500, 4000)
    return y * np.hanning(len(k)) ** 0.6


def breaching():
    save("door_creak", room(creak(1.0, 74, 1.3), 0.5, 0.25), 0.34)
    save("door_latch", room(add(clack([1400, 2300], 0.012), clack([800, 1500], 0.02), 0.07), 0.3, 0.2), 0.42)
    y = add(thump(150, 45, 0.12, 0.7) * 1.4, band(white(0.5), 180, 5200) * env(int(0.5 * SR), 0.0005, 0.045), 0, 1.1)
    for k in range(14):
        y = add(y, clack([rng.uniform(500, 2400), rng.uniform(900, 3500)], 0.018, 0.1, 0.8), rng.uniform(0.005, 0.32), rng.uniform(0.1, 0.5))
    save("door_kick", room(y, 0.7, 0.35), 0.95)
    save("pick", add(add(clack([4200, 6100], 0.008, 0.08, 0.2), clack([3800, 5600], 0.007, 0.08, 0.2), 0.16), clack([4600, 6900], 0.006, 0.08, 0.2), 0.27), 0.22)
    save("pry", room(creak(0.7, 38, 2.6), 0.3, 0.2), 0.36)
    y = band(white(2.4), 25, 4200, 2) * env(int(2.4 * SR), 0.0004, 0.16) * 1.8
    y = add(y, thump(130, 26, 0.42, 2.2), 0, 2.8)
    y = add(y, band(white(0.02), 2000, 16000) * env(int(0.02 * SR), 0.0001, 0.003), 0, 2.5)
    for k in range(46):
        y = add(y, clack([rng.uniform(300, 1900), rng.uniform(700, 4200)], 0.02, 0.12, 0.9), 0.12 + rng.exponential(0.42), rng.uniform(0.03, 0.22))
    save("breach", room(np.tanh(y * 1.4), 1.4, 0.35), 1.0)
    y = band(white(1.4), 80, 11000, 2) * env(int(1.4 * SR), 0.0002, 0.055) * 2
    y = add(y, thump(240, 60, 0.12, 0.8), 0, 1.8)
    save("flashbang", room(np.tanh(y * 1.8), 1.1, 0.35), 1.0)
    k = t(6.0)
    y = (np.sin(2 * np.pi * 6200 * k) + 0.6 * np.sin(2 * np.pi * 7150 * k)) * np.exp(-k / 1.9) * np.minimum(1, k / 0.05)
    save("ears_ring", y, 0.22)
    y = band(white(0.5), 1800, 14000) * env(int(0.5 * SR), 0.0003, 0.035)
    for k in range(60):
        f = rng.uniform(2300, 9500)
        y = add(y, clack([f, f * 1.47, f * 2.09], rng.uniform(0.01, 0.05), 0.16, 0.12, 14000), rng.exponential(0.16), rng.uniform(0.05, 0.4))
    save("glass", room(y, 0.5, 0.22), 0.9)
    save("pin", add(clack([5200, 7400], 0.012, 0.09, 0.2), clack([3100, 6200], 0.03, 0.14, 0.2), 0.16), 0.45)
    y = band(white(0.9), 150, 1900) * np.hanning(int(0.9 * SR)) * (0.6 + 0.4 * np.sin(t(0.9) * 60))
    save("rope", y, 0.3)
    for i in range(2):
        g = np.abs(band(white(0.7), 0, 25)) ** 1.3
        save("brick_%d" % i, room(band(white(0.7), 350, 3400) * g * np.hanning(int(0.7 * SR)), 0.6, 0.3), 0.4)
    y = add(thump(95, 42, 0.09, 0.5), band(white(0.3), 90, 900) * env(int(0.3 * SR), 0.004, 0.05), 0.02, 0.8)
    y = add(y, thump(80, 40, 0.07, 0.4), 0.19, 0.6)
    save("body_fall", room(y, 0.35, 0.18), 0.7)
    save("zip", band(white(0.3), 1200, 7000) * (np.sin(2 * np.pi * 95 * t(0.3)) > 0) * np.hanning(int(0.3 * SR)), 0.4)
    save("cloth", band(white(0.3), 500, 4200) * np.hanning(int(0.3 * SR)) ** 2, 0.2)
    k = t(0.5)
    save("nvg_on", np.sin(2 * np.pi * np.cumsum(900 + 9500 * (1 - np.exp(-k / 0.18))) / SR) * np.exp(-k / 0.25) + 0.6 * np.pad(clack([1600, 2700], 0.01), (0, len(k) - int(0.12 * SR))), 0.18)


def radio():
    n = int(0.16 * SR)
    y = np.pad(clack([1300, 2100], 0.008, 0.05, 0.4), (0, n - int(0.05 * SR))) + band(white(0.16), 700, 3000) * env(n, 0.002, 0.05) * 0.5
    save("radio_open", band(y, 400, 3400), 0.3)
    n = int(0.22 * SR)
    y = band(white(0.22), 600, 3300) * np.concatenate([np.ones(int(0.1 * SR)), np.exp(-np.arange(n - int(0.1 * SR)) / SR / 0.012)])
    save("radio_close", y, 0.2)


def ambience():
    sec = 16.0
    k = t(sec)
    slow = 0.55 + 0.45 * np.interp(k, np.linspace(0, sec, 12), rng.random(12))
    y = band(white(sec), 60, 420) * slow + 0.16 * band(white(sec), 600, 1500) * slow ** 3
    save("wind", y, 0.5, loop=True)
    y = band(white(sec), 30, 140) * 0.7
    for f, a in ((54.9, 0.5), (55.3, 0.4), (82.2, 0.18), (109.6, 0.12)):
        y += a * np.sin(2 * np.pi * f * k) * (0.7 + 0.3 * np.sin(2 * np.pi * k / sec * 3 + f))
    save("dread", y, 0.5, loop=True)
    y = np.zeros(int(1.0 * SR))
    save("heart", add(add(y, thump(62, 38, 0.07, 0.3)), thump(54, 34, 0.09, 0.35), 0.27, 0.75), 0.8)


def tine(f, sec=2.6):
    k = t(sec)
    y = np.zeros_like(k)
    for m, a, d in ((1, 1.0, 1.0), (2.01, 0.32, 0.6), (5.4, 0.22, 0.16), (9.1, 0.10, 0.06), (13.3, 0.05, 0.03)):
        if f * m < 18000:
            y += a * np.sin(2 * np.pi * f * m * k) * np.exp(-k / d)
    y[:200] *= np.linspace(0, 1, 200)
    return y + np.pad(band(white(0.02), 2500, 9000) * env(int(0.02 * SR), 0.0002, 0.004), (0, len(k) - int(0.02 * SR))) * 0.12


def music_box():
    """Stille Nacht in B flat, 6/8, played by a tired mechanism that slows as it runs down."""
    N = {"F4": 65, "G4": 67, "A4": 69, "Bb4": 70, "C5": 72, "D5": 74, "Eb5": 75, "F5": 77, "G5": 79, "Ab5": 80, "Bb5": 82, "D4": 62}
    a = [("F5", 1.5), ("G5", .5), ("F5", 1), ("D5", 3)] * 2
    b = [("C6", 2), ("C6", 1), ("A5", 3), ("Bb5", 2), ("Bb5", 1), ("F5", 3)]
    c = [("G5", 2), ("G5", 1), ("Bb5", 1.5), ("A5", .5), ("G5", 1), ("F5", 1.5), ("G5", .5), ("F5", 1), ("D5", 3)]
    d = [("C6", 2), ("C6", 1), ("Eb6", 1.5), ("C6", .5), ("A5", 1), ("Bb5", 3), ("D6", 3)]
    e = [("Bb5", 1), ("F5", 1), ("D5", 1), ("F5", 1.5), ("Eb5", .5), ("C5", 1), ("Bb4", 6)]
    N.update({"A5": 81, "C6": 84, "D6": 86, "Eb6": 87})
    chords = [("Bb", 24)] + [("F", 6), ("Bb", 6)] + [("Eb", 6), ("Bb", 6)] * 2 + [("F", 6), ("Bb", 6), ("Bb", 3), ("F", 3), ("Bb", 6)]
    tones = {"Bb": (58, 62, 65), "F": (57, 60, 65), "Eb": (58, 63, 67)}
    beat = 0.44
    total = sum(x[1] for x in a + b + c * 2 + d + e)
    warp = lambda q: beat * (q + 0.16 * (q / total) ** 4 * total)
    y = np.zeros(int((warp(total) + 4) * SR))
    hz = lambda m: 440 * 2 ** ((m - 69) / 12) * 2 ** (rng.normal(0, 5) / 1200)
    q = 0.0
    for n, l in a + b + c * 2 + d + e:
        y = add(y, tine(hz(N[n])), warp(q) + rng.uniform(0, 0.012), 0.8)
        q += l
    q = 0.0
    for name, l in chords:
        for i in range(int(l)):
            y = add(y, tine(hz(tones[name][i % 3])), warp(q + i) + rng.uniform(0, 0.012), 0.26)
        q += l
    save("music_box", room(y, 2.2, 0.35, 300, 6000), 0.7, 0.5)


OUT.mkdir(parents=True, exist_ok=True)
guns()
steps()
breaching()
radio()
ambience()
music_box()
