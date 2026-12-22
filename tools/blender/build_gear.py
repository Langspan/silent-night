"""Builds the original SNU carbine, first-person gloves, grenade, charge, elf ears and Santa parts.

Usage: blender -b -P tools/blender/build_gear.py
Carbine space: muzzle toward -Z, up +Y, origin at the top of the pistol grip.
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sn_kit as kit  # noqa: E402

OUT = HERE.parents[1] / "assets" / "models"
BORE = 0.055


def rail(p, z0, z1, y, x=0.0, side=0):
    """Picatinny rail with real 10 mm pitch. side 0 faces up, -1 left, 1 right."""
    n = int(abs(z1 - z0) / 0.010)
    mid, l = (z0 + z1) / 2, abs(z1 - z0)
    if side == 0:
        p.box("gun_black", (x, y, mid), (0.0156, 0.004, l), 0.0006)
        for i in range(n):
            p.box("gun_black", (x, y + 0.0042, max(z0, z1) - 0.005 - i * 0.010), (0.0212, 0.005, 0.0053), 0.0009, seg=1)
    else:
        p.box("gun_black", (x, y, mid), (0.004, 0.0156, l), 0.0006)
        for i in range(n):
            p.box("gun_black", (x + side * 0.0042, y, max(z0, z1) - 0.005 - i * 0.010), (0.005, 0.0212, 0.0053), 0.0009, seg=1)


def pin(p, x, y, z, r=0.0036):
    p.cyl("gun_steel", (-x, y, z), (x, y, z), r, seg=14)


def carbine():
    kit.reset()
    p = kit.Part("Body")
    p.box("candy", (0, BORE, -0.012), (0.036, 0.046, 0.205), 0.006, seg=3)
    p.box("candy", (0, BORE + 0.022, -0.012), (0.022, 0.016, 0.205), 0.003)
    p.box("candy", (0, 0.018, 0.012), (0.031, 0.036, 0.15), 0.005, seg=3)
    p.box("candy", (0, 0.004, -0.068), (0.033, 0.068, 0.072), 0.006, seg=3)
    p.box("candy", (0, -0.03, -0.068), (0.037, 0.01, 0.077), 0.003)
    p.box("gun_black", (0.0185, BORE + 0.002, -0.03), (0.0025, 0.017, 0.062), 0.001)
    p.box("gun_steel", (0.0192, BORE + 0.003, -0.026), (0.002, 0.012, 0.045), 0.0006)
    p.box("candy", (0.022, BORE + 0.002, 0.012), (0.01, 0.02, 0.016), 0.004, seg=3)
    p.cyl("gun_steel", (0.018, BORE - 0.002, 0.045), (0.032, BORE - 0.006, 0.056), 0.0065, seg=18)
    p.cyl("gun_steel", (0.0175, 0.012, -0.022), (0.021, 0.012, -0.022), 0.0058, seg=18)
    for y, z in ((0.012, 0.064), (0.012, -0.012), (0.026, 0.03), (0.026, 0.008), (0.024, -0.098)):
        pin(p, 0.0172, y, z)
    p.box("gun_steel", (-0.0172, 0.027, 0.04), (0.004, 0.007, 0.022), 0.0016, [("X", 18)])
    p.box("gun_steel", (-0.0175, 0.016, -0.028), (0.004, 0.024, 0.012), 0.0016)
    p.box("gun_black", (0, BORE + 0.021, 0.088), (0.044, 0.008, 0.018), 0.002)
    guard = [(0.0, -0.026, 0.004), (0.0, -0.034, -0.012), (0.0, -0.034, -0.03)]
    for a, b in zip(guard, guard[1:]):
        p.cyl("gun_black", a, b, 0.0042, seg=10)
    p.cyl("gun_black", (0, 0.002, 0.02), (0, -0.026, 0.004), 0.0042, seg=10)
    p.box("gun_steel", (0, -0.008, -0.008), (0.006, 0.026, 0.006), 0.002, [("X", -14)])
    for i in range(9):
        t = i / 8
        p.box("polymer", (0, -0.008 - 0.092 * t, 0.034 + 0.034 * t), (0.029 - 0.002 * math.sin(t * 6), 0.0165, 0.046 + 0.005 * math.sin(t * 7)), 0.0075, [("X", -20)], 3)
    p.cyl("gun_black", (0, BORE, 0.088), (0, BORE, 0.265), 0.0148, seg=28)
    p.cyl("gun_steel", (0, BORE, 0.089), (0, BORE, 0.099), 0.0185, seg=12)
    p.box("candy", (0, BORE, 0.225), (0.038, 0.044, 0.13), 0.011, seg=4)
    p.box("candy", (0, BORE + 0.02, 0.22), (0.03, 0.02, 0.115), 0.009, seg=4)
    p.box("candy", (0, BORE - 0.044, 0.266), (0.029, 0.072, 0.046), 0.008, seg=3)
    p.box("candy", (0, BORE - 0.034, 0.215), (0.026, 0.016, 0.1), 0.005, [("X", -18)], 3)
    p.box("rubber", (0, BORE - 0.025, 0.297), (0.036, 0.124, 0.017), 0.006, seg=3)
    for i in range(8):
        p.box("rubber", (0, BORE - 0.075 + i * 0.0145, 0.306), (0.032, 0.005, 0.004), 0.0012, seg=1)
    n = 8
    for i in range(n):
        a = math.tau * (i + 0.5) / n
        c, s = math.cos(a), math.sin(a)
        w = 2 * 0.0225 * math.tan(math.pi / n)
        cx, cy = 0.0205 * c, BORE + 0.0205 * s
        deg = math.degrees(a)
        for y in (-0.5, 0.5):
            off = y * (w - 0.004)
            p.box("candy", (cx - s * off * 0.98, cy + c * off * 0.98, -0.286), (0.0042, 0.0052, 0.332), 0.0009, [("Z", deg)])
        for k in range(9):
            p.box("candy", (cx, cy, -0.122 - k * 0.041), (0.0042, w, 0.0105), 0.0009, [("Z", deg)])
    p.cyl("candy", (0, BORE, -0.118), (0, BORE, -0.142), 0.0245, seg=32)
    p.cyl("gun_steel", (0, BORE, -0.1), (0, BORE, -0.475), 0.0088, seg=20)
    p.cyl("gun_steel", (0, BORE + 0.0, -0.2), (0, BORE, -0.24), 0.012, seg=18)
    rail(p, 0.084, -0.448, BORE + 0.0315)
    rail(p, -0.3, -0.42, BORE, 0.0245, 1)
    p.cyl("candy", (0, BORE, -0.462), (0, BORE, -0.648), 0.0196, seg=48)
    p.cyl("gun_steel", (0, BORE, -0.452), (0, BORE, -0.464), 0.0165, seg=24)
    for z in (-0.468, -0.640):
        p.cyl("gun_black", (0, BORE, z), (0, BORE, z - 0.008), 0.0202, seg=48)
    p.cyl("gun_black", (0, BORE, -0.6475), (0, BORE, -0.6492), 0.0065, seg=20)
    for i in range(16):
        a = i * math.tau / 16
        p.box("gun_black", (0.0202 * math.cos(a), BORE + 0.0202 * math.sin(a), -0.478), (0.002, 0.003, 0.014), 0.0006, [("Z", math.degrees(a))], 1)
    sight(p)
    laser_box(p)
    light(p)
    grip(p)
    p.build(32)
    magazine()
    p = kit.Part("Charging")
    p.box("gun_black", (0, BORE + 0.029, 0.084), (0.05, 0.008, 0.012), 0.002)
    p.box("gun_black", (0, BORE + 0.028, 0.05), (0.012, 0.006, 0.06), 0.001)
    p.build(32)
    kit.export(OUT / "carbine.glb")


def sight(p):
    y, z = BORE + 0.0385, -0.018
    p.box("gun_black", (0, y + 0.005, z), (0.034, 0.010, 0.05), 0.002)
    p.box("gun_black", (0, y + 0.018, z), (0.016, 0.018, 0.046), 0.002)
    p.box("gun_steel", (0.021, y + 0.006, z), (0.008, 0.011, 0.018), 0.003)
    cy = y + 0.044
    for r, a, b in ((0.0195, z + 0.032, z + 0.018), (0.0175, z + 0.018, z - 0.024), (0.0205, z - 0.024, z - 0.040)):
        n = 40
        prof = [(r - 0.003, a), (r, a), (r, b), (r - 0.003, b)]
        t = kit.bmesh.new()
        rings = [[t.verts.new((q * math.cos(i * math.tau / n), cy + q * math.sin(i * math.tau / n), zz)) for i in range(n)] for q, zz in prof]
        for lo, hi in zip(rings, rings[1:] + rings[:1]):
            for i in range(n):
                j = (i + 1) % n
                t.faces.new((lo[i], lo[j], hi[j], hi[i]))
        kit.bmesh.ops.recalc_face_normals(t, faces=t.faces)
        p.take(t, "gun_black")
    p.cyl("gun_black", (0, cy + 0.014, z), (0, cy + 0.027, z), 0.0085, seg=20)
    p.cyl("gun_black", (0.014, cy, z), (0.028, cy, z), 0.0092, seg=20)
    for zz in (z + 0.026, z - 0.034):
        t = kit.bmesh.new()
        kit.bmesh.ops.create_circle(t, cap_ends=True, segments=36, radius=0.0168)
        p.take(t, "optic_glass", kit.Matrix.Translation((0, cy, zz)))


def laser_box(p):
    y, z = BORE + 0.0385, -0.375
    p.box("polymer_tan", (0, y + 0.017, z), (0.058, 0.028, 0.092), 0.005, seg=3)
    p.box("gun_black", (0, y + 0.032, z + 0.012), (0.03, 0.004, 0.034), 0.0015)
    for x in (-0.016, 0.004, 0.02):
        p.cyl("gun_black", (x, y + 0.018, z - 0.045), (x, y + 0.018, z - 0.054), 0.0075, seg=20)
        p.cyl("optic_glass", (x, y + 0.018, z - 0.0535), (x, y + 0.018, z - 0.0545), 0.0055, seg=20)


def light(p):
    x, y = 0.044, BORE
    p.box("gun_black", (0.034, y, -0.36), (0.012, 0.022, 0.03), 0.002)
    p.cyl("gun_black", (x + 0.004, y, -0.31), (x + 0.004, y, -0.395), 0.0125, seg=28)
    p.cyl("gun_black", (x + 0.004, y, -0.395), (x + 0.004, y, -0.42), 0.0125, 0.0165, 28)
    p.cyl("gun_black", (x + 0.004, y, -0.42), (x + 0.004, y, -0.436), 0.0165, seg=28)
    p.cyl("optic_glass", (x + 0.004, y, -0.4355), (x + 0.004, y, -0.4366), 0.0142, seg=28)
    p.cyl("rubber", (x + 0.004, y, -0.302), (x + 0.004, y, -0.311), 0.0095, seg=20)


def grip(p):
    p.box("gun_black", (0, BORE - 0.028, -0.315), (0.024, 0.008, 0.05), 0.002)
    for i in range(6):
        t = i / 5
        p.box("polymer", (0, BORE - 0.034 - 0.056 * t, -0.315 + 0.012 * t), (0.027 - 0.003 * t, 0.015, 0.036 - 0.004 * t), 0.008, [("X", -12)], 3)


def magazine():
    p = kit.Part("Magazine")
    n = 12
    for i in range(n):
        t = i / (n - 1)
        a = 17 * t
        y = -0.012 - 0.142 * t
        z = -0.068 - 0.030 * t * t
        p.box("polymer", (0, y, z), (0.0245, 0.0185, 0.062), 0.0028, [("X", a)])
        if i > 3 and i % 2 == 0:
            p.box("polymer", (0, y, z), (0.0268, 0.0055, 0.0645), 0.0022, [("X", a)])
    p.box("polymer", (0, -0.166, -0.1), (0.029, 0.013, 0.07), 0.004, [("X", 17)], 3)
    p.box("candy", (0, -0.176, -0.103), (0.012, 0.012, 0.05), 0.004, [("X", 17)], 3)
    for k in range(2):
        p.cyl("brass", (-0.004 + 0.008 * k, 0.004 - k * 0.006, -0.045), (-0.004 + 0.008 * k, 0.004 - k * 0.006, -0.09), 0.0048, seg=14)
    p.build(32)


def finger(p, base, dirs, lens, r):
    a = kit.Vector(base)
    for i, (d, l) in enumerate(zip(dirs, lens)):
        b = a + kit.Vector(d).normalized() * l
        k = r * (1 - 0.09 * i)
        p.cyl("glove", a, b, k, k * 0.94, 14)
        p.ball("glove", a, k * 1.07, 14)
        a = b
    p.ball("glove", a, r * 0.78, 14)


def right_hand():
    """Wrapped around the pistol grip, index finger laid along the receiver."""
    p = kit.Part("HandR")
    p.cushion("glove", (0.024, -0.045, 0.062), (0.034, 0.088, 0.072), 0.5, [("X", -20), ("Z", -8)])
    p.cushion("glove", (0.012, -0.042, 0.083), (0.05, 0.07, 0.034), 0.6, [("X", -20)])
    finger(p, (0.026, -0.012, 0.036), [(0.12, -0.05, -1), (-0.1, 0.08, -1), (-0.1, 0.0, -1)], [0.04, 0.026, 0.02], 0.0093)
    for i in range(3):
        y, z = -0.031 - i * 0.0215, 0.032 + i * 0.008
        finger(p, (0.027, y, z), [(0.0, -0.1, -1), (-1, -0.05, -0.45), (-0.75, 0, 0.8)], [0.03 - 0.002 * i, 0.031 - 0.002 * i, 0.021], 0.0096 - 0.0004 * i)
    finger(p, (0.012, -0.008, 0.082), [(-1, 0.25, -0.35), (-0.25, -0.05, -1), (0.05, -0.1, -1)], [0.034, 0.03, 0.022], 0.0112)
    p.cyl("glove", (0.024, -0.075, 0.095), (0.035, -0.112, 0.15), 0.03, 0.031, 20)
    ob = kit.fuse(p.build())
    q = kit.Part("PadsR")
    for i in range(4):
        q.box("knuckle", (0.0385, -0.014 - i * 0.021, 0.036 + i * 0.008), (0.008, 0.017, 0.022), 0.004, seg=3)
    q.box("knuckle", (0.0415, -0.045, 0.066), (0.006, 0.06, 0.036), 0.003, [("X", -20), ("Z", -4)], 3)
    sleeve(q, (0.032, -0.1, 0.133), (0.085, -0.235, 0.40), 1)
    q.build()
    return ob


def left_hand():
    """C-clamp hold on the handguard."""
    p = kit.Part("HandL")
    z0 = -0.262
    p.cushion("glove", (-0.034, BORE - 0.026, z0 + 0.012), (0.03, 0.078, 0.086), 0.5, [("Z", 28)])
    for i in range(4):
        z = z0 - 0.034 + i * 0.0215
        finger(p, (-0.022, BORE - 0.044, z), [(1, -0.18, -0.05), (0.75, 0.75, 0), (-0.12, 1, 0)], [0.036, 0.03, 0.021], 0.0094)
    finger(p, (-0.036, BORE + 0.002, z0 + 0.03), [(0.25, 0.62, -1), (0.42, 0.22, -1), (0.3, -0.05, -1)], [0.032, 0.03, 0.022], 0.011)
    p.cyl("glove", (-0.045, BORE - 0.052, z0 + 0.045), (-0.072, BORE - 0.09, z0 + 0.105), 0.029, 0.031, 20)
    kit.fuse(p.build())
    q = kit.Part("PadsL")
    for i in range(4):
        q.box("knuckle", (-0.0335, BORE - 0.05, z0 - 0.033 + i * 0.0215), (0.015, 0.012, 0.017), 0.004, [("Z", 35)], 3)
    q.box("knuckle", (-0.050, BORE - 0.026, z0 + 0.018), (0.006, 0.05, 0.05), 0.003, [("Z", 28)], 3)
    sleeve(q, (-0.066, BORE - 0.082, z0 + 0.09), (-0.19, BORE - 0.245, z0 + 0.40), -1)
    q.build()


def sleeve(p, a, b, side):
    a, b = kit.Vector(a), kit.Vector(b)
    d = b - a
    L = d.length
    n, seg = 46, 36
    t = kit.bmesh.new()
    rings = []
    for i in range(n + 1):
        f = i / n
        r = 0.037 + 0.02 * f
        ring = []
        for k in range(seg):
            q = k * math.tau / seg
            fold = 0.0032 * math.sin(f * 44 + 1.8 * math.sin(q * 2 + f * 9)) * (0.4 + 0.6 * abs(math.sin(q + f * 5)))
            fold += 0.0018 * math.sin(f * 83 + q * 3)
            if f < 0.09:
                fold = 0.0035
            ring.append(t.verts.new(((r + fold) * math.cos(q), (r + fold) * math.sin(q), f * L)))
        rings.append(ring)
    for lo, hi in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            t.faces.new((lo[k], lo[j], hi[j], hi[k]))
    xf = kit.Matrix.Translation(a) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    p.take(t, "sleeve", xf)
    c = a + d * 0.045
    e = a + d * 0.105
    p.cyl("strap", c, e, 0.0435, 0.045, 36, False)
    m = a + d * 0.52
    p.cyl("candy_band", m - d.normalized() * 0.018, m + d.normalized() * 0.018, 0.0555, 0.0565, 36, False)


def hands():
    kit.reset()
    right_hand()
    left_hand()
    kit.export(OUT / "hands.glb")


def ordnance():
    kit.reset()
    p = kit.Part("Flashbang")
    p.cyl("gun_steel", (0, 0.0, 0), (0, 0.1, 0), 0.0195, seg=28)
    for y in (0.0, 0.092):
        p.cyl("candy", (0, y, 0), (0, y + 0.012, 0), 0.0215, seg=6)
    for i in range(6):
        for y in (0.032, 0.052, 0.072):
            a = i * math.tau / 6 + (0.5 if y == 0.052 else 0)
            p.ball("gun_black", (0.0188 * math.cos(a), y, 0.0188 * math.sin(a)), 0.0052, 10)
    p.cyl("gun_steel", (0, 0.1, 0), (0, 0.122, 0), 0.009, seg=16)
    p.box("gun_steel", (0.013, 0.09, 0), (0.003, 0.075, 0.012), 0.001, [("Z", -8)])
    p.build()
    kit.export(OUT / "flashbang.glb")
    kit.reset()
    p = kit.Part("Charge")
    for i, y in enumerate((0.55, 1.05, 1.55)):
        p.box("candy", (0, y, 0), (0.055, 0.44, 0.018), 0.004)
    for y in (0.36, 0.8, 1.3, 1.74):
        p.box("strap", (0, y, 0.004), (0.13, 0.05, 0.014), 0.003)
    p.box("gun_black", (0.0, 1.05, 0.024), (0.07, 0.1, 0.03), 0.005)
    p.ball("laser_glow", (0.018, 1.085, 0.04), 0.004, 10)
    pts = [(0.03, 1.02, 0.03), (0.09, 0.94, 0.03), (0.07, 0.75, 0.025), (0.03, 0.6, 0.02)]
    for a, b in zip(pts, pts[1:]):
        p.cyl("gun_black", a, b, 0.003, seg=8)
    p.build()
    kit.export(OUT / "charge.glb")


def ears():
    """Sweep the pinna out below the helmet rim. The little bell is tied off at its base."""
    kit.reset()
    p = kit.Part("Ears")
    for s in (-1, 1):
        t = kit.bmesh.new()
        rows = []
        for i in range(29):
            f = i / 28
            half = 0.043 * (1 - f) ** 0.81 * (0.49 + 0.79 * math.sin(3.30 * f)) + 0.0005
            h = -0.057 + 0.133 * f ** 2.25
            back = 0.019 - 0.053 * f - 0.072 * f * f
            row = []
            for j in range(19):
                u = -1 + 2 * j / 18
                lip = 0.011 * math.exp(-((abs(u) - 0.83) / 0.18) ** 2)
                bowl = -0.012 * math.exp(-((u + 0.16) / 0.42) ** 2)
                fold = 0.007 * math.exp(-((u - 0.38 + 0.72 * f) / 0.19) ** 2) * (1 - f)
                depth = (lip + bowl + fold) * (1 - f ** 1.5)
                x = 0.067 + 0.118 * f ** 0.72 + 0.63 * depth
                row.append(t.verts.new((s * x, h + u * half, back + depth - u * half * 0.28)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a) - 1):
                t.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        kit.bmesh.ops.solidify(t, geom=t.faces[:], thickness=0.005)
        kit.bmesh.ops.recalc_face_normals(t, faces=t.faces)
        p.take(t, "skin_ear")

    gold = "ornament_gold"
    for x in (0.118, 0.127):
        p.ball(gold, (x, -0.072, 0.007), 0.005, squash=(0.73, 1.0, 1.55))
    p.cyl("wrap_red", (0.118, -0.072, 0.007), (0.118, -0.085, 0.007), 0.0026, seg=8)
    p.lathe(gold, (0.118, -0.092, 0.007), [
        (0.001, -0.009), (0.012, -0.009), (0.012, -0.006), (0.009, -0.004),
        (0.008, 0.004), (0.005, 0.008), (0.001, 0.009)
    ], seg=14)
    p.ball("brass", (0.118, -0.102, 0.007), 0.0036, seg=8)
    p.build(80)
    kit.export(OUT / "ears.glb")


def strands(p, mat, root, tip, r, wob, rnd):
    a, d = kit.Vector(root), kit.Vector(tip) - kit.Vector(root)
    k = 3
    off = rnd.uniform(0, 6)
    pts = [a + d * (i / k) + kit.Vector((wob * math.sin(i * 1.7 + off), 0, wob * math.cos(i * 1.3 + off))) * (i / k) for i in range(k + 1)]
    for i in range(k):
        p.cyl(mat, pts[i], pts[i + 1], r * (1 - i / k) + 0.0004, r * (1 - (i + 1) / k) + 0.0004, 3, False)


def fur(p, c, r, rnd, squash=1.0):
    p.ball("fur", c, r * 0.8, 10, (1, 1, squash))
    for _ in range(46):
        d = kit.Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1) * squash)).normalized()
        a = kit.Vector(c) + d * r * 0.7
        q = kit.Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))) * 0.35
        p.cyl("fur", a, a + (d + q).normalized() * r * rnd.uniform(0.45, 0.8), 0.0022, 0.0003, 3, False)


def santa():
    """Beard and hair share the head-bone frame with ears(). Coat is in standing world space."""
    rnd = random.Random(1225)
    kit.reset()
    p = kit.Part("Beard")
    for i in range(5200):
        a = rnd.uniform(-1.42, 1.42)
        v = rnd.random()
        x = 0.071 * math.sin(a)
        z = 0.012 + 0.079 * math.cos(a) - 0.012 * v
        y = -0.028 - 0.052 * v - 0.016 * math.cos(a)
        long = 0.10 + 0.115 * math.cos(a) ** 2 * (0.55 + 0.45 * v)
        if abs(x) < 0.027 and y > -0.063:
            continue
        strands(p, "beard", (x, y, z), (x * (1.05 - 0.4 * math.cos(a)), y - long * rnd.uniform(0.75, 1.05), z + 0.030 * math.cos(a) + rnd.uniform(-0.008, 0.014)), 0.0016, 0.011, rnd)
    for i in range(900):
        s = rnd.choice((-1, 1))
        u = rnd.random()
        x = s * (0.003 + 0.022 * u)
        strands(p, "beard", (x, -0.043 - 0.004 * u, 0.096 - 0.010 * u), (s * (0.028 + 0.034 * u), -0.071 - 0.03 * u, 0.094 - 0.018 * u), 0.0013, 0.005, rnd)
    for i in range(420):
        s = rnd.choice((-1, 1))
        u = rnd.random()
        strands(p, "beard", (s * (0.013 + 0.03 * u), 0.026 + 0.006 * math.sin(u * 3), 0.089 - 0.010 * u), (s * (0.024 + 0.036 * u), 0.030 + 0.004 * math.sin(u * 3), 0.092 - 0.015 * u), 0.0011, 0.003, rnd)
    for i in range(4200):
        a = rnd.uniform(1.15, math.tau - 1.15)
        v = rnd.random()
        r = 0.083 - 0.05 * v * v
        y = 0.018 + 0.088 * v
        x, z = r * math.sin(a), r * 1.12 * math.cos(a) - 0.012
        strands(p, "beard", (x, y, z), (x * 1.25, y - rnd.uniform(0.09, 0.17) - 0.05 * v, z * 1.2 - 0.012), 0.0016, 0.012, rnd)
    p.build(80)
    kit.export(OUT / "santa_hair.glb")
    kit.reset()
    p = kit.Part("Coat")
    t = kit.bmesh.new()
    prof = [(0.79, 0.205, 0.175), (0.86, 0.212, 0.195), (0.94, 0.222, 0.225), (1.02, 0.225, 0.245), (1.10, 0.224, 0.246), (1.18, 0.222, 0.225),
            (1.26, 0.222, 0.196), (1.34, 0.216, 0.170), (1.41, 0.180, 0.142), (1.46, 0.125, 0.108), (1.50, 0.085, 0.085)]
    seg = 56
    rings = []
    for y, w, d in prof:
        ring = []
        for k in range(seg):
            q = k * math.tau / seg
            front = math.sin(q)
            dd = d if front > 0 else 0.145
            fold = 0.004 * math.sin(q * 7 + y * 31) + 0.003 * math.sin(q * 13 - y * 57)
            ring.append(t.verts.new(((w + fold) * math.cos(q), y, (dd + fold) * front - 0.012)))
        rings.append(ring)
    for lo, hi in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            t.faces.new((lo[k], hi[k], hi[j], lo[j]))
    kit.bmesh.ops.subdivide_edges(t, edges=t.edges[:], cuts=1, use_grid_fill=True, smooth=0.6)
    p.take(t, "santa_red")
    for i in range(64):
        q = i * math.tau / 64
        z = (0.177 if math.sin(q) > 0 else 0.147) * math.sin(q) - 0.012
        fur(p, (0.208 * math.cos(q), 0.80 + 0.004 * math.sin(i * 5), z), 0.032, rnd)
    for i in range(34):
        y = 0.83 + i * 0.0193
        d = 0.0
        for (y0, _, d0), (y1, _, d1) in zip(prof, prof[1:]):
            if y0 <= y <= y1:
                d = d0 + (d1 - d0) * (y - y0) / (y1 - y0)
        if abs(y - 1.0) > 0.03:
            fur(p, (0.003 * math.sin(i), y, d - 0.012), 0.03, rnd, 0.7)
    for i in range(38):
        q = i * math.tau / 38
        fur(p, (0.105 * math.cos(q), 1.475 - 0.012 * math.sin(q), 0.098 * math.sin(q) - 0.01), 0.032, rnd)
    n = 60
    for i in range(n):
        q, w = i * math.tau / n, (i + 1) * math.tau / n
        f = lambda a: (0.233 * math.cos(a), 1.0, (0.252 if math.sin(a) > 0 else 0.156) * math.sin(a) - 0.012)
        a, b = kit.Vector(f(q)), kit.Vector(f(w))
        m, dv = (a + b) / 2, b - a
        p.box("belt", m, (dv.length + 0.004, 0.055, 0.008), 0.001, [("Y", -math.degrees(math.atan2(dv.z, dv.x)))], 1)
    p.box("brass", (0, 1.0, 0.247), (0.085, 0.075, 0.012), 0.004)
    p.box("belt", (0, 1.0, 0.250), (0.055, 0.046, 0.011), 0.002)
    p.build(60)
    kit.export(OUT / "santa_coat.glb")


def main():
    carbine()
    hands()
    ordnance()
    ears()
    santa()


main()
