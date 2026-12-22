## Priority voice playback and squad calls for one mission.
class_name FieldComms
extends RefCounted

var battle: Battle
var sources: Dictionary[String,Vector3] = {}
var _stairs_reported := false
var _inspect_in := 0.0
var _warrant := false
var _talking := false
var _last_contact := -5.0


func _init(owner: Battle) -> void:
	battle = owner


## Dispatch only when the caption wins priority. Queued lines can change origin.
func voice(speaker: String, line: String) -> void:
	var key := speaker + "|" + line
	var source: Vector3 = sources.get(key, Vector3.INF)
	for member: Elf in battle.elves:
		if member.call_sign == speaker:
			if not member.is_alive():
				return
			if source.is_finite():
				source = member.eye()
	if speaker == "Santa" and battle.hostage != null:
		source = battle.hostage.eye()
	if not source.is_finite():
		battle.sounds.close("radio_open", -18.0)
	battle.sounds.voice(key, source)


func report_contact(elf: Elf, threat: Captor) -> void:
	if (
		not battle.state.alarm
		or battle.clock - _last_contact < 4.0
		or battle.clock < battle.speech_until
	):
		return
	var pos := threat.global_position
	var stairs: Dictionary = battle.plan.raw["stairs"]
	var floor_id := 1 if pos.y >= 2.7 else 0
	if (
		pos.x >= float(stairs.x0)
		and pos.x <= float(stairs.x1)
		and pos.z >= float(stairs.z_top)
		and pos.z <= float(stairs.z_bottom)
	):
		floor_id = 2
	_last_contact = battle.clock
	battle.speak(elf.call_sign, str(battle.lines.lines["elf_contact"][floor_id]), Vector3.INF)


func say_idle(guard: Captor, line: String) -> void:
	if battle.clock >= battle.speech_until:
		battle.speak(guard.call_sign, line, guard.eye(), Battle.Weight.CHATTER)


func converse(guard: Captor) -> void:
	if (
		_talking
		or battle.clock < battle.speech_until
		or battle.state.phase != MissionState.Phase.FIND
		or battle.last_friendly_shot > 0.0
	):
		return
	if guard.is_mayor:
		return
	var exchange: Variant = battle.lines.pick("idle")
	if not exchange is Array or battle.clock < 12.0:
		return
	var partner: Captor
	for other: Captor in battle.captors:
		if (
			other != guard
			and not other.is_mayor
			and other.mood == Captor.Mood.POST
			and guard.eye().distance_to(other.eye()) < 6.0
		):
			partner = other
			break
	_talking = true
	for line: Array in exchange:
		if (
			partner == null
			or guard.mood != Captor.Mood.POST
			or partner.mood != Captor.Mood.POST
			or battle.last_friendly_shot > 0.0
			or battle.clock < battle.speech_until
			or battle.state.phase != MissionState.Phase.FIND
			or battle.state.alarm
			or battle.state.is_over()
		):
			break
		say_idle(guard, str(line[1]))
		var previous := guard
		guard = partner
		partner = previous
		await battle.get_tree().create_timer(1.5 + str(line[1]).length() * 0.05).timeout
	_talking = false


func nearest_gate(watcher: Elf, at: Vector3, reach: float) -> Vector3:
	var best := Vector3.INF
	for gate: DoorUnit in battle.house.doors.values():
		var gap := at.distance_to(gate.global_position)
		if gap >= reach or absf(at.y - gate.global_position.y) > 1.0:
			continue
		var point := (
			gate.center() + Vector3.UP * 0.43 - gate.through(watcher.global_position) * 0.18
		)
		if watcher.eye().distance_to(point) > 0.55 and battle.clear_line(watcher.eye(), point):
			best = point
			reach = gap
	return best


func escort_slot(goal: Vector3) -> Vector3:
	var lead := battle.player
	var escort := battle.hostage
	if escort != null and not escort.bound and not escort.boarding and not escort.waiting:
		var behind := lead.global_position.distance_to(escort.global_position)
		if (
			behind > 2.7
			and behind < 5.0
			and absf(lead.global_position.y - escort.global_position.y) < 0.5
		):
			goal = goal.lerp(escort.global_position, 0.35)
	return goal


func check_stairs(delta: float) -> void:
	_overhear_mayor()
	if _stairs_reported or battle.elves.is_empty() or battle.state.identified:
		return
	_inspect_in -= delta
	if _inspect_in > 0.0 or battle.clock < battle.speech_until:
		return
	_inspect_in = 0.32
	var scout := battle.elves[0]
	if scout.call_sign != "Juniper" or not scout.is_alive() or scout.target != null:
		return
	var stair: Dictionary = battle.plan.raw["stairs"]
	for guard: Captor in battle.captors:
		if guard.is_alive():
			continue
		var p := guard.global_position
		if (
			p.x < float(stair.x0)
			or p.x > float(stair.x1)
			or p.z < float(stair.z_top)
			or p.z > float(stair.z_bottom)
		):
			continue
		var spot := p + Vector3.UP * 0.24
		if (
			scout.eye().distance_to(spot) > 4.0
			or scout.facing().dot(scout.eye().direction_to(spot)) < 0.34
			or not battle.clear_line(scout.eye(), spot)
		):
			continue
		_stairs_reported = true
		battle.speak(
			"Juniper", "Alder. I've got blood on the stairs.", Vector3.INF, Battle.Weight.CHATTER
		)
		var exchange := battle.create_tween()
		exchange.tween_interval(2.78)
		exchange.tween_callback(_stairs_reply.bind(scout, "Alder", "His?"))
		exchange.tween_interval(1.42)
		exchange.tween_callback(_stairs_reply.bind(scout, "Juniper", "Don't know yet."))
		return


func _stairs_reply(scout: Elf, who: String, line: String) -> void:
	if (
		scout.is_alive()
		and scout.target == null
		and not battle.state.identified
		and battle.clock >= battle.speech_until
	):
		battle.speak(who, line, Vector3.INF, Battle.Weight.CHATTER)


## An overheard argument can lead a quiet team to the right door.
func _overhear_mayor() -> void:
	if _warrant or _talking or battle.clock < maxf(7.0, battle.speech_until):
		return
	if battle.state.alarm or battle.state.phase != MissionState.Phase.FIND:
		return
	if maxf(battle.last_enemy_shot, battle.last_friendly_shot) > 0.0:
		return
	var santa := battle.hostage
	if santa == null or battle.captors.is_empty():
		return
	var distance := battle.player.eye() - santa.eye()
	if absf(distance.y) > 1.45 or distance.length() > 6.4:
		return
	var mayor := battle.captors[0]
	if not mayor.is_mayor or mayor.mood != Captor.Mood.POST:
		return
	_warrant = true
	say_idle(mayor, "Two billion counts of breaking and entering.")
	var beat := battle.create_tween()
	beat.tween_interval(3.24)
	beat.tween_callback(_reply.bind(mayor))


func _reply(mayor: Captor) -> void:
	if battle.state.alarm or battle.state.phase != MissionState.Phase.FIND:
		return
	if mayor.mood == Captor.Mood.POST and battle.clock >= battle.speech_until:
		battle.speak("Santa", "They left me cookies.", battle.hostage.eye(), Battle.Weight.CHATTER)
