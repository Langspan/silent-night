## Plays a mission the way a person does: only key, mouse button and mouse motion events.
## It may look at the game state to decide what to press, never to change it.
extends RefCounted

const STEP := 1.0 / 60.0

var tree: SceneTree
var flow: GameFlow
var log_lines: PackedStringArray = []
var timeline: Callable
var _down: Dictionary[Key, bool] = {}
var _buttons: Dictionary[MouseButton, bool] = {}
var _path := PackedVector3Array()
var _repath := 0.0
var _stuck := 0.0
var _last := Vector3.ZERO
var _tap_wait := 0.0
var _cramped := 0.0


func _init(scene_tree: SceneTree, game: GameFlow) -> void:
	tree = scene_tree
	flow = game


## Runs until the mission ends or the time limit passes. Returns true when Santa got out.
func play(limit: float) -> bool:
	var spent := 0.0
	var won := false
	while spent < limit and flow.mission != null:
		if flow.mission.battle.state.phase == MissionState.Phase.WON:
			won = true
		if not flow.mission.ending:
			_think(STEP)
		else:
			release_all()
		await tree.physics_frame
		spent += STEP
		if timeline.is_valid():
			await timeline.call(spent)
	release_all()
	return won


func release_all() -> void:
	for code: Key in _down.keys():
		key(code, false)
	for index: MouseButton in _buttons.keys():
		button(index, false)


func key(code: Key, pressed: bool) -> void:
	if _down.get(code, false) == pressed:
		return
	_down[code] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func button(index: MouseButton, pressed: bool) -> void:
	if _buttons.get(index, false) == pressed:
		return
	_buttons[index] = pressed
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func note(text: String) -> void:
	if log_lines.is_empty() or not log_lines[-1].ends_with(text):
		log_lines.append("%05.1f %s" % [flow.mission.battle.clock, text])


func _think(delta: float) -> void:
	var player := flow.mission.player
	_tap_wait -= delta
	if player.insertion.active:
		_insert(player)
		return
	key(KEY_S, false)
	var foe := _visible_foe(player)
	if foe != null:
		note("fighting")
		_fight(player, foe)
		return
	button(MOUSE_BUTTON_LEFT, false)
	button(MOUSE_BUTTON_RIGHT, false)
	if player.hands.rounds < 12 and player.hands.reloading <= 0.0:
		_tap(KEY_R)
	_travel(player, delta)


func _insert(player: Player) -> void:
	var kind := str(player.insertion.entry["kind"])
	key(KEY_S, kind == "chimney")
	if kind == "rope":
		_tap(KEY_F)


func _visible_foe(player: Player) -> Captor:
	var battle := flow.mission.battle
	var best: Captor = null
	var nearest := 16.0
	for captor: Captor in battle.captors:
		var gap := player.eye().distance_to(captor.eye())
		var armed := captor.can_fight() or captor.mood == Captor.Mood.STUNNED
		if armed and gap < nearest and battle.clear_line(player.eye(), captor.chest()):
			nearest = gap
			best = captor
	return best


func _fight(player: Player, foe: Captor) -> void:
	for code: Key in [KEY_W, KEY_SHIFT, KEY_F]:
		key(code, false)
	button(MOUSE_BUTTON_RIGHT, true)
	var off := _look_at(player, foe.chest(), 0.16)
	if player.hands.rounds == 0:
		_tap(KEY_R)
	_cramped = _cramped + STEP if player.hands.pose.crowd.value > 0.3 else 0.0
	key(KEY_S, _cramped > 0.5 and _cramped < 1.6)
	key(KEY_D, _cramped > 1.6)
	if _cramped > 2.6:
		_cramped = 0.0
	button(MOUSE_BUTTON_LEFT, off < 0.035 and _tap_wait <= 0.0)
	if off < 0.035 and _tap_wait <= 0.0:
		_tap_wait = 0.16


## Turns with mouse motion at a human pace. Returns the remaining error in radians.
func _look_at(player: Player, at: Vector3, most: float) -> float:
	var to := player.eye().direction_to(at)
	var forward := player.look_direction()
	var yaw := wrapf(atan2(-to.x, -to.z) - atan2(-forward.x, -forward.z), -PI, PI)
	var pitch := asin(clampf(to.y, -1.0, 1.0)) - asin(clampf(forward.y, -1.0, 1.0))
	var scale := flow.tuning.mouse_sensitivity * lerpf(1.0, 0.62, player.hands.aim_amount)
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(
		-clampf(yaw * 0.35, -most, most) / scale, -clampf(pitch * 0.35, -most, most) / scale
	)
	event.screen_relative = event.relative
	flow.get_viewport().push_input(event, true)
	return Vector2(yaw, pitch).length()


func _travel(player: Player, delta: float) -> void:
	var santa := flow.mission.battle.hostage
	var goal := santa.global_position + santa.facing() * 0.8
	if not santa.bound:
		goal = FloorPlan.vec(flow.plan.raw["extraction"]["pos"])
	elif player.global_position.distance_to(santa.global_position) < 1.45:
		note("untying Santa")
		key(KEY_W, false)
		_look_at(player, santa.eye(), 0.12)
		key(KEY_F, player.tools.focus == santa)
		return
	if not santa.bound and player.global_position.distance_to(santa.global_position) > 4.5:
		key(KEY_W, false)
		return
	_walk(player, goal, delta)


func _walk(player: Player, goal: Vector3, delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.5
		var map := player.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, player.global_position, goal, true)
	while _path.size() > 0 and _flat(_path[0] - player.global_position).length() < 0.28:
		_path.remove_at(0)
	if _way_in(player) or _path.is_empty():
		return
	_round_open_doors(player)
	var ahead := _path[0]
	if _door_ahead(player, _flat(ahead - player.global_position).normalized()):
		return
	var off := _look_at(player, Vector3(ahead.x, player.eye().y, ahead.z), 0.16)
	key(KEY_F, false)
	key(KEY_W, off < 0.5)
	_stuck = _stuck + delta if player.global_position.distance_to(_last) < 0.004 else 0.0
	_last = player.global_position
	key(KEY_D, _stuck > 0.8)
	if _stuck > 1.6:
		_stuck = 0.0


## Ground floor windows and locked doors are not on the walking map, so they are handled first.
func _way_in(player: Player) -> bool:
	if flow.plan.room_at(player.global_position) != "":
		return false
	var entry := flow.mission.alpha
	if not flow.mission.battle.hostage.bound or str(entry["kind"]) != "window":
		return false
	var window := flow.house.windows[entry["opening"]]
	note("at the window")
	_look_at(player, window.center(), 0.16)
	if player.tools.focus != window:
		key(KEY_W, true)
		return true
	key(KEY_W, false)
	if window.is_open():
		key(KEY_F, false)
		_tap(KEY_F)
	else:
		key(KEY_F, true)
	return true


func _door_ahead(player: Player, along: Vector3) -> bool:
	for door: DoorUnit in flow.house.doors.values():
		var gap := _flat(door.global_position - player.global_position)
		if not door.is_shut() or gap.length() > 1.3 or gap.normalized().dot(along) < 0.4:
			continue
		if absf(door.global_position.y - player.global_position.y) > 1.0:
			continue
		note("opening " + door.id)
		key(KEY_W, false)
		# WHY: Aim at the handle to distinguish it from someone surrendering in the doorway.
		_look_at(player, door.handle(), 0.16)
		if player.tools.focus == door:
			if door.locked:
				key(KEY_F, true)
			elif is_equal_approx(door.angle, door.target):
				key(KEY_F, false)
				_tap(KEY_F)
		return true
	return false


## An open leaf is not on the walking map, so step round its free edge as anyone would.
func _round_open_doors(player: Player) -> void:
	for door: DoorUnit in flow.house.doors.values():
		if _flat(door.global_position - player.global_position).length() > 2.2:
			continue
		var around := door.detour(player.global_position, _path[0])
		if around != Vector3.INF:
			_path.insert(0, around)
			return


func _tap(code: Key) -> void:
	if _tap_wait > 0.0:
		return
	_tap_wait = 0.3
	key(code, true)
	tree.create_timer(0.08, true, true).timeout.connect(key.bind(code, false))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
