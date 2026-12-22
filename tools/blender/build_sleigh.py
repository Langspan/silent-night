"""Builds Santa's sleigh: curled runners, a raised prow, a shaped back and a padded bench.

Usage: blender -b -P tools/blender/build_sleigh.py
Forward is -Z. The floor of the runners is y = 0.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bmesh  # noqa: E402
import sn_kit as kit  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = HERE.parents[1] / "assets" / "models" / "sleigh.glb"
HALF = 0.62
SHELL = [(1.40, 1.60), (1.29, 1.63), (1.18, 1.52), (1.08, 1.22), (1.00, 0.85), (0.86, 0.58), (0.60, 0.47),
         (0.0, 0.45), (-0.55, 0.46), (-0.88, 0.55), (-1.10, 0.76), (-1.20, 1.02), (-1.30, 1.24), (-1.46, 1.30), (-1.56, 1.20)]
RAIL = [(1.18, 1.52), (0.98, 1.36), (0.66, 1.10), (0.28, 0.98), (-0.12, 0.86), (-0.50, 0.78), (-0.85, 0.84), (-1.10, 0.99), (-1.24, 1.16)]
RUNNER = [(1.62, 0.17), (1.46, 0.06), (1.2, 0.03), (0.4, 0.03), (-0.6, 0.03), (-1.25, 0.04), (-1.62, 0.15), (-1.90, 0.40),
          (-2.02, 0.72), (-1.95, 1.02), (-1.74, 1.14), (-1.56, 1.04), (-1.55, 0.86), (-1.68, 0.80)]


def smooth(points, steps=8):
    """Catmull-Rom through every point."""
    p = [Vector((0, y, z)) for z, y in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(steps):
            t = i / steps
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-2]]


def tube(part, mat, path, x, rx, ry, seg=14):
    """Sweeps an ellipse (rx across, ry along the bend) down a curve in the side plane."""
    t = bmesh.new()
    rings = []
    for i, at in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        up = Vector((1, 0, 0)).cross(along)
        rings.append([t.verts.new(at + Vector((x + rx * math.cos(k * math.tau / seg), 0, 0)) + up * ry * math.sin(k * math.tau / seg))
                      for k in range(seg)])
    for lo, hi in zip(rings, rings[1:]):
        for k in range(seg):
            t.faces.new((lo[k], lo[(k + 1) % seg], hi[(k + 1) % seg], hi[k]))
    for ring in (rings[0], rings[-1]):
        t.faces.new(ring)
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    part.take(t, mat)


def sheet(part, mat, path, half, thick):
    """A curved panel the full width of the sleigh, following the shell line."""
    t = bmesh.new()
    rows = []
    for i, at in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        up = Vector((1, 0, 0)).cross(along) * thick / 2
        rows.append([t.verts.new(at + Vector((s * half, 0, 0)) + up * k) for s, k in ((-1, 1), (1, 1), (1, -1), (-1, -1))])
    for lo, hi in zip(rows, rows[1:]):
        for k in range(4):
            t.faces.new((lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]))
    t.faces.new(rows[0])
    t.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    part.take(t, mat)


def nearest(path, z, low):
    """Height of a curve at z, taking the lower or upper crossing."""
    hits = []
    for a, b in zip(path, path[1:]):
        if min(a.z, b.z) <= z <= max(a.z, b.z) and abs(a.z - b.z) > 1e-6:
            hits.append(a.y + (b.y - a.y) * (z - a.z) / (b.z - a.z))
    return (min if low else max)(hits) if hits else None


def side(part, mat, shell, rail, x, thick):
    """The side panel: filled between the shell below and the swept rail above, gently bulged."""
    t = bmesh.new()
    cols = []
    n, m = 64, 6
    for i in range(n + 1):
        z = -1.22 + (1.17 + 1.22) * i / n
        y0, y1 = nearest(shell, z, True), nearest(rail, z, False)
        if y0 is None or y1 is None or y1 - y0 < 0.004:
            continue
        col = []
        for j in range(m + 1):
            v = j / m
            bulge = 0.035 * math.sin(v * math.pi)
            col.append((z, y0 + (y1 - y0) * v, bulge))
        cols.append(col)
    s = 1 if x > 0 else -1
    outer = [[t.verts.new((x + s * (thick / 2 + b), y, z)) for z, y, b in c] for c in cols]
    inner = [[t.verts.new((x - s * (thick / 2 - b), y, z)) for z, y, b in c] for c in cols]
    for grid in (outer, inner):
        for a, b in zip(grid, grid[1:]):
            for j in range(m):
                t.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    for e in (0, m):
        for i in range(len(cols) - 1):
            t.faces.new((outer[i][e], outer[i + 1][e], inner[i + 1][e], inner[i][e]))
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    part.take(t, mat)


def main():
    kit.reset()
    p = kit.Part("Sleigh")
    shell, rail, runner = smooth(SHELL), smooth(RAIL), smooth(RUNNER)
    sheet(p, "door_red", shell, HALF, 0.036)
    for s in (-1, 1):
        x = s * HALF
        side(p, "door_red", shell, rail, x, 0.034)
        tube(p, "brass", rail, x + s * 0.004, 0.026, 0.021)
        tube(p, "brass", [v + Vector((0, 0.0, 0)) for v in shell[8:-6]], x + s * 0.024, 0.010, 0.012, 10)
        tube(p, "walnut", [v + Vector((0, 0.042, 0)) for v in runner], s * 0.50, 0.026, 0.026)
        tube(p, "steel", runner, s * 0.50, 0.030, 0.018)
        for z in (0.78, -0.02, -0.80):
            top = nearest(shell, z, True) - 0.01
            strut = smooth([(z + 0.10, 0.07), (z + 0.03, 0.18), (z - 0.03, 0.30), (z, top)], 6)
            tube(p, "gun_black", strut, s * 0.50, 0.017, 0.022, 10)
        scroll = smooth([(-1.50, 1.05), (-1.42, 1.12), (-1.36, 1.20)], 5)
        tube(p, "gun_black", scroll, s * 0.50, 0.014, 0.014, 10)
    for z in (0.78, -0.02, -0.80):
        p.cyl("gun_black", (-0.5, 0.27, z - 0.02), (0.5, 0.27, z - 0.02), 0.017, seg=12)
    for z, y in ((1.40, 1.60), (-1.56, 1.20)):
        p.cyl("brass", (-HALF - 0.03, y, z), (HALF + 0.03, y, z), 0.030, seg=20)
        for s in (-1, 1):
            p.ball("brass", (s * (HALF + 0.045), y, z), 0.044, 20)
    p.box("walnut", (0, 0.60, 0.52), (1.17, 0.24, 0.72), 0.02, seg=3)
    p.cushion("leather_brown", (0, 0.79, 0.50), (1.14, 0.24, 0.80), 0.30, None, 0.004)
    for i in range(3):
        p.cushion("leather_brown", (-0.37 + i * 0.37, 1.13, 0.965), (0.40, 0.62, 0.17), 0.34, [("X", 11)], 0.004)
    p.box("runner", (0, 0.487, -0.35), (1.12, 0.018, 0.85), 0.006)
    p.cushion("wool_grey", (0.30, 0.96, 0.42), (0.46, 0.12, 0.42), 0.25, None, 0.008)
    # The lamp that brings everyone in: hung from the prow on an iron hook.
    hook = smooth([(-1.24, 1.22), (-1.28, 1.50), (-1.40, 1.64), (-1.54, 1.60), (-1.58, 1.52)], 7)
    tube(p, "gun_black", hook, 0.0, 0.011, 0.011, 10)
    p.lathe("brass", (0, 1.24, -1.58), [(0.0, 0.0), (0.055, 0.0), (0.062, 0.02), (0.040, 0.035)], 24)
    p.lathe("lamp_glow", (0, 1.275, -1.58), [(0.0, 0.0), (0.034, 0.0), (0.043, 0.06), (0.034, 0.13), (0.0, 0.135)], 24)
    p.lathe("brass", (0, 1.40, -1.58), [(0.052, 0.0), (0.060, 0.012), (0.030, 0.05), (0.012, 0.075), (0.0, 0.08)], 24)
    for k in range(4):
        a = k * math.tau / 4 + 0.4
        x, z = 0.05 * math.cos(a), -1.58 + 0.05 * math.sin(a)
        p.cyl("brass", (x, 1.26, z), (x, 1.41, z), 0.004, seg=8)
    p.build(50)
    kit.export(OUT)


main()
