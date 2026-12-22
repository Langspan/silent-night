"""Original winter caribou and tack. Run blender -b -P tools/blender/build_team.py."""

import math
import os
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

out = Path(
    os.environ.get(
        "TEAM_DEST",
        str(Path(__file__).resolve().parents[2] / "assets/models/winter_team.glb"),
    )
)
bpy.ops.wm.read_factory_settings(use_empty=True)
points, faces, colors = [], [], []
dark, brown, russet, tan = "3B2722", "6F4430", "985C35", "BE8554"
buff, ivory, black, horn = "D6B98F", "F3E6CA", "211B19", "AA815D"
red, gold, ox, hoof = "BE2223", "F6B94C", "64211C", "342922"


# Vertex alpha identifies the finish, independently of fur tint and baked shade.
finish_code = {
    black: 0.2,
    "0B0D0E": 0.2,
    "281609": 0.2,
    "FFF5E5": 0.2,
    red: 0.4,
    ox: 0.4,
    hoof: 0.4,
    gold: 0.6,
    horn: 0.8,
}


def occlude(mesh):
    """Short cosine-weighted rays darken seams without baking a light direction.
    Use each moving part's own BVH so the turning head leaves no shadow behind.
    """
    mesh.update()
    verts = mesh.vertices
    tree = BVHTree.FromPolygons(
        [v.co for v in verts], [f.vertices[:] for f in mesh.polygons]
    )
    rays = []
    for j in range(48):
        a = j * 2.39996323
        r = math.sqrt((j + 0.5) / 48.0)
        rays.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r * r))))
    colors = mesh.color_attributes["Fur"].data
    for v in verts:
        n = v.normal.normalized()
        if not n.length:
            continue
        q = n.to_track_quat("Z", "Y")
        start = v.co + n * 0.0012
        blocked = 0.0
        for ray in rays:
            distance = tree.ray_cast(start, q @ ray, 0.18)[3]
            if distance is not None:
                blocked += (1.0 - distance / 0.18) ** 2
        src = colors[v.index].color
        fade = max(0.24, (1.0 - blocked / len(rays)) ** 1.65)
        colors[v.index].color = (src[0] * fade, src[1] * fade, src[2] * fade, src[3])


def tube(seq, color, segments=12, ref=(1, 0, 0), loop=False):
    start = len(points)
    for i, data in enumerate(seq):
        center = Vector(data[:3])
        delta = Vector(
            seq[(i + 1) % len(seq) if loop else min(i + 1, len(seq) - 1)][:3]
        ) - Vector(seq[i - 1 if i or loop else 0][:3])
        direction = delta.normalized()
        b = direction.cross(Vector(ref)).normalized()
        if b.length < 0.001:
            b = direction.cross(Vector((0, 1, 0))).normalized()
        a = b.cross(direction).normalized()
        for j in range(segments):
            angle = math.tau * j / segments
            pos = (
                center
                + a * (data[3] * math.cos(angle))
                + b * ((data[4] if len(data) > 4 else data[3]) * math.sin(angle))
            )
            points.append((pos.x, -pos.z, pos.y))
            dye = color(pos, i) if callable(color) else color
            colors.append(
                tuple((int(dye[l : l + 2], 16) / 255) ** 2.2 for l in [0, 2, 4])
                + (finish_code.get(dye, 1.0),)
            )
            cur = start + i * segments
            if i or loop:
                prev = start + ((i - 1) % len(seq)) * segments
                j2 = (j + 1) % segments
                faces.append((prev + j, prev + j2, cur + j2, cur + j))
    if not loop:
        faces.append(tuple(reversed(range(start, start + segments))))
        faces.append(tuple(range(cur, cur + segments)))


def ball(x, y, z, rx, ry, rz, c, n=12):
    tube(
        [
            (x, y + ry * math.sin(t), z, rx * math.cos(t), rz * math.cos(t))
            for t in [-1.54, -1.16, -0.8, -0.4, 0, 0.4, 0.8, 1.16, 1.54]
        ],
        c,
        n,
    )


def harness(x, y, z, w, h, depth, r, c, slope=0):
    tube(
        [
            (x + w * math.cos(t), y + h * math.sin(t), z + depth * math.sin(t), r)
            for t in [j * math.tau / 32 for j in range(32)]
        ],
        c,
        9,
        ref=(0, -depth, h),
        loop=True,
    )


def finish(name, origin=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    org = Vector((origin[0], -origin[2], origin[1]))
    mesh.from_pydata([Vector(v) - org for v in points], [], faces)
    attr = mesh.color_attributes.new(name="Fur", domain="POINT", type="FLOAT_COLOR")
    for dst, color in zip(attr.data, colors):
        dst.color = color
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    occlude(mesh)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = org
    points.clear()
    colors.clear()
    faces.clear()
    return obj


def coat(pos, i):
    x, y, z = pos
    if z > 0.62 or (y < 0.71 and z > -0.32):
        return buff
    if y > 1.20:
        return dark
    if y < 0.79 or z < -0.52:
        return tan
    return brown if y > 1.04 else russet


tube(
    [
        (0, 0.97, 0.73, 0.025, 0.04),
        (0, 0.964, 0.649, 0.157, 0.214),
        (0, 0.96, 0.52, 0.204, 0.274),
        (0, 0.946, 0.3, 0.211, 0.256),
        (0, 0.925, 0.02, 0.232, 0.295),
        (0, 0.95, -0.243, 0.239, 0.3),
        (0, 0.981, -0.399, 0.21, 0.291),
        (0, 1.05, -0.53, 0.164, 0.25),
        (0, 1.15, -0.628, 0.108, 0.131),
    ],
    coat,
    24,
)
tube(
    [
        (0, 1.13, 0.59, 0.056),
        (0, 1.12, 0.719, 0.065),
        (0, 1.015, 0.792, 0.039),
        (0, 0.992, 0.793, 0.01),
    ],
    ivory,
)
for side in [-1, 1]:
    x = side * 0.146
    for rear in [False, True]:
        z = 0.443 if rear else -0.35
        stride = side * (0.068 if rear else -0.06)

        def leg_col(pos, i):
            return (
                buff
                if pos.y < 0.227
                else dark
                if pos.y < 0.55
                else brown
                if pos.y < 0.836
                else russet
            )

        leg = (
            [
                (1.16, 0.02, 0.07, 0.117),
                (0.979, 0.015, 0.106, 0.202),
                (0.78, -0.037, 0.087, 0.162),
                (0.641, -0.077, 0.067, 0.097),
                (0.481, 0.082, 0.041, 0.053),
                (0.427, 0.134, 0.047, 0.055),
                (0.369, 0.127, 0.036, 0.036),
            ]
            if rear
            else [
                (1.175, 0.01, 0.057, 0.072),
                (0.98, 0, 0.099, 0.144),
                (0.78, 0.025, 0.08, 0.113),
                (0.68, 0.047, 0.057, 0.064),
                (0.484, 0.004, 0.036, 0.041),
                (0.405, -0.009, 0.045, 0.045),
                (0.36, -0.006, 0.032, 0.034),
            ]
        )
        base = 0.099 if rear else -0.012
        leg += [
            (0.215, base, 0.025, 0.033),
            (0.151, base - 0.008, 0.039, 0.037),
            (0.089, base - 0.035, 0.042, 0.048),
            (0.072, base - 0.05, 0.048, 0.042),
        ]
        tube(
            [
                (x, y, z + off + stride * max(0, 1 - y / 0.92), r, d)
                for y, off, r, d in leg
            ],
            leg_col,
        )
        for split in [-0.025, 0.025]:
            tube(
                [
                    (x + split, 0.107, z + base + stride - 0.04, 0.022, 0.034),
                    (x + split, 0.045, z + base + stride - 0.062, 0.029, 0.069),
                    (x + split, 0.006, z + base + stride - 0.07, 0.031, 0.078),
                ],
                hoof,
                9,
            )
tube(
    [
        (0, 0.96, -0.382, 0.213, 0.212),
        (0, 1.085, -0.491, 0.206, 0.243),
        (0, 1.24, -0.592, 0.148, 0.185),
        (0, 1.39, -0.698, 0.118, 0.136),
        (0, 1.49, -0.746, 0.105, 0.101),
    ],
    lambda p, i: ivory if p.z < -0.7 or i in [1, 2, 3] else buff,
    22,
)
# Layer the shaggy throat bib into the neck instead of two pointed cones.
for layer in range(3):
    for i in range(-6, 7):
        a = i * 0.203 + 0.034 * math.sin(i + layer * 8)
        z = -0.58 - 0.175 * math.cos(a) + 0.032 * layer
        x = 0.161 * math.sin(a)
        h = 1.21 - 0.102 * layer + 0.022 * math.sin(3.1 * i + layer)
        length = 0.138 + 0.041 * math.cos(a) + 0.012 * math.sin(6.7 * i + 3.2 * layer)
        tube(
            [
                (x * 0.82, h, z + 0.04, 0.036, 0.032),
                (x, h - 0.066, z, 0.032, 0.021),
                (x * 1.04, h - 0.127, z + 0.020, 0.025, 0.023),
                (x * 1.01, h - length, z + 0.062, 0.008, 0.006),
            ],
            lambda p, k: ivory if k in (1, 2) and layer < 2 else buff,
            8,
        )
harness(0, 0.957, -0.195, 0.244, 0.311, 0.016, 0.038, ox)
harness(0, 0.957, -0.195, 0.26, 0.33, 0.016, 0.026, red)
harness(0, 1.147, -0.535, 0.197, 0.148, 0.221, 0.05, ox)
harness(0, 1.147, -0.535, 0.222, 0.161, 0.24, 0.037, red)
for j in [-1, 1]:
    harness(0, 1.147 + j * 0.032, -0.535 - j * 0.024, 0.224, 0.164, 0.244, 0.008, gold)
    tube(
        [
            (j * 0.203, 1.146, -0.516, 0.028),
            (j * 0.257, 1.02, -0.225, 0.026),
            (j * 0.25, 1.002, 0.167, 0.022),
            (j * 0.236, 0.976, 0.494, 0.025),
            (j * 0.184, 0.886, 0.666, 0.017),
        ],
        ox,
        10,
        ref=(0, 1, 0),
    )
    for z in [-0.31, -0.11, 0.089, 0.26, 0.458]:
        # Follow the leather as it tapers over the hindquarter.
        x = 0.264 - 0.060 * max(0.0, z) - 0.16 * max(0.0, -0.22 - z)
        h = 1.012 - z * 0.067 + 0.37 * max(0.0, -0.22 - z)
        ball(j * x, h, z, 0.018, 0.023, 0.023, gold, 12)
    for dz in (-0.044, 0.044):
        tube(
            [
                (j * 0.278, 0.987, -0.195 + dz, 0.006),
                (j * 0.287, 1.048, -0.195 + dz, 0.006),
            ],
            gold,
            8,
        )
    for y in (0.987, 1.048):
        tube([(j * 0.284, y, -0.239, 0.006), (j * 0.284, y, -0.151, 0.006)], gold, 8)
    for y in (-0.015, 0.015):
        tube(
            [
                (j * 0.278, 1.026 + y, -0.13, 0.0025),
                (j * 0.271, 1.003 + y, 0.168, 0.0025),
                (j * 0.256, 0.978 + y, 0.492, 0.0025),
            ],
            tan,
            6,
        )
for i in range(-3, 4):
    t = i * 0.407
    ball(
        0.249 * math.sin(t),
        1.132 - 0.153 * math.cos(t),
        -0.535 - 0.272 * math.cos(t),
        0.033,
        0.041,
        0.036,
        gold,
    )
    ball(
        0.25 * math.sin(t),
        1.113 - 0.153 * math.cos(t),
        -0.535 - 0.300 * math.cos(t),
        0.013,
        0.012,
        0.012,
        dark,
        7,
    )
finish("Stag")
pivot = (0, 1.46, -0.745)
tube(
    [
        (0, 1.482, -0.62, 0.035, 0.05),
        (0, 1.5, -0.709, 0.123, 0.123),
        (0, 1.487, -0.81, 0.145, 0.159),
        (0, 1.455, -0.914, 0.119, 0.14),
        (0, 1.395, -1.023, 0.08, 0.097),
        (0, 1.35, -1.121, 0.082, 0.078),
        (0, 1.341, -1.167, 0.054, 0.048),
    ],
    lambda p, i: ivory if p.y < 1.31 else tan if i >= 4 else russet,
    24,
)
ball(0, 1.359, -1.151, 0.082, 0.063, 0.055, black, 18)
tube(
    [
        (0, 1.303, -1.123, 0.066, 0.02),
        (0, 1.302, -1.067, 0.073, 0.025),
        (0, 1.33, -0.908, 0.081, 0.047),
    ],
    ivory,
)
for s in [-1, 1]:
    ball(s * 0.051, 1.364, -1.19, 0.019, 0.012, 0.016, "0B0D0E")
    ball(s * 0.12, 1.497, -0.887, 0.038, 0.036, 0.05, buff)
    ball(s * 0.129, 1.495, -0.896, 0.034, 0.029, 0.042, black)
    ball(s * 0.141, 1.495, -0.906, 0.028, 0.023, 0.032, "281609")
    ball(s * 0.164, 1.504, -0.922, 0.0045, 0.0045, 0.0045, "FFF5E5")
    tube(
        [
            (s * 0.067, 1.308, -1.165, 0.002),
            (s * 0.077, 1.309, -1.114, 0.004),
            (s * 0.075, 1.318, -1.043, 0.002),
        ],
        dark,
        8,
    )
    tube(
        [
            (s * 0.118, 1.536, -0.82, 0.009),
            (s * 0.144, 1.535, -0.875, 0.012),
            (s * 0.131, 1.542, -0.93, 0.006),
        ],
        buff,
        10,
        ref=(0, 1, 0),
    )
    tube(
        [
            (s * 0.134, 1.538, -0.832, 0.012),
            (s * 0.14, 1.526, -0.885, 0.017),
            (s * 0.114, 1.511, -0.95, 0.007),
        ],
        dark,
        ref=(0, 1, 0),
    )
    tube(
        [
            (s * 0.087, 1.507, -0.821, 0.024),
            (s * 0.124, 1.451, -0.884, 0.019),
            (s * 0.108, 1.364, -0.949, 0.018),
        ],
        red,
        ref=(0, 0, 1),
    )
    ball(s * 0.13, 1.427, -0.898, 0.014, 0.025, 0.025, gold)

    def branch(*coords):
        tube(
            [(x * s, y, z, r) for x, y, z, r in coords],
            lambda p, i: ivory if i == len(coords) - 1 else horn,
            10,
            ref=(0, 0, 1),
        )

    branch(
        (0.07, 1.563, -0.76, 0.035),
        (0.113, 1.693, -0.701, 0.032),
        (0.19, 1.815, -0.533, 0.026),
        (0.287, 1.956, -0.51, 0.03),
        (0.337, 2.054, -0.598, 0.034),
        (0.35, 2.187, -0.772, 0.019),
        (0.322, 2.242, -0.916, 0.002),
    )
    branch(
        (0.17, 1.78, -0.57, 0.021),
        (0.231, 1.89, -0.72, 0.019),
        (0.232, 2.063, -0.81, 0.002),
    )
    branch(
        (0.299, 1.98, -0.528, 0.025),
        (0.359, 2.142, -0.438, 0.018),
        (0.4, 2.294, -0.46, 0.003),
    )
    branch(
        (0.335, 2.045, -0.578, 0.027),
        (0.407, 2.211, -0.58, 0.019),
        (0.42, 2.335, -0.635, 0.001),
    )
    branch((0.352, 2.165, -0.752, 0.021), (0.392, 2.289, -0.77, 0.002))
    branch(
        (0.11, 1.68, -0.703, 0.024),
        (0.159, 1.742, -0.825, 0.02),
        (0.128, 1.765, -0.98, 0.011),
        (0.081, 1.826, -1.04, 0.003),
    )
    branch((0.145, 1.757, -0.89, 0.014), (0.152, 1.853, -0.951, 0.003))
harness(0, 1.365, -1.063, 0.092, 0.094, -0.037, 0.014, red)
finish("Crown", pivot)
for side in [-1, 1]:
    tube(
        [
            (side * 0.088, 1.548, -0.734, 0.024),
            (side * 0.174, 1.592, -0.685, 0.059, 0.032),
            (side * 0.241, 1.647, -0.662, 0.043, 0.023),
            (side * 0.299, 1.702, -0.649, 0.003),
        ],
        lambda p, i: buff if p.z < -0.684 else brown,
        16,
        ref=(0, 1, 0),
    )
    finish("EarL" if side < 0 else "EarR", (side * 0.09, 1.547, -0.721))
bpy.ops.export_scene.gltf(
    filepath=str(out),
    export_format="GLB",
    export_vertex_color="ACTIVE",
    export_all_vertex_colors=True,
    export_materials="NONE",
    export_yup=True,
)
