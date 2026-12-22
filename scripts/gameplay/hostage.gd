## Santa. Bound to a chair until someone cuts him loose, then he walks out beside them.
class_name Hostage
extends Agent

signal following

const RELEASE := 0.45
const RISE := 1.5
const CLEAR_OF_CHAIR := 0.55

var bound := true
var waiting := false
var aboard := false
var boarding := false
var _step_z := -0.75
var _pass_side := 0.0
var _climbing := false
var _stepped := false
var _greeted := false
var _rising := -1.0
var _first_steps := 0.0
var _tie: MeshInstance3D
var _seat := Transform3D.IDENTITY
var _rise_from := Vector3.ZERO


func bind_to(spot: Dictionary) -> void:
	global_position = FloorPlan.vec(spot["pos"])
	rotation.y = deg_to_rad(float(spot["yaw"]))
	body.poser.sit = 1.0
	body.wrists_tied = true
	_tie = MeshInstance3D.new()
	var band := TorusMesh.new()
	band.inner_radius = 0.073
	band.outer_radius = 0.087
	_tie.mesh = band
	_tie.material_override = Look.surface("tape")
	add_child(_tie)
	var chair := House.prop_model("woodenchair_01", Vector3(0.66, 1.75, 0.6))
	chair.top_level = true
	add_child(chair)
	chair.global_transform = (
		Transform3D(Basis(Vector3.UP, rotation.y + PI), global_position).scaled_local(chair.scale)
	)


func eye() -> Vector3:
	return global_position + Vector3(0, lerpf(1.6, 1.2, body.poser.sit), 0)


func is_rising() -> bool:
	return _rising >= 0.0


func untie() -> void:
	bound = false
	body.poser.recognition = 0.0
	body.poser.glance = 0.0
	_rising = 0.0
	_rise_from = global_position
	battle.sounds.at("zip", global_position, 0.0)
	battle.state.free_hostage()


func _process(_delta: float) -> void:
	if _tie == null or not _tie.visible:
		return
	var left := body.skeleton.get_bone_global_pose(body.skeleton.find_bone("LeftHand"))
	var right := body.skeleton.get_bone_global_pose(body.skeleton.find_bone("RightHand"))
	_tie.global_position = body.skeleton.global_transform * left.origin.lerp(right.origin, 0.5)
	_tie.rotation.x = PI / 2.0
	if not body.wrists_tied:
		_tie.top_level = true
		var drop := create_tween()
		(
			drop
			. tween_property(_tie, "global_position:y", _rise_from.y + 0.025, 0.36)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_IN)
		)
		drop.parallel().tween_property(_tie, "global_rotation:x", 0.0, 0.36)
		set_process(false)


## The approach is still live until he reaches the seat.
func board(seat: Transform3D) -> void:
	_seat = seat
	boarding = true
	waiting = false


func take_hit(damage: float, by: Node3D, at: Vector3) -> void:
	if not battle.state.is_over():
		super(damage, by, at)


func on_death(by: Node3D) -> void:
	if by is Player:
		battle.state.fail("You shot Santa.")
	else:
		battle.state.fail("Santa was killed.")


func _physics_process(delta: float) -> void:
	if not is_alive() or battle.player == null:
		return
	if bound:
		_greet()
	elif is_rising():
		_rise(delta)
	elif boarding:
		_climb_aboard(delta)
	else:
		_follow(delta)


func _follow(delta: float) -> void:
	var lead := battle.player
	var gap := global_position.distance_to(lead.global_position)
	_first_steps = maxf(0.0, _first_steps - delta)
	if waiting:
		halt()
		turn_to(lead.global_position - global_position, delta, 2.0)
	elif gap > 1.64:
		var behind := lead.global_position + lead.global_basis * Vector3(-0.47, 0, .91)
		if gap > 3.5 or not battle.clear_line(eye(), lead.eye()):
			behind = lead.global_position
		var pace := lerpf(1.68, 3.2, smoothstep(1.67, 3.95, gap))
		go_to(behind, lerpf(pace, 0.85, _first_steps))
	elif gap < 1.28:
		halt()
	if speed_now > 0.3 and (_first_steps <= 0.0 or gap > 1.65):
		turn_to(velocity, delta)
	move(delta)


## Rubs the wrists free, leans forward, gets up and takes one step clear of the chair.
func _rise(delta: float) -> void:
	_rising += delta
	body.wrists_tied = _rising < RELEASE * 0.5
	var up := smoothstep(RELEASE, RELEASE + RISE, _rising)
	body.poser.sit = 1.0 - up
	var ahead := smoothstep(RELEASE + 0.5, RELEASE + RISE, _rising)
	var room := _flat(battle.player.global_position - _rise_from).length() - 1.24
	var goal := _rise_from + facing() * clampf(room, 0.0, CLEAR_OF_CHAIR) * ahead
	var step := goal - global_position
	step.y = 0.0
	move_and_collide(step)
	body.set_motion(0.6 if ahead > 0.0 and ahead < 1.0 else 0.0, delta)
	if _rising >= RELEASE + RISE:
		_rising = -1.0
		_first_steps = 1.0
		_answer()
		following.emit()


## Pick the clear half of the running board. Keep the chosen passing side
## until the player is behind us, even when the player turns to look back.
func _board_approach() -> Vector3:
	var eye_pos := battle.player.eye()
	var near_step := _seat * Vector3(1.15, 0, -0.86)
	var far_step := _seat * Vector3(1.15, 0, 0.01)
	var near_gap := _flat(near_step - eye_pos).length()
	var far_gap := _flat(far_step - eye_pos).length()
	if near_gap < 1.20 or far_gap < 1.20:
		_step_z = -0.86 if near_gap > far_gap else 0.01
	var foot := _seat * Vector3(1.15, 0, _step_z)
	foot.y = 0.0
	var path := _flat(foot - global_position)
	var relative := _flat(eye_pos - global_position)
	var course := path.normalized()
	var ahead := relative.dot(course)
	var lateral := course.cross(Vector3.UP)
	if ahead > -0.05 and ahead < path.length() and absf(relative.dot(lateral)) < 0.94:
		if _pass_side == 0.0:
			_pass_side = -1.0 if relative.dot(lateral) > 0.0 else 1.0
		var detour := eye_pos + lateral * _pass_side * 1.16
		detour.y = 0.0
		if battle.clear_line(chest(), detour + Vector3.UP * 0.65):
			return detour
	return foot


func _separation() -> Vector3:
	if not boarding:
		var push := super()
		if _first_steps > 0.0:
			var gap := _flat(global_position - battle.player.global_position)
			if gap.length() < 1.35:
				var away := gap.normalized()
				push -= away * minf(0.0, push.dot(away))
				push += away * clampf((1.10 - gap.length()) * 3.0, 0.0, 0.85)
				push = push.limit_length(0.85)
		return push
	var away := _flat(global_position - battle.player.eye())
	return away.normalized() * clampf((0.94 - away.length()) * 8.0, 0.0, 2.2)


func _climb_aboard(delta: float) -> void:
	if aboard:
		body.poser.sit = minf(1.0, body.poser.sit + delta / 0.9)
		turn_to(-_seat.basis.z, delta, 3.0)
		body.set_motion(0.0, delta)
		return
	if not _climbing:
		var approach := _board_approach()
		var foot := _seat * Vector3(1.15, 0, _step_z)
		if _flat(foot - global_position).length() > 0.31:
			go_to(approach, 1.9)
			turn_to(velocity, delta)
			move(delta)
			return
	_climbing = true
	collision_mask = 0
	# WHY: he steps up over the low part of the side, not through the panel.
	var over := _seat * Vector3(0.45, 0.22, _step_z)
	_stepped = _stepped or global_position.distance_to(over) < 0.05
	var goal := _seat.origin if _stepped else over
	global_position = global_position.move_toward(goal, 0.95 * delta)
	turn_to(-_seat.basis.z, delta, 4.0)
	body.poser.sit = 0.55 * (1.0 - smoothstep(0.0, 0.64, global_position.distance_to(_seat.origin)))
	body.set_motion(0.7, delta)
	aboard = _stepped and global_position.distance_to(_seat.origin) < 0.02


func _greet() -> void:
	var offset := global_basis.inverse() * (battle.player.eye() - eye())
	var near := offset.length() <= 3.5 and battle.clear_line(battle.player.eye(), eye())
	body.poser.recognition = 1.0 if near else 0.0
	body.poser.glance = clampf(atan2(-offset.x, -offset.z), -0.78, 0.78) if near else 0.0
	if _greeted or not near:
		return
	_greeted = true
	battle.speak("Alder", "Sir. Look at me. Can you walk?", Vector3.INF, Battle.Weight.CRITICAL)


func _answer() -> void:
	if battle.elves.is_empty() or battle.elves[0].is_alive():
		if _drummer_deserves_credit():
			battle.speak("Santa", "That little drummer. He gets a raise.", eye())
			var thanks := create_tween()
			thanks.tween_interval(2.95)
			thanks.tween_callback(_praise_drumming)
			return
		battle.speak("Santa", str(battle.lines.pick("santa_free")), eye())
		return
	battle.speak("Santa", "Where's Juniper?", eye(), Battle.Weight.CRITICAL)
	var exchange := create_tween()
	exchange.tween_interval(2.15)
	exchange.tween_callback(_reply.bind("Alder", "We've got to move."))
	exchange.tween_interval(1.95)
	exchange.tween_callback(_reply.bind("Santa", "I asked you where she is."))


func _reply(who: String, words: String) -> void:
	if (
		is_alive()
		and not boarding
		and not battle.state.is_over()
		and eye().distance_to(battle.player.eye()) < 6.0
	):
		battle.speak(who, words, eye() if who == "Santa" else Vector3.INF)


func restraint() -> Vector3:
	return _tie.global_position


## Leave room for urgent radio traffic and abandon the joke if the situation changes.
func _drummer_deserves_credit() -> bool:
	return (
		battle.state.diversions > 0
		and not battle.state.alarm
		and battle.state.elves_down == 0
		and battle.state.unlawful == 0
		and battle.clock > maxf(battle.last_enemy_shot, battle.last_friendly_shot) + 3.0
		and not boarding
		and is_alive()
		and not battle.state.is_over()
		and eye().distance_to(battle.player.eye()) < 6.0
	)


func _praise_drumming() -> void:
	if _drummer_deserves_credit() and battle.clock >= battle.speech_until:
		_reply("Alder", "He's a toy.")
		get_tree().create_timer(1.78).timeout.connect(_union_reply)


func _union_reply() -> void:
	if _drummer_deserves_credit() and battle.clock >= battle.speech_until:
		_reply("Santa", "He's union.")
