"""Pack Poly Haven (CC0) glTF folders into single GLBs: args = source_dir out_dir name name ..."""
import os
import sys

import bpy
import mathutils

SRC, OUT, *NAMES = sys.argv[sys.argv.index("--") + 1 :]
LIMIT = {"brass_candleholders": 12000, "gothic_coffee_table": 12000, "Lantern_01": 14000}
ONLY = {"brass_candleholders": "brass_candleholder_02"}
for name in NAMES:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath="%s/%s/%s.gltf" % (SRC, name, name))
    meshes = []
    for ob in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        if name in ONLY and not ob.name.startswith(ONLY[name]):
            bpy.data.objects.remove(ob)
            continue
        ob.data = ob.data.copy()
        ob.data.transform(ob.matrix_world)
        ob.parent = None
        ob.matrix_world = mathutils.Matrix.Identity(4)
        meshes.append(ob)
    pts = [v.co for o in meshes for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    shift = mathutils.Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))
    tris = sum(len(o.data.loop_triangles) or len(o.data.polygons) for o in meshes)
    for ob in meshes:
        ob.data.transform(shift)
        limit = LIMIT.get(name, 16000)
        if tris > limit:
            bpy.context.view_layer.objects.active = ob
            mod = ob.modifiers.new("d", "DECIMATE")
            mod.ratio = limit / tris
            bpy.ops.object.modifier_apply(modifier="d")
    size = [hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]]
    out = "%s/%s.glb" % (OUT, name.lower())
    bpy.ops.export_scene.gltf(
        filepath=out, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90,
        export_animations=False,
    )
    print("PROP", name.lower(), [round(s, 3) for s in size], os.path.getsize(out))
