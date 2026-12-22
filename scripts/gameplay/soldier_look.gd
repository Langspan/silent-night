## Clothes, skin and gear for the rigged soldier model, painted by role.
class_name SoldierLook
extends RefCounted

const SKIN := "res://scripts/gameplay/soldier_skin.gdshader"
const GEAR := "res://scripts/gameplay/soldier_gear.gdshader"

static var _meshes: Dictionary[Mesh, ArrayMesh] = {}

var body: SoldierBody


func _init(owner: SoldierBody) -> void:
	body = owner


func dress(mesh: MeshInstance3D) -> void:
	var label := mesh.name.to_lower()
	if label.contains("icosphere"):
		mesh.visible = false
		return
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if label.contains("eyebrow"):
		mesh.visible = body.role == SoldierBody.Role.ELF
		var brow := StandardMaterial3D.new()
		brow.albedo_texture = Look.texture("people/soldier_eyebrow_alpha.png")
		brow.albedo_color = Color(0.3, 0.24, 0.2)
		brow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mesh.set_surface_override_material(0, brow)
	elif label.contains("eyes"):
		var eye := StandardMaterial3D.new()
		eye.albedo_texture = Look.texture("people/soldier_eye_albedo.png")
		eye.roughness = 0.08
		mesh.set_surface_override_material(0, eye)
	elif label.contains("head"):
		mesh.mesh = _with_rest(mesh)
		mesh.set_surface_override_material(0, _skin())
	else:
		mesh.mesh = _with_rest(mesh)
		mesh.set_surface_override_material(0, _gear(mesh.mesh.surface_get_material(0)))


## Rebuilds a mesh with its standing-pose position in CUSTOM0 so shaders can paint by body part.
func _with_rest(node: MeshInstance3D) -> ArrayMesh:
	var source := node.mesh as ArrayMesh
	if _meshes.has(source):
		return _meshes[source]
	var out := ArrayMesh.new()
	out.blend_shape_mode = source.blend_shape_mode
	for i: int in source.get_blend_shape_count():
		out.add_blend_shape(source.get_blend_shape_name(i))
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var skin := node.skin
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	@warning_ignore("integer_division")
	var stride := bones.size() / points.size()
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var to_model := body.skeleton_to_model()
	var binds: Array[Transform3D] = []
	var fingers: Array[bool] = []
	for i: int in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = body.skeleton.find_bone(skin.get_bind_name(i))
		fingers.append(str(body.skeleton.get_bone_name(bone)).contains("Hand"))
		binds.append(to_model * body.skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(i))
	var rest := PackedFloat32Array()
	rest.resize(points.size() * 4)
	for v: int in points.size():
		var at := Vector3.ZERO
		for k: int in stride:
			var w := weights[v * stride + k]
			if w > 0.0:
				at += binds[bones[v * stride + k]] * points[v] * w
				if fingers[bones[v * stride + k]]:
					rest[v * 4 + 3] += w
		rest[v * 4] = at.x
		rest[v * 4 + 1] = at.y
		rest[v * 4 + 2] = at.z
	arrays[Mesh.ARRAY_CUSTOM0] = rest
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if stride == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var shapes := source.surface_get_blend_shape_arrays(0)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, flags)
	out.surface_set_material(0, source.surface_get_material(0))
	_meshes[source] = out
	return out


func _skin() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SKIN)
	var face := "us" if body.role == SoldierBody.Role.ELF else "ru"
	mat.set_shader_parameter("albedo_tex", Look.texture("people/soldier_face_albedo_%s.jpg" % face))
	mat.set_shader_parameter("normal_tex", Look.texture("people/soldier_face_normal.png"))
	mat.set_shader_parameter("orm_tex", Look.texture("people/soldier_face_orm_mask.png"))
	mat.set_shader_parameter("pore_tex", Look.texture("people/skin_pore_normal.png"))
	mat.set_shader_parameter("grain", Look.texture("plaster_orm.jpg"))
	mat.set_shader_parameter("balaclava", 1.0 if body.role == SoldierBody.Role.CAPTOR else 0.0)
	mat.set_shader_parameter("stubble", [0.0, 0.94, 0.53][body.seed_id % 3])
	if body.role == SoldierBody.Role.ELF:
		mat.set_shader_parameter("operator_id", float(body.seed_id % 3))
	return mat


func _gear(source: Material) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(GEAR)
	if body.role == SoldierBody.Role.ELF:
		mat.set_shader_parameter("unit_tex", Look.texture("unit.png"))
		# WHY: The tape rows follow Juniper, Birch and Hale in roster order.
		var agent := body.get_parent() as Agent
		var tape := ["Juniper", "Birch", "Hale"].find(agent.call_sign) if agent != null else -1
		mat.set_shader_parameter("operator_id", float(tape))
	var base := source as BaseMaterial3D
	mat.set_shader_parameter("albedo_tex", base.albedo_texture)
	mat.set_shader_parameter("normal_tex", base.normal_texture)
	mat.set_shader_parameter("orm_tex", base.roughness_texture)
	mat.set_shader_parameter("weave_tex", Look.texture("people/fabric_weave_normal.png"))
	mat.set_shader_parameter("zone_tex", Look.texture("people/soldier_lod0_zones.png"))
	mat.set_shader_parameter("grain", Look.texture("steel_orm.jpg"))
	var palette: Dictionary = {
		SoldierBody.Role.ELF:
		{
			"cloth_color": Color(0.62, 0.64, 0.64),
			"trouser_color": Color(0.58, 0.60, 0.60),
			"kit_color": Color(0.075, 0.115, 0.075),
			"helmet_color": Color(0.74, 0.73, 0.69),
			"boot_color": Color(0.05, 0.045, 0.04),
			"stripes": 1.0,
		},
		SoldierBody.Role.CAPTOR:
		{
			"cloth_color":
			[Color("68241d"), Color("285345"), Color("653431"), Color("38475b")][body.seed_id % 4],
			"trouser_color":
			[Color(0.09, 0.10, 0.12), Color(0.14, 0.14, 0.11)][(body.seed_id + 1) % 2],
			"kit_color": Color(0.045, 0.045, 0.048),
			"boot_color": Color(0.03, 0.028, 0.026),
			"hide_helmet": 1.0,
		},
	}[body.role]
	for key: String in palette:
		mat.set_shader_parameter(key, palette[key])
	return mat
