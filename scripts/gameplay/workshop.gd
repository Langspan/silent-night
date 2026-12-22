## Painted wooden parts share one draw per moving assembly. Dimensions in millimetres.
class_name Workshop
extends RefCounted

const BRASS := Color("e1a744")
const BLACK := Color("191821")
const IVORY := Color("f4dbab")
const RED := Color("b92720")
const GREEN := Color("135049")

var surface := SurfaceTool.new()
var _count := 0


func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func ball(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	var part := SphereMesh.new()
	part.radius = 0.5
	part.height = 2.0
	part.radial_segments = 16
	part.rings = 9
	_add(part, at, size * Vector3(1, 0.5, 1), color, turn)


func box(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	_add(BoxMesh.new(), at, size, color, turn)


func lathe(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO, taper := 1.0) -> void:
	var part := CylinderMesh.new()
	part.bottom_radius = 0.5
	part.height = 2.0
	part.radial_segments = 24
	part.top_radius = taper * 0.5
	part.rings = 0
	_add(part, at, size * Vector3(1, 0.5, 1), color, turn)


func hoop(at: Vector3, width: float, tint: Color) -> void:
	var part := TorusMesh.new()
	part.inner_radius = 0.32
	part.outer_radius = 0.5
	part.rings = 16
	part.ring_segments = 8
	_add(part, at, Vector3.ONE * width, tint, Vector3(PI / 2, 0, 0))


func _add(part: PrimitiveMesh, at: Vector3, size: Vector3, tint: Color, turn: Vector3) -> void:
	var data := part.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var rot := Basis.from_euler(turn)
	var offset := _count
	_count += points.size()
	for i: int in points.size():
		surface.set_normal((rot * (normals[i] / size)).normalized())
		surface.set_color(tint.srgb_to_linear())
		surface.add_vertex((at + rot * (points[i] * size)) * 0.001)
	for index: int in data[Mesh.ARRAY_INDEX]:
		surface.add_index(offset + index)


func finish(parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var finish_mat := ShaderMaterial.new()
	finish_mat.shader = preload("res://scripts/gameplay/lacquer.gdshader")
	mesh.mesh = surface.commit()
	mesh.material_override = finish_mat
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mesh.position = at * 0.001
	parent.add_child(mesh)
	return mesh
