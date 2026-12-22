## Shared services for one mission: who is where, who hears what, where bullets go.
class_name Battle
extends Node3D

signal subtitle(speaker: String, line: String, weight: Weight)
signal alarm_raised
signal go_given
signal eyes_on_hostage(room_id: String)

## How badly a line needs to be read: chatter gives way to orders, orders to what can kill you.
enum Weight { CHATTER, ORDER, CRITICAL }

var house: House
var plan: FloorPlan
var tuning: Tuning
var state := MissionState.new()
var sounds: SoundBoard
var effects: Effects
var lines: ScriptLines
var player: Player
var hostage: Hostage
var captors: Array[Captor] = []
var elves: Array[Elf] = []
var last_friendly_shot := -99.0
var last_enemy_shot := -99.0
var clock := 0.0
var went := false
var comms := FieldComms.new(self)
var speech_until := 0.0
var _rng := RandomNumberGenerator.new()


func _physics_process(delta: float) -> void:
	clock += delta
	state.tick(delta)


## Everyone the captors want to shoot.
func intruders() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if player != null and player.is_alive():
		out.append(player)
	for elf: Elf in elves:
		if elf.is_alive():
			out.append(elf)
	return out


func say(speaker: String, context: String, at: Vector3, urgent: bool = false) -> void:
	if clock < speech_until and not urgent:
		return
	var line: Variant = lines.pick(context)
	if line is String and line != "":
		speak(speaker, line, at, Weight.ORDER if urgent else Weight.CHATTER)


func speak(speaker: String, line: String, at: Vector3, weight: Weight = Weight.ORDER) -> void:
	if state.is_over() and weight != Weight.CRITICAL:
		return
	var parts := ScriptLines.split_speaker(line, speaker)
	speech_until = clock + 1.2 + parts[1].length() * 0.045
	comms.sources[parts[0] + "|" + parts[1]] = at
	subtitle.emit(parts[0], parts[1], weight)


## A sound that captors can react to. violent means gunfire or a breach.
func noise(at: Vector3, radius: float, violent: bool = false) -> void:
	for captor: Captor in captors:
		if not captor.is_alive():
			continue
		var ear := captor.eye()
		var distance := ear.distance_to(at)
		if distance > radius:
			continue
		var floors := absi(FloorPlan.level_of(at.y) - FloorPlan.level_of(ear.y))
		var loud := Awareness.hearing(radius, distance, walls_between(ear, at), floors)
		if loud > 0.0:
			captor.hear(at, loud, violent)


func raise_alarm() -> void:
	if state.raise_alarm():
		alarm_raised.emit()
		var context := (
			"command_loud" if state.phase == MissionState.Phase.FIND else "command_escort_loud"
		)
		speak("", str(lines.pick(context)), Vector3.INF)


func walls_between(from: Vector3, to: Vector3) -> int:
	var count := 0
	var start := from
	for i: int in 4:
		var hit := ray(start, to, Layers.WORLD)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(to) < 0.2:
			break
		count += 1
		start = (hit["position"] as Vector3) + start.direction_to(to) * 0.3
	return count


func ray(from: Vector3, to: Vector3, mask: int, exclude: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
	return get_world_3d().direct_space_state.intersect_ray(query)


func clear_line(from: Vector3, to: Vector3) -> bool:
	return ray(from, to, Layers.SIGHT_MASK).is_empty()


## How well lit a position is, 0 to 1. Lamps only count when they can really reach it.
func light_at(pos: Vector3) -> float:
	var best := 0.05
	if plan.room_at(pos) == "":
		best = 0.18
	for lamp: OmniLight3D in house.lamps.values():
		if lamp.light_energy <= 0.0:
			continue
		var distance := lamp.global_position.distance_to(pos)
		if distance > lamp.omni_range:
			continue
		var level := lamp.light_energy * pow(1.0 - distance / lamp.omni_range, 1.2)
		if level > best and ray(pos, lamp.global_position, Layers.WORLD).is_empty():
			best = level
	if player != null and player.lamp_on():
		best = maxf(best, 0.8 if player.global_position.distance_to(pos) < 1.5 else best)
	return clampf(best, 0.0, 1.0)


## One bullet. Goes through a single interior wall, door panel or window at reduced energy.
func fire(
	shooter: Node3D, from: Vector3, direction: Vector3, damage: float, friendly: bool
) -> void:
	if friendly:
		last_friendly_shot = clock
	else:
		last_enemy_shot = clock
	var exclude: Array[RID] = [(shooter as CollisionObject3D).get_rid()]
	var start := from
	var power := damage
	var end := from + direction * 60.0
	var pane := ray(from, end, Layers.BLOCKER)
	for pass_index: int in 3:
		var hit := ray(start, end, Layers.BULLET_MASK, exclude)
		if pane and pane["collider"] != null and (pane["collider"] as Node).has_meta("window"):
			var reach := start.distance_to(hit["position"]) if hit else 60.0
			if start.distance_to(pane["position"]) < reach:
				_break_window(pane["collider"], from)
				pane = {}
		if hit.is_empty():
			return
		var at: Vector3 = hit["position"]
		var target := hit["collider"] as Node
		if target.has_method("take_hit"):
			effects.impact(at, hit["normal"], true)
			sounds.at("hit", at, -6.0, 3)
			target.call("take_hit", power, shooter, at)
			return
		effects.impact(at, hit["normal"], false)
		sounds.at("impact", at, -9.0, 3)
		if not (target.has_meta("soft") or target.has_meta("door")):
			return
		power *= 0.45
		start = at + direction * 0.2


func smash_window(window: WindowUnit, from: Vector3) -> void:
	if window.broken:
		return
	window.smash()
	sounds.at("glass", window.center(), 3.0)
	effects.glass(window, from)


func detonate(door: DoorUnit, from: Vector3) -> void:
	if door.destroyed:
		return
	var inward := door.through(from)
	door.detonate()
	sounds.at("breach", door.center(), 10.0)
	effects.explosion(door.center(), inward)
	for captor: Captor in captors:
		var chest := captor.global_position + Vector3(0, 1.1, 0)
		var distance := chest.distance_to(door.center())
		if captor.is_alive() and distance < 5.0 and walls_between(door.center(), chest) == 0:
			captor.stun(3.5)
			if distance < 1.7:
				captor.take_hit(130.0, player, chest)
	if player != null:
		player.jolt(clampf(1.4 - player.global_position.distance_to(door.center()) / 9.0, 0.0, 1.0))


func flash(at: Vector3) -> void:
	sounds.at("flashbang", at, 9.0)
	effects.flashbang(at)
	noise(at, 45.0, true)
	for captor: Captor in captors:
		if (
			captor.is_alive()
			and captor.eye().distance_to(at) < 9.0
			and clear_line(at, captor.eye())
		):
			captor.stun(tuning.flash_time)
	if player != null and player.is_alive():
		var eye := player.eye()
		if clear_line(at, eye) and eye.distance_to(at) < 12.0:
			var facing := maxf(0.25, player.look_direction().dot(eye.direction_to(at)))
			player.dazzle(facing * clampf(1.4 - eye.distance_to(at) / 12.0, 0.0, 1.0))


## A rifle someone let go of. It keeps the place and the speed it had in their hands.
func drop_rifle(weapon: Node3D, velocity: Vector3) -> void:
	var prop := RigidBody3D.new()
	prop.name = "DroppedRifle"
	prop.collision_layer = 0
	prop.collision_mask = Layers.WORLD
	prop.continuous_cd = true
	prop.mass = 3.4
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.05, 0.17, 1.05)
	shape.shape = box
	shape.position = Vector3(0, 0.03, -0.27)
	prop.add_child(shape)
	add_child(prop, true)
	prop.global_transform = weapon.global_transform.orthonormalized()
	weapon.reparent(prop)
	prop.linear_velocity = velocity
	prop.angular_velocity = weapon.global_basis.x * -1.4
	get_tree().create_timer(0.55).timeout.connect(
		func() -> void: sounds.at("body_fall", prop.global_position, -12.0)
	)


func throw_flash(from: Vector3, velocity: Vector3) -> void:
	var grenade := Flashbang.new()
	grenade.battle = self
	add_child(grenade)
	grenade.launch(from, velocity)


func give_go() -> void:
	if not went:
		went = true
		go_given.emit()


func captors_left() -> int:
	var count := 0
	for captor: Captor in captors:
		if captor.is_alive():
			count += 1
	return count


func roll(chance: float) -> bool:
	return _rng.randf() < chance


func jitter(degrees: float) -> Vector3:
	var s := deg_to_rad(degrees)
	return Vector3(_rng.randfn(0.0, s), _rng.randfn(0.0, s), _rng.randfn(0.0, s)) * 0.6


func _break_window(collider: Node, from: Vector3) -> void:
	smash_window(collider.get_meta("window") as WindowUnit, from)


## Account for the actual roster when Alder keys the radio.
func extraction_report() -> String:
	var missing: Array[String] = []
	for elf: Elf in elves:
		if not elf.is_alive():
			missing.append(elf.call_sign)
	var reports := ["command_win", "command_loss_one", "command_loss_two", "command_loss_three"]
	var line := str(lines.pick(reports[missing.size()]))
	return line % missing[0] if missing.size() == 1 else line
