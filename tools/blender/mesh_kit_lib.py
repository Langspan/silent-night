#!/usr/bin/env python3
"""Generic headless Blender hard-surface & architectural mesh library.

Provides reusable, game-agnostic building blocks extracted from studio production:
- Beveled primitives (boxes, cylinders, spheres, struts, rods, swept tube paths, bolt rows)
- Recessed/raised panel seams and panel grids
- Full-assembly BVH vertex-color baking (COLOR_0: R=AO, G=convex edge wear, B=normalized height)
- Hierarchy-preserving LOD1 decimation (keeps named aiming/animation child nodes intact)
- Watertight voxel-remeshed ShadowProxy generation
- Godot import pitfall checks (flags *_vehicle node names)
- Canonical Godot-ready GLB export settings (+Y up, COLOR_0 preserved)

Self-check (requires Blender):
    blender -b -P tools/blender/mesh_kit_lib.py -- --self-test /tmp/mesh_kit_test
"""

import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

AO_SAMPLES = 28
AO_MAX_DIST = 4.0
LOD_MODE = False


def clear_scene():
    """Reset Blender to an empty factory scene."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color=(0.5, 0.5, 0.5), metallic=0.1, roughness=0.75):
    """Create or replace a Principled BSDF material with flat PBR defaults."""
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (base_color[0], base_color[1], base_color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_empty(name, loc=(0.0, 0.0, 0.0), parent=None):
    """Create a named Empty pivot object (e.g. Hull, Turret, Gun, Muzzle)."""
    obj = bpy.data.objects.new(name, None)
    obj.location = Vector(loc)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse = Matrix.Identity(4)
    return obj


class MeshBuilder:
    """Accumulates beveled hard-surface and architectural subparts around a local pivot."""

    def __init__(self, name, mats, origin=(0.0, 0.0, 0.0)):
        self.name = name
        self.mats = mats
        self.origin = Vector(origin)
        self.bm = bmesh.new()
        self.mat_order = []
        self.mat_map = {}

    def mat_idx(self, mat_name):
        if mat_name not in self.mat_map:
            if mat_name not in self.mats:
                self.mats[mat_name] = make_material(mat_name)
            self.mat_map[mat_name] = len(self.mat_order)
            self.mat_order.append(self.mats[mat_name])
        return self.mat_map[mat_name]

    def _finish_verts(self, verts, mat_name, smooth=False, xform=None):
        vset = set(verts)
        if xform is not None:
            for v in verts:
                v.co = xform @ v.co
        for v in verts:
            v.co -= self.origin
        midx = self.mat_idx(mat_name)
        seen = set()
        for v in verts:
            for f in v.link_faces:
                if f not in seen and all(fv in vset for fv in f.verts):
                    seen.add(f)
                    f.material_index = midx
                    f.smooth = smooth
        return seen

    def add_box(self, center, size, mat_name="Default", rot_deg=(0.0, 0.0, 0.0), bevel=0.0):
        """Add an optionally beveled rectangular solid."""
        ret = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = ret["verts"]
        sx, sy, sz = size
        rot_rad = tuple(math.radians(a) for a in rot_deg)
        xf = (
            Matrix.Translation(Vector(center))
            @ Euler(rot_rad, "XYZ").to_matrix().to_4x4()
            @ Matrix.Diagonal((sx, sy, sz, 1.0))
        )
        eff_bevel = 0.0 if LOD_MODE else min(bevel, min(sx, sy, sz) * 0.35)
        if eff_bevel > 0.0:
            vset = set(verts)
            edges = list(
                {e for v in verts for e in v.link_edges if all(ev in vset for ev in e.verts)}
            )
            for v in verts:
                v.co = xf @ v.co
            bev = bmesh.ops.bevel(
                self.bm,
                geom=edges,
                offset=eff_bevel,
                segments=1,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
            all_verts = [v for v in (vset | set(bev.get("verts", []))) if v.is_valid]
            self._finish_verts(all_verts, mat_name, smooth=False, xform=None)
        else:
            self._finish_verts(verts, mat_name, smooth=False, xform=xf)

    def add_cylinder(
        self,
        center,
        r1,
        r2,
        height,
        mat_name="Default",
        segments=14,
        rot_deg=(0.0, 0.0, 0.0),
        smooth=True,
    ):
        """Add a capped cylinder or frustum."""
        eff_segs = max(6, segments // 2) if LOD_MODE else segments
        ret = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=eff_segs,
            radius1=r1,
            radius2=r2,
            depth=height,
        )
        rot_rad = tuple(math.radians(a) for a in rot_deg)
        xf = Matrix.Translation(Vector(center)) @ Euler(rot_rad, "XYZ").to_matrix().to_4x4()
        self._finish_verts(ret["verts"], mat_name, smooth=smooth, xform=xf)

    def add_sphere(self, center, radius, mat_name="Default", segments=14, rings=8, scale=(1, 1, 1)):
        """Add a UV sphere with optional axis scaling."""
        eff_segs = max(8, segments // 2) if LOD_MODE else segments
        eff_rings = max(5, rings // 2) if LOD_MODE else rings
        ret = bmesh.ops.create_uvsphere(
            self.bm, u_segments=eff_segs, v_segments=eff_rings, radius=radius
        )
        xf = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
        self._finish_verts(ret["verts"], mat_name, smooth=True, xform=xf)

    def add_strut(self, p0, p1, width, height, mat_name="Default"):
        """Add a rectangular beam connecting two 3D points."""
        a, b = Vector(p0), Vector(p1)
        delta = b - a
        length = delta.length
        if length < 1e-4:
            return
        axis_y = delta.normalized()
        ref_up = Vector((0.0, 0.0, 1.0)) if abs(axis_y.z) < 0.95 else Vector((1.0, 0.0, 0.0))
        axis_x = axis_y.cross(ref_up).normalized()
        axis_z = axis_x.cross(axis_y).normalized()
        rot_m = Matrix((axis_x, axis_y, axis_z)).transposed().to_4x4()
        xf = Matrix.Translation((a + b) * 0.5) @ rot_m @ Matrix.Diagonal((width, length, height, 1.0))
        ret = bmesh.ops.create_cube(self.bm, size=1.0)
        self._finish_verts(ret["verts"], mat_name, smooth=False, xform=xf)

    def add_rod(self, p0, p1, radius, mat_name="Default", segments=10, smooth=True):
        """Add a cylindrical rod connecting two 3D points."""
        a, b = Vector(p0), Vector(p1)
        delta = b - a
        length = delta.length
        if length < 1e-4:
            return
        axis_z = delta.normalized()
        ref = Vector((0.0, 0.0, 1.0)) if abs(axis_z.z) < 0.95 else Vector((1.0, 0.0, 0.0))
        axis_x = ref.cross(axis_z).normalized()
        axis_y = axis_z.cross(axis_x).normalized()
        rot_m = Matrix((axis_x, axis_y, axis_z)).transposed().to_4x4()
        xf = Matrix.Translation((a + b) * 0.5) @ rot_m
        eff_segs = max(4, segments // 2) if LOD_MODE else segments
        ret = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=eff_segs,
            radius1=radius,
            radius2=radius,
            depth=length,
        )
        self._finish_verts(ret["verts"], mat_name, smooth=smooth, xform=xf)

    def add_tube_path(self, points, radius, mat_name="Default", segs=8):
        """Sweep a circular tube along a 3D polyline (for cables, hoses, or pipes)."""
        if len(points) < 2:
            return
        eff_segs = max(4, segs // 2) if LOD_MODE else segs
        pts = [Vector(p) - self.origin for p in points]
        rings = []
        midx = self.mat_idx(mat_name)
        for i, p in enumerate(pts):
            if i == 0:
                tangent = (pts[1] - pts[0]).normalized()
            elif i == len(pts) - 1:
                tangent = (pts[-1] - pts[-2]).normalized()
            else:
                tangent = (pts[i + 1] - pts[i - 1]).normalized()
            if tangent.length_squared < 1e-6:
                tangent = Vector((0.0, 1.0, 0.0))
            up = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
            side = tangent.cross(up).normalized()
            binorm = side.cross(tangent).normalized()
            ring = []
            for s in range(eff_segs):
                ang = (2.0 * math.pi * s) / eff_segs
                v_pos = p + (side * math.cos(ang) + binorm * math.sin(ang)) * radius
                ring.append(self.bm.verts.new(v_pos))
            rings.append(ring)
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for s in range(eff_segs):
                sn = (s + 1) % eff_segs
                try:
                    f = self.bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                    f.material_index = midx
                    f.smooth = True
                except ValueError:
                    pass
        for cap_ring, rev in ((rings[0], True), (rings[-1], False)):
            try:
                f = self.bm.faces.new(tuple(reversed(cap_ring)) if rev else tuple(cap_ring))
                f.material_index = midx
            except ValueError:
                pass

    def add_panel_seam(self, p0, p1, normal_dir, width=0.016, depth=0.014, mat_name="Seam_Dark"):
        """Place a crisp dark panel line strip along a surface normal (omitted in LOD_MODE)."""
        if LOD_MODE:
            return
        a, b = Vector(p0), Vector(p1)
        n = Vector(normal_dir).normalized()
        delta = b - a
        length = delta.length
        if length < 1e-4:
            return
        axis_y = delta.normalized()
        axis_x = axis_y.cross(n).normalized()
        axis_z = axis_x.cross(axis_y).normalized()
        rot_m = Matrix((axis_x, axis_y, axis_z)).transposed().to_4x4()
        xf = (
            Matrix.Translation((a + b) * 0.5 + n * (depth * 0.5))
            @ rot_m
            @ Matrix.Diagonal((width, length, depth, 1.0))
        )
        ret = bmesh.ops.create_cube(self.bm, size=1.0)
        self._finish_verts(ret["verts"], mat_name, smooth=False, xform=xf)

    def add_panel_grid(
        self,
        center,
        u_dir,
        v_dir,
        u_size,
        v_size,
        cols,
        rows,
        mat_name="Default",
        gap=0.015,
        thickness=0.02,
        bevel=0.005,
    ):
        """Tile a flat surface with beveled rectangular armor/cladding panels separated by seams."""
        u_ax = Vector(u_dir).normalized()
        v_ax = Vector(v_dir).normalized()
        n_ax = u_ax.cross(v_ax).normalized()
        cell_u = u_size / float(max(cols, 1))
        cell_v = v_size / float(max(rows, 1))
        pw = max(cell_u - gap, 0.01)
        ph = max(cell_v - gap, 0.01)
        rot_m = Matrix((u_ax, v_ax, n_ax)).transposed()
        rot_deg = tuple(math.degrees(a) for a in rot_m.to_euler("XYZ"))
        base = Vector(center)
        for r in range(rows):
            for c in range(cols):
                uo = (c + 0.5) * cell_u - u_size * 0.5
                vo = (r + 0.5) * cell_v - v_size * 0.5
                p = base + u_ax * uo + v_ax * vo + n_ax * (thickness * 0.5)
                self.add_box(p, (pw, ph, thickness), mat_name=mat_name, rot_deg=rot_deg, bevel=bevel)

    def add_bolt_row(self, start, end, count, radius=0.022, depth=0.022, rot_deg=(0, 0, 0), mat_name="Steel_Dark"):
        """Place evenly spaced hex bolts along a line segment (omitted in LOD_MODE)."""
        if LOD_MODE:
            return
        p0, p1 = Vector(start), Vector(end)
        for i in range(count):
            t = 0.0 if count <= 1 else float(i) / float(count - 1)
            self.add_cylinder(p0.lerp(p1, t), radius, radius, depth, mat_name=mat_name, segments=6, rot_deg=rot_deg, smooth=False)

    def finalize(self, parent=None, split_sharp_deg=40.0):
        """Triangulate, compute outward normals, create UVMap, and link the Blender mesh object."""
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.normal_update()
        if split_sharp_deg is not None:
            self.bm.edges.ensure_lookup_table()
            thresh = math.radians(split_sharp_deg)
            sharp = [
                e
                for e in self.bm.edges
                if len(e.link_faces) == 2
                and math.acos(max(-1.0, min(1.0, e.link_faces[0].normal.dot(e.link_faces[1].normal)))) > thresh
            ]
            if sharp:
                bmesh.ops.split_edges(self.bm, edges=sharp)
        mesh = bpy.data.meshes.new(f"{self.name}_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mat in self.mat_order:
            mesh.materials.append(mat)
        if not mesh.uv_layers:
            mesh.uv_layers.new(name="UVMap")
        mesh.update()
        mesh.validate(verbose=False)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        if parent is not None:
            bpy.context.view_layer.update()
            obj.parent = parent
            obj.matrix_parent_inverse = Matrix.Identity(4)
            obj.location = self.origin - parent.matrix_world.translation
        else:
            obj.location = self.origin
        return obj


def _fibonacci_hemisphere(n):
    dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n):
        z = (i + 0.5) / n
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * i
        dirs.append(Vector((math.cos(theta) * r, math.sin(theta) * r, z)))
    return dirs


def bake_ao_wear_height(mesh_objs, ao_samples=AO_SAMPLES, ao_max_dist=AO_MAX_DIST):
    """Bake COLOR_0 (R=geometric AO, G=convex edge wear, B=normalized height) across `mesh_objs`."""
    bpy.context.view_layer.update()
    bm_all = bmesh.new()
    z_min, z_max = 1e9, -1e9
    for obj in mesh_objs:
        mw = obj.matrix_world
        tmp = bmesh.new()
        tmp.from_mesh(obj.data)
        for v in tmp.verts:
            wp = mw @ v.co
            z_min = min(z_min, wp.z)
            z_max = max(z_max, wp.z)
        bmesh.ops.transform(tmp, matrix=mw, verts=tmp.verts)
        bmesh.ops.triangulate(tmp, faces=tmp.faces)
        me_tmp = bpy.data.meshes.new("_bvh_tmp")
        tmp.to_mesh(me_tmp)
        tmp.free()
        bm_all.from_mesh(me_tmp)
        bpy.data.meshes.remove(me_tmp)
    bvh = BVHTree.FromBMesh(bm_all)
    bm_all.free()

    z_span = max(z_max - z_min, 0.25)
    hemi = _fibonacci_hemisphere(ao_samples)
    for obj in mesh_objs:
        me = obj.data
        mw = obj.matrix_world
        nrm_m = mw.to_3x3().inverted_safe().transposed()
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        vert_col = {}
        for v in bm.verts:
            wp = mw @ v.co
            wn = (nrm_m @ v.normal).normalized()
            if wn.length_squared < 0.01:
                wn = Vector((0.0, 0.0, 1.0))
            ref = Vector((0.0, 0.0, 1.0)) if abs(wn.z) < 0.9 else Vector((1.0, 0.0, 0.0))
            tx = wn.cross(ref).normalized()
            ty = wn.cross(tx).normalized()
            origin = wp + wn * 0.03
            hits = sum(
                1
                for d in hemi
                if bvh.ray_cast(origin, (tx * d.x + ty * d.y + wn * d.z).normalized(), ao_max_dist)[0]
                is not None
            )
            ao = max(0.14, min(1.0, 1.0 - (hits / float(ao_samples)) * 0.88))
            convex = 0.0
            for e in v.link_edges:
                if len(e.link_faces) == 2:
                    n1, n2 = e.link_faces[0].normal, e.link_faces[1].normal
                    ang = math.acos(max(-1.0, min(1.0, n1.dot(n2))))
                    other = e.other_vert(v)
                    mid = (v.co + other.co) * 0.5
                    fc = (
                        e.link_faces[0].calc_center_median() + e.link_faces[1].calc_center_median()
                    ) * 0.5
                    if (mid - fc).dot(n1 + n2) > 0.0:
                        convex = max(convex, min(1.0, ang / (math.pi * 0.55)))
            h_norm = max(0.0, min(1.0, (wp.z - z_min) / z_span))
            vert_col[v.index] = (ao, convex, h_norm, 1.0)
        col_layer = bm.loops.layers.color.verify()
        for f in bm.faces:
            for loop in f.loops:
                loop[col_layer] = vert_col[loop.vert.index]
        bm.to_mesh(me)
        bm.free()
        if me.color_attributes:
            me.color_attributes.active_color = me.color_attributes[0]
            me.color_attributes.render_color_index = 0
        me.update()


def collect_hierarchy(root_obj):
    out = [root_obj]
    for ch in root_obj.children:
        out.extend(collect_hierarchy(ch))
    return out


def count_tris(objs):
    total = 0
    for obj in objs:
        if obj.type != "MESH":
            continue
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
    return total


def measure_gltf_size(objs):
    """Return [X, Y, Z] size in meters in glTF Y-up coordinates (Blender Z -> glTF Y)."""
    bpy.context.view_layer.update()
    xs, ys, zs = [], [], []
    for obj in objs:
        if obj.type != "MESH":
            continue
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wp = mw @ v.co
            xs.append(wp.x)
            ys.append(wp.z)
            zs.append(-wp.y)
    if not xs:
        return [0.0, 0.0, 0.0]
    return [round(max(xs) - min(xs), 3), round(max(ys) - min(ys), 3), round(max(zs) - min(zs), 3)]


def check_godot_node_names(objs):
    """Return any object names ending in '_vehicle' (Godot turns those into VehicleBody3D)."""
    return [o.name for o in objs if o.name.lower().endswith("_vehicle")]


def clone_hierarchy_decimated(src_root, lod_ratio=0.45, min_polys=40):
    """Duplicate a node hierarchy (preserving child names & pivots) and collapse-decimate meshes."""
    def _clone(src, parent_copy):
        if src.type == "MESH":
            cp = src.copy()
            cp.data = src.data.copy()
        else:
            cp = bpy.data.objects.new(src.name, None)
        cp.name = src.name
        cp.location = src.location.copy()
        cp.rotation_euler = src.rotation_euler.copy()
        cp.scale = src.scale.copy()
        bpy.context.collection.objects.link(cp)
        if parent_copy is not None:
            cp.parent = parent_copy
            cp.matrix_parent_inverse = Matrix.Identity(4)
        for ch in src.children:
            _clone(ch, cp)
        return cp

    lod_root = _clone(src_root, None)
    for o in collect_hierarchy(lod_root):
        if o.type != "MESH" or len(o.data.polygons) < min_polys:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        dec = o.modifiers.new(name="LodDecimate", type="DECIMATE")
        dec.decimate_type = "COLLAPSE"
        dec.ratio = max(0.05, min(1.0, lod_ratio))
        dec.delimit = {"MATERIAL"}
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=dec.name)
        o.data.validate(verbose=False)
    bpy.context.view_layer.update()
    return lod_root


def make_shadow_proxy(
    src_obj,
    proxy_name="ShadowProxy",
    target_tris=180,
    voxel_size=0.22,
    shrink=0.98,
    shadow_mat=None,
    parent_obj=None,
):
    """Build a watertight low-poly voxel-remeshed shadow proxy shrunk slightly inside the hull."""
    if src_obj is None or src_obj.type != "MESH" or count_tris([src_obj]) == 0:
        return None
    if shadow_mat is None:
        shadow_mat = make_material("Shadow_Proxy", (0.2, 0.2, 0.2), 0.0, 1.0)
    parent = parent_obj if parent_obj is not None else src_obj
    dup = src_obj.copy()
    dup.data = src_obj.data.copy()
    dup.name = proxy_name
    dup.data.name = proxy_name + "_Mesh"
    bpy.context.collection.objects.link(dup)
    bpy.context.view_layer.update()
    dup.parent = parent
    dup.matrix_parent_inverse = parent.matrix_world.inverted()
    dup.matrix_world = src_obj.matrix_world.copy()

    bpy.ops.object.select_all(action="DESELECT")
    dup.select_set(True)
    bpy.context.view_layer.objects.active = dup

    rm = dup.modifiers.new(name="ShadowRemesh", type="REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = voxel_size
    rm.adaptivity = 0.0
    bpy.ops.object.modifier_apply(modifier=rm.name)

    after_remesh = count_tris([dup])
    if after_remesh > target_tris:
        dec = dup.modifiers.new(name="ShadowDecimate", type="DECIMATE")
        dec.decimate_type = "COLLAPSE"
        dec.ratio = max(0.005, min(1.0, float(target_tris) / float(max(after_remesh, 1))))
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=dec.name)

    for v in dup.data.vertices:
        v.co *= shrink
    dup.data.materials.clear()
    dup.data.materials.append(shadow_mat)
    while dup.data.color_attributes:
        dup.data.color_attributes.remove(dup.data.color_attributes[0])
    while dup.data.uv_layers:
        dup.data.uv_layers.remove(dup.data.uv_layers[0])
    dup.data.validate(verbose=False)
    dup.data.update()
    return dup


def export_glb(root_obj, out_path, copyright_str, vertex_color_mode="ACTIVE"):
    """Export `root_obj` hierarchy to a Godot-ready GLB (+Y up, COLOR_0 preserved)."""
    objs = collect_hierarchy(root_obj)
    bad = check_godot_node_names(objs)
    if bad:
        raise ValueError(f"Forbidden Godot '*_vehicle' node names found: {bad}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root_obj
    out_path = Path(out_path)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color=vertex_color_mode,
        export_all_vertex_colors=True,
        export_materials="EXPORT",
        export_yup=True,
        export_copyright=copyright_str,
    )


def _run_self_test(out_dir):
    out_dir = Path(out_dir)
    clear_scene()
    mats = {
        "Body": make_material("Body", (0.45, 0.48, 0.50), 0.15, 0.72),
        "Steel_Dark": make_material("Steel_Dark", (0.18, 0.19, 0.21), 0.75, 0.45),
        "Seam_Dark": make_material("Seam_Dark", (0.08, 0.08, 0.09), 0.2, 0.9),
    }
    root = make_empty("PropRoot")
    hull_b = MeshBuilder("Hull", mats)
    hull_b.add_box((0.0, 0.0, 0.6), (2.4, 4.0, 1.2), mat_name="Body", bevel=0.06)
    hull_b.add_panel_grid((0.0, 0.0, 1.2), (1, 0, 0), (0, 1, 0), 2.1, 3.6, 2, 3, mat_name="Body")
    hull_b.add_panel_seam((-1.2, -1.5, 0.6), (-1.2, 1.5, 0.6), (-1, 0, 0))
    hull_b.add_bolt_row((-1.0, -1.6, 1.24), (1.0, -1.6, 1.24), 6)
    hull_b.add_tube_path([(1.22, -1.2, 0.7), (1.28, 0.0, 0.55), (1.22, 1.2, 0.7)], 0.03, mat_name="Steel_Dark")
    hull = hull_b.finalize(parent=root)

    turret_b = MeshBuilder("Turret", mats, origin=(0.0, 0.0, 1.25))
    turret_b.add_box((0.0, 0.0, 1.55), (1.4, 1.8, 0.6), mat_name="Body", bevel=0.05)
    turret_b.add_cylinder((0.0, -1.3, 1.55), 0.07, 0.06, 1.4, mat_name="Steel_Dark", rot_deg=(90, 0, 0))
    turret = turret_b.finalize(parent=hull)
    make_empty("Muzzle", loc=(0.0, -2.0, 0.30), parent=turret)

    hq_meshes = [o for o in collect_hierarchy(root) if o.type == "MESH"]
    bake_ao_wear_height(hq_meshes, ao_samples=12)
    hq_tris = count_tris(hq_meshes)
    size_m = measure_gltf_size(hq_meshes)
    hq_path = out_dir / "selftest_hq.glb"
    export_glb(root, hq_path, "CC0 mesh_kit_lib self-test")

    lod_root = clone_hierarchy_decimated(root, lod_ratio=0.45)
    lod_hull = next(o for o in collect_hierarchy(lod_root) if o.name.startswith("Hull"))
    proxy = make_shadow_proxy(lod_hull, "ShadowProxy", target_tris=120, voxel_size=0.22)
    lod_vis = [o for o in collect_hierarchy(lod_root) if o.type == "MESH" and o != proxy]
    lod_tris = count_tris(lod_vis)
    proxy_tris = count_tris([proxy])
    lod_path = out_dir / "selftest_lod1.glb"
    export_glb(lod_root, lod_path, "CC0 mesh_kit_lib self-test")

    assert hq_path.exists() and lod_path.exists()
    assert lod_tris < hq_tris, f"expected LOD1 ({lod_tris}) < HQ ({hq_tris})"
    assert 0 < proxy_tris <= 240, f"unexpected ShadowProxy tri count: {proxy_tris}"
    print(
        json.dumps(
            {
                "ok": True,
                "hq_tris": hq_tris,
                "lod1_tris": lod_tris,
                "shadow_proxy_tris": proxy_tris,
                "size_m": size_m,
            }
        )
    )


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if "--self-test" in argv:
        idx = argv.index("--self-test")
        target = argv[idx + 1] if idx + 1 < len(argv) else "/tmp/mesh_kit_selftest"
        _run_self_test(target)
