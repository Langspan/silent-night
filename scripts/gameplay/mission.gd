## Builds one playable mission from the floor plan and a chosen pair of entries, then runs it.
class_name Mission
extends Node3D

signal finished(state: MissionState)
## Something the player must not miss. Tone is one of the UiKit colour names.
signal notice(text: String, tone: String)

const TRACE_WARNING := 30.0
## How near Santa has to be before looking at him counts as finding him.
const KNOW_HIM := 9.0
## Alder has to be at the sleigh too, though not standing on top of it.
const LEAD_SLACK := 1.5

var battle: Battle
var player: Player
var lens: Lens
var tuning: Tuning
var alpha: Dictionary
var bravo: Dictionary
var ending := false
var _spot: Dictionary
var _warned := false
var _rng := RandomNumberGenerator.new()
var _bravo_called := false
var _separated := false


func start(
	house: House, settings: Tuning, alpha_id: String, bravo_id: String, mission_seed: int
) -> void:
	tuning = settings
	_rng.seed = mission_seed
	battle = Battle.new()
	battle.house = house
	battle.plan = house.plan
	battle.tuning = tuning
	battle.lines = ScriptLines.new(mission_seed)
	battle.sounds = SoundBoard.new()
	battle.effects = Effects.new()
	add_child(battle)
	battle.add_child(battle.sounds)
	battle.add_child(battle.effects)
	for unit: Node in house.doors.values() + house.windows.values():
		unit.connect("noise", battle.noise)
	alpha = house.plan.entry(alpha_id)
	bravo = house.plan.entry(bravo_id)
	_spawn_hostage()
	_spawn_captors()
	_spawn_player()
	_spawn_elves()
	battle.alarm_raised.connect(_on_alarm)
	battle.eyes_on_hostage.connect(_on_eyes_on)
	battle.hostage.following.connect(_on_following)
	battle.go_given.connect(_on_go)
	for elf: Elf in battle.elves:
		elf.fell.connect(_on_elf_down)
	# WHY: GameFlow attaches the HUD immediately after start returns.
	battle.speak.call_deferred("", str(battle.lines.lines["command_start"][0]), Vector3.INF)


func _physics_process(delta: float) -> void:
	if ending:
		return
	var shaft := (
		player.insertion.hands_busy()
		and player.global_position.y > 0.2
		and player.global_position.y < 5.4
	)
	var outdoors := battle.plan.room_at(player.global_position) == ""
	battle.sounds.mix_room(delta, outdoors, shaft, battle.state.alarm)
	var tense := battle.state.alarm and battle.state.phase == MissionState.Phase.FIND
	battle.sounds.set_dread(0.0 if shaft else (0.58 if tense else 0.15))
	if not _bravo_called and battle.clock > 9.0:
		_bravo_called = true
		if bravo_waiting():
			battle.speak(_bravo_voice(), str(battle.lines.pick("bravo_ready")), Vector3.INF)
	battle.comms.check_stairs(delta)
	_idle_talk(delta)
	_look_for_santa()
	_watch_hostage()
	_update_escort_gap()
	_check_extraction()
	if battle.state.is_over():
		_end()


func _spawn_hostage() -> void:
	var spots: Array = battle.plan.raw["hostage_rooms"]
	_spot = spots[_rng.randi_range(0, spots.size() - 1)]
	battle.hostage = Hostage.new()
	battle.hostage.battle = battle
	battle.hostage.call_sign = "Santa"
	battle.hostage.build(SoldierBody.Role.SANTA, 0)
	battle.add_child(battle.hostage)
	battle.hostage.bind_to(_spot)
	battle.house.light_hostage(_spot)


func _spawn_captors() -> void:
	var guard := _add_captor([FloorPlan.vec(_spot["guard"])], deg_to_rad(float(_spot["guard_yaw"])))
	guard.is_guard = true
	guard.is_mayor = true
	guard.call_sign = "Burgermeister"
	var posts: Array = (battle.plan.raw["guards"] as Array).duplicate()
	for i: int in range(posts.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var held: Variant = posts[i]
		posts[i] = posts[j]
		posts[j] = held
	for i: int in mini(tuning.captors - 1, posts.size()):
		var points: Array[Vector3] = []
		for p: Array in posts[i]["route"]:
			points.append(FloorPlan.vec(p))
		var yaw := _rng.randf() * TAU
		if points.size() > 1:
			if _rng.randf() < .5:
				points.reverse()
			var route_start := _rng.randi_range(0, points.size() - 1)
			for k: int in route_start:
				points.append(points.pop_front())
		if int(posts[i]["level"]) == 0 and points[0].x < 6.0:
			points = [Vector3(5, 0, 5.2), Vector3(4.95, 0, 9.2), Vector3(1.4, 0, 5.8)]
			yaw = -1.15
		var sentry := _add_captor(points, yaw)
		sentry.start_round(_rng.randf_range(1.4, 4.2))
	battle.state.captors_total = battle.captors.size()


func _add_captor(points: Array[Vector3], yaw: float) -> Captor:
	var captor := Captor.new()
	captor.battle = battle
	captor.call_sign = "Captor"
	captor.build(SoldierBody.Role.CAPTOR, battle.captors.size())
	battle.add_child(captor)
	captor.place(points, yaw)
	battle.captors.append(captor)
	return captor


func _spawn_player() -> void:
	player = Player.new()
	player.battle = battle
	battle.player = player
	battle.add_child(player)
	player.insertion.begin(alpha)
	player.insertion.entered.connect(_on_player_inside)
	player.camera.make_current()
	lens = Lens.new()
	lens.player = player
	lens.house = battle.house
	lens.tuning = tuning
	add_child(lens)


func _spawn_elves() -> void:
	var out := FloorPlan.vec(alpha["out"])
	var ground := Vector3(out.x + 1.1, 0.0, out.z)
	if float(out.y) > 1.0:
		ground = Vector3(6.2, 0.0, 14.5)
	var juniper := _add_elf("Juniper", ground, 3)
	if float(out.y) > 1.0:
		juniper.order = Elf.Order.HOLD
		juniper.hold_spot = ground
	var away := FloorPlan.vec(bravo["out"])
	for i: int in 2:
		var elf := _add_elf(
			["Birch", "Hale"][i], Vector3(away.x + (i * 1.2 - 0.6), 0, away.z), 4 + i
		)
		elf.is_bravo = true
		elf.leader = i == 0
		elf.entry = bravo
		elf.order = Elf.Order.WAIT_FOR_GO
		elf.rotation.y = deg_to_rad(float(bravo["yaw"]))
		battle.go_given.connect(elf.go)


func _add_elf(call_sign: String, at: Vector3, seed_id: int) -> Elf:
	var elf := Elf.new()
	elf.battle = battle
	elf.call_sign = call_sign
	elf.build(SoldierBody.Role.ELF, seed_id)
	battle.add_child(elf)
	elf.global_position = at
	battle.elves.append(elf)
	return elf


func _on_player_inside() -> void:
	if str(alpha["kind"]) in ["chimney", "rope"]:
		battle.elves[0].enter_by(alpha, 2.2)


func _on_alarm() -> void:
	battle.give_go()
	notice.emit("They know you are here", "red")


func _on_go() -> void:
	notice.emit("Go order sent. Bravo is moving", "green")


func _bravo_voice() -> String:
	for elf: Elf in battle.elves:
		if elf.is_bravo and elf.is_alive() and elf.leader:
			return elf.call_sign
	return "North Pole Actual"


func _on_elf_down(elf: Elf) -> void:
	if elf.is_bravo and elf.leader:
		for partner: Elf in battle.elves:
			if partner.is_bravo and partner.is_alive():
				partner.leader = true
	notice.emit("%s is down" % elf.call_sign, "red")


func _on_following() -> void:
	notice.emit("Santa following", "green")


## Bravo is standing by and the go order would still do something.
func bravo_waiting() -> bool:
	if battle.went:
		return false
	for elf: Elf in battle.elves:
		if elf.is_bravo and elf.is_alive() and elf.order == Elf.Order.WAIT_FOR_GO:
			return true
	return false


## Seconds left to free Santa, or -1 when no clock is running.
func deadline_left() -> float:
	if not battle.state.alarm or battle.state.phase != MissionState.Phase.FIND:
		return -1.0
	return maxf(0.0, tuning.hostage_deadline - battle.state.alarm_time)


## A seven-metre gap raises the cue. Clear it at normal escort distance,
## even if the player doubles back immediately. Never delay a new order.
func _update_escort_gap() -> void:
	var santa := battle.hostage
	if santa.bound or santa.waiting or santa.boarding or santa.is_rising():
		_separated = false
		return
	var gap := santa.global_position.distance_to(player.global_position)
	_separated = gap > (3.0 if _separated else 7.0)


## Why the walk out has not finished yet, in a few words, or "" when all is well.
func escort_note() -> String:
	if battle.state.phase != MissionState.Phase.ESCORT:
		return ""
	var santa := battle.hostage
	if santa.boarding:
		return "Santa boarding"
	if santa.is_rising():
		return "Santa is getting up"
	return _escort_words(santa, _place_name(santa.global_position))


func _escort_words(santa: Hostage, place: String) -> String:
	if _at_sleigh(santa.global_position, 0.0):
		return "Santa is at the sleigh. Get to him"
	if _at_sleigh(player.global_position, LEAD_SLACK):
		var told := "You told him to stay %s" if santa.waiting else "He is %s"
		return "Waiting for Santa. " + told % place
	if santa.waiting:
		return "Santa is waiting %s. Move close and press %s" % [place, Controls.key_name("use")]
	if _separated:
		return "Santa has fallen behind. He is %s" % place
	return "Santa following"


func _place_name(at: Vector3) -> String:
	var id := battle.plan.room_at(at)
	return "in the %s" % _spoken_room(id) if id != "" else "outside"


func _spoken_room(id: String) -> String:
	if id == "":
		return "yard"
	var data := battle.plan.room(id)
	var words := str(data["name"]).to_lower()
	return words if int(data["level"]) == 0 or id == "landing" else "upstairs " + words


## Alder finds Santa by looking at him with enough light, or goggles, to know who it is.
func _look_for_santa() -> void:
	var state := battle.state
	if state.identified or state.phase != MissionState.Phase.FIND:
		return
	var at := battle.hostage.eye()
	var gap := player.eye().distance_to(at)
	if gap > KNOW_HIM or player.look_direction().dot(player.eye().direction_to(at)) < 0.86:
		return
	var lit := player.tools.night_vision or gap < 3.0 or battle.light_at(at) > 0.12
	if lit and battle.clear_line(player.eye(), at) and state.identify():
		notice.emit("Santa located", "green")


## The radio call and the objective come from the same report, so they always agree.
func _on_eyes_on(room_id: String) -> void:
	var where := _spoken_room(room_id)
	if battle.state.report_room(room_id, where):
		var line := "Eyes on Santa. %s." % where.capitalize()
		battle.speak(_bravo_voice(), line, Vector3.INF, Battle.Weight.CRITICAL)


func _idle_talk(delta: float) -> void:
	if battle.state.alarm or not battle.roll(delta * 0.06):
		return
	for captor: Captor in battle.captors:
		var near := captor.global_position.distance_to(player.global_position) < 8.0
		if captor.mood == Captor.Mood.POST and near and captor.is_alive():
			battle.comms.converse(captor)
			return


## Once the shooting starts, whoever still stands over Santa will use him when time runs out.
func _watch_hostage() -> void:
	if not battle.state.alarm or battle.state.phase != MissionState.Phase.FIND:
		return
	var left := tuning.hostage_deadline - battle.state.alarm_time
	var guard := _guard()
	if guard == null:
		return
	if left < TRACE_WARNING and not _warned:
		_warned = true
		var threat := "mayor_deadline" if guard.is_mayor else "deadline"
		battle.say(guard.call_sign, threat, guard.eye(), true)
	if left <= 0.0 and guard.can_fight():
		if guard.global_position.distance_to(battle.hostage.global_position) < 5.0:
			battle.sounds.at("shot_loud_0", guard.eye(), 8.0)
			battle.hostage.take_hit(400.0, guard, battle.hostage.eye())


func _guard() -> Captor:
	for captor: Captor in battle.captors:
		if captor.is_guard and captor.can_fight():
			return captor
	for captor: Captor in battle.captors:
		if captor.mood == Captor.Mood.HOLDING and not captor.is_guard:
			captor.is_guard = true
			captor.route = [FloorPlan.vec(_spot["guard"])]
			return captor
	return null


func _check_extraction() -> void:
	if battle.state.phase != MissionState.Phase.ESCORT or battle.hostage.is_rising():
		return
	if battle.hostage.boarding:
		if battle.hostage.aboard and battle.hostage.is_alive():
			battle.state.extract()
		return
	var both := (
		battle.hostage.is_alive()
		and _at_sleigh(battle.hostage.global_position, 0.0)
		and _at_sleigh(player.global_position, LEAD_SLACK)
	)
	if both:
		battle.hostage.board(battle.house.grounds.seat())


func _at_sleigh(at: Vector3, slack: float) -> bool:
	var zone: Dictionary = battle.plan.raw["extraction"]
	return at.distance_to(FloorPlan.vec(zone["pos"])) < float(zone["radius"]) + slack


func _end() -> void:
	ending = true
	if battle.state.phase == MissionState.Phase.WON:
		await _bring_him_home()
		return
	player.frozen = true
	if not battle.hostage.is_alive():
		battle.speak(
			"", str(battle.lines.pick("command_lose_santa")), Vector3.INF, Battle.Weight.CRITICAL
		)
	await get_tree().create_timer(2.6).timeout
	lens.fade_goal = 1.0
	await get_tree().create_timer(1.2).timeout
	finished.emit(battle.state)


## Only the seat confirmation lowers the rifle and clears the combat display.
func _bring_him_home() -> void:
	player.at_ease = true
	battle.sounds.set_dread(0.0)
	notice.emit("Santa aboard", "green")
	await get_tree().create_timer(1.0).timeout
	battle.speak("Alder", battle.extraction_report(), Vector3.INF, Battle.Weight.CRITICAL)
	var flight := SleighFlight.new()
	add_child(flight)
	await flight.launch(self)
	lens.fade_goal = 1.0
	await get_tree().create_timer(1.2).timeout
	player.frozen = true
	finished.emit(battle.state)
