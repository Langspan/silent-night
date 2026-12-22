## A blunt strap cutter carried in the same channel as the rappel line.
class_name RescueHook
extends Node3D


func _ready() -> void:
	visible = false
	var rubber := Color("252726")
	var alloy := Color("e0ddc7")
	var red := Color("bc3527")
	_piece(Vector3.ZERO, Vector3(0.026, 0.027, 0.15), rubber)
	for side: float in [-1.0, 1.0]:
		_piece(Vector3(0, 0, 0.068 * side), Vector3(0.031, 0.036, 0.014), red)
	_piece(Vector3(0, -0.004, 0.127), Vector3(0.014, 0.026, 0.112), red)
	_piece(Vector3(0, 0.002, 0.17), Vector3(0.009, 0.035, 0.035), alloy, 0.45)
	_piece(Vector3(0, 0.014, 0.183), Vector3(0.015, 0.056, 0.017), red, 0.32)
	_piece(Vector3(0, 0.038, 0.177), Vector3(0.014, 0.012, 0.045), red, -0.14)
	for i: int in 3:
		_piece(Vector3(0, -0.004, 0.092 + i * 0.009), Vector3(0.015, 0.027, 0.003), rubber)


func _piece(at: Vector3, size: Vector3, tint: Color, angle: float = 0.0) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var finish := StandardMaterial3D.new()
	finish.albedo_color = tint
	finish.roughness = 0.44
	mesh.material = finish
	part.mesh = mesh
	part.layers = 1 | PlayerHands.FILL_LAYER
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	part.rotation.x = angle
	add_child(part)
