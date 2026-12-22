## A Silent Night Unit operator. Juniper covers the player; Birch and Hale breach on the go code.
class_name Elf
extends Agent

signal fell(elf: Elf)

enum Order { FOLLOW, HOLD, WAIT_FOR_GO, ENTER, CLEAR, BREACH, DONE }

var order := Order.FOLLOW
var is_bravo := false
var leader := false
var offset := Vector3(0.7, 0, 1.3)
var entry: Dictionary
var target: Captor
var hold_spot := Vector3.ZERO
var covering := false
var _sector := Vector3.INF
var _check_sector := 0.0
var _rooms: Array[String] = []
var _react := 0.0
var _trigger := 0.0
var _linger := 0.0
var _breach_door: DoorUnit
var _stage := 0
var _timer := 0.0
var _found := false


func toggle_hold() -> void:
	if order == Order.HOLD:
		order = Order.FOLLOW
		battle.say(call_sign, "elf_ack", eye(), true)
	else:
		order = Order.HOLD
		hold_spot = global_position
		body.poser.hold_signal = 0.72
		battle.say(call_sign, "elf_hold", eye(), true)


## Stack on a door, open it hard, bang it and clear the room behind.
func breach(door: DoorUnit) -> void:
	order = Order.BREACH
	_breach_door = door
	_stage = 0
	battle.say(call_sign, "elf_ack", eye(), true)


## Comes through the same way the player did, a moment behind.
func enter_by(data: Dictionary, delay: float) -> void:
	entry = data
	order = Order.ENTER
	_timer = delay
	_stage = 0


func on_hurt(_by: Node3D) -> void:
	battle.say(call_sign, "elf_hit", eye())


func on_death(_by: Node3D) -> void:
	battle.state.elves_down += 1
	battle.speak(
		"North Pole Actual", "%s is down." % call_sign, Vector3.INF, Battle.Weight.CRITICAL
	)
	fell.emit(self)


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_timer -= delta
	if is_traversing():
		move(delta)
		return
	if order != Order.WAIT_FOR_GO and not (is_bravo and order == Order.ENTER):
		_engage(delta)
	covering = false
	if target == null and _cover(delta):
		move(delta)
		return
	if target == null:
		match order:
			Order.FOLLOW:
				_follow(delta)
			Order.HOLD:
				_stay(delta, hold_spot)
			Order.ENTER:
				_enter()
			Order.CLEAR:
				_clear(delta)
			Order.BREACH:
				_do_breach(delta)
	else:
		halt()
	move(delta)


func go() -> void:
	if order == Order.WAIT_FOR_GO:
		order = Order.ENTER
		_timer = 0.0 if leader else 1.1
		_stage = 0
		if leader and not battle.state.alarm:
			battle.speak(call_sign, str(battle.lines.pick("bravo_go")), Vector3.INF)


func _engage(delta: float) -> void:
	if target != null and (not target.can_fight() and target.mood != Captor.Mood.STUNNED):
		target = null
		_linger = 0.6
	if target == null:
		target = _pick_target()
		_react = battle.tuning.elf_reaction
		if target == null:
			body.aiming = false
			return
		battle.comms.report_contact(self, target)
	var at := target.chest()
	if not battle.clear_line(eye(), at) and not battle.clear_line(eye(), target.eye()):
		target = null
		return
	body.aiming = true
	body.aim_point = at
	turn_to(at - global_position, delta, 10.0)
	_react -= delta
	_trigger -= delta
	var ready := _react <= 0.0 and _trigger <= 0.0 and can_shoot()
	if ready and facing().dot(eye().direction_to(at)) > 0.85:
		_trigger = 0.22
		shoot(at, battle.tuning.elf_spread, 46.0, true)
		battle.noise(global_position, 7.0)


## Nobody shoots first while the house is asleep unless the player does or they are spotted.
func _pick_target() -> Captor:
	var loose := (
		battle.state.alarm
		or battle.clock - battle.last_friendly_shot < 1.5
		or order == Order.BREACH
		or (is_bravo and battle.went)
	)
	var best: Captor = null
	var nearest := 18.0
	for captor: Captor in battle.captors:
		if not captor.can_fight() and captor.mood != Captor.Mood.STUNNED:
			continue
		if not loose and captor.mood != Captor.Mood.ENGAGED:
			continue
		var gap := eye().distance_to(captor.eye())
		if gap > nearest or facing().dot(eye().direction_to(captor.eye())) < -0.2:
			continue
		if battle.clear_line(eye(), captor.eye()):
			nearest = gap
			best = captor
	return best


## Orders and visible threats take precedence over covering an opening.
func _cover(delta: float) -> bool:
	if order not in [Order.FOLLOW, Order.CLEAR, Order.HOLD] or battle.player == null:
		return false
	_check_sector -= delta
	if _check_sector <= 0.0:
		_sector = _watch_point()
		_check_sector = 0.16
	if _sector == Vector3.INF:
		return false
	covering = true
	halt()
	body.aiming = true
	body.aim_point = _sector
	turn_to(_sector - eye(), delta, 5.0)
	return true


func _watch_point() -> Vector3:
	var santa := battle.hostage
	var lead := battle.player
	if (
		santa != null
		and (
			santa.is_rising()
			or (santa.bound and lead.tools.focus == santa and lead.tools.is_working())
		)
	):
		var gap := eye().distance_to(santa.eye())
		if gap < 5.0 and battle.clear_line(eye(), santa.eye()):
			for other: Elf in battle.elves:
				if other != self and other.is_alive() and other.covering and other.target == null:
					return Vector3.INF
			return battle.comms.nearest_gate(self, santa.global_position, 5.5)
	if order == Order.CLEAR and not leader:
		for other: Elf in battle.elves:
			if (
				other.leader
				and other.is_alive()
				and other.order == Order.CLEAR
				and other.speed_now > 0.35
				and eye().distance_to(other.eye()) < 3.0
				and battle.clear_line(eye(), other.eye())
			):
				return battle.comms.nearest_gate(self, other.global_position, 1.25)
	if (
		order == Order.FOLLOW
		and lead.global_position.distance_to(global_position) < 2.6
		and lead.speed_now < 0.35
	):
		var room := battle.plan.room_at(global_position)
		if room in ["hall", "landing"] and lead.global_position.z < 7.5:
			var angle := Vector3.BACK if lead.look_direction().z < 0.0 else Vector3.FORWARD
			return eye() + angle * 3.0
	return Vector3.INF


func _follow(delta: float) -> void:
	var lead := battle.player
	if lead == null or lead.is_inserting():
		return
	var goal := lead.global_position + lead.global_basis * offset
	var escort := battle.hostage
	goal = battle.comms.escort_slot(goal)
	var gap := global_position.distance_to(lead.global_position)
	if gap > 2.2 or (absf(global_position.y - lead.global_position.y) > 1.0):
		go_to(goal, 3.6 if gap > 5.0 else (2.1 if lead.speed_now > 1.4 else 1.5))
	elif gap < 1.6:
		halt()
	if speed_now > 0.4:
		turn_to(velocity, delta)
	else:
		var sector := (
			-lead.look_direction()
			if escort != null and not escort.bound
			else lead.look_direction().rotated(Vector3.UP, 0.5)
		)
		turn_to(sector, delta, 3.0)


func _stay(delta: float, spot: Vector3) -> void:
	go_to(spot, 1.6)
	if speed_now > 0.4:
		turn_to(velocity, delta)


func _enter() -> void:
	if _timer > 0.0 or _stage > 0:
		return
	_stage = 1
	var inside := FloorPlan.vec(entry["in"])
	var out := FloorPlan.vec(entry["out"])
	var side := Vector3(0.45, 0, 0) if leader else Vector3(-0.45, 0, 0)
	var landing := inside + side
	if entry["kind"] == "chimney":
		landing = inside + Vector3(.5, 0, 0)
	if not _way_is_free(landing):
		_stage = 0
		_timer = 0.15
		return
	var path := Climb.new()
	match str(entry["kind"]):
		"chimney":
			global_position = Vector3(-0.56, 3.2, 7.0)
			path.add(Vector3(-0.56, 0.05, 7.0), 1.05)
			path.add(Vector3(0.75, 0.02, 7.0), 1.05)
			path.add(inside + Vector3(0.5, 0.02, 0), TALL)
		"door":
			var door := battle.house.doors[entry["opening"]]
			if is_bravo and leader and not door.destroyed:
				battle.detonate(door, out)
				battle.noise(door.center(), 70.0, true)
			var line := door.through(out)
			var gate := Vector3(door.global_position.x, 0.02, door.global_position.z)
			path.add(gate - line * 0.7, TALL)
			path.add(gate + line * 0.7, TALL)
			path.add(door.clear_of_leaf(inside + side), TALL)
		_:
			var window := battle.house.windows[entry["opening"]]
			battle.smash_window(window, out)
			if is_bravo and leader:
				battle.noise(window.center(), 19.0)
				battle.throw_flash(
					window.center() + window.through(out) * 0.4, window.through(out) * 3.5
				)
			if str(entry["kind"]) == "rope":
				global_position = out + side
			path = Climb.over_sill(window, out, inside + side, 0.0)
	traverse(path, 2.7)
	if is_bravo:
		order = Order.CLEAR
		_plan_rooms()
	else:
		order = Order.FOLLOW


## The next operator holds until the one in front has cleared the opening and the landing.
func _way_is_free(landing: Vector3) -> bool:
	for other: Elf in battle.elves:
		if other == self or not other.is_alive():
			continue
		if other.is_traversing() and str(other.entry.get("id")) == str(entry["id"]):
			return false
		if other.global_position.distance_to(landing) < 0.6:
			return false
	return battle.player == null or battle.player.global_position.distance_to(landing) > 0.7


func _plan_rooms() -> void:
	var level := int(entry["level"])
	var start := str(entry["room"])
	_rooms.append(start)
	var here := battle.plan.room_center(start)
	var rest: Array[Dictionary] = []
	for data: Dictionary in battle.plan.rooms:
		if data["id"] != start:
			rest.append(data)
	rest.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var pa := here.distance_to(battle.plan.room_center(a["id"]))
			var pb := here.distance_to(battle.plan.room_center(b["id"]))
			return (
				pa + (0.0 if int(a["level"]) == level else 50.0)
				< pb + (0.0 if int(b["level"]) == level else 50.0)
			)
	)
	for data: Dictionary in rest:
		if int(data["level"]) == level:
			_rooms.append(data["id"])


func _clear(delta: float) -> void:
	_linger -= delta
	if _linger > 0.0:
		turn_to(facing().rotated(Vector3.UP, 1.2), delta, 1.8)
		return
	if leader:
		_spot_hostage()
	if _rooms.is_empty():
		order = Order.HOLD
		hold_spot = global_position
		if leader:
			battle.speak(call_sign, str(battle.lines.pick("bravo_set")), Vector3.INF)
		return
	var goal := battle.plan.room_center(_rooms[0])
	goal += Vector3(0.7, 0, 0.3) if leader else Vector3(-0.7, 0, -0.5)
	go_to(goal, 1.9)
	if speed_now > 0.3:
		turn_to(velocity, delta)
	if arrived(0.8) or _stalled(delta):
		_rooms.remove_at(0)
		_linger = 1.5
		if leader:
			battle.say(call_sign, "elf_clear", eye())


func _stalled(delta: float) -> bool:
	_stage = _stage + 1 if speed_now < 0.15 else 1
	return _stage > int(2.5 / delta)


func _spot_hostage() -> void:
	if _found or battle.hostage == null or battle.state.phase != MissionState.Phase.FIND:
		return
	if (
		battle.clear_line(eye(), battle.hostage.eye())
		and eye().distance_to(battle.hostage.eye()) < 7.0
	):
		_found = true
		battle.eyes_on_hostage.emit(battle.plan.room_at(battle.hostage.global_position))


func _do_breach(delta: float) -> void:
	var door := _breach_door
	var near := door.through(battle.player.global_position)
	match _stage:
		0:
			var spot := door.global_position - near * 0.75 + door.global_basis.x * 0.75
			go_to(spot, 2.2)
			if arrived(0.5) or _timer < -8.0:
				_stage = 1
				_timer = 0.5
		1:
			turn_to(near, delta)
			if _timer < 0.0:
				if not door.kick(global_position) and not door.kick(global_position):
					return
				battle.sounds.at("door_kick", door.center(), 4.0)
				battle.noise(door.center(), 20.0, true)
				battle.say(call_sign, "elf_flash", eye(), true)
				battle.throw_flash(eye() + near * 0.5, near * 5.0 + Vector3(0, 0.6, 0))
				hold_spot = door.global_position + near * 2.4
				_stage = 2
				_timer = 1.75
		2:
			if _timer < 0.0:
				go_to(hold_spot, 2.6)
				turn_to(velocity, delta)
				if arrived(0.6) or _timer < -4.0:
					order = Order.HOLD
					battle.say(call_sign, "elf_clear", eye(), true)
