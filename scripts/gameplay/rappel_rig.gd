## First-person climbing kit. Mounted to the insertion bearing so free look moves only the head.
class_name RappelRig
extends Node3D

const EYELET := Vector3(-.13, -.545, -.27)
const OUTLET := Vector3(-.077, -.539, -.27)
const BRAKE := Vector3(.304, -.653, -.018)
var _player: Player
var _line: MeshInstance3D
var _hook: float
var _brake: MeshInstance3D
var _lower: MeshInstance3D
var _tail: MeshInstance3D
var _carbine: Node3D
var _trigger: Node3D
var _cord := ShaderMaterial.new()
var _vest := Node3D.new()
var _sleeve: MeshInstance3D
var _slide := 0.
var _last := 0.
var _angle := Basis.IDENTITY


func fit(player: Player, line: MeshInstance3D, angle: Basis) -> void:
	_player = player
	_angle = angle
	_line = line
	_hook = line.position.y + line.mesh.height * .5
	_last = player.position.y
	_cord.shader = preload("res://scripts/gameplay/cord.gdshader")
	line.material_override = _cord
	_carbine = player.hands.carbine
	_trigger = player.hands.find_child("HandR", true, false)
	_carbine.hide()
	_trigger.hide()
	_brake = player.hands.find_child("HandL", true, false).duplicate() as MeshInstance3D
	for item: Node in _brake.get_children():
		item.free()
	add_child(_brake)
	_brake.name = "Brake"
	_brake.set_instance_shader_parameter("support_arm", 2.)
	_brake.set_instance_shader_parameter("rappel", 1.)
	_brake.extra_cull_margin = .85
	_device()
	FlightSuit.arm(self, false)
	_sleeve = FlightSuit.arm(self, true)
	add_child(_vest)
	FlightSuit.harness(_vest)
	_lower = _strand()
	_tail = _strand()
	_update_kit(0.)


func _device() -> void:
	var p := Workshop.new()
	var alloy := Color("d2a254")
	var steel := Color("8796a2")
	p.hoop(Vector3.ZERO, 107, alloy)
	p.hoop(Vector3(0, -73, 0), 60, alloy)
	p.lathe(Vector3(0, -47, 0), Vector3(31, 24, 22), alloy)
	p.lathe(Vector3(0, -48, 0), Vector3(34, 10, 27), Color("35282b"))
	p.finish(self).transform = Transform3D(Basis(Vector3.RIGHT, -1.04), EYELET)
	var link := Workshop.new()
	link.hoop(Vector3.ZERO, 63, steel)
	link.lathe(Vector3(24, 0, 0), Vector3(16, 29, 16), Workshop.RED)
	link.lathe(Vector3(24, 5, 0), Vector3(17, 4, 17), Workshop.BRASS)
	var clip := link.finish(self)
	clip.transform = Transform3D(
		Basis.from_euler(Vector3(-1.08, -.37, .11)), Vector3(-.116, -.602, -.171)
	)
	clip.scale = Vector3(.81, 1.57, 1.)
	var belt := Workshop.new()
	belt.box(Vector3.ZERO, Vector3(55, 12, 170), Color("213632"))
	for side: int in [-1, 1]:
		belt.box(Vector3(21 * side, 7, 0), Vector3(3, 2, 169), Workshop.RED)
	belt.box(Vector3(0, 7, 6), Vector3(45, 3, 6), Workshop.BRASS)
	belt.finish(self).transform = Transform3D(
		Basis.from_euler(Vector3(.37, .48, 0)), Vector3(-.064, -.64, -.073)
	)
	var path: Array[Vector3] = [
		EYELET,
		EYELET + Vector3(.001, -.028, .016),
		Vector3(-.153, -.583, -.228),
		Vector3(-.15, -.562, -.206),
		Vector3(-.13, -.549, -.207),
		Vector3(-.107, -.544, -.222),
		OUTLET
	]
	for i: int in path.size() - 1:
		_join(_strand(), path[i], path[i + 1])


func _strand() -> MeshInstance3D:
	var segment := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.height = 1.
	shape.top_radius = .01
	shape.bottom_radius = .01
	shape.radial_segments = 12
	segment.mesh = shape
	segment.material_override = _cord
	segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(segment)
	return segment


func _join(segment: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	segment.position = (a + b) * .5
	segment.basis = (
		Basis(Quaternion(Vector3.UP, b.direction_to(a)))
		* Basis.from_scale(Vector3(1, a.distance_to(b) + .005, 1))
	)


func _process(delta: float) -> void:
	if _player.insertion.rope_grip() == Vector3.INF:
		_carbine.show()
		_trigger.show()
		_line.scale = Vector3.ONE
		_line.position.y = _hook - _line.mesh.height * .5
		queue_free()
		return
	_update_kit(delta)


func _update_kit(delta: float) -> void:
	global_transform = Transform3D(_angle, _player.eye())
	var bottom := to_global(EYELET).y
	_line.position.y = (_hook + bottom) * .5
	_line.scale.y = (_hook - bottom) / _line.mesh.height
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop := _last - _player.position.y
	_last = _player.position.y
	_vest.rotation.z = .019 * sin(_last * 4.7) * _slide
	_slide = move_toward(_slide, clampf(drop / maxf(delta, .001) * .62, 0, 1), delta * 4.)
	var hand := BRAKE + Vector3(.005, .025, -.046) * _slide
	var from_hand := hand.direction_to(OUTLET)
	var grip := Basis.looking_at(-PlayerHands.PALM_NORMAL, PlayerHands.GRIP_AXIS)
	var normal := from_hand.cross(Vector3(0, -.76, 1)).cross(from_hand).normalized()
	var wrist := Basis.looking_at(-normal, from_hand) * Basis.FLIP_X * grip.inverse()
	_brake.transform = Transform3D(wrist, hand - wrist * PlayerHands.PALM)
	_sleeve.position = _brake.transform * FlightSuit.CUFF - FlightSuit.CUFF_CENTER
	var exit_point := hand - from_hand * .089
	_join(_lower, OUTLET, exit_point)
	_join(_tail, exit_point, Vector3(.32, -maxf(.84, global_position.y), .13))
