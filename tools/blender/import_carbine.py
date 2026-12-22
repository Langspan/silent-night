"""Assemble javadbayat's M4 (CC BY) into the unit's suppressed carbine: args = m4.glb out.glb

Gun space matches the game: muzzle -Z, up +Y, origin at the top of the pistol grip."""
import sys

import bpy
import mathutils

SRC, OUT = sys.argv[sys.argv.index("--") + 1 :]
V = mathutils.Vector
BORE_X, BORE_Z, GRIP_Y = -0.008, 0.127, 0.150
# material name -> (part, node, shift applied in the source file's space)
KEEP = {
    "body": ("body", "Body", (0, 0, 0)),
    "body_02": ("body", "Body", (0, 0, 0)),
    "butts_2": ("stock", "Body", (0, 0, 0)),
    "khafe_kon_2": ("can", "Body", None),
    "sight_1": ("sight", "Body", (0, -0.150, -0.014)),
    "magzine_1": ("mag", "Magazine", (0, -0.046, 0.060)),
}
PICH_KEEP = {"defaultMaterial.002": (0, 0, 0), "defaultMaterial.009": (0, -0.150, -0.014)}
EXTRA = {"defaultMaterial.007": (0, -0.150, -0.014), "defaultMaterial.008": (0, -0.150, -0.014)}


def bounds(ob):
    pts = [v.co for v in ob.data.vertices]
    return (V([min(p[i] for p in pts) for i in range(3)]), V([max(p[i] for p in pts) for i in range(3)]))


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
nodes = {"Body": [], "Magazine": []}
reticle = None
for ob in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    ob.data.transform(ob.matrix_world)
    ob.parent = None
    ob.matrix_world = mathutils.Matrix.Identity(4)
    mat = ob.data.materials[0]
    key = mat.name.split(".")[0]
    if key in KEEP:
        _part, node, shift = KEEP[key]
        if shift is None:
            lo, hi = bounds(ob)
            mid = (lo + hi) / 2
            shift = (BORE_X - mid.x, -0.405 - hi.y, BORE_Z - mid.z)
    elif ob.name in PICH_KEEP:
        node, shift = "Body", PICH_KEEP[ob.name]
    elif ob.name in EXTRA:
        node, shift = "Body", EXTRA[ob.name]
    else:
        bpy.data.objects.remove(ob)
        continue
    ob.data.transform(mathutils.Matrix.Translation(shift))
    if ob.name == "defaultMaterial.007":
        lo, hi = bounds(ob)
        reticle = (lo + hi) / 2
    nodes[node].append(ob)
    mat.name = "m4_" + key
for ob in [o for o in bpy.context.scene.objects if o.type != "MESH"]:
    bpy.data.objects.remove(ob)


def box(name, mat, at, size, bevel=0.002):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    ob = bpy.context.object
    ob.scale = size
    bpy.ops.object.transform_apply(location=True, scale=True)
    m = ob.modifiers.new("b", "BEVEL")
    m.width, m.segments = bevel, 3
    bpy.ops.object.modifier_apply(modifier="b")
    ob.data.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    nodes["Body"].append(ob)
    return ob


def tube(mat, at, radius, length):
    bpy.ops.mesh.primitive_cylinder_add(
        radius=radius, depth=length, location=at, rotation=(1.5708, 0, 0), vertices=32
    )
    ob = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True)
    m = ob.modifiers.new("b", "BEVEL")
    m.width, m.segments = radius * 0.12, 3
    bpy.ops.object.modifier_apply(modifier="b")
    ob.data.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    nodes["Body"].append(ob)


top = 0.176
box("laser", "polymer_tan", (BORE_X, -0.135, top + 0.013), (0.046, 0.072, 0.024), 0.004)
box("laser_btn", "rubber", (BORE_X, -0.120, top + 0.026), (0.016, 0.016, 0.004), 0.0015)
box("laser_clamp", "gun_black", (BORE_X, -0.135, top - 0.001), (0.030, 0.05, 0.008))
tube("gun_black", (BORE_X - 0.014, -0.172, top + 0.014), 0.007, 0.006)
tube("laser_glow", (BORE_X - 0.014, -0.1755, top + 0.014), 0.0028, 0.001)
lamp = V((BORE_X - 0.043, -0.165, BORE_Z))
tube("gun_black", lamp, 0.0125, 0.085)
tube("gun_black", lamp + V((0, -0.046, 0)), 0.0155, 0.022)
tube("optic_glass", lamp + V((0, -0.0575, 0)), 0.0125, 0.001)
box("lamp_clamp", "gun_black", lamp + V((0.016, 0.01, 0)), (0.014, 0.03, 0.016))

turn = mathutils.Matrix.Rotation(3.14159265, 4, "Z")
place = turn @ mathutils.Matrix.Translation(V((-BORE_X, -GRIP_Y, -(BORE_Z - 0.055))))
for name, obs in nodes.items():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.data.transform(place)
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    bpy.context.object.name = name
can_front = max(v.co.y for v in bpy.data.objects["Body"].data.vertices)
marks = {
    "Muzzle": V((0, can_front, 0.055)),
    "Optic": place @ reticle,
    "Laser": place @ V((BORE_X - 0.014, -0.178, top + 0.014)),
    "Lamp": place @ (lamp + V((0, -0.06, 0))),
}
for name, at in marks.items():
    e = bpy.data.objects.new(name, None)
    e.location = at
    bpy.context.scene.collection.objects.link(e)
    print("MARK", name, [round(c, 4) for c in at])
for img in bpy.data.images:
    if img.size[0] > 1024:
        img.scale(1024, 1024)
bpy.ops.export_scene.gltf(
    filepath=OUT, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=92,
    export_animations=False, export_tangents=True,
)
print("DONE", OUT)
