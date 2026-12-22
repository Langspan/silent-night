## Plays every sound. Muffles anything on the far side of walls from the listener.
class_name SoundBoard
extends Node3D

const DIR := "res://assets/sounds/"

var listener: Node3D
var _streams: Dictionary[String, AudioStream] = {}
var _rng := RandomNumberGenerator.new()
var _box := AudioStreamPlayer3D.new()
var _sample_in := 0.0
var _loss := 0.0
var _room_bus := ""
var _room := AudioEffectReverb.new()
var _voice: Node
var _ring := 0.0
var _wind: AudioStreamPlayer
var _dread: AudioStreamPlayer


func _ready() -> void:
	_room_bus = "TownHall%d" % get_instance_id()
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, _room_bus)
	_room.room_size = 0.32
	_room.damping = 0.72
	_room.wet = 0.0
	AudioServer.add_bus_effect(index, _room)
	_box.bus = _room_bus
	var song := stream("music_box") as AudioStreamWAV
	song.loop_end = int(song.get_length() * song.mix_rate)
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_box.stream = song
	_box.position = Vector3(2.45, 0.54, 7.0)
	_box.unit_size = 2.0
	_box.volume_db = -50.0
	_box.max_distance = 14.0
	add_child(_box)
	_box.play()
	_wind = _loop("wind", -20.0)
	_dread = _loop("dread", -26.0)


func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(_room_bus)
	if index > 0:
		AudioServer.remove_bus(index)


func stream(key: String) -> AudioStream:
	if not _streams.has(key):
		_streams[key] = load(DIR + key + ".wav") as AudioStream
	return _streams[key]


## Plays at a world position. variants > 0 picks key_0..key_n-1.
func at(key: String, pos: Vector3, volume: float = 0.0, variants: int = 0) -> AudioStreamPlayer3D:
	if variants > 0:
		key += "_%d" % _rng.randi_range(0, variants - 1)
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(key)
	player.bus = _room_bus
	player.unit_size = 5.0
	player.max_db = 4.0
	player.volume_db = volume
	player.pitch_scale = _rng.randf_range(0.96, 1.04)
	player.attenuation_filter_cutoff_hz = 20500.0
	var walls := _walls_between(pos)
	if walls > 0:
		player.volume_db -= 4.5 * walls
		player.attenuation_filter_cutoff_hz = maxf(420.0, 3400.0 / walls)
		player.attenuation_filter_db = -40.0
	add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()
	return player


## Plays in the player's ears with no position.
func close(key: String, volume: float = 0.0, variants: int = 0) -> AudioStreamPlayer:
	if variants > 0:
		key += "_%d" % _rng.randi_range(0, variants - 1)
	var player := AudioStreamPlayer.new()
	player.stream = stream(key)
	player.volume_db = volume
	player.pitch_scale = _rng.randf_range(0.97, 1.03)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


func mix_room(delta: float, outdoors: bool, shaft: bool, urgent: bool) -> void:
	if _ring > 0.0:
		_ring = maxf(0.0, _ring - delta)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(_room_bus), -10.0 * _ring)
	_room.wet = move_toward(_room.wet, 0.0 if outdoors or shaft else 0.13, delta * 0.5)
	var wind := -42.0 if shaft else (-15.0 if outdoors else -32.0)
	_wind.volume_db = move_toward(_wind.volume_db, wind, delta * 45.0)
	_sample_in -= delta
	if _sample_in <= 0.0:
		_sample_in = 0.2
		_loss = 7.0 * _walls_between(_box.global_position)
	var level := -44.0 if shaft else (-23.0 if urgent else -13.0)
	_box.volume_db = move_toward(_box.volume_db, level - _loss, delta * 35.0)
	_box.attenuation_filter_cutoff_hz = 1200.0 if shaft or _loss > 0.0 else 16000.0


func set_dread(amount: float) -> void:
	_dread.volume_db = lerpf(-34.0, -15.0, amount)


func _loop(key: String, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var wav := stream(key) as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	player.stream = wav
	player.volume_db = volume
	add_child(player)
	player.play()
	return player


func _walls_between(pos: Vector3) -> int:
	if listener == null or not listener.is_inside_tree():
		return 0
	var space := get_world_3d().direct_space_state
	if space == null:
		return 0
	var from := listener.global_position
	var count := 0
	for i: int in 4:
		var query := PhysicsRayQueryParameters3D.create(from, pos, Layers.SIGHT_MASK)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(pos) < 0.25:
			break
		count += 1
		from = hit["position"] as Vector3 + from.direction_to(pos) * 0.32
	return count


func ring(amount: float) -> void:
	_ring = maxf(_ring, clampf(amount, 0.0, 1.0))


func voice(key: String, source: Vector3) -> void:
	if is_instance_valid(_voice):
		_voice.queue_free()
	var id := "field/" + key.sha256_text().left(16)
	if not ResourceLoader.exists(DIR + id + ".wav"):
		return
	if source.is_finite():
		var spatial := at(id, source, -6.0)
		spatial.max_db = -4.0
		spatial.pitch_scale = 1.0
		_voice = spatial
	else:
		var radio := close(id, -5.0)
		radio.pitch_scale = 1.0
		_voice = radio
