## A brief side view on a quiet arrest. Both characters keep their live
## positions and the player's usual camera keeps responding to look input.
class_name TakedownView
extends Node3D

const END := .59
const MASK := Layers.SIGHT_MASK | Layers.GAP
var _player: Player
var _guard: Captor
var _double: SoldierBody
var _lens := Camera3D.new()
var _start := Vector3.ZERO
var _sight := Vector3.ZERO
var _side := 0.
var _off := true
var _cut := false
var _cuff_shot := false
var _health := 0.


func setup(player: Player) -> void:
	_player = player
	_lens.near = .028
	_lens.far = 120.
	add_child(_lens)
	_double = SoldierBody.create(SoldierBody.Role.ELF, 4)
	add_child(_double)
	_double.weapon.hide()
	_double.hide()
	_double.process_mode = Node.PROCESS_MODE_DISABLED


func begin(guard: Captor) -> void:
	_guard = guard
	_off = not _player.camera.current or not _player.hands.visible or _unsafe()
	_cuff_shot = false
	_health = _player.health
	_start = _player.global_position
	_sight = _player.look_direction()
	_side = 0.


func _unsafe() -> bool:
	var b := _player.battle
	return (
		b.state.alarm
		or b.tuning.reduce_motion
		or _player.tools.night_vision
		or b.state.is_over()
		or _player.frozen
		or _player.at_ease
		or b.clock - maxf(b.last_enemy_shot, b.last_friendly_shot) < 1.2
	)


func _clear(at: Vector3, focus: Vector3) -> bool:
	var b := _player.battle
	var far := at + focus.direction_to(at) * .15
	if b.ray(_player.chest(), far, MASK) or b.ray(focus, far, MASK):
		return false
	if b.ray(_guard.chest(), far, MASK):
		return false
	for other: Agent in b.elves + b.captors:
		if other != _guard and other.is_alive() and other.chest().distance_to(far) < .72:
			return false
	return true


func track(elapsed: float, progress: float) -> void:
	if _off:
		return
	if _unsafe() or _health > _player.health or _player.menu_open or not _guard.is_alive():
		finish()
		return
	var tying := progress >= .42 and elapsed >= END + .18
	if not tying and elapsed >= END:
		_restore()
		if _cuff_shot or progress == 0. and elapsed > 4.:
			_off = true
		return
	if not _cut and not _player.camera.current:
		finish()
		return
	if tying and not _cuff_shot:
		_cuff_shot = true
		_start = _player.global_position
		_sight = _player.look_direction()
		_side = 0.
	if (
		_player.look_direction().dot(_sight) < .925
		or _start.distance_to(_player.global_position) > .34
	):
		finish()
		return
	var u := smoothstep(.42, 1., progress) if tying else smoothstep(.03, END, elapsed)
	var middle := _player.global_position.lerp(_guard.global_position, .53)
	var low := _player.is_crouched()
	var height := (1.17 if low else 1.47) - .12 * u
	var aim := middle + Vector3.UP * height
	if tying:
		var rig := _guard.body.skeleton
		var wrist := rig.get_bone_global_pose(rig.find_bone("LeftHand"))
		aim = rig.global_transform * wrist.origin + Vector3.UP * .06
	var back := _player.global_basis
	var reach := .98 if tying else 1.46
	var lateral := back.x * (reach - .12 * u)
	# WHY: Clear a worktop when both characters are low and close together.
	var rise := .39 if low else .10
	var origin := (
		aim
		+ back.z * (-.22 + .14 * u if tying else .43 - .32 * u)
		+ Vector3.UP * (.05 if tying else rise)
	)
	if _side == 0.:
		_side = -1. if _clear(origin - lateral, aim) else 1.
	var eye := origin + lateral * _side
	if not _clear(eye, aim):
		finish()
		return
	_double.global_transform = _player.global_transform
	_double.poser.pin_target = _guard
	_double.poser.crouch_goal = .67 if low else .23 * smoothstep(.1, .48, progress)
	_double.poser.snatch = elapsed
	_double.poser.fasten = progress
	_double.set_motion(_player.speed_now, get_physics_process_delta_time())
	if not _cut:
		_double.poser.crouch.value = _double.poser.crouch_goal
		_double.process_mode = Node.PROCESS_MODE_INHERIT
		_double.show()
		_player.hands.hide()
		_lens.make_current()
		_cut = true
	_lens.fov = 42. if not tying else 38.
	_lens.look_at_from_position(eye, aim)


func finish() -> void:
	_restore()
	_off = true
	_guard = null


func _restore() -> void:
	if not _cut:
		return
	if _lens.current:
		_player.camera.make_current()
	_player.hands.show()
	_double.poser.pin_target = null
	_double.hide()
	_double.process_mode = Node.PROCESS_MODE_DISABLED
	_cut = false
