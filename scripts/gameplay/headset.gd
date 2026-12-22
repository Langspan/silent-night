## A single mesh carried on the same head attachment as the ears.
class_name Headset
extends RefCounted


static func make(id: int) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rubber := Color("242524")
	var brass := Color("cc9451")
	var side := -1.0 if id == 5 else 1.0
	var path := PackedVector3Array(
		[
			Vector3(0.085, 0.022, 0.048),
			Vector3(0.091, -0.019, 0.050),
			Vector3(0.092, -0.046, 0.068),
			Vector3(0.078, -0.058, 0.107),
			Vector3(0.041, -0.061, 0.125),
			Vector3(0.024, -0.061, 0.127)
		]
	)
	for i: int in path.size():
		path[i] *= Vector3(side, 1, 1)
	for i: int in range(1, path.size()):
		_segment(surface, path[i - 1], path[i], 0.0029, rubber)
	_segment(surface, path[1], path[1] + Vector3.RIGHT * 0.009 * side, 0.014, rubber)
	_segment(
		surface,
		path[1] + Vector3.RIGHT * 0.009 * side,
		path[1] + Vector3.RIGHT * 0.010 * side,
		0.009,
		brass
	)
	_segment(surface, path[4], path[5], 0.008, rubber)
	_segment(surface, path[4], path[4].lerp(path[5], 0.14), 0.0083, brass)
	var result := MeshInstance3D.new()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.56
	result.mesh = surface.commit()
	result.material_override = finish
	return result


static func _segment(surface: SurfaceTool, a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 10
	tube.rings = 0
	tube.top_radius = r
	tube.bottom_radius = r
	tube.height = a.distance_to(b) + 0.001
	var arrays := tube.get_mesh_arrays()
	var axis := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		surface.set_color(c)
		surface.set_normal(axis * (arrays[Mesh.ARRAY_NORMAL][i] as Vector3))
		surface.add_vertex(axis * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3) + (a + b) * 0.5)
