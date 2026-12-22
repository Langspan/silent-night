"""Builds the Pike house, its doors and windows from data/plan.json.

Usage: blender -b -P tools/blender/build_house.py
"""
import json
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sn_kit as kit  # noqa: E402
import sn_props as props  # noqa: E402

ROOT = HERE.parents[1]
PLAN = json.loads((ROOT / "data" / "plan.json").read_text())
OUT = ROOT / "assets" / "models"
WH, EXT, INT = PLAN["wall_height"], PLAN["ext_thickness"], PLAN["int_thickness"]
ST = PLAN["stairs"]
EAVE, RIDGE = 5.95, 8.1


def room_at(level, x, z):
    for r in PLAN["rooms"]:
        x0, z0, x1, z1 = r["rect"]
        if r["level"] == level and x0 < x < x1 and z0 < z < z1:
            return r
    return None


def split(rects, hole):
    out = []
    hx0, hz0, hx1, hz1 = hole
    for x0, z0, x1, z1 in rects:
        if hx1 <= x0 or hx0 >= x1 or hz1 <= z0 or hz0 >= z1:
            out.append((x0, z0, x1, z1))
            continue
        if hz0 > z0: out.append((x0, z0, x1, hz0))
        if hz1 < z1: out.append((x0, hz1, x1, z1))
        a, b = max(z0, hz0), min(z1, hz1)
        if hx0 > x0: out.append((x0, a, hx0, b))
        if hx1 < x1: out.append((hx1, a, x1, b))
    return out


def openings(w):
    return sorted((o for o in PLAN["openings"] if o["level"] == w["level"] and o["axis"] == w["axis"]
                   and abs(o["at"] - w["at"]) < 0.01 and w["from"] < o["center"] < w["to"]),
                  key=lambda o: o["center"])


def wall(w):
    lvl, base = w["level"], PLAN["levels"][w["level"]]
    t = EXT if w["ext"] else INT
    along = w["axis"] == "x"
    p = kit.Part("Wall_%d_%s_%s_%s" % (lvl, w["axis"], str(w["at"]).replace(".", "p"), str(w["from"]).replace(".", "p")))
    ops = openings(w)
    ext = t / 2 if along and w["ext"] else 0
    cuts = {w["from"] - ext, w["to"] + ext}
    for q in PLAN["walls"]:
        if q["level"] == lvl and q["axis"] != w["axis"] and w["from"] < q["at"] < w["to"]:
            cuts.add(q["at"])
    for o in ops:
        cuts |= {o["center"] - o["width"] / 2, o["center"] + o["width"] / 2}
    cuts = sorted(cuts)

    def face(f):
        n = f.normal
        s = n.z if along else n.x
        if abs(s) < 0.5:
            return "trim" if abs(n.y) < 0.5 else "plaster"
        c = f.calc_center_median()
        side = 0.3 if s > 0 else -0.3
        r = room_at(lvl, c.x, w["at"] + side) if along else room_at(lvl, w["at"] + side, c.z)
        return r["wall"] if r else "siding"

    def piece(a, b, y0, y1):
        if b - a < 0.001 or y1 - y0 < 0.001:
            return
        m, l = (a + b) / 2, b - a
        c = (m, (y0 + y1) / 2, w["at"]) if along else (w["at"], (y0 + y1) / 2, m)
        p.box("plaster", c, (l, y1 - y0, t) if along else (t, y1 - y0, l), pick=face)

    lo_ext = base - (0.35 if lvl == 0 else 0)
    for a, b in zip(cuts, cuts[1:]):
        m = (a + b) / 2
        hit = next((o for o in ops if abs(m - o["center"]) < o["width"] / 2), None)
        if hit is None:
            piece(a, b, base, base + WH)
        else:
            piece(a, b, base, base + hit["sill"])
            piece(a, b, base + hit["top"], base + WH)
        for side in (-1, 1):
            q = (m, w["at"] + side * 0.3) if along else (w["at"] + side * 0.3, m)
            r = room_at(lvl, *q)
            if r is None:
                continue
            off = w["at"] + side * (t / 2 + 0.008)
            def strip(mat, y, h, d):
                o2 = off + side * (d / 2 - 0.008)
                c = (m, y, o2) if along else (o2, y, m)
                p.box(mat, c, (b - a, h, d) if along else (d, h, b - a), 0.004)
            if hit is None or hit["sill"] > 0.3:
                strip("trim", base + 0.075, 0.15, 0.018)
                strip("trim", base + 0.155, 0.02, 0.026)
            strip("trim", base + WH - 0.05, 0.1, 0.045)
            if r["wall"] == "panel" and hit is None:
                strip("trim", base + 1.0, 0.045, 0.026)
    if w["ext"]:
        m, l = (w["from"] + w["to"]) / 2, w["to"] - w["from"] + (t if along else 0)
        for y0, y1 in ((lo_ext, base), (base + WH, base + WH + 0.3)):
            if y1 - y0 > 0.01:
                c = (m, (y0 + y1) / 2, w["at"]) if along else (w["at"], (y0 + y1) / 2, m)
                p.box("brick" if y0 < 0 else "siding", c, (l, y1 - y0, t) if along else (t, y1 - y0, l))
    for o in ops:
        casing(p, o, base, t, along, w)
    p.build()


def casing(p, o, base, t, along, w):
    if o["id"] == "hearth":
        return
    h0, h1, hw = base + o["sill"], base + o["top"], o["width"] / 2
    for side in (-1, 1):
        off = w["at"] + side * (t / 2 + 0.012)
        def bar(u, y, lu, ly, d=0.03):
            c = (u, y, off) if along else (off, y, u)
            p.box("trim", c, (lu, ly, d) if along else (d, ly, lu), 0.006)
        for s in (-1, 1):
            bar(o["center"] + s * (hw + 0.045), (h0 + h1) / 2, 0.1, h1 - h0)
        bar(o["center"], h1 + 0.05, o["width"] + 0.24, 0.11, 0.038)
        if o["kind"] == "window":
            bar(o["center"], h0 - 0.02, o["width"] + 0.26, 0.04, 0.11)
            bar(o["center"], h0 - 0.08, o["width"] + 0.16, 0.08)
            if side == 1 and w["at"] > 5 or side == -1 and w["at"] < 5:
                c = (o["center"], h0 + 0.02, off + side * 0.02) if along else (off + side * 0.02, h0 + 0.02, o["center"])
                p.box("snow", c, (o["width"] + 0.2, 0.05, 0.12) if along else (0.12, 0.05, o["width"] + 0.2), 0.024, seg=3)


def floors():
    hole = (ST["x0"] - 0.07, ST["z_top"], ST["x1"], ST["z_bottom"])
    for r in PLAN["rooms"]:
        y = PLAN["levels"][r["level"]]
        rects = [tuple(r["rect"])]
        if r["id"] == "landing":
            rects = split(rects, hole)
        p = kit.Part("Floor_" + r["id"])
        for x0, z0, x1, z1 in rects:
            pick = lambda f, m=r["floor"]: m if f.normal.y > 0.5 else "plaster"
            p.box("plaster", ((x0 + x1) / 2, y - 0.15, (z0 + z1) / 2), (x1 - x0, 0.3, z1 - z0), pick=pick)
        p.build()
    p = kit.Part("Ceiling_top")
    p.box("plaster", (7, 5.75, 5), (14, 0.1, 10))
    p.build()
    p = kit.Part("Beams")
    for x in (1.2, 2.8, 4.4):
        p.box("walnut", (x, 2.6, 7), (0.16, 0.2, 5.86), 0.014)
    p.build()


def stairs():
    p = kit.Part("Stairs")
    n, dz = ST["steps"], (ST["z_bottom"] - ST["z_top"]) / ST["steps"]
    cx, w = (ST["x0"] + ST["x1"]) / 2, ST["x1"] - ST["x0"]
    for i in range(n):
        y, z = (i + 1) * ST["rise"] / n, ST["z_bottom"] - (i + 0.5) * dz
        p.box("oak", (cx, y - 0.018, z + 0.012), (w, 0.036, dz + 0.03), 0.01)
        p.box("trim", (cx, y / 2 - 0.02, z + dz / 2 - 0.01), (w - 0.02, y - 0.03, 0.02))
        p.box("trim", (ST["x1"] - 0.02, y / 2 - 0.02, z), (0.03, y - 0.03, dz))
        p.box("runner", (cx, y + 0.003, z + 0.012), (w * 0.62, 0.008, dz + 0.034), 0.003)
        p.box("runner", (cx, y - ST["rise"] / n / 2, z + dz / 2 + 0.004), (w * 0.62, ST["rise"] / n, 0.01))
        for k in (-0.25, 0.25):
            zz = z + k * dz
            p.lathe("trim", (ST["x1"] - 0.045, y, zz), [(0.016, 0), (0.016, 0.12), (0.01, 0.16), (0.017, 0.4), (0.009, 0.62), (0.014, 0.8), (0.014, 0.92)], 10)
    a = (ST["x1"] - 0.045, 1.1, ST["z_bottom"] - 0.1)
    b = (ST["x1"] - 0.045, 3.98, ST["z_top"] + 0.1)
    p.cyl("walnut", a, b, 0.032, seg=14)
    newels = [(ST["x1"] - 0.045, 0, ST["z_bottom"] + 0.02), (ST["x1"] - 0.02, 3, ST["z_top"] + 0.02),
              (ST["x1"] - 0.02, 3, ST["z_bottom"]), (ST["x0"] + 0.05, 3, ST["z_bottom"])]
    for x, y, z in newels:
        p.box("walnut", (x, y + 0.56, z), (0.1, 1.12, 0.1), 0.008)
        p.ball("walnut", (x, y + 1.17, z), 0.055, 18)
    for (x0, z0), (x1, z1) in (((ST["x1"] - 0.02, ST["z_top"]), (ST["x1"] - 0.02, ST["z_bottom"])),
                              ((ST["x0"], ST["z_bottom"]), (ST["x1"], ST["z_bottom"]))):
        p.cyl("walnut", (x0, 4.0, z0), (x1, 4.0, z1), 0.032, seg=14)
        m = int(math.hypot(x1 - x0, z1 - z0) / 0.125)
        for i in range(1, m):
            f = i / m
            p.lathe("trim", (x0 + (x1 - x0) * f, 3, z0 + (z1 - z0) * f), [(0.016, 0), (0.016, 0.12), (0.01, 0.16), (0.017, 0.42), (0.009, 0.66), (0.014, 0.85), (0.014, 1.0)], 10)
    p.build()


def fireplace():
    c = PLAN["chimney"]
    sx0, sz0, sx1, sz1 = c["stack"]
    fx0, fz0, fx1, fz1 = c["flue"]
    top = c["top"]
    p = kit.Part("Chimney")
    for x0, z0, x1, z1 in split([(sx0, sz0, sx1, sz1)], (fx0, fz0, fx1, fz1)):
        p.box("brick", ((x0 + x1) / 2, top / 2 - 0.15, (z0 + z1) / 2), (x1 - x0, top + 0.3, z1 - z0))
    p.box("brick", (-0.07, (1.3 + top) / 2, 7), (0.13, top - 1.3, 1.9))
    for y, g, h in ((top - 0.35, 0.05, 0.12), (top - 0.12, 0.09, 0.14)):
        for x0, z0, x1, z1 in split([(sx0 - g, sz0 - g, g, sz1 + g)], (fx0, fz0, fx1, fz1)):
            p.box("brick", ((x0 + x1) / 2, y, (z0 + z1) / 2), (x1 - x0, h, z1 - z0), 0.01)
    for x0, z0, x1, z1 in split([(sx0 - 0.1, sz0 - 0.1, 0.1, sz1 + 0.1)], (fx0, fz0, fx1, fz1)):
        p.box("snow", ((x0 + x1) / 2, top + 0.0, (z0 + z1) / 2), (x1 - x0, 0.12, z1 - z0), 0.05, seg=4)
    p.box("brick_soot", (-0.5, -0.02, 7), (1.1, 0.06, 1.3))
    for x0, z0, x1, z1 in ((fx0, fz0, fx0 + 0.015, fz1), (fx0, fz0, fx1, fz0 + 0.015), (fx0, fz1 - 0.015, fx1, fz1)):
        p.box("brick_soot", ((x0 + x1) / 2, top / 2 - 0.2, (z0 + z1) / 2), (x1 - x0, top, z1 - z0))
    p.box("stone", (0.42, 0.02, 7), (0.62, 0.05, 1.9), 0.012)
    r = random.Random(3)
    for i in range(3):
        z = 6.72 + i * 0.27
        p.cyl("bark", (-0.8, 0.09, z), (-0.35, 0.09 + r.uniform(0, 0.05), z + r.uniform(-0.1, 0.1)), 0.05, 0.045, 12)
    for i in range(70):
        p.ball("ember_glow" if i % 4 == 0 else "coal", (-0.86 + r.random() * 0.6, 0.02 + r.random() * 0.03, 6.55 + r.random() * 0.9), r.uniform(0.012, 0.035), 6)
    p.build()


def slope(p, mat, x0, x1, s, far, lift, thick, bevel):
    """One layer of a roof pitch from the ridge down to far, notched so nothing crosses the flue."""
    rise, run = RIDGE - EAVE, 5.0
    ang = math.degrees(math.atan2(rise, run))
    stack = PLAN["chimney"]["stack"]
    cut = 0.0 if x0 < stack[2] and s > 0 else x0
    pieces = [(max(x0, cut), x1, 5.0, far)]
    if cut > x0:
        pieces += [(x0, cut, 5.0, stack[1] + 0.02), (x0, cut, stack[3] - 0.02, far)]
        pieces = [q for q in pieces if q[1] - q[0] > 0.001]
    for a, b, z0, z1 in pieces:
        mid = (z0 + z1) / 2
        y = RIDGE - rise * abs(mid - 5) / run + lift
        p.box(mat, ((a + b) / 2, y, mid), (b - a, thick, abs(z1 - z0) / math.cos(math.radians(ang))), bevel, [("X", s * ang)], 4 if bevel > 0.02 else 2)


def roof():
    p = kit.Part("Roof")
    rise, run, over = RIDGE - EAVE, 5.0, 0.55
    ang = math.degrees(math.atan2(rise, run))
    length = math.hypot(rise, run) + over
    for s in (-1, 1):
        far = 5 + s * (run + over * math.cos(math.radians(ang)))
        slope(p, "shingle", -0.5, 14.5, s, far, 0.08, 0.1, 0.01)
        slope(p, "snow", -0.45, 14.45, s, far - s * 0.04, 0.21, 0.19, 0.08)
        zf = 5 + s * (run + over)
        p.box("trim", (7, EAVE - over * rise / run + 0.03, zf - s * 0.02), (15.0, 0.2, 0.035), 0.006)
        p.cyl("steel", (-0.45, EAVE - over * rise / run + 0.03, zf + s * 0.05), (14.45, EAVE - over * rise / run + 0.03, zf + s * 0.05), 0.06, seg=12)
        r = random.Random(5 + s)
        for i in range(95):
            x = -0.4 + i * 0.156 + r.uniform(-0.04, 0.04)
            y = EAVE - over * rise / run - 0.01
            l = r.uniform(0.04, 0.17) * (2.1 if r.random() < 0.18 else 1)
            p.cyl("ice", (x, y, zf + s * 0.05), (x, y - l, zf + s * 0.05), r.uniform(0.007, 0.016), 0.001, 7)
        p.box("trim", (7, EAVE - 0.17, 5 + s * (run + over / 2 + 0.05)), (15, 0.02, over + 0.05))
    for x in (0, 14):
        n = 24
        for i in range(n):
            z0, z1 = i * 10 / n, (i + 1) * 10 / n
            h = min(z0, 10 - z1) / 5 * rise
            p.box("siding", (x, EAVE - 0.05 + h / 2 + 0.05, (z0 + z1) / 2), (EXT, max(h, 0.02) + 0.12, z1 - z0))
        for s in (-1, 1):
            c = (x + (0.42 if x else -0.42), (EAVE + RIDGE) / 2 - 0.02, 5 + s * 2.6)
            if x or s < 0:
                p.box("trim", c, (0.04, 0.22, length), 0.006, [("X", s * ang)])
            else:
                slope(p, "trim", -0.44, -0.40, s, 5 + run + over * math.cos(math.radians(ang)), -0.02, 0.22, 0.006)
    p.build()


def outside():
    p = kit.Part("Porch")
    p.box("panel", (7.3, -0.06, 10.95), (2.8, 0.12, 1.65), 0.01)
    p.box("snow", (6.35, 0.03, 11.0), (0.8, 0.09, 1.5), 0.04, seg=3)
    p.box("snow", (8.4, 0.03, 11.0), (0.5, 0.08, 1.5), 0.035, seg=3)
    for x in (6.05, 8.55):
        p.box("trim", (x, 1.25, 11.6), (0.13, 2.5, 0.13), 0.01)
    p.box("shingle", (7.3, 2.62, 10.98), (3.0, 0.09, 1.75), 0.01, [("X", 7)])
    p.box("snow", (7.3, 2.75, 10.98), (2.95, 0.16, 1.7), 0.07, [("X", 7)], 4)
    p.build()
    p = kit.Part("FrontWreath")
    for i in range(64):
        a, r = i * math.tau / 64, 0.21 + 0.025 * math.sin(i * 5)
        props.sprig(p, (r * math.cos(a), r * math.sin(a), 0.0),
                    (0.09 * math.cos(a + 1.1), 0.09 * math.sin(a + 1.1), 0.05))
    p.build()


def templates():
    for name, w, ext in (("door_int", 0.95, False), ("door_ext", 1.0, True)):
        kit.reset()
        p = kit.Part("Panel")
        h, t = 2.08, 0.05 if ext else 0.04
        m = "door_red" if ext else "trim"
        p.box(m, (w / 2, h / 2, 0), (w - 0.014, h - 0.006, t * 0.5))
        for x in (0.065, w / 2, w - 0.065):
            p.box(m, (x, h / 2, 0), (0.12, h - 0.006, t), 0.004)
        for y, bh in ((0.12, 0.23), (0.92, 0.15), (h - 0.075, 0.14)):
            p.box(m, (w / 2, y, 0), (w - 0.014, bh, t), 0.004)
        for y, bh in ((0.54, 0.54), (1.47, 0.88)):
            for x in (w / 4 + 0.032, w * 3 / 4 - 0.032):
                p.box(m, (x, y, 0), (w / 2 - 0.24, bh - 0.06, t * 0.86), 0.016, seg=3)
        for s in (-1, 1):
            z = s * (t / 2)
            p.box("brass", (w - 0.065, 1.0, z + s * 0.003), (0.045, 0.2, 0.006), 0.002)
            p.cyl("brass", (w - 0.065, 1.03, z), (w - 0.065, 1.03, z + s * 0.045), 0.01, seg=12)
            p.ball("brass", (w - 0.065, 1.03, z + s * 0.055), 0.028, 20, (1, 1, 0.75))
            if ext:
                p.cyl("brass", (w - 0.065, 1.22, z), (w - 0.065, 1.22, z + s * 0.012), 0.026, seg=20)
        for y in (0.25, 1.05, 1.85):
            p.cyl("brass", (0.0, y - 0.045, t / 2), (0.0, y + 0.045, t / 2), 0.009, seg=10)
        p.build()
        kit.export(OUT / (name + ".glb"))
    kit.reset()
    p = kit.Part("Frame")
    for s in (-1, 1):
        p.box("trim", (s * 0.4775, 0.5, 0), (0.045, 1.0, 0.06), 0.005)
        p.box("trim", (0, 0.5 + s * 0.4775, 0), (0.91, 0.045, 0.06), 0.005)
    p.build()
    p = kit.Part("Bars")
    p.box("trim", (0, 0.5, 0), (0.91, 0.03, 0.05), 0.005)
    for x in (-0.155, 0.155):
        p.box("trim", (x, 0.5, 0), (0.016, 0.91, 0.026), 0.003)
    p.build()
    kit.export(OUT / "window_frame.glb")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    kit.reset()
    for w in PLAN["walls"]:
        wall(w)
    floors()
    stairs()
    fireplace()
    roof()
    outside()
    for i, q in enumerate(PLAN["props"]):
        if "model" in q:
            continue
        p = kit.Part("Prop_%02d_%s" % (i, q["kind"]), q["x"], PLAN["levels"][q["level"]] + q.get("y", 0), q["z"], q["rot"])
        getattr(props, q["kind"])(p, *q["size"])
        p.build()
    kit.export(OUT / "house.glb")
    if "--house-only" not in sys.argv:
        templates()


main()
