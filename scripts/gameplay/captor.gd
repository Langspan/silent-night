## One of the town watch: patrols, notices, hunts, holds an angle, panics, gives up.
class_name Captor
extends Agent

enum Mood { POST, SUSPICIOUS, ENGAGED, HOLDING, STUNNED, SURRENDERED, CUFFED, DOWN }

var mood := Mood.POST
var route: Array[Vector3] = []
var post_yaw := 0.0
var awareness := 0.0
var is_mayor := false
var is_guard := false
var target: Node3D
var last_seen := Vector3.ZERO
var drawn := 0.0
var secured := false
var _leg := 0
var _wait := 0.0
var _stun := 0.0
var _react := 0.0
var _burst := 0
var _trigger := 0.0
var _lost := 0.0
var _scan := 0.0
var _hunter := false
var _asked := false
var _bodies_seen: Array[Captor] = []


func place(points: Array[Vector3], yaw: float) -> void:
	route = points
	post_yaw = yaw
	global_position = points[0]
	rotation.y = yaw


func start_round(pause: float) -> void:
	_wait = pause
	if route[0].x < 6.0 and route[0].y < 1.0:
		_wait += 6.0


func inspect_toy(at: Vector3) -> void:
	if mood not in [Mood.POST, Mood.SUSPICIOUS] or is_guard:
		return
	mood = Mood.SUSPICIOUS
	halt()
	last_seen = at
	_wait = .45
	drawn = 5.6
	battle.say(call_sign, "clockwork", eye())


func can_fight() -> bool:
	return is_alive() and mood < Mood.STUNNED


func hear(at: Vector3, loud: float, violent: bool) -> void:
	if not can_fight():
		return
	if violent and loud > 0.05:
		last_seen = at
		battle.raise_alarm()
		if mood != Mood.ENGAGED:
			_enter_holding()
		return
	if mood == Mood.POST or mood == Mood.SUSPICIOUS:
		awareness = maxf(awareness, 0.3 + 0.45 * loud)
		last_seen = at
		_suspect()


func stun(seconds: float) -> void:
	if not is_alive() or mood >= Mood.SURRENDERED:
		return
	mood = Mood.STUNNED
	_stun = maxf(_stun, seconds)
	halt()
	body.aiming = false
	battle.say(call_sign, "breach_shock", eye())
	battle.raise_alarm()


func surrender(quiet := false) -> void:
	mood = Mood.SURRENDERED
	halt()
	body.give_up()
	if quiet:
		body.poser.reading = false
		body.poser.peering = false
		return
	var line: String = battle.lines.pick("surrender")
	battle.speak(call_sign, line, eye(), Battle.Weight.CRITICAL)


## Only once the rifle has left his hands and they are up where you can see them.
func can_be_cuffed() -> bool:
	return is_alive() and mood == Mood.SURRENDERED and body.poser.yielding > 0.8


func cuff() -> void:
	mood = Mood.CUFFED
	body.in_cuffs = true
	battle.state.captors_arrested += 1


func on_hurt(by: Node3D) -> void:
	if mood >= Mood.SURRENDERED:
		return
	last_seen = by.global_position
	target = by
	if health < 40.0 and not _asked and not is_mayor:
		_asked = true
		if battle.roll(0.35):
			surrender()
			return
	if mood != Mood.STUNNED:
		_engage(by)


func on_death(by: Node3D) -> void:
	if (mood == Mood.SURRENDERED or mood == Mood.CUFFED) and not by is Captor:
		battle.state.unlawful += 1
	else:
		battle.state.captors_down += 1
	mood = Mood.DOWN
	if by is Elf:
		battle.say((by as Elf).call_sign, "elf_down", (by as Elf).eye())


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	if secured:
		return
	drawn = maxf(0.0, drawn - delta) if mood == Mood.SUSPICIOUS and not battle.state.alarm else 0.0
	body.poser.reading = mood == Mood.POST and speed_now < .25 and _wait > .6
	body.poser.peering = drawn > 0.0 and arrived(1.2) and _wait < 0.0
	_scan -= delta
	if _scan <= 0.0 and mood < Mood.STUNNED:
		_look_around(0.1 - _scan)
		_scan = 0.1
	match mood:
		Mood.POST:
			_patrol(delta)
		Mood.SUSPICIOUS:
			_investigate(delta)
		Mood.ENGAGED:
			_fight(delta)
		Mood.HOLDING:
			_hold(delta)
		Mood.STUNNED:
			_recover(delta)
	move(delta)


func _look_around(elapsed: float) -> void:
	var best := 0.0
	var seen: Node3D = null
	var outdoors := battle.plan.room_at(global_position) == ""
	for other: Node3D in battle.intruders():
		var at: Vector3 = other.call("eye")
		var gap := at - eye()
		if gap.length() > Awareness.SIGHT_RANGE:
			continue
		var angle := facing().angle_to(Vector3(gap.x, 0, gap.z))
		var crouched := other is Player and (other as Player).is_crouched()
		var pace: float = other.get("speed_now")
		var gain := Awareness.sight_gain(gap.length(), angle, battle.light_at(at), crouched, pace)
		if not outdoors and battle.plan.room_at(other.global_position) == "":
			gain *= Awareness.THROUGH_GLASS
			if (
				not battle.state.alarm
				and pace < .1
				and gap.length() > 2.8
				and not battle.player.lamp_on()
			):
				gain = 0.0
		if not battle.state.alarm and gap.length() > 1.05 and not battle.player.lamp_on():
			if drawn > 0.0:
				gain *= .20
			elif crouched or pace < .25:
				gain *= .36
			if body.poser.reading:
				gain *= .42
		if gain > best and battle.clear_line(eye(), at):
			best = gain
			seen = other
	if seen != null:
		var alert := 2.2 if battle.state.alarm else 1.0
		awareness = minf(1.2, awareness + best * alert * elapsed)
		if drawn <= 0 or awareness >= .78:
			last_seen = seen.global_position
		if awareness >= 1.0:
			_engage(seen)
		elif awareness > 0.35 and mood == Mood.POST:
			_suspect()
	else:
		awareness = maxf(0.0, awareness - 0.10 * elapsed)
	for other: Captor in battle.captors:
		if other.mood != Mood.DOWN or _bodies_seen.has(other):
			continue
		var floor_spot := other.global_position + Vector3(0, 0.3, 0)
		if (
			eye().distance_to(floor_spot) < 7.0
			and _in_view(floor_spot)
			and battle.clear_line(eye(), floor_spot)
		):
			_bodies_seen.append(other)
			battle.say(call_sign, "found_body", eye(), true)
			battle.raise_alarm()
			last_seen = other.global_position
			_enter_holding()


func _in_view(at: Vector3) -> bool:
	return facing().dot(eye().direction_to(at)) > 0.3


func _patrol(delta: float) -> void:
	body.aiming = false
	if battle.state.alarm:
		_enter_holding()
		return
	if _wait > 0 and arrived():
		_wait -= delta
		turn_to(Vector3(-sin(post_yaw), 0, -cos(post_yaw)), delta, 1.8)
		return
	if route.size() < 2:
		turn_to(Vector3(-sin(post_yaw), 0, -cos(post_yaw)), delta, 2.0)
		if not arrived() or global_position.distance_to(route[0]) > 0.6:
			go_to(route[0], 1.1)
		return
	if arrived():
		_wait -= delta
		if _wait <= 0.0:
			_leg = (_leg + 1) % route.size()
			_wait = 3.0 + 4.0 * absf(sin(battle.clock + get_index()))
			post_yaw = rotation.y + (.86 if _leg % 2 else -.92)
			go_to(route[_leg], 1.1)
	else:
		turn_to(velocity, delta, 3.5)


func _suspect() -> void:
	if mood == Mood.POST:
		mood = Mood.SUSPICIOUS
		_wait = 1.1
		halt()
		battle.say(call_sign, "mayor_suspicious" if is_mayor else "suspicious", eye())


func _investigate(delta: float) -> void:
	body.aiming = false
	_wait -= delta
	if _wait > 0.0 or is_guard:
		turn_to(last_seen - global_position, delta, 3.0)
		if is_guard and _wait < -5.0:
			_stand_down()
		return
	go_to(last_seen, 1.3)
	if not arrived(0.9):
		turn_to(velocity, delta, 4.0)
		if _wait > -14.0:
			return
	halt()
	if drawn > 0:
		turn_to(last_seen - global_position, delta, 3.8)
	else:
		turn_to(facing().rotated(Vector3.UP, 0.9), delta, 1.4)
	if _wait < -9.0:
		_stand_down()


func _stand_down() -> void:
	awareness = 0.0
	mood = Mood.POST
	battle.say(call_sign, "nothing", eye())
	go_to(route[_leg], 1.1)


func _engage(who: Node3D) -> void:
	target = who
	_lost = 0.0
	if mood == Mood.ENGAGED:
		return
	mood = Mood.ENGAGED
	_react = battle.tuning.captor_reaction * (0.6 if battle.state.alarm else 1.25)
	_burst = 0
	halt()
	battle.say(call_sign, "contact", eye(), not battle.state.alarm)
	get_tree().create_timer(0.7).timeout.connect(_shout)


func _shout() -> void:
	if is_alive() and mood == Mood.ENGAGED:
		battle.raise_alarm()


func _fight(delta: float) -> void:
	if target == null or not bool(target.call("is_alive")):
		_enter_holding()
		return
	var at: Vector3 = target.call("chest")
	var visible_now := battle.clear_line(eye(), target.call("eye")) or battle.clear_line(eye(), at)
	body.aiming = true
	body.aim_point = at if visible_now else last_seen + Vector3(0, 1.2, 0)
	turn_to(body.aim_point - global_position, delta)
	if not visible_now:
		_lost += delta
		if _lost > 1.6:
			_enter_holding()
		return
	_lost = 0.0
	last_seen = target.global_position
	_react -= delta
	_trigger -= delta
	if _react > 0.0 or _trigger > 0.0 or not can_shoot():
		return
	if facing().dot((at - global_position).normalized()) < 0.8:
		return
	_burst += 1
	_trigger = 0.11
	if _burst >= 3:
		_burst = 0
		_trigger = 0.75
	var distance := eye().distance_to(at)
	var spread := battle.tuning.captor_spread * (1.0 + 0.12 * _burst)
	spread *= 0.7 if distance > 8.0 else 1.0
	shoot(at, spread, battle.tuning.captor_damage, false)
	battle.noise(global_position, 45.0, true)


func _enter_holding() -> void:
	if mood == Mood.HOLDING:
		return
	mood = Mood.HOLDING
	_wait = 2.5
	_hunter = not is_guard and battle.roll(0.45)
	halt()


## After contact: guards cover the door to Santa, some push toward the noise, others wait for it.
func _hold(delta: float) -> void:
	body.aiming = true
	body.aim_point = last_seen + Vector3(0, 1.2, 0)
	_wait -= delta
	if is_guard:
		if global_position.distance_to(route[0]) > 0.7:
			go_to(route[0], 2.6)
			turn_to(velocity, delta)
			return
		halt()
		var door := _nearest_door()
		body.aim_point = door
		turn_to(door - global_position, delta)
		return
	if _hunter and _wait < 0.0:
		go_to(last_seen, 1.7)
		if arrived(1.0):
			_hunter = false
			halt()
		else:
			turn_to(velocity, delta)
			body.aim_point = eye() + facing() * 4.0
			return
	turn_to(body.aim_point - global_position, delta, 3.0)


func _nearest_door() -> Vector3:
	var best := last_seen + Vector3(0, 1.2, 0)
	var nearest := 9.0
	for door: DoorUnit in battle.house.doors.values():
		var gap := door.center().distance_to(eye())
		if gap < nearest and absf(door.global_position.y - global_position.y) < 0.5:
			nearest = gap
			best = door.center()
	return best


func _recover(delta: float) -> void:
	_stun -= delta
	body.aiming = false
	turn_to(facing().rotated(Vector3.UP, sin(battle.clock * 5.0)), delta, 1.2)
	if not _asked:
		for other: Node3D in battle.intruders():
			if (
				other.global_position.distance_to(global_position) < 4.5
				and battle.clear_line(eye(), other.call("eye"))
			):
				_asked = true
				if is_mayor or battle.roll(0.5):
					surrender()
				return
	if _stun <= 0.0:
		_enter_holding()
