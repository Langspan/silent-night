"""Builds the original tileable PBR texture sets in assets/textures (all generated, CC0).

Usage: blender -b -P tools/blender/build_textures.py
"""
from pathlib import Path

import bpy
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets" / "textures"
N = 1024
rng = np.random.default_rng(1224)


def noise(beta=2.0, lo=1, hi=512, sx=1.0, sy=1.0, seed=0, n=N):
    """Tileable spectral noise in 0..1. Raise sx/sy to stretch grain along an axis."""
    r = np.random.default_rng(seed + 77)
    fy, fx = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n, indexing="ij")
    f = np.sqrt((fx * sx) ** 2 + (fy * sy) ** 2)
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1) ** (beta / 2 + 0.5), 0)
    z = np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * amp).real
    z = (z - z.mean()) / (z.std() + 1e-9)
    return np.clip(z / 6 + 0.5, 0, 1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def save(name, rgb, fmt="JPEG"):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h)
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)[::-1]
    im.pixels.foreach_set(px.ravel())
    im.file_format = fmt
    im.filepath_raw = str(OUT / (name + ".jpg"))
    im.save()


def write(name, albedo, height, rough, depth, ao_amount=0.7, metal=None):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * depth * N / 256
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * depth * N / 256
    nrm = np.stack([-gx, gy, np.ones_like(gx)], -1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    k = np.fft.fft2(height)
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N)))
    blur = np.fft.ifft2(k * np.exp(-(f * 60) ** 2)).real
    ao = 1 - np.clip((blur - height) * 3, 0, 1) * ao_amount
    save(name + "_albedo", albedo)
    save(name + "_normal", nrm * 0.5 + 0.5)
    m = np.zeros_like(ao) if metal is None else metal
    save(name + "_orm", np.stack([ao, np.clip(rough, 0.05, 1), m], -1))
    print("TEX", name)


Y, X = np.meshgrid((np.arange(N) + 0.5) / N, (np.arange(N) + 0.5) / N, indexing="ij")


def wood(cols, rows, tone_a, tone_b, gap, seed, tint=0.35, gloss=0.42):
    """Boards running along +X; cols boards across, rows joints along."""
    board = np.floor(Y * cols).astype(int)
    v = Y * cols - board
    offs = rng.random(cols)[board]
    u = (X + offs) * rows
    joint = u - np.floor(u)
    ident = (board * 7 + np.floor(u).astype(int) % rows * 13) % 97
    shade = rng.random(97)[ident]
    shift = (ident * 131) % N
    idx = np.arange(N)
    grain = noise(1.2, 2, 512, sx=14, seed=seed)[(idx[:, None] + shift) % N, (idx[None] + shift * 3) % N]
    rings = noise(2.4, 1, 60, sx=7, seed=seed + 1)[(idx[:, None] + shift) % N, (idx[None] + shift * 5) % N]
    line = 0.5 + 0.5 * np.sin(rings * 95)
    t = np.clip(0.45 * line + 0.85 * (grain - 0.2) + tint * (shade - 0.5), 0, 1)
    alb = lerp(tone_a, tone_b, t) * (0.78 + 0.44 * shade[..., None])
    edge = np.minimum(v, 1 - v) / cols
    seam = 1 - smooth(0.0, gap, edge)
    seam = np.maximum(seam, 1 - smooth(0.0, gap, np.minimum(joint, 1 - joint) / rows))
    wear = noise(2.0, 1, 90, seed=seed + 2)
    alb *= (1 - 0.82 * seam)[..., None]
    height = 0.55 + 0.10 * (grain - 0.5) + 0.05 * line - 0.5 * seam
    return alb, height, gloss + 0.26 * (wear - 0.5) + 0.16 * line + 0.3 * seam


def paper(base, ink, seed):
    """Aged damask wallpaper with a woven ground and water staining."""
    k = 4
    u, v = X * k, Y * k
    v = v + 0.5 * (np.floor(u) % 2)
    a, b = (u % 1) - 0.5, (v % 1) - 0.5
    r, th = np.hypot(a * 1.35, b), np.arctan2(b, a * 1.35)
    petal = 0.27 + 0.11 * np.cos(6 * th) + 0.05 * np.cos(12 * th + 1.0)
    motif = smooth(0.012, -0.012, r - petal) - smooth(0.012, -0.012, r - petal * 0.68)
    motif = np.maximum(motif, smooth(0.01, -0.01, r - petal * 0.36))
    stem = smooth(0.016, 0.004, np.abs(a - 0.09 * np.sin(b * 2 * np.pi))) * (r > petal)
    motif = np.clip(np.maximum(motif, stem), 0, 1)
    fine = noise(0.4, 20, 512, seed=seed)
    age = noise(2.6, 1, 40, seed=seed + 1)
    alb = lerp(base, ink, motif * (0.62 + 0.3 * fine))
    alb *= (0.8 + 0.34 * age)[..., None] * (0.92 + 0.16 * fine)[..., None]
    return alb, 0.5 + 0.12 * motif + 0.10 * (fine - 0.5), 0.86 - 0.22 * motif + 0.1 * (age - 0.5)


def bricks(cols, rows, mortar):
    row = np.floor(Y * rows)
    u = X * cols + 0.5 * (row % 2)
    a, b = u % 1, (Y * rows) % 1
    ident = (np.floor(u) % cols * 17 + row * 31).astype(int) % 211
    d = np.minimum(np.minimum(a, 1 - a) / cols, np.minimum(b, 1 - b) / rows)
    warp = 0.0035 * (noise(1.2, 8, 200, seed=5) - 0.5)
    return smooth(mortar * 0.6, mortar * 1.5, d + warp), ident


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    write("oak", *wood(8, 2, (0.10, 0.052, 0.024), (0.36, 0.215, 0.11), 0.0016, 10), 1.6)
    write("walnut", *wood(1, 1, (0.045, 0.022, 0.012), (0.20, 0.105, 0.055), 0.0, 20, gloss=0.34), 0.9)
    write("panel", *wood(6, 1, (0.055, 0.026, 0.013), (0.19, 0.098, 0.05), 0.004, 30, gloss=0.4), 2.2)
    write("siding", *wood(7, 1, (0.23, 0.225, 0.21), (0.42, 0.41, 0.385), 0.006, 40, 0.15, 0.7), 3.0)
    write("paper_green", *paper((0.075, 0.125, 0.09), (0.21, 0.24, 0.145), 50), 0.8)
    write("paper_red", *paper((0.20, 0.032, 0.03), (0.36, 0.19, 0.105), 60), 0.8)
    write("paper_blue", *paper((0.15, 0.185, 0.225), (0.33, 0.35, 0.35), 70), 0.8)
    f, c, s = noise(1.1, 6, 400, seed=80), noise(2.6, 1, 30, seed=81), noise(1.8, 3, 90, seed=82)
    crack = smooth(0.006, 0.0, np.abs(noise(2.2, 1, 30, seed=83) - 0.5)) * smooth(0.55, 0.7, c)
    alb = lerp((0.42, 0.395, 0.35), (0.60, 0.575, 0.525), 0.5 * f + 0.5 * c) * (1 - 0.0 * crack)[..., None]
    write("plaster", alb, 0.5 + 0.3 * (s - 0.5) + 0.18 * (f - 0.5) - 0.0 * crack, 0.82 + 0.2 * (f - 0.5), 1.1)
    m, ident = bricks(4, 12, 0.006)
    rough = noise(1.2, 6, 500, seed=90)
    tone = rng.random(211)[ident]
    face = lerp((0.15, 0.052, 0.036), (0.36, 0.145, 0.092), tone) * (0.6 + 0.8 * rough)[..., None]
    soot = smooth(0.42, 0.72, noise(2.6, 1, 24, seed=91))
    alb = lerp((0.34, 0.315, 0.28), (0, 0, 0), np.zeros_like(m)) * (1 - m)[..., None] + face * m[..., None]
    write("brick", alb * (1 - 0.6 * soot)[..., None], 0.62 * m + 0.42 * rough, 0.93 - 0.1 * m, 2.6)
    a, b = (X * 6) % 1, (Y * 6) % 1
    d = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)) / 6
    t = smooth(0.0012, 0.0032, d)
    chk = ((np.floor(X * 6) + np.floor(Y * 6)) % 2)
    vein = noise(2.0, 2, 200, seed=100)
    alb = lerp((0.045, 0.05, 0.052), (0.55, 0.535, 0.50), chk) * (0.72 + 0.5 * vein)[..., None]
    alb = alb * t[..., None] + np.array((0.12, 0.11, 0.10)) * (1 - t)[..., None]
    write("tile", alb, 0.5 * t + 0.05 * vein, 0.22 + 0.25 * noise(2, 1, 100, seed=101) + 0.5 * (1 - t), 1.6)
    tuft, tone = noise(0.2, 60, 512, seed=110), noise(2.4, 1, 40, seed=111)
    alb = lerp((0.07, 0.066, 0.06), (0.25, 0.235, 0.21), 0.6 * tuft + 0.4 * tone)
    write("carpet", alb, tuft, 0.97 + 0 * tuft, 2.4)
    warp = np.sin(X * 2 * np.pi * 128) * np.sign(np.sin(Y * 2 * np.pi * 64))
    weft = np.sin(Y * 2 * np.pi * 128) * np.sign(np.sin(X * 2 * np.pi * 64))
    weave = 0.5 + 0.25 * (warp + weft)
    wear = noise(2.2, 1, 80, seed=120)
    write("fabric", lerp((0.42,) * 3, (0.86,) * 3, 0.5 * weave + 0.5 * wear), weave, 0.95 - 0.1 * weave, 0.9)
    cell = noise(1.0, 24, 300, seed=130)
    crease = smooth(0.03, 0.0, np.abs(cell - 0.5))
    write("leather", lerp((0.62,) * 3, (0.95,) * 3, wear) * (1 - 0.35 * crease)[..., None],
          0.6 - 0.35 * crease + 0.2 * wear, 0.42 + 0.3 * (1 - wear) + 0.2 * crease, 0.8)
    drift, grit = noise(3.0, 1, 30, seed=140), noise(0.7, 30, 512, seed=141)
    alb = lerp((0.70, 0.755, 0.83), (0.90, 0.92, 0.95), 0.5 * drift + 0.5 * grit)
    write("snow", alb, 0.8 * drift + 0.16 * grit, 0.62 + 0.3 * grit, 1.7)
    row = np.floor(Y * 12)
    u = X * 14 + 0.5 * (row % 2)
    b = (Y * 12) % 1
    ident = (np.floor(u) % 14 * 17 + row * 31).astype(int) % 211
    gap = smooth(0.0, 0.05, np.minimum(u % 1, 1 - u % 1))
    alb = lerp((0.035, 0.036, 0.04), (0.11, 0.105, 0.10), rng.random(211)[ident]) * (0.5 + rough)[..., None]
    write("shingle", alb * gap[..., None], 0.6 * b * gap + 0.25 * rough, 0.92 + 0 * b, 3.0)
    scr, dust = noise(0.8, 4, 512, sx=0.15, sy=6, seed=150), noise(2.0, 1, 200, seed=151)
    write("steel", lerp((0.30,) * 3, (0.62,) * 3, 0.5 * scr + 0.5 * dust), 0.5 + 0.12 * scr,
          0.30 + 0.35 * dust, 0.7, metal=np.ones_like(scr))
    frost = np.clip(noise(1.6, 2, 400, seed=160) * 1.6 - 0.45, 0, 1)
    save("frost", np.stack([frost] * 3, -1))


main()
