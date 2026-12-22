"""Pose bobeer's gloves (CC BY) on the carbine: args = gloves.glb out.glb"""
import sys

import bpy
import mathutils
import numpy as np

SRC, OUT = sys.argv[sys.argv.index("--") + 1 :]
V, M = mathutils.Vector, mathutils.Matrix
FINGERS = {"L": [(5, 18, 19), (6, 7, 8), (10, 11, 12), (14, 15, 16)], "R": [(28, 29, 30), (32, 33, 34), (36, 37, 38), (40, 41, 42)]}
THUMB = {"L": (21, 22, 23), "R": (44, 45, 46)}
ROOT = {"L": (1, 2, 3, 4), "R": (24, 25, 26, 27)}
SCALE = 0.0094
# fingers direction, palm direction, wrist position, elbow offset (game gun space as Blender axes)
POSE = {
    "R": {
        "f": V((-0.10, 0.90, -0.36)), "p": V((-1.0, -0.12, 0.02)), "at": V((0.030, -0.060, -0.040)),
        "elbow": V((0.09, -0.21, -0.12)),
        "curl": [(22, 38, 18), (58, 74, 40), (62, 74, 40), (66, 72, 40)],
        "thumb": [(20, 10), (24, 0), (22, 0)],
    },
    "L": {
        "f": V((0.72, 0.52, 0.18)), "p": V((0.42, 0.0, 0.9)), "at": V((-0.040, 0.215, -0.006)),
        "elbow": V((-0.11, -0.20, -0.12)),
        "curl": [(38, 58, 30), (44, 58, 32), (48, 58, 34), (52, 56, 34)],
        "thumb": [(-4, 8), (16, 0), (14, 0)],
    },
}


def basis(f, p):
    f = f.normalized()
    p = (p - f * p.dot(f)).normalized()
    return M((f, p, f.cross(p))).transposed()


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
bones = {}
for b in arm.data.bones:
    digits = b.name.split("_")[0].replace("joint", "")
    if b.name != "_rootJoint":
        bones[int(digits) if digits else 1] = (b.name, arm.matrix_world @ b.head_local)
parent = {}
for b in arm.data.bones:
    if b.parent:
        parent[b.name] = b.parent.name
done = []
for ob in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.vertex_groups]:
    dep = [ob.matrix_world @ v.co for v in ob.data.vertices]
    s = "L" if sum(p.x for p in dep) > 0 else "R"
    pose = POSE[s]
    rest_f, rest_p = V((0, 0, -1)), V((-1 if s == "L" else 1, 0, 0))
    hand = basis(pose["f"], pose["p"]) @ basis(rest_f, rest_p).inverted()
    axis = rest_f.cross(rest_p)
    up, elbow, wrist, palm = (bones[i] for i in ROOT[s])
    grip = palm[1]
    hand_m = M.Translation(pose["at"]) @ hand.to_4x4() @ M.Scale(SCALE, 4) @ M.Translation(-grip)
    move = {palm[0]: hand_m}
    wrist_at = hand_m @ wrist[1]
    thumb_dir = hand @ V((0, -1, 0))
    fore_dir = -pose["elbow"].normalized()
    fore = basis(fore_dir, thumb_dir) @ basis((wrist[1] - elbow[1]).normalized(), V((0, -1, 0))).inverted()
    fore_m = M.Translation(wrist_at) @ fore.to_4x4() @ M.Scale(SCALE, 4) @ M.Translation(-wrist[1])
    move[elbow[0]] = move[up[0]] = fore_m
    half = fore.to_quaternion().slerp(hand.to_quaternion(), 0.55).to_matrix()
    move[wrist[0]] = M.Translation(wrist_at) @ half.to_4x4() @ M.Scale(SCALE, 4) @ M.Translation(-wrist[1])

    def chain(ids, turns):
        cur = hand_m
        for i, turn in zip(ids, turns):
            name, at = bones[i]
            cur = cur @ M.Translation(at) @ turn.to_4x4() @ M.Translation(-at)
            move[name] = cur

    for ids, curl in zip(FINGERS[s], pose["curl"]):
        chain(ids, [M.Rotation(np.radians(c), 3, axis) for c in curl])
    turns = []
    for flex, roll in pose["thumb"]:
        inward = V((-1 if s == "L" else 1, 0, 0))
        along = (bones[THUMB[s][2]][1] - bones[THUMB[s][0]][1]).normalized()
        turns.append(M.Rotation(np.radians(flex), 3, along.cross(inward - V((0, -0.2, 0)))) @ M.Rotation(np.radians(roll), 3, rest_f))
    chain(THUMB[s], turns)

    def resolve(name):
        while name not in move:
            if name not in parent:
                return hand_m
            name = parent[name]
        return move[name]

    rest_z = [p.z for p in dep]
    new = []
    for v, p in zip(ob.data.vertices, dep):
        out, total = V((0, 0, 0)), 0.0
        for g in v.groups:
            out += (resolve(ob.vertex_groups[g.group].name) @ p) * g.weight
            total += g.weight
        new.append(out / total if total else hand_m @ p)
    glove = ob.data.materials[0]
    sleeve = bpy.data.materials.get("sleeve_snow") or glove.copy()
    sleeve.name, glove.name = "sleeve_snow", "glove_black"
    ob.data.materials.append(sleeve)
    for poly in ob.data.polygons:
        if sum(rest_z[i] for i in poly.vertices) / len(poly.vertices) > -29.6:
            poly.material_index = 1
    ob.modifiers.clear()
    ob.parent = None
    ob.matrix_world = M.Identity(4)
    for v, p in zip(ob.data.vertices, new):
        v.co = p
    ob.vertex_groups.clear()
    ob.name = "Hand" + s
    sub = ob.modifiers.new("s", "SUBSURF")
    sub.levels = 1
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="s")
    ob.data.shade_smooth()
    done.append(ob)
for ob in [o for o in bpy.context.scene.objects if o not in done]:
    bpy.data.objects.remove(ob)
bpy.ops.export_scene.gltf(
    filepath=OUT, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=92,
    export_animations=False,
)
print("DONE", OUT)
