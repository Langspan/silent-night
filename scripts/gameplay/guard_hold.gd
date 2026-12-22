## Control a surprised guard with both hands. The guard's real body intercepts fire.
class_name GuardHold
extends RefCounted

var held: Captor
var progress := 0.0
var _elapsed := 0.0
var _view: TakedownView
var _player: Player


func _init(owner: Player) -> void:
	_player = owner
	_view = TakedownView.new()
	_player.tools.add_child(_view)
	_view.setup(_player)


func available() -> Captor:
	var from := _player.eye()
	var best: Captor
	var nearest := 1.24
	for guard: Captor in _player.battle.captors:
		if not guard.can_fight() or guard.mood == Captor.Mood.ENGAGED:
			continue
		var gap := guard.global_position - _player.global_position
		if absf(gap.y) > .27 or gap.length() > nearest:
			continue
		if guard.facing().dot(gap.normalized()) < .53:
			continue
		if _player.look_direction().dot(from.direction_to(guard.chest())) < .71:
			continue
		var trace := _player.battle.ray(from, guard.chest(), Layers.BULLET_MASK & ~Layers.PLAYER)
		if trace.get("collider") != guard:
			continue
		best = guard
		nearest = gap.length()
	return best


func take(guard: Captor) -> void:
	held = guard
	_player.battle.state.grabs += 1
	progress = 0
	_elapsed = 0
	_player.hands.interrupt_reload()
	guard.surrender(true)
	guard.secured = true
	guard.velocity = Vector3.ZERO
	_view.begin(guard)
	_player.battle.sounds.close("cloth", -5)
	_player.battle.noise(guard.chest(), 2.3)


func release() -> void:
	_view.finish()
	if is_instance_valid(held):
		held.secured = false
		held.body.poser.fasten = 0.
		held.body.poser.crouch_goal = 0
	held = null
	progress = 0.0


func move(delta: float) -> void:
	if not held.is_alive() or Input.is_action_just_pressed("grab"):
		release()
		return
	_elapsed += delta
	var back := _player.global_basis
	var goal := _player.global_position + back * Vector3(-.139, 0, -.45)
	var step := goal - held.global_position
	var gap := held.global_position.distance_to(_player.global_position)
	if gap > 1.55 or gap < .265 or absf(step.y) > .55 or (_elapsed > .45 and step.length() > .63):
		release()
		return
	step.y = 0.0
	held.velocity = step.limit_length(delta * 4.3) / delta
	held.velocity.y = -1.0
	held.move_and_slide()
	held.turn_to(-back.z + back.x * .29, delta, 9)
	held.body.set_motion(held.get_position_delta().length() / delta, delta)
	var pull := sin(PI * smoothstep(.02, .42, _elapsed))
	var low := .39 + .204 * pull + .23 * smoothstep(.18, .72, progress)
	held.duck_under_arm(.94 if _player.is_crouched() else low, delta)
	if not _player.battle.clear_line(_player.chest(), held.chest()):
		release()
		return
	progress = progress + delta if Input.is_action_pressed("use") else 0.0
	held.body.poser.fasten = progress
	_view.track(_elapsed, progress)
	if progress >= 1.0:
		held.cuff()
		_player.battle.sounds.close("zip", -5)
		release()


## The hand rides the collar as the prisoner ducks or steps backwards.
func shoulder() -> Vector3:
	var rig := held.body.skeleton
	var joint := rig.get_bone_global_pose(rig.find_bone("LeftArm"))
	return rig.global_transform * joint.origin + held.global_basis * Vector3(.032, .045, .055)
