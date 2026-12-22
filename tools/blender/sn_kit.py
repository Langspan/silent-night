"""Small modelling kit shared by the Silent Night Blender builders. Coordinates are Godot metres."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    return m


class Part:
    """One exported object. Shapes are added in local space, then placed with x, y, z, rot."""

    def __init__(self, name, x=0.0, y=0.0, z=0.0, rot=0.0):
        self.name = name
        self.mats = []
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.wear = self.bm.loops.layers.color.new("Color")
        a = math.radians(rot)
        self.place = Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, "Y")

    def slot(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def take(self, src, mat, xf=None, smooth=True, uv=True, pick=None, edges=()):
        """Merge a temporary bmesh with box-projected UVs. Bevel faces get red vertex color for edge wear."""
        worn = {f.index for f in edges}
        if xf is not None:
            src.transform(xf)
        src.normal_update()
        vs = {v: self.bm.verts.new(self.place @ v.co) for v in src.verts}
        old = src.loops.layers.uv.active
        for f in src.faces:
            try:
                g = self.bm.faces.new([vs[v] for v in f.verts])
            except ValueError:
                continue
            g.material_index = self.slot(pick(f) if pick else mat)
            g.smooth = smooth
            w = 1.0 if f.index in worn else 0.0
            for b in g.loops:
                b[self.wear] = (w, w, w, 1)
            n = f.normal
            for a, b in zip(f.loops, g.loops):
                p = a.vert.co
                if not uv and old:
                    b[self.uv].uv = a[old].uv
                elif abs(n.y) >= max(abs(n.x), abs(n.z)):
                    b[self.uv].uv = (p.x, p.z)
                elif abs(n.x) > abs(n.z):
                    b[self.uv].uv = (p.z, p.y)
                else:
                    b[self.uv].uv = (p.x, p.y)
        src.free()

    def box(self, mat, c, s, bevel=0.0, tilt=None, seg=2, pick=None):
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=1)
        bmesh.ops.scale(t, vec=s, verts=t.verts)
        worn = ()
        if bevel > 0:
            b = min(bevel, min(s) * 0.45)
            worn = bmesh.ops.bevel(t, geom=t.edges[:], offset=b, segments=seg, profile=0.5, affect="EDGES")["faces"]
            t.faces.index_update()
        xf = Matrix.Translation(c)
        if tilt:
            for axis, deg in tilt:
                xf = xf @ Matrix.Rotation(math.radians(deg), 4, axis)
        self.take(t, mat, xf, pick=pick, edges=worn)

    def cyl(self, mat, a, b, r0, r1=None, seg=16, caps=True):
        a, b = Vector(a), Vector(b)
        d = b - a
        t = bmesh.new()
        bmesh.ops.create_cone(t, cap_ends=caps, segments=seg, radius1=r0,
                              radius2=r0 if r1 is None else r1, depth=d.length)
        self.take(t, mat, Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())

    def ball(self, mat, c, r, seg=16, squash=(1, 1, 1)):
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=seg, v_segments=max(6, seg // 2), radius=r)
        self.take(t, mat, Matrix.Translation(c) @ Matrix.Diagonal((*squash, 1)))

    def lathe(self, mat, c, profile, seg=20):
        """Spin (radius, height) pairs around +Y at c."""
        t = bmesh.new()
        rings = [[t.verts.new((r * math.cos(i * math.tau / seg), h, r * math.sin(i * math.tau / seg)))
                  for i in range(seg)] for r, h in profile]
        for lo, hi in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                t.faces.new((lo[i], hi[i], hi[j], lo[j]))
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        self.take(t, mat, Matrix.Translation(c))

    def cushion(self, mat, c, s, puff=0.35, tilt=None, wrinkle=0.0):
        """A soft pillow: a dense cube pulled toward an ellipsoid with slight sag."""
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=2)
        bmesh.ops.subdivide_edges(t, edges=t.edges[:], cuts=9, use_grid_fill=True)
        for v in t.verts:
            p = v.co.copy()
            n = p.normalized() * 1.18
            q = p.lerp(n, puff)
            edge = 1 - 0.20 * (p.x * p.x * p.z * p.z)
            q.y *= edge
            w = wrinkle * math.sin(p.x * 9 + p.z * 7) * math.cos(p.z * 11 - p.x * 4)
            v.co = Vector((q.x * s[0] / 2, q.y * s[1] / 2 + w, q.z * s[2] / 2))
        xf = Matrix.Translation(c)
        if tilt:
            for axis, deg in tilt:
                xf = xf @ Matrix.Rotation(math.radians(deg), 4, axis)
        self.take(t, mat, xf)

    def quad(self, mat, pts, uvs=None):
        t = bmesh.new()
        layer = t.loops.layers.uv.new("UVMap")
        f = t.faces.new([t.verts.new(p) for p in pts])
        if uvs:
            for loop, uv in zip(f.loops, uvs):
                loop[layer].uv = uv
        self.take(t, mat, uv=uvs is None, smooth=False)

    def build(self, angle=38):
        """Bake into a Blender object, converting Godot Y-up to Blender Z-up."""
        me = bpy.data.meshes.new(self.name)
        self.bm.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(material(m))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(ob)
        if hasattr(me, "set_sharp_from_angle"):
            me.set_sharp_from_angle(angle=math.radians(angle))
        return ob


def export(path, **extra):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_apply=True,
                              export_yup=True, export_tangents=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, **extra)
    print("GLB", path)


def fuse(ob, voxel=0.0022, passes=6):
    """Voxel-remesh overlapping shapes into one smooth skin."""
    m = ob.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size, m.use_smooth_shade = "VOXEL", voxel, True
    s = ob.modifiers.new("s", "SMOOTH")
    s.iterations, s.factor = passes, 0.5
    d = ob.modifiers.new("d", "DECIMATE")
    d.ratio = 0.35
    bpy.context.view_layer.objects.active = ob
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    mats = [x for x in ob.data.materials]
    ob.modifiers.clear()
    ob.data = me
    me.materials.clear()
    me.materials.append(mats[0])
    layer = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for poly in me.polygons:
        poly.use_smooth = True
        n = poly.normal
        for li in poly.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            if abs(n.x) > max(abs(n.y), abs(n.z)):
                layer.data[li].uv = (c.y, c.z)
            elif abs(n.z) > abs(n.y):
                layer.data[li].uv = (c.x, c.y)
            else:
                layer.data[li].uv = (c.x, c.z)
    return ob
