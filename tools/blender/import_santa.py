"""Fit lawtrigg's Santa (CC BY) to the soldier skeleton: python args = santa.glb soldier.glb out.glb"""
import sys

import bmesh
import bpy
import mathutils
import mathutils.bvhtree
import numpy as np

SRC, SOLDIER, OUT = sys.argv[sys.argv.index("--") + 1 :]
V = mathutils.Vector
BUDGET = {"TOP": 16000, "Santa": 9000, "SHOE_L": 3500, "SHOE_R": 3500, "TROUS": 7000}
HEAD_ONLY = ("Eye", "moustache", "Hat")


def side(x, y, z):
    return {"Left": V((x, y, z)), "Right": V((-x, y, z))}


ARM, ELBOW, WRIST = side(0.19, 0.0, 1.36), side(0.325, 0.01, 1.15), side(0.40, -0.06, 0.93)
HIP, KNEE, ANKLE = side(0.10, 0.0, 0.875), side(0.125, -0.03, 0.50), side(0.14, 0.04, 0.12)
TOE = side(0.15, -0.08, 0.03)
SANTA = {"Hips": (V((0, 0, 0.97)), V((0, 0, 1.11))), "Spine02": (V((0, 0, 1.11)), V((0, 0, 1.25)))}
SANTA["Spine01"] = (V((0, 0, 1.25)), V((0, 0, 1.37)))
SANTA["Spine"] = (V((0, 0, 1.37)), V((0, 0, 1.47)))
SANTA["neck"] = (V((0, 0, 1.47)), V((0, -0.01, 1.56)))
SANTA["Head"] = (V((0, -0.01, 1.56)), V((0, -0.01, 1.78)))
CHAIN = {"Hips": "Spine02", "Spine02": "Spine01", "Spine01": "Spine", "Spine": "neck", "neck": "Head"}
for s in ("Left", "Right"):
    SANTA[s + "Arm"] = (ARM[s], ELBOW[s])
    SANTA[s + "ForeArm"] = (ELBOW[s], WRIST[s])
    SANTA[s + "Hand"] = (WRIST[s], WRIST[s] + (WRIST[s] - ELBOW[s]) * 0.6)
    SANTA[s + "UpLeg"] = (HIP[s], KNEE[s])
    SANTA[s + "Leg"] = (KNEE[s], ANKLE[s])
    SANTA[s + "Foot"] = (ANKLE[s], TOE[s])
    CHAIN.update({s + "Arm": s + "ForeArm", s + "ForeArm": s + "Hand", s + "UpLeg": s + "Leg"})
    CHAIN.update({s + "Leg": s + "Foot", s + "Foot": s + "ToeBase"})


def active(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
groups = {}
for ob in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    ob.data.transform(ob.matrix_world)
    ob.parent = None
    ob.matrix_world = mathutils.Matrix.Identity(4)
    groups.setdefault(ob.name.split(".")[0], []).append(ob)
for ob in [o for o in bpy.context.scene.objects if o.type != "MESH"]:
    bpy.data.objects.remove(ob)
parts = []
for name, obs in groups.items():
    active(obs[0])
    for ob in obs[1:]:
        ob.select_set(True)
    if len(obs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.00002)
    bpy.ops.object.mode_set(mode="OBJECT")
    if name.startswith("Santa"):
        co = np.empty(len(ob.data.vertices) * 3)
        ob.data.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        drop = ~((co[:, 2] > 1.38) | ((np.abs(co[:, 0]) > 0.36) & (co[:, 2] < 0.99)))
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(drop)[0]], context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
    for key, tris in BUDGET.items():
        if name.startswith(key):
            mod = ob.modifiers.new("d", "DECIMATE")
            mod.ratio = min(1.0, tris / max(1, len(ob.data.polygons)))
            bpy.ops.object.modifier_apply(modifier="d")
    ob.data.shade_smooth()
    print("PART", ob.name, len(ob.data.vertices), len(ob.data.polygons))
    parts.append(ob)

body = [o for o in parts if o.name.startswith(("TOP", "TROUS", "SHOE", "Santa", "Belt_"))]
active(body[0])
for ob in body:
    ob.select_set(True)
bpy.ops.object.duplicate()
bpy.ops.object.join()
proxy = bpy.context.view_layer.objects.active
mod = proxy.modifiers.new("r", "REMESH")
mod.mode, mod.voxel_size = "VOXEL", 0.018
bpy.ops.object.modifier_apply(modifier="r")
rig = bpy.data.objects.new("fit", bpy.data.armatures.new("fit"))
bpy.context.scene.collection.objects.link(rig)
active(rig)
bpy.ops.object.mode_set(mode="EDIT")
for name, (a, b) in SANTA.items():
    bone = rig.data.edit_bones.new(name)
    bone.head, bone.tail = a, b
bpy.ops.object.mode_set(mode="OBJECT")
active(rig)
proxy.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
names = [g.name for g in proxy.vertex_groups]
pw = np.zeros((len(proxy.data.vertices), len(names)))
for v in proxy.data.vertices:
    for g in v.groups:
        pw[v.index, g.group] = g.weight
print("UNWEIGHTED", int((pw.sum(1) < 0.01).sum()), "of", len(pw))
tree = mathutils.kdtree.KDTree(len(pw))
for v in proxy.data.vertices:
    if pw[v.index].sum() > 0.01:
        tree.insert(v.co, v.index)
tree.balance()

bpy.ops.import_scene.gltf(filepath=SOLDIER)
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE" and o != rig)
rest = {b.name: arm.matrix_world @ b.head_local for b in arm.data.bones}


def frame(a, b):
    y = (b - a).normalized()
    x = y.cross(V((0, 1, 0)) if abs(y.y) < 0.8 else V((0, 0, 1))).normalized()
    m = mathutils.Matrix((x, y, x.cross(y))).transposed().to_4x4()
    m.translation = a
    return m


moves = np.zeros((len(names), 4, 4))
for i, name in enumerate(names):
    a, b = SANTA[name]
    if name in CHAIN:
        c, d = rest[name], rest[CHAIN[name]]
    elif name.endswith("Hand"):
        c = rest[name]
        d = c + (c - rest[name.replace("Hand", "ForeArm")])
    else:
        c, d = rest[name], rest[name] + V((0, 0, 0.2))
    if name in ("Hips", "Spine02", "Spine01", "Spine", "neck", "Head"):
        m = mathutils.Matrix.Translation(c - a)
    else:
        m = frame(c, d) @ frame(a, b).inverted()
    moves[i] = np.array(m)

final = []
for ob in parts:
    n = len(ob.data.vertices)
    w = np.zeros((n, len(names)))
    for v in ob.data.vertices:
        if ob.name.startswith(HEAD_ONLY) or (ob.name.startswith("Santa") and v.co.z > 1.5):
            w[v.index, names.index("Head")] = 1
        elif ob.name.startswith("Beard"):
            k = min(1.0, max(0.0, (v.co.z - 1.30) / 0.2))
            w[v.index, names.index("Head")] = 0.45 + 0.55 * k
            w[v.index, names.index("Spine")] = 0.55 * (1 - k)
        else:
            for _co, idx, dist in tree.find_n(v.co, 4):
                w[v.index] += pw[idx] / (dist + 0.004)
    order = np.argsort(-w, axis=1)[:, 4:]
    np.put_along_axis(w, order, 0, axis=1)
    w /= w.sum(1, keepdims=True)
    co = np.empty(n * 3)
    ob.data.vertices.foreach_get("co", co)
    co = np.concatenate([co.reshape(-1, 3), np.ones((n, 1))], 1)
    new = np.einsum("vb,bij,vj->vi", w, moves, co)[:, :3]
    ob.data.vertices.foreach_set("co", new.ravel())
    ob.data.update()
    ob.vertex_groups.clear()
    for i, name in enumerate(names):
        group = ob.vertex_groups.new(name=name)
        for v in np.nonzero(w[:, i] > 0.001)[0]:
            group.add([int(v)], float(w[v, i]), "REPLACE")
    final.append(ob)
# WHY: the coat's fur trim showed through gaps in the beard, so every part of the body and coat that the beard covers is kept behind the back of the beard.
beard = next(o for o in final if o.name.startswith("Beard"))
coat = next(o for o in final if o.name.startswith("TOP"))
veil = mathutils.bvhtree.BVHTree.FromPolygons(
    [v.co for v in beard.data.vertices], [tuple(p.vertices) for p in beard.data.polygons]
)
AROUND = [(dx, dz) for dx in (-0.03, -0.015, 0, 0.015, 0.03) for dz in (-0.03, -0.015, 0, 0.02)]
for ob in (coat, next(o for o in final if o.name.startswith("Santa"))):
    for v in ob.data.vertices:
        if v.co.y > 0.0 or v.co.z > 1.47:
            continue
        rays = [veil.ray_cast(V((v.co.x + dx, 0.0, v.co.z + dz)), V((0, -1, 0)), 0.5)[0] for dx, dz in AROUND]
        hits = [p.y for p in rays if p]
        cover = max(0.0, len(hits) / len(rays) - 0.4) / 0.6
        if hits:
            v.co.y += max(0.0, min(max(hits) + 0.012, 0.0) - v.co.y) * cover
for ob in [o for o in bpy.context.scene.objects if o not in final and o != arm]:
    bpy.data.objects.remove(ob)
inv = arm.matrix_world.inverted()
for ob in final:
    ob.data.transform(inv)
    ob.parent = arm
    ob.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    ob.modifiers.new("Armature", "ARMATURE").object = arm
    ob.name = "Santa_" + ob.name.split("_")[0]
    for mat in ob.data.materials:
        mat.name = "santa_" + mat.name
for img in bpy.data.images:
    if img.size[0] > 1024:
        img.scale(1024, 1024)
bpy.ops.export_scene.gltf(
    filepath=OUT, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90,
    export_animations=True, export_animation_mode="ACTIONS", export_skins=True,
)
print("DONE", OUT)
