## The mission bot with a person's hands: the view speeds up and slows down instead of snapping.
extends "res://tools/mission_bot.gd"

var cue: Callable
var _rate := Vector2.ZERO
var _seen := ""
var _goggles := 0
var _side_step := 0.0


func note(text: String) -> void:
	super(text)
	if text != _seen:
		_seen = text
		cue.call("[%s]" % text)


## With DEMO_NVG set, puts the goggles on once inside and takes them off beside Santa.
func _think(delta: float) -> void:
	# WHY: Losing window focus can release keys while the recorder still remembers them as held.
	for code: Key in [KEY_W, KEY_S, KEY_A, KEY_D]:
		if _down.get(code, false) and not Input.is_physical_key_pressed(code):
			_down[code] = false
	if _side_step > 0.0:
		_side_step -= delta
		if _side_step <= 0.0:
			key(KEY_A, false)
	super(delta)
	if OS.get_environment("DEMO_NVG") == "" or _goggles > 1:
		return
	var player := flow.mission.player
	var santa := flow.mission.battle.hostage
	var near := player.global_position.distance_to(santa.global_position) < 2.2
	var inside := flow.plan.room_at(player.global_position) != "" and not player.insertion.active
	if _tap_wait <= 0.0 and ((_goggles == 0 and inside) or (_goggles == 1 and near)):
		_goggles += 1
		_tap(KEY_N)


func _look_at(player: Player, at: Vector3, most: float) -> float:
	var to := player.eye().direction_to(at)
	var forward := player.look_direction()
	var error := Vector2(
		wrapf(atan2(-to.x, -to.z) - atan2(-forward.x, -forward.z), -PI, PI),
		asin(clampf(to.y, -1.0, 1.0)) - asin(clampf(forward.y, -1.0, 1.0))
	)
	var fighting := player.hands.aim_amount > 0.05
	var top := 7.5 if fighting else 3.2
	var want := (error * (11.0 if fighting else 5.0)).limit_length(top)
	_rate = _rate.move_toward(want, (75.0 if fighting else 16.0) * STEP)
	var scale := flow.tuning.mouse_sensitivity * lerpf(1.0, 0.62, player.hands.aim_amount)
	var event := InputEventMouseMotion.new()
	event.relative = -_rate.limit_length(most / STEP) * STEP / scale
	event.screen_relative = event.relative
	flow.get_viewport().push_input(event, true)
	return error.length()


## Keep watching the rescue through the actual player camera. The normal combat
## decision still takes priority over this when a threat appears.
func _travel(player: Player, delta: float) -> void:
	var santa := flow.mission.battle.hostage
	if santa.is_rising() or santa.boarding:
		key(KEY_W, false)
		key(KEY_D, false)
		key(KEY_F, false)
		_look_at(player, santa.eye() - Vector3.UP * 0.23, 0.12)
		return
	super(player, delta)


## Backing away from a balustrade runs into the opposite wall. Move up a
## tread while tracking the contact, then let the usual fire check resume.
func _fight(player: Player, foe: Captor) -> void:
	var stair: Dictionary = flow.plan.raw["stairs"]
	var p := player.global_position
	var rail := float(stair["x1"])
	if (
		p.x >= float(stair["x0"])
		and p.x < rail
		and p.z > float(stair["z_top"])
		and p.z < float(stair["z_bottom"])
		and foe.position.x > rail
		and foe.position.y > 2.8
		and (_side_step > 0.0 or player.hands.pose.crowd.value > 0.3)
	):
		if _side_step <= 0.0:
			_side_step = 0.56
			note("moving clear of the rail")
		for code: Key in [KEY_W, KEY_S, KEY_D, KEY_F]:
			key(code, false)
		key(KEY_A, true)
		button(MOUSE_BUTTON_LEFT, false)
		button(MOUSE_BUTTON_RIGHT, true)
		_look_at(player, foe.chest(), 0.16)
		return
	key(KEY_A, false)
	_side_step = 0.0
	super(player, foe)
