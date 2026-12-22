## Alder. Moves, crouches, leans and looks. Weapon, tools and insertion live in child nodes.
class_name Player
extends CharacterBody3D

signal hurt(amount: float)
signal dazzled(amount: float)
signal died

const STAND := 1.66
const CROUCH := 1.02
const LEAN := 0.42

var battle: Battle
var health := 100.0
var speed_now := 0.0
var camera: Camera3D
var hands: PlayerHands
var tools: PlayerTools
var insertion: Insertion
var frozen := false
## The job is done: weapon down and no more orders, but still free to look and walk.
var at_ease := false
var menu_open := false
var _pitch := 0.0
var _height := STAND
var _lean := 0.0
var _step := 0.0
var _bob := 0.0
var _shake := 0.0
var _fall := 0.0
var _kick := Vector2.ZERO
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WALK_MASK
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.26
	_capsule.height = 1.75
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.885
	add_child(_shape)
	camera = Camera3D.new()
	camera.near = 0.02
	camera.far = 120.0
	camera.position.y = STAND
	add_child(camera)
	hands = PlayerHands.new()
	hands.player = self
	camera.add_child(hands)
	tools = PlayerTools.new()
	tools.player = self
	add_child(tools)
	insertion = Insertion.new()
	insertion.player = self
	add_child(insertion)
	battle.sounds.listener = camera


func is_alive() -> bool:
	return health > 0.0


func is_crouched() -> bool:
	return _height < 1.35


func get_height() -> float:
	return _capsule.height


func is_inserting() -> bool:
	return insertion.active


func eye() -> Vector3:
	return camera.global_position


func chest() -> Vector3:
	return camera.global_position - Vector3(0, 0.32, 0)


func look_direction() -> Vector3:
	return -camera.global_basis.z


func lamp_on() -> bool:
	return hands.lamp.visible


func face_yaw(degrees: float) -> void:
	rotation.y = deg_to_rad(degrees)
	_pitch = 0.0


func jolt(amount: float) -> void:
	_shake = maxf(_shake, amount)


func recoil(up: float, side: float) -> void:
	_kick += Vector2(up, side)


func dazzle(amount: float) -> void:
	dazzled.emit(amount)
	battle.sounds.ring(amount)
	battle.sounds.close("ears_ring", linear_to_db(amount) - 4.0)


func take_hit(damage: float, _by: Node3D, _at: Vector3) -> void:
	if not is_alive() or battle.state.is_over():
		return
	health -= damage
	jolt(0.4)
	hurt.emit(damage)
	if health <= 0.0:
		health = 0.0
		frozen = true
		battle.state.elves_down += 1
		battle.state.fail("Alder is down.")
		died.emit()


func _unhandled_input(event: InputEvent) -> void:
	if frozen or not event is InputEventMouseMotion:
		return
	if menu_open:
		return
	var motion := (event as InputEventMouseMotion).screen_relative
	var sensitivity := battle.tuning.mouse_sensitivity * lerpf(1.0, 0.62, hands.aim_amount)
	rotation.y -= motion.x * sensitivity
	_pitch = clampf(_pitch - motion.y * sensitivity, -1.45, 1.45)


func _physics_process(delta: float) -> void:
	_update_camera(delta)
	if frozen or insertion.active:
		speed_now = 0.0
		return
	var wish := Input.get_vector("left", "right", "forward", "back")
	var pace := battle.tuning.walk_speed
	var hurry := Input.is_action_pressed("hurry") and wish.y < 0.0 and hands.aim_amount < 0.3
	if Input.is_action_pressed("crouch") or _blocked_above():
		pace = battle.tuning.crouch_speed
	elif hurry and not at_ease:
		pace = battle.tuning.run_speed
	if tools.hold.held != null:
		pace = minf(1.14, pace)
	pace *= lerpf(1.0, 0.65, hands.aim_amount)
	var want := global_basis * Vector3(wish.x, 0, wish.y) * pace
	velocity.x = move_toward(velocity.x, want.x, 16.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 16.0 * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	StepUp.climb(self, want)
	speed_now = Vector2(velocity.x, velocity.z).length()
	_footsteps(delta)


func _update_camera(delta: float) -> void:
	var low := Input.is_action_pressed("crouch")
	var goal := CROUCH if low or (is_crouched() and _blocked_above()) else STAND
	if insertion.active:
		goal = insertion.eye_height()
	_height = move_toward(_height, goal, 2.6 * delta)
	_capsule.height = maxf(_height + 0.09, 0.53)
	_shape.position.y = _capsule.height / 2.0 + 0.01
	var lean_goal := 0.0
	if not frozen and not insertion.active:
		lean_goal = Input.get_axis("lean_left", "lean_right")
	if absf(lean_goal) > 0.1:
		var side := global_basis.x * signf(lean_goal)
		var from := global_position + Vector3(0, _height, 0)
		var hit := battle.ray(from, from + side * (LEAN + 0.22), Layers.WALK_MASK)
		if hit:
			lean_goal *= clampf((from.distance_to(hit["position"]) - 0.22) / LEAN, 0.0, 1.0)
	_lean = move_toward(_lean, lean_goal, 5.0 * delta)
	_bob += speed_now * delta * 4.0
	_shake = move_toward(_shake, 0.0, 1.3 * delta)
	_kick = _kick.lerp(Vector2.ZERO, clampf(delta * 7.0, 0.0, 1.0))
	var sway := (
		Vector3(sin(_bob * 0.5) * 0.012, absf(sin(_bob * 0.5)) * -0.02, 0) * minf(speed_now, 2.5)
	)
	var tremor := Vector3(randf() - 0.5, randf() - 0.5, 0) * _shake * 0.07
	if not is_alive():
		_fall = move_toward(_fall, 1.0, delta * 1.6)
		_height = lerpf(STAND, 0.22, _fall * _fall)
	if battle.tuning.reduce_motion:
		sway = Vector3.ZERO
		tremor = Vector3.ZERO
	camera.position = Vector3(_lean * LEAN, _height - absf(_lean) * 0.07, 0) + sway + tremor
	camera.rotation = Vector3(
		_pitch + _kick.x, _kick.y, -_lean * 0.2 + tremor.x + _fall * _fall * 1.1
	)
	camera.fov = lerpf(
		battle.tuning.field_of_view, battle.tuning.field_of_view * 0.72, hands.aim_amount
	)


func _blocked_above() -> bool:
	if not is_crouched():
		return false
	var from := global_position + Vector3(0, 0.9, 0)
	return not battle.ray(from, from + Vector3(0, 0.88, 0), Layers.WORLD).is_empty()


func _footsteps(delta: float) -> void:
	_step += speed_now * delta
	var stride := 1.15 if speed_now > 2.6 else 0.72
	if _step < stride or not is_on_floor():
		return
	_step -= stride
	if speed_now > 2.6:
		battle.sounds.close("cloth", -28.0)
	var surface := battle.house.surface_at(global_position)
	var loud := Awareness.step_radius(speed_now, is_crouched(), surface)
	battle.sounds.at(
		"step_" + surface, global_position, lerpf(-24.0, -6.0, clampf(loud / 9.0, 0.0, 1.0)), 4
	)
	battle.noise(global_position, loud)
