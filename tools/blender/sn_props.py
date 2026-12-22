"""Furniture for the Pike house. Each function adds shapes to a Part in local space, front at +Z."""
import math
import random


def rug(p, w, h, d):
    p.box("rug", (0, h / 2, 0), (w, h, d), 0.006)
    p.box("rug_border", (0, h / 2 - 0.002, 0), (w + 0.12, h, d + 0.12), 0.006)


def runner(p, w, h, d):
    rug(p, w, h, d)


def sofa(p, w, h, d):
    for x in (-w / 2 + 0.09, w / 2 - 0.09):
        for z in (-d / 2 + 0.09, d / 2 - 0.09):
            p.cyl("walnut", (x, 0, z), (x, 0.13, z), 0.02, 0.032, 12)
    p.box("leather_brown", (0, 0.23, 0), (w - 0.06, 0.22, d - 0.08), 0.04, seg=3)
    for i in (-1, 1):
        p.cushion("leather_brown", (i * (w / 4 - 0.1), 0.41, 0.08), (w / 2 - 0.19, 0.19, d - 0.3), 0.12, wrinkle=0.003)
        p.cushion("leather_brown", (i * (w / 4 - 0.1), 0.66, -d / 2 + 0.24), (w / 2 - 0.19, 0.46, 0.2), 0.16,
                  [("X", -12)], 0.003)
        p.box("leather_brown", (i * (w / 2 - 0.11), 0.36, 0.0), (0.2, 0.5, d - 0.06), 0.07, seg=4)
        p.cyl("leather_brown", (i * (w / 2 - 0.11), 0.6, -d / 2 + 0.05), (i * (w / 2 - 0.11), 0.6, d / 2 - 0.02), 0.105, seg=20)
    p.box("leather_brown", (0, 0.5, -d / 2 + 0.09), (w - 0.1, h - 0.14, 0.16), 0.06, [("X", -6)], 3)
    p.cushion("wool_red", (w / 2 - 0.42, 0.62, 0.02), (0.42, 0.4, 0.15), 0.4, [("X", -28), ("Z", 9)])


def armchair(p, w, h, d):
    p.box("leather_brown", (0, 0.24, 0), (w - 0.1, 0.24, d - 0.1), 0.05, seg=3)
    p.cushion("leather_brown", (0, 0.43, 0.06), (w - 0.34, 0.2, d - 0.25), 0.15, wrinkle=0.003)
    p.box("leather_brown", (0, 0.62, -d / 2 + 0.12), (w - 0.12, h - 0.25, 0.18), 0.08, [("X", -9)], 4)
    for i in (-1, 1):
        p.box("leather_brown", (i * (w / 2 - 0.1), 0.38, 0.02), (0.18, 0.5, d - 0.12), 0.08, seg=4)
        for z in (-d / 2 + 0.1, d / 2 - 0.1):
            p.cyl("walnut", (i * (w / 2 - 0.1), 0, z), (i * (w / 2 - 0.1), 0.14, z), 0.02, 0.03, 12)


def legs(p, mat, w, h, d, r=0.03, inset=0.05):
    for x in (-w / 2 + inset, w / 2 - inset):
        for z in (-d / 2 + inset, d / 2 - inset):
            p.lathe(mat, (x, 0, z), [(r * 0.55, 0), (r * 0.75, 0.05), (r * 0.6, h * 0.3), (r * 1.1, h * 0.62),
                                     (r * 0.8, h * 0.68), (r * 1.25, h * 0.75), (r * 1.25, h)], 14)


def coffee_table(p, w, h, d):
    legs(p, "walnut", w, h - 0.05, d)
    p.box("walnut", (0, h - 0.02, 0), (w, 0.04, d), 0.012)
    p.box("walnut", (0, h - 0.08, 0), (w - 0.12, 0.08, d - 0.12), 0.006)
    p.box("walnut", (0, 0.12, 0), (w - 0.1, 0.022, d - 0.1), 0.005)
    mug(p, 0.25, h, 0.08)
    mug(p, -0.3, h, -0.12)
    p.box("paper", (0.0, h + 0.004, 0.02), (0.21, 0.006, 0.297), 0, [("Y", 24)])
    p.box("paper", (-0.08, h + 0.009, 0.0), (0.21, 0.005, 0.297), 0, [("Y", -8)])


def mug(p, x, y, z):
    p.lathe("ceramic", (x, y, z), [(0.0, 0.0), (0.036, 0.0), (0.04, 0.01), (0.04, 0.095), (0.036, 0.095),
                                   (0.035, 0.02), (0.0, 0.018)], 24)
    for i in range(7):
        a = -1.3 + i * 0.37
        b = a + 0.37
        q = lambda t: (x + 0.04 + 0.026 * math.cos(t), y + 0.05 + 0.03 * math.sin(t), z)
        p.cyl("ceramic", q(a), q(b), 0.005, seg=8)


def side_table(p, w, h, d):
    legs(p, "walnut", w, h - 0.04, d, 0.022)
    p.box("walnut", (0, h - 0.015, 0), (w, 0.03, d), 0.01)
    lantern(p, 0, h, 0)


def lantern(p, x, y, z):
    p.lathe("gear_black", (x, y, z), [(0, 0), (0.075, 0), (0.078, 0.012), (0.072, 0.045), (0.05, 0.055)], 24)
    p.lathe("lamp_glow", (x, y + 0.05, z), [(0.05, 0), (0.054, 0.02), (0.054, 0.12), (0.048, 0.135)], 24)
    p.lathe("gear_black", (x, y + 0.18, z), [(0.05, 0), (0.066, 0.006), (0.06, 0.04), (0.02, 0.06), (0, 0.06)], 24)
    for i in range(4):
        a = i * math.pi / 2
        c, s = 0.064 * math.cos(a), 0.064 * math.sin(a)
        p.cyl("gear_black", (x + c, y + 0.03, z + s), (x + c, y + 0.2, z + s), 0.004, seg=8)


def bookcase(p, w, h, d):
    r = random.Random(int(w * 100 + p.place.translation.x * 91))
    t = 0.028
    for x in (-w / 2 + t / 2, w / 2 - t / 2):
        p.box("walnut", (x, h / 2, 0), (t, h, d), 0.004)
    p.box("walnut", (0, h / 2, -d / 2 + 0.008), (w - t, h, 0.014))
    p.box("walnut", (0, h - 0.02, 0.01), (w + 0.05, 0.05, d + 0.03), 0.012)
    p.box("walnut", (0, 0.05, 0), (w, 0.1, d), 0.006)
    n = 5
    for i in range(n):
        y = 0.1 + i * (h - 0.16) / n
        p.box("walnut", (0, y, 0.005), (w - t, 0.022, d - 0.02), 0.003)
        x = -w / 2 + t + 0.01
        while x < w / 2 - t - 0.05:
            if r.random() < 0.13:
                x += r.uniform(0.08, 0.24)
                continue
            bw, bh = r.uniform(0.018, 0.05), r.uniform(0.18, 0.29)
            bd = r.uniform(0.15, 0.21)
            lean = 0 if r.random() < 0.88 else r.uniform(-9, -4)
            p.box(r.choice(["book_a", "book_b", "book_c", "book_d"]),
                  (x + bw / 2, y + 0.011 + bh / 2, d / 2 - 0.05 - bd / 2 + r.uniform(-0.012, 0.012)),
                  (bw, bh, bd), 0.003, [("Z", lean)], 1)
            x += bw + 0.0015 + (0.02 if lean else 0)


def mantel(p, w, h, d):
    for i in (-1, 1):
        p.box("trim", (i * (w / 2 - 0.12), 0.6, 0), (0.24, 1.2, 0.16), 0.01)
        p.box("trim", (i * (w / 2 - 0.12), 0.07, 0.01), (0.28, 0.14, 0.2), 0.012)
        p.box("trim", (i * (w / 2 - 0.12), 0.62, 0.085), (0.13, 0.78, 0.02), 0.006)
        p.box("trim", (i * (w / 2 - 0.12), 1.18, 0.02), (0.28, 0.07, 0.22), 0.015)
    p.box("trim", (0, 1.34, 0), (w, 0.2, 0.16), 0.008)
    p.box("trim", (0, 1.43, 0.03), (w + 0.1, 0.035, 0.26), 0.012)
    p.box("trim", (0, 1.475, 0.05), (w + 0.2, 0.05, 0.34), 0.014)
    # Keep stockings against the pilasters, outside the flue and the exit view.
    for side in (-1, 1):
        x, z = side * (w / 2 - 0.11), 0.16
        p.cyl("brass", (x, 1.40, 0.08), (x, 1.40, z), 0.014, seg=8)
        p.cushion("wool_red", (x, 1.24, z), (0.13, 0.30, 0.045), 0.1)
        p.cushion("wool_red", (x + side * 0.05, 1.11, z + 0.012), (0.22, 0.105, 0.05), 0.35, [("Z", side * 14)])
        p.cushion("wool_white", (x, 1.37, z), (0.155, 0.09, 0.062), 0.2)
    for i in range(26):
        x = -w / 2 + (i + 0.5) * w / 26
        y = 1.52 + 0.02 * math.sin(i * 2.1)
        for k in range(4):
            a = i * 1.7 + k * 1.57
            sprig(p, (x, y, 0.13), (math.cos(a) * 0.16, 0.05 + 0.03 * math.sin(a * 3), math.sin(a) * 0.09))
        if i % 4 == 1:
            p.ball("ornament_red", (x, y + 0.03, 0.17), 0.022, 14)
    for x in (-0.72, 0.7):
        p.lathe("brass", (x, 1.5, 0.05), [(0, 0), (0.05, 0), (0.045, 0.015), (0.012, 0.03), (0.011, 0.12), (0.03, 0.135), (0.0, 0.135)], 18)
        p.cyl("wax", (x, 1.63, 0.05), (x, 1.80, 0.05), 0.011, 0.01, 12)


def sprig(p, base, d):
    """A crossed pair of needle cards."""
    bx, by, bz = base
    dx, dy, dz = d
    n = math.sqrt(dx * dx + dy * dy + dz * dz)
    for ux, uy, uz in ((-dz / n, 0, dx / n), (dx * dy / n / n, -(dx * dx + dz * dz) / n / n, dz * dy / n / n)):
        k = n * 0.36
        p.quad("needles", [(bx - ux * k, by - uy * k, bz - uz * k), (bx + ux * k, by + uy * k, bz + uz * k),
                           (bx + dx + ux * k, by + dy + uy * k, bz + dz + uz * k),
                           (bx + dx - ux * k, by + dy - uy * k, bz + dz - uz * k)],
               [(0, 0), (1, 0), (1, 1), (0, 1)])


def tree(p, w, h, d):
    r = random.Random(24)
    p.cyl("bark", (0, 0.1, 0), (0, h - 0.1, 0), 0.045, 0.012, 12)
    p.lathe("fabric_red", (0, 0.0, 0), [(0.55, 0.0), (0.42, 0.045), (0.2, 0.12), (0.05, 0.16)], 32)
    rows = 17
    for i in range(rows):
        f = i / (rows - 1)
        y = 0.32 + f * (h - 0.5)
        reach = (w / 2) * (1 - f) ** 0.85 + 0.08
        n = max(5, int(17 * (1 - f) + 4))
        for k in range(n):
            a = k * math.tau / n + i * 0.7 + r.uniform(-0.13, 0.13)
            L = reach * r.uniform(0.82, 1.06)
            dx, dz = math.cos(a), math.sin(a)
            p.cyl("bark", (0, y + 0.05, 0), (dx * L * 0.85, y - 0.04 * L, dz * L * 0.85), 0.007, 0.003, 5, False)
            steps = max(2, int(L / 0.12))
            for s in range(steps):
                t = (s + 0.35) / steps
                sx, sz = dx * L * t, dz * L * t
                sy = y + 0.05 - 0.13 * t * L
                for side in (-1, 0, 1):
                    b = a + side * 0.72
                    q = 0.21 * (1.1 - 0.35 * t)
                    sprig(p, (sx, sy, sz), (math.cos(b) * q, r.uniform(-0.03, 0.045), math.sin(b) * q))
            if r.random() < 0.34:
                p.ball(r.choice(["ornament_red", "ornament_gold", "ornament_silver"]),
                       (dx * L * 0.97, y - 0.13 * L - 0.02, dz * L * 0.97), r.uniform(0.028, 0.04), 18)
            if r.random() < 0.6:
                p.ball("tree_bulb", (dx * L * 0.88, y + 0.02 - 0.1 * L, dz * L * 0.88), 0.008, 8)
    for k in range(5):
        a = k * math.tau / 5 + math.pi / 2
        p.cyl("brass", (0, h - 0.06, 0), (0.09 * math.cos(a), h - 0.06 + 0.09 * math.sin(a), 0), 0.02, 0.001, 6)


def gifts(p, w, h, d):
    for x, z, s, a, m, rb in ((-0.22, 0.05, (0.34, 0.24, 0.3), 12, "wrap_red", "ribbon_gold"),
                              (0.2, -0.05, (0.28, 0.34, 0.26), -21, "wrap_green", "ribbon_red"),
                              (0.12, 0.26, (0.4, 0.1, 0.26), 34, "wrap_cream", "ribbon_red"),
                              (-0.2, 0.04, (0.2, 0.13, 0.17), -9, "wrap_green", "ribbon_gold")):
        y = 0.24 if m == "wrap_green" and x < 0 else 0
        g = [("Y", a)]
        p.box(m, (x, y + s[1] / 2, z), s, 0.006, g)
        p.box(rb, (x, y + s[1] / 2, z), (0.028, s[1] + 0.006, s[2] + 0.006), 0, g)
        p.box(rb, (x, y + s[1] / 2, z), (s[0] + 0.006, s[1] + 0.006, 0.028), 0, g)
        for q in (-32, 32):
            p.cushion(rb, (x + math.sin(math.radians(q)) * 0.05, y + s[1] + 0.03, z), (0.09, 0.045, 0.03), 0.5, [("Z", -q)])


def cabinet(p, w, h, d, doors, drawers, top="walnut", body="walnut", knob="brass"):
    p.box(body, (0, h / 2 + 0.03, 0), (w - 0.02, h - 0.1, d - 0.03), 0.005)
    p.box("gear_black", (0, 0.04, -0.02), (w - 0.08, 0.08, d - 0.12))
    p.box(top, (0, h - 0.018, 0.005), (w + 0.03, 0.036, d + 0.02), 0.01)
    dh = 0.17 if drawers else 0
    for i in range(doors):
        x = -w / 2 + (i + 0.5) * w / doors
        cw, y0, y1 = w / doors - 0.018, 0.1, h - 0.05 - dh
        z = d / 2 - 0.006
        p.box(body, (x, (y0 + y1) / 2, z), (cw, y1 - y0 - 0.01, 0.02), 0.004)
        for s in (-1, 1):
            p.box(body, (x + s * (cw / 2 - 0.03), (y0 + y1) / 2, z + 0.014), (0.06, y1 - y0 - 0.01, 0.014), 0.004)
            p.box(body, (x, (y0 + y1) / 2 + s * ((y1 - y0) / 2 - 0.035), z + 0.014), (cw - 0.12, 0.06, 0.014), 0.004)
        side = 1 if i % 2 == 0 else -1
        p.ball(knob, (x + side * (cw / 2 - 0.03), y1 - 0.12, z + 0.035), 0.013, 12)
        if drawers:
            p.box(body, (x, h - 0.045 - dh / 2, z + 0.004), (cw, dh - 0.02, 0.026), 0.006)
            p.ball(knob, (x, h - 0.045 - dh / 2, z + 0.03), 0.013, 12)


def console(p, w, h, d):
    legs(p, "walnut", w, h - 0.05, d, 0.025)
    p.box("walnut", (0, h - 0.09, 0), (w - 0.06, 0.12, d - 0.06), 0.006)
    p.box("walnut", (0, h - 0.015, 0), (w, 0.03, d), 0.01)
    lantern(p, 0.0 if p.place.translation.y > 1 else 0.3, h, 0) if p.place.translation.y > 1 else mug(p, 0.3, h, 0)
    p.box("brass", (-0.25, h + 0.1, -0.05), (0.17, 0.22, 0.012), 0.004, [("X", -12)])
    p.box("paper", (-0.25, h + 0.1, -0.043), (0.14, 0.19, 0.006), 0, [("X", -12)])


def coat_rack(p, w, h, d):
    p.cyl("walnut", (0, 0.04, 0), (0, h, 0), 0.022, 0.018, 14)
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        c, s = math.cos(a), math.sin(a)
        p.cyl("walnut", (0, 0.14, 0), (c * 0.24, 0.015, s * 0.24), 0.014, 0.018, 10)
        p.cyl("brass", (0, h - 0.1, 0), (c * 0.13, h - 0.02, s * 0.13), 0.007, 0.007, 8)
    p.cushion("wool_grey", (0.1, 1.2, 0.06), (0.3, 0.95, 0.2), 0.16, wrinkle=0.012)
    p.cushion("wool_grey", (-0.1, 1.25, -0.05), (0.26, 0.85, 0.2), 0.16, wrinkle=0.012)


def dining_table(p, w, h, d):
    legs(p, "walnut", w, h - 0.06, d, 0.045, 0.09)
    p.box("walnut", (0, h - 0.1, 0), (w - 0.18, 0.09, d - 0.18), 0.006)
    p.box("walnut", (0, h - 0.022, 0), (w, 0.044, d), 0.014)
    for x, z in ((-0.7, 0.33), (-0.7, -0.33), (0.1, 0.33), (0.1, -0.33)):
        p.lathe("ceramic", (x, h, z), [(0, 0.004), (0.07, 0.004), (0.125, 0.018), (0.128, 0.022), (0.07, 0.009), (0, 0.009)], 32)
    mug(p, 0.6, h, 0.1)
    p.box("gear_black", (0.75, h + 0.02, -0.15), (0.2, 0.04, 0.12), 0.008, [("Y", 20)])


def chair(p, w, h, d):
    s = 0.46
    for x in (-w / 2 + 0.03, w / 2 - 0.03):
        p.cyl("walnut", (x, 0, d / 2 - 0.04), (x, s, d / 2 - 0.05), 0.014, 0.02, 12)
        p.cyl("walnut", (x, 0, -d / 2 + 0.01), (x, s, -d / 2 + 0.05), 0.014, 0.019, 12)
        p.cyl("walnut", (x, s, -d / 2 + 0.05), (x * 0.94, h, -d / 2 - 0.03), 0.019, 0.013, 12)
        p.cyl("walnut", (x, 0.2, -d / 2 + 0.03), (x, 0.2, d / 2 - 0.045), 0.009, seg=8)
    p.box("walnut", (0, s, 0.0), (w, 0.035, d - 0.05), 0.012)
    for y in (0.62, 0.74, 0.88):
        p.box("walnut", (0, y, -d / 2 + 0.03 - (y - s) * 0.16), (w - 0.07, 0.06, 0.016), 0.006, [("X", 9)])


def sideboard(p, w, h, d):
    cabinet(p, w, h, d, 4, True)
    for x in (-0.5, 0.45):
        p.lathe("brass", (x, h, 0), [(0, 0), (0.06, 0), (0.05, 0.02), (0.014, 0.035), (0.012, 0.2), (0.036, 0.22), (0, 0.22)], 18)
        p.cyl("wax", (x, h + 0.21, 0), (x, h + 0.4, 0), 0.012, 0.011, 12)


def counter(p, w, h, d):
    cabinet(p, w, h, d, max(2, round(w / 0.6)), True, "stone", "cab_paint", "steel")
    if w > 2.6:
        p.box("steel", (0, h + 0.001, 0.02), (0.72, 0.012, 0.44), 0.004)
        p.box("gear_black", (0, h + 0.002, 0.02), (0.64, 0.014, 0.36), 0.03)
        p.cyl("steel", (0, h, -0.2), (0, h + 0.28, -0.2), 0.013, seg=14)
        p.cyl("steel", (0, h + 0.28, -0.2), (0, h + 0.24, 0.0), 0.011, seg=14)
        for x in (0.75, 0.86, 0.99):
            p.lathe("ceramic", (x, h, -0.12), [(0, 0), (0.045, 0), (0.05, 0.14), (0.035, 0.16), (0, 0.16)], 20)
    else:
        p.box("gear_black", (0.1, h + 0.005, 0.0), (0.6, 0.012, 0.52), 0.004)
        for x in (-0.03, 0.25):
            for z in (-0.12, 0.13):
                p.lathe("steel", (x, h + 0.012, z), [(0.03, 0), (0.09, 0.004), (0.092, 0.01), (0.03, 0.006)], 20)


def fridge(p, w, h, d):
    p.box("enamel", (0, h / 2 + 0.02, -0.03), (w, h - 0.04, d - 0.08), 0.03, seg=4)
    p.box("enamel", (0, 0.55, d / 2 - 0.05), (w, 0.96, 0.07), 0.025, seg=4)
    p.box("enamel", (0, 1.44, d / 2 - 0.05), (w, 0.76, 0.07), 0.025, seg=4)
    for y, l in ((0.82, 0.3), (1.28, 0.3)):
        p.cyl("steel", (-w / 2 + 0.07, y - l / 2, d / 2 + 0.03), (-w / 2 + 0.07, y + l / 2, d / 2 + 0.03), 0.011, seg=12)
    p.box("paper", (0.12, 1.45, d / 2 - 0.012), (0.2, 0.27, 0.004), 0, [("Z", 4)])


def island(p, w, h, d):
    cabinet(p, w, h, d, 3, True, "stone", "cab_paint", "steel")
    lantern(p, 0, h, 0)
    p.box("gear_black", (-0.5, h + 0.06, 0.1), (0.3, 0.12, 0.2), 0.02)
    mug(p, 0.4, h, 0.15)


def desk(p, w, h, d):
    for i in (-1, 1):
        p.box("walnut", (i * (w / 2 - 0.2), h / 2 - 0.02, 0), (0.36, h - 0.06, d - 0.06), 0.006)
        for k in range(3):
            y = 0.14 + k * 0.215
            p.box("walnut", (i * (w / 2 - 0.2), y + 0.06, d / 2 - 0.02), (0.32, 0.19, 0.02), 0.006)
            p.ball("brass", (i * (w / 2 - 0.2), y + 0.06, d / 2), 0.013, 10)
    p.box("walnut", (0, h - 0.018, 0), (w, 0.036, d), 0.01)
    p.box("walnut", (0, h - 0.4, -d / 2 + 0.05), (w - 0.7, 0.6, 0.02))
    if p.place.translation.y < 1:
        p.box("gear_black", (0, h + 0.01, 0.02), (0.36, 0.018, 0.25), 0.004)
        p.box("gear_black", (0, h + 0.13, -0.13), (0.36, 0.24, 0.01), 0.003, [("X", -14)])
        p.box("screen_glow", (0, h + 0.132, -0.123), (0.33, 0.2, 0.002), 0, [("X", -14)])
    for k in range(5):
        p.box("paper", (-0.5 + k * 0.02, h + 0.004 + k * 0.004, 0.05), (0.21, 0.004, 0.297), 0, [("Y", k * 13 - 20)])


def crate(p, w, h, d):
    p.box("case_green", (0, h / 2, 0), (w, h, d), 0.014)
    for y in (0.1, 0.5, 0.9):
        p.box("case_green", (0, h * y, 0), (w + 0.02, 0.05, d + 0.02), 0.008)
    for x in (-w * 0.3, w * 0.3):
        p.box("steel", (x, h * 0.72, d / 2 + 0.014), (0.05, 0.09, 0.02), 0.004)
    p.cyl("gear_black", (-0.08, h * 0.5, d / 2 + 0.03), (0.08, h * 0.5, d / 2 + 0.03), 0.01, seg=10)


def cot(p, w, h, d):
    for z in (-d / 2 + 0.02, d / 2 - 0.02):
        p.cyl("steel", (-w / 2, 0.38, z), (w / 2, 0.38, z), 0.014, seg=12)
    for x in (-w * 0.4, 0, w * 0.4):
        p.cyl("steel", (x - 0.1, 0, -d / 2 + 0.03), (x + 0.1, 0.38, d / 2 - 0.03), 0.01, seg=10)
        p.cyl("steel", (x + 0.1, 0, d / 2 - 0.03), (x - 0.1, 0.38, -d / 2 + 0.03), 0.01, seg=10)
    p.box("canvas_green", (0, 0.385, 0), (w - 0.03, 0.02, d - 0.02), 0.008)
    p.cushion("canvas_green", (0.1, 0.43, 0), (w - 0.5, 0.1, d - 0.12), 0.1, wrinkle=0.012)
    p.cushion("wool_grey", (-w / 2 + 0.22, 0.45, 0), (0.3, 0.12, 0.5), 0.35)


def bed(p, w, h, d):
    p.box("walnut", (0, h / 2, -d / 2 + 0.03), (w, h, 0.05), 0.012)
    p.box("walnut", (0, h - 0.01, -d / 2 + 0.03), (w + 0.06, 0.05, 0.08), 0.014)
    p.box("walnut", (0, 0.3, d / 2 - 0.03), (w, 0.56, 0.05), 0.012)
    for i in (-1, 1):
        p.box("walnut", (i * (w / 2 - 0.02), 0.26, 0), (0.035, 0.2, d - 0.08), 0.008)
    p.box("linen", (0, 0.42, 0), (w - 0.08, 0.22, d - 0.14), 0.06, seg=4)
    p.cushion("quilt", (0, 0.5, 0.2), (w + 0.04, 0.2, d - 0.55), 0.06, wrinkle=0.014)
    p.cushion("linen", (0, 0.575, -d / 2 + 0.62), (w - 0.02, 0.09, 0.32), 0.1, wrinkle=0.01)
    n = 2 if w > 1.3 else 1
    for i in range(n):
        x = (i - (n - 1) / 2) * 0.78
        p.cushion("linen", (x, 0.6, -d / 2 + 0.29), (0.68, 0.17, 0.42), 0.38, [("X", 14), ("Y", 4 - 8 * i)], 0.006)


def nightstand(p, w, h, d):
    cabinet(p, w, h, d, 1, True)
    p.lathe("ceramic", (0, h, 0), [(0, 0), (0.05, 0), (0.07, 0.07), (0.05, 0.16), (0.012, 0.19), (0.01, 0.27)], 24)
    p.lathe("linen", (0, h + 0.22, 0), [(0.13, 0), (0.085, 0.17)], 28)


def dresser(p, w, h, d):
    p.box("walnut", (0, h / 2, 0), (w, h - 0.06, d - 0.03), 0.008)
    p.box("walnut", (0, h - 0.018, 0.005), (w + 0.04, 0.036, d + 0.02), 0.01)
    for r in range(4):
        for c in (-1, 1):
            y = 0.14 + r * 0.205
            p.box("walnut", (c * w / 4, y + 0.045, d / 2 - 0.01), (w / 2 - 0.03, 0.185, 0.022), 0.007)
            for s in (-1, 1):
                p.ball("brass", (c * w / 4 + s * 0.16, y + 0.045, d / 2 + 0.014), 0.013, 10)


def wardrobe(p, w, h, d):
    cabinet(p, w, h, d, 2, False)
    p.box("walnut", (0, h + 0.03, 0.01), (w + 0.09, 0.07, d + 0.05), 0.02)


def toy_chest(p, w, h, d):
    p.box("cab_paint", (0, h / 2, 0), (w, h - 0.04, d), 0.01)
    p.box("cab_paint", (0, h - 0.02, 0.01), (w + 0.04, 0.04, d + 0.03), 0.012)
    for x, c in ((-0.25, "ornament_red"), (0.05, "wrap_green"), (0.28, "wrap_cream")):
        p.box(c, (x, h + 0.055, 0.0), (0.11, 0.11, 0.11), 0.008, [("Y", x * 90)])


def moving_boxes(p, w, h, d):
    for x, y, z, s, a in ((0, 0.25, 0, (0.75, 0.5, 0.6), 4), (-0.08, 0.7, 0.03, (0.55, 0.38, 0.45), -9)):
        p.box("cardboard", (x, y, z), s, 0.006, [("Y", a)], 1)
        p.box("tape", (x, y, z), (0.05, s[1] + 0.003, s[2] + 0.003), 0, [("Y", a)])
