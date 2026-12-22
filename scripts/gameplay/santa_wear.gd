## Multiply the imported textures by marks fixed to the unposed vertices.
class_name SantaWear
extends RefCounted

static var _cache: Dictionary[Mesh,ArrayMesh] = {}


static func apply(node: MeshInstance3D) -> void:
	var source := node.mesh
	if source.get_surface_count() == 0:
		return
	var original := source.surface_get_material(0) as BaseMaterial3D
	if original == null:
		return
	var label := original.resource_name.to_lower()
	if (
		label
		not in [
			"santa_skin",
			"santa_beard",
			"santa_moustach",
			"santa_material",
			"santa_material_11",
			"santa_pants"
		]
	):
		return
	if _cache.has(source):
		node.mesh = _cache[source]
		return
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for v: Vector3 in points:
		var dye := Color.WHITE
		var grain := 0.5 + 0.5 * sin(v.x * 256.0 + sin(v.y * 119.0) * 2.0 + v.z * 67.0)
		if label == "santa_skin" and v.y > 1.52 and v.z > 0.035:
			var knock := Vector2((v.x - 0.038) / 0.047, (v.y - 1.631) / 0.033).length()
			dye = dye.lerp(
				Color("7f4b67"), (1.0 - smoothstep(0.16, 1.1, knock)) * (.78 + .14 * grain)
			)
			var cut := absf(v.y - 1.619 - (v.x + 0.047) * 0.32)
			dye = dye.lerp(
				Color("861f18"),
				(
					(1.0 - smoothstep(.0015, .007, cut))
					* (1.0 - smoothstep(.008, .025, absf(v.x + .044)))
				)
			)
		elif label == "santa_beard" or label == "santa_moustach":
			var streak := absf(v.x + .054 + (v.y - 1.54) * .32)
			var dirt := (1.0 - smoothstep(.01, .079, streak)) * smoothstep(.09, .15, v.z)
			dye = dye.lerp(Color("5c483b"), dirt * (.45 + .39 * grain))
		elif label != "santa_skin":
			var scuff := minf(
				v.distance_to(Vector3(.20, 1.29, .15)), v.distance_to(Vector3(-.18, .52, .18))
			)
			dye = dye.lerp(
				Color("442c26"), (1.0 - smoothstep(.035, .18, scuff)) * (.50 + .48 * grain)
			)
		colors.append(dye.srgb_to_linear())
	arrays[Mesh.ARRAY_COLOR] = colors
	var mat := original.duplicate() as BaseMaterial3D
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	_cache[source] = mesh
	node.mesh = mesh
