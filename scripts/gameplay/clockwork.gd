## The little drummer rolls under his own spring. A second tap stops him to play.
class_name Clockwork
extends Node3D

const BEAT := 0.21
const DISTANCE := 6.4
const BARRIER := Layers.WALK_MASK | Layers.PANEL

var battle: Battle
var playing := false
var listener: Captor
var _figure := Node3D.new()
var _age := 0.0
var _elapsed := 0.0
var _travel := 0.0
var _beat := -1
var _ended := false
var _direction := Vector3.ZERO
var _check := 0.0


static func send(player: Player) -> Clockwork:
	var world := player.battle
	var start := player.global_position + Vector3.UP * .24
	var dir := -player.global_basis.z
	var next := start + dir * .54
	if world.ray(start, next + dir * .20, BARRIER):
		return null
	var floor_hit := world.ray(next + Vector3.UP * .28, next - Vector3.UP * .50, Layers.WORLD)
	if floor_hit.is_empty():
		return null
	var ground: Vector3 = floor_hit["position"]
	if absf(ground.y - player.global_position.y) > .11:
		return null
	var toy := Clockwork.new()
	toy.battle = world
	toy._direction = dir
	world.add_child(toy)
	toy.global_position = ground
	toy.rotation.y = atan2(dir.x, dir.z)
	world.sounds.at("wind_key", ground, -5.0)
	return toy


func _ready() -> void:
	add_child(_figure)
	ToyDesign.drummer(_figure)
	ToyDesign.contact(self)


func ring() -> void:
	if playing or _ended:
		return
	playing = true
	battle.sounds.at("jingle", global_position, -2.5)
	_listen()


func _listen() -> void:
	if listener != null or battle.state.alarm:
		return
	var nearest := 8.5
	for guard: Captor in battle.captors:
		if guard.mood not in [Captor.Mood.POST, Captor.Mood.SUSPICIOUS] or guard.is_guard:
			continue
		var foot := guard.global_position
		if absf(foot.y - global_position.y) > .65:
			continue
		var distance := foot.distance_to(global_position)
		if distance >= nearest:
			continue
		if battle.walls_between(guard.eye(), global_position + Vector3.UP * .32) > 0:
			continue
		listener = guard
		nearest = distance
	if listener != null:
		battle.state.diversions += 1
		listener.inspect_toy(global_position)


func _physics_process(delta: float) -> void:
	if _ended:
		return
	_age += delta
	if playing:
		_elapsed += delta
		_check -= delta
		if _check <= 0:
			_listen()
			_check = .45
		if _elapsed > 5.4:
			_ended = true
			set_physics_process(false)
	elif _age > .24:
		_walk(delta)
	_animate()


func _walk(delta: float) -> void:
	var step := delta * 1.31 * smoothstep(.24, .53, _age)
	var from := global_position + Vector3.UP * .23
	var front := from + _direction * (step + .21)
	var floor_hit := battle.ray(front, front - Vector3.UP * .35, Layers.WORLD)
	if (
		floor_hit.is_empty()
		or _travel >= DISTANCE
		or battle.ray(from, front, BARRIER | Layers.PERSON)
	):
		ring()
		return
	var surface: Vector3 = floor_hit["position"]
	if absf(surface.y - global_position.y) > .055:
		ring()
		return
	_travel += step
	global_position += _direction * step
	global_position.y = surface.y


func _animate() -> void:
	var phase := PI * _age / BEAT
	var active := smoothstep(0.0, .26, _age) * (1.0 - smoothstep(4.55, 5.4, _elapsed))
	var march := active * (1.0 - smoothstep(0.0, .17, _elapsed))
	_figure.rotation.z = cos(phase) * .047 * active
	var sole := INF
	var key := _figure.get_node("Key") as Node3D
	key.rotation.z = -_age * 3.5 + sin(phase) * .06
	for side: int in [-1, 1]:
		var leg := _figure.get_node("Leg%d" % side) as Node3D
		var arm := _figure.get_node("Arm%d" % side) as Node3D
		leg.rotation.x = .63 * sin(phase) * side * march
		# WHY: The boot is an ellipsoid. Keep the lowest point on the floor as it rolls.
		var pose := Transform3D(_figure.basis, Vector3.ZERO) * leg.transform
		var up := pose.basis.transposed() * Vector3.UP
		var extent := (up * ToyDesign.BOOT_RADII).length()
		sole = minf(sole, (pose * ToyDesign.BOOT_CENTER).y - extent)
		arm.rotation.x = -.76 - (.24 + .24 * cos(phase) * side) * active
	_figure.position.y = -sole
	var count := floori(_age / BEAT)
	if count != _beat and not playing:
		_beat = count
		battle.sounds.at("tick", global_position, -14.0)
