## Anyone who is not the player: walks the nav mesh, opens doors, faces, sees, bleeds.
class_name Agent
extends CharacterBody3D

const TURN := 7.5
const HEAD_LINE := 1.48
const TALL := 1.76

var battle: Battle
var body: SoldierBody
var health := 100.0
var call_sign := ""
var speed_now := 0.0
var _path := PackedVector3Array()
var _goal := Vector3.INF
var _pace := 1.4
var _repath := 0.0
var _step := 0.0
var _climb: Climb
var _climb_speed := 2.5
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _off_wall := Vector3.ZERO
var _barrel_check := 0.0
var _yield_side := Vector3.ZERO
var _yield_time := 0.0
var _exhale := 0.0
var _cramped := 0.0


func build(role: SoldierBody.Role, seed_id: int) -> void:
	collision_layer = Layers.PERSON
	collision_mask = Layers.WALK_MASK
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.26
	_capsule.height = TALL
	_shape.shape = _capsule
	_shape.position.y = 0.89
	add_child(_shape)
	_exhale = 0.4 + (seed_id % 3) * 0.65
	body = SoldierBody.create(role, seed_id)
	add_child(body)
	body.poser.let_go.connect(
		func(velocity: Vector3) -> void: battle.drop_rifle(_give_up_weapon(), velocity)
	)


func is_alive() -> bool:
	return health > 0.0


func eye() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func facing() -> Vector3:
	return -global_basis.z


func go_to(goal: Vector3, pace: float) -> void:
	_pace = pace
	if _goal.distance_to(goal) > 0.25:
		_goal = goal
		_repath = 0.0


func halt() -> void:
	_goal = Vector3.INF
	_path = PackedVector3Array()


func arrived(slack: float = 0.35) -> bool:
	if _goal == Vector3.INF:
		return true
	var gap := _goal - global_position
	return Vector2(gap.x, gap.z).length() < slack and absf(gap.y) < 1.2


## Follows a set path through a window, out of a chimney or across a threshold.
func traverse(path: Climb, pace: float) -> void:
	_climb = path
	_climb_speed = pace
	halt()


func is_traversing() -> bool:
	return _climb != null


func turn_to(direction: Vector3, delta: float, rate: float = TURN) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	var want := atan2(-direction.x, -direction.z)
	body.poser.look_ahead = clampf(angle_difference(rotation.y, want), -0.6, 0.6)
	rotation.y = rotate_toward(rotation.y, want, rate * delta)


func move(delta: float) -> void:
	if is_traversing():
		_follow_climb(delta)
		return
	_exhale -= delta
	if _exhale <= 0.0:
		_exhale = 3.5 - minf(speed_now * 0.52, 1.7)
		battle.effects.frost(self)
	_stand(TALL, delta)
	_watch_barrel(delta)
	var want := Vector3.ZERO
	if _goal != Vector3.INF and not arrived(0.15):
		want = _steer(delta) * _pace
	want += _separation() + _off_wall
	if self is Elf or body.poser.yielding > 0.45:
		want = _make_room(want, delta)
	velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	var travelled := get_position_delta()
	StepUp.climb(self, want)
	speed_now = Vector2(velocity.x, velocity.z).length()
	body.set_motion(_flat(travelled).length() / maxf(delta, 0.0001), delta)
	_footsteps(delta)


func take_hit(damage: float, by: Node3D, at: Vector3) -> void:
	if not is_alive():
		return
	var head := at.y - global_position.y > HEAD_LINE - (TALL - _capsule.height)
	body.poser.hit(at)
	health -= damage * (3.2 if head else 1.0)
	if is_alive():
		on_hurt(by)
		return
	health = 0.0
	collision_layer = 0
	halt()
	body.die()
	body.fit_stairs(battle.plan.raw["stairs"])
	battle.sounds.at("body_fall", global_position, -3.0)
	on_death(by)


func on_hurt(_by: Node3D) -> void:
	pass


func on_death(_by: Node3D) -> void:
	pass


func shoot(target: Vector3, spread: float, damage: float, friendly: bool) -> void:
	var from := body.muzzle.global_position
	# WHY: a muzzle past a wall must not reach what the wall is hiding, so the wall is hit first.
	var shoulder := chest() + Vector3(0, 0.2, 0)
	if not battle.clear_line(shoulder, from):
		target = from
		from = shoulder
	var direction := (from.direction_to(target) + battle.jitter(spread)).normalized()
	battle.effects.muzzle(from, direction, friendly)
	battle.sounds.at("shot_quiet" if friendly else "shot_loud", from, 0.0 if friendly else 8.0, 3)
	battle.fire(self, from, direction, damage, friendly)


func _steer(delta: float) -> Vector3:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.5
		var map := get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, global_position, _goal, true)
	while _path.size() > 0 and _flat(_path[0] - global_position).length() < 0.22:
		_path.remove_at(0)
	if _path.is_empty():
		return Vector3.ZERO
	for door: DoorUnit in battle.house.doors.values():
		if door.global_position.distance_to(global_position) < 2.2:
			var around := door.detour(global_position, _path[0])
			if around != Vector3.INF:
				_path.insert(0, around)
				break
	var direction := _flat(_path[0] - global_position).normalized()
	_open_doors(direction)
	return direction


func _open_doors(direction: Vector3) -> void:
	for door: DoorUnit in battle.house.doors.values():
		if not door.is_shut() or door.global_position.distance_to(global_position) > 1.25:
			continue
		var to_door := _flat(door.global_position - global_position)
		if to_door.length() > 0.2 and to_door.normalized().dot(direction) < 0.35:
			continue
		if door.locked:
			door.unlock()
		if door.target < 0.9:
			battle.sounds.at("door_creak", door.center(), -8.0)
			door.swing_to(DoorUnit.OPEN, 2.0)


## Predict the player's passing lane. Yield on one side until clear, so a
## crossing operator never chases the camera from side to side.
func _make_room(want: Vector3, delta: float) -> Vector3:
	var lead := battle.player
	if lead == null or lead.is_inserting():
		return want
	if self is Elf:
		var retreat := _clear_stair(lead)
		if retreat != Vector3.INF:
			body.poser.tuck_goal = 1.0
			return retreat
	var gap := _flat(global_position - lead.global_position)
	var distance := gap.length()
	_yield_time -= delta
	if distance > 2.15 or absf(global_position.y - lead.global_position.y) > 1.25:
		return want
	var travel := _flat(lead.velocity)
	var direction := travel.normalized()
	var ahead := direction.dot(gap)
	var side := direction.cross(Vector3.UP)
	var crossing := travel.length() > 0.6 and ahead > 0.0 and absf(side.dot(gap)) < 0.88
	if crossing and distance < 0.88 + travel.length() * 0.38 and _yield_time <= 0.0:
		_yield_side = side if side.dot(gap) > 0.0 else -side
		if not battle.clear_line(chest(), chest() + _yield_side * 0.65):
			_yield_side = -_yield_side
		_yield_time = 0.48
	var passing := _yield_time > 0.0 and distance < 1.65
	if passing or distance < 0.92:
		if self is Elf:
			body.poser.tuck_goal = 1.0
		var duck := 1.0 - smoothstep(0.50, 1.12, distance)
		body.poser.crouch_goal = maxf(body.poser.crouch_goal, duck)
		var away := gap.normalized()
		var closing := minf(0.0, want.dot(away))
		want -= away * closing
		want += away * maxf(0.0, 0.92 - distance) * 3.3
		if passing:
			want += _yield_side * 1.85
	return want.limit_length(3.6)


func _separation() -> Vector3:
	var push := Vector3.ZERO
	var others: Array[Node3D] = battle.intruders()
	others.append_array(battle.captors)
	others.append(battle.hostage)
	for other: Node3D in others:
		if other == self or other == null:
			continue
		var gap := _flat(global_position - other.global_position)
		var close := gap.length()
		if (
			close < 0.85
			and close > 0.01
			and absf(global_position.y - other.global_position.y) < 1.0
		):
			push += gap.normalized() * (0.85 - close) * 2.2
			if gap.dot(velocity) < 0.0:
				push += _around(gap) * 1.4
	return push.limit_length(1.6)


## Steps around someone in the way, to whichever side already leads past them.
func _around(gap: Vector3) -> Vector3:
	var side := gap.normalized().cross(Vector3.UP)
	return side if side.dot(velocity) >= 0.0 else -side


func _footsteps(delta: float) -> void:
	_step += speed_now * delta
	if _step < 0.78 or not is_on_floor():
		return
	_step = 0.0
	var key := "step_" + battle.house.surface_at(global_position)
	battle.sounds.at(key, global_position, -14.0 if speed_now < 2.0 else -7.0, 4)


func _follow_climb(delta: float) -> void:
	var goal := _climb.points[0]
	turn_to(goal - global_position, delta)
	_stand(_climb.height(), delta)
	velocity = Vector3.ZERO
	speed_now = _climb_speed
	body.set_motion(1.2, delta)
	# WHY: ducking first keeps the helmet clear of the lintel.
	if _capsule.height > _climb.height() + 0.05:
		return
	if not _climb.step(self, _climb_speed, delta) or _climb.is_done():
		_climb = null
		# WHY: standing on the floor before walking stops the first step snapping through it.
		move_and_collide(Vector3(0, -0.1, 0))


## Ducks or rises. The capsule and the visible body change together.
func _stand(height: float, delta: float) -> void:
	_capsule.height = move_toward(_capsule.height, clampf(height, 0.54, TALL), 3.4 * delta)
	_shape.position.y = _capsule.height / 2.0 + 0.01
	body.poser.crouch_goal = clampf((TALL - _capsule.height) / 0.6, 0.0, 1.0)


## Keep the collision capsule on the captive as he ducks under the player's arm.
func duck_under_arm(amount: float, delta: float) -> void:
	_stand(TALL - amount * BodyPoser.CROUCH_DROP, delta)


func can_shoot() -> bool:
	return body.weapon != null and body.poser.tuck.value < 0.4 and body.aim_weight > 0.7


## Swings the rifle in when a wall is where the barrel should be, and steps back off that wall.
func _watch_barrel(delta: float) -> void:
	_barrel_check -= delta
	if _barrel_check > 0.0 or body.weapon == null:
		return
	_barrel_check = 0.05
	var facing_now := facing()
	var along := facing_now
	var hand := chest() + facing_now * 0.34 + global_basis.x * 0.14 + Vector3(0, 0.08, 0)
	if body.aiming:
		along = hand.direction_to(body.aim_point)
	else:
		along = (facing_now * 3.0 + Vector3(0, -1.5, 0)).normalized()
	var room := 0.98 if body.poser.tuck_goal > 0.0 else 0.86
	var middle := Vector3(global_position.x, hand.y, global_position.z)
	var hit := battle.ray(middle, hand, Layers.BARREL_MASK)
	if hit.is_empty():
		hit = battle.ray(hand, hand + along * room, Layers.BARREL_MASK)
	body.poser.tuck_goal = 0.0 if hit.is_empty() else 1.0
	_off_wall = Vector3.ZERO
	if not body.aiming or hit.is_empty():
		_cramped = 0.0
		return
	_cramped += 0.05
	_off_wall = _flat(hit["normal"]) * 0.8
	if _cramped > 0.6:
		_off_wall += _find_room()


## A rifle with nowhere to go across a rail or stair edge needs a different place to stand:
## back from the target, drifting to one side and then the other.
func _find_room() -> Vector3:
	var back := -_flat(body.aim_point - global_position).normalized()
	var drift := back.cross(Vector3.UP) * (1.0 if fmod(_cramped, 3.0) < 1.5 else -1.0)
	return (back + drift * 0.7).normalized() * 1.1


func _give_up_weapon() -> Node3D:
	var weapon := body.weapon
	body.weapon = null
	return weapon


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## No room to pass mid-flight. Back out toward the landing even if the
## climber pauses to aim, then step sideways once clear of the newel.
func _clear_stair(lead: Player) -> Vector3:
	var stair: Dictionary = battle.plan.raw["stairs"]
	var lip := float(stair["z_top"])
	var bottom := float(stair["z_bottom"])
	var edge := float(stair["x1"])
	var wall := float(stair["x0"])
	var p := lead.global_position
	var here := global_position
	if p.x < wall - 0.1 or p.x > edge + 0.12 or here.x < wall or here.x > edge + 0.48:
		return Vector3.INF
	if (
		p.z < lip - 0.12
		or p.z > bottom + 0.65
		or here.z < lip - 1.1
		or here.z > bottom + 0.28
		or (here.x > edge and here.z > lip and here.z < bottom)
	):
		return Vector3.INF
	var grade := float(stair["rise"]) / (bottom - lip)
	if absf(p.y - (bottom - p.z) * grade) > 0.55 or absf(here.y - (bottom - here.z) * grade) > 0.62:
		return Vector3.INF
	var goal := Vector3((wall + edge) * 0.5, here.y, lip - 0.94)
	if here.z < p.z:
		if lead.velocity.z > 0.4 or (p.z > bottom and lead.velocity.z > -0.1):
			return Vector3.INF
		if here.z < lip - 0.38:
			goal.x = edge + 0.42
	elif lead.velocity.z > 0.4:
		goal.z = bottom + 0.94
	else:
		return Vector3.INF
	return ((goal - here) * 5.0).limit_length(4.2)
