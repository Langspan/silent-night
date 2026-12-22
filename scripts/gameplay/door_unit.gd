## A hinged door: cracked for a peek, swung quietly, kicked in, or blown off by a charge.
class_name DoorUnit
extends Node3D

signal noise(at: Vector3, radius: float)
signal burst(door: DoorUnit, violent: bool)

const CRACK := 0.16
const OPEN := 1.0
const FULL := deg_to_rad(104.0)

var id := ""
var data: Dictionary
var locked := false
var destroyed := false
var target := 0.0
var angle := 0.0
var charge: Node3D
var kicks := 0
var _speed := 1.6
var _hinge: Node3D
var _panel: AnimatableBody3D
var _blocker: CollisionShape3D
var _swing := 1.0
var _width := 0.95


func setup(plan: FloorPlan, opening: Dictionary) -> void:
	data = opening
	id = opening["id"]
	name = id
	locked = bool(opening["ext"])
	_swing = float(opening["swing"])
	position = plan.opening_center(opening)
	rotation.y = 0.0 if opening["axis"] == "x" else -PI / 2.0
	var width := float(opening["width"])
	_width = width
	_hinge = Node3D.new()
	_hinge.position = Vector3(-width / 2.0, 0.01, 0)
	add_child(_hinge)
	_panel = AnimatableBody3D.new()
	_panel.sync_to_physics = false
	_panel.collision_layer = Layers.PANEL
	_panel.collision_mask = 0
	_panel.set_meta("door", self)
	_hinge.add_child(_panel)
	var model := (
		(load("res://assets/models/%s.glb" % ("door_ext" if locked else "door_int")) as PackedScene)
		. instantiate()
	)
	Look.dress(model)
	_panel.add_child(model)
	_panel.add_child(_shape(Vector3(width, 2.08, 0.05), Vector3(width / 2.0, 1.04, 0)))
	var frame := StaticBody3D.new()
	frame.collision_layer = Layers.BLOCKER
	frame.collision_mask = 0
	_blocker = _shape(Vector3(width, 2.1, 0.12), Vector3(0, 1.05, 0))
	frame.add_child(_blocker)
	add_child(frame)


func hang_wreath(wreath: MeshInstance3D) -> void:
	wreath.reparent(_panel, false)
	wreath.position = Vector3(_width * 0.5, 1.61, 0.036)
	wreath.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	burst.connect(
		func(_door: DoorUnit, violent: bool) -> void:
			if violent:
				return
			var swing := wreath.create_tween()
			swing.tween_property(wreath, "rotation:z", 0.21, 0.09)
			(
				swing
				. tween_property(wreath, "rotation:z", 0.0, 0.94)
				. set_trans(Tween.TRANS_ELASTIC)
				. set_ease(Tween.EASE_OUT)
			)
	)


func center() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


## Unit vector through the doorway, pointing away from the given position.
func through(from: Vector3) -> Vector3:
	var normal := global_basis.z
	return normal if normal.dot(global_position - from) > 0.0 else -normal


## Where the knob is right now.
func handle() -> Vector3:
	return _hinge.global_transform * Vector3(_width - 0.08, 1.0, 0)


## The free edge of the leaf at floor height.
func tip() -> Vector3:
	return _hinge.global_transform * Vector3(_width, 0, 0)


## A point to walk to first when an open leaf lies between two spots, or Vector3.INF if it does not.
func detour(from: Vector3, to: Vector3) -> Vector3:
	if destroyed or is_shut() or absf(global_position.y - from.y) > 1.0:
		return Vector3.INF
	var root := _hinge.global_position
	var end := tip()
	var along := (end - root).normalized()
	var reach := end + along * 0.30
	var crossed: Variant = Geometry2D.segment_intersects_segment(
		Vector2(from.x, from.z),
		Vector2(to.x, to.z),
		Vector2(root.x, root.z),
		Vector2(reach.x, reach.z)
	)
	return Vector3.INF if crossed == null else end + along * 0.42


## The same spot, moved off the open leaf if a person standing there would be inside it.
func clear_of_leaf(at: Vector3) -> Vector3:
	if destroyed or is_shut():
		return at
	var root := _hinge.global_position
	var near := Geometry3D.get_closest_point_to_segment(at, root, tip())
	var away := Vector3(at.x - near.x, 0, at.z - near.z)
	if away.length() > 0.42:
		return at
	var opening := (global_position - root).normalized()
	return Vector3(near.x, at.y, near.z) + opening * 0.46


func is_shut() -> bool:
	return not destroyed and angle < 0.45


func use(quietly: bool = true) -> void:
	if destroyed or locked:
		return
	var next := 0.0
	if target < CRACK * 0.5:
		next = CRACK
	elif target < 0.5:
		next = OPEN
	swing_to(next, 0.9 if quietly else 2.6)


func swing_to(value: float, speed: float = 1.2) -> void:
	if destroyed or locked:
		return
	target = value
	_speed = speed
	noise.emit(center(), 2.2 if speed < 1.5 else 5.0)


func unlock() -> void:
	locked = false
	noise.emit(center(), 1.6)


## Returns true when the kick opens it. Locked outside doors take two.
func kick(from: Vector3) -> bool:
	if destroyed:
		return true
	kicks += 1
	noise.emit(center(), 20.0)
	if locked and kicks < 2:
		return false
	locked = false
	_swing = 1.0 if through(from).dot(global_basis.z) > 0.0 else -1.0
	target = OPEN
	_speed = 7.5
	burst.emit(self, false)
	return true


func arm(charge_model: Node3D, from: Vector3) -> void:
	charge = charge_model
	_panel.add_child(charge)
	var side := -signf(through(from).dot(global_basis.z))
	charge.position = Vector3(_width * .5, -.01, .012 * side)
	charge.rotation.y = 0.0 if side > 0.0 else PI


func detonate() -> void:
	if destroyed:
		return
	destroyed = true
	locked = false
	if charge != null:
		charge.queue_free()
		charge = null
	_panel.queue_free()
	_blocker.disabled = true
	noise.emit(center(), 70.0)
	burst.emit(self, true)


func _physics_process(delta: float) -> void:
	if destroyed:
		return
	if is_equal_approx(angle, target):
		_settle()
		return
	_panel.collision_layer = Layers.PANEL
	var before := angle
	var was_clear := not _touches(Layers.PLAYER)
	angle = move_toward(angle, target, _speed * delta)
	_hinge.rotation.y = -angle * FULL * _swing
	# WHY: a door stops against the player instead of swinging through them and their rifle.
	if was_clear and _touches(Layers.PLAYER):
		angle = before
		_hinge.rotation.y = -angle * FULL * _swing
	_blocker.disabled = angle > 0.45


## An open leaf becomes solid once it stops and nobody is standing in it.
func _settle() -> void:
	if angle <= 0.45 or _panel.collision_layer & Layers.LEAF:
		return
	if not _touches(Layers.PERSON | Layers.PLAYER):
		_panel.collision_layer = Layers.PANEL | Layers.LEAF


func _touches(mask: int) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_width, 2.0, 0.1)
	query.shape = box
	query.transform = _hinge.global_transform * Transform3D(Basis(), Vector3(_width / 2, 1.05, 0))
	query.collision_mask = mask
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _shape(size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	return shape
