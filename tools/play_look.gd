## Plays a scripted mission with real key and mouse events and saves screenshots along the way.
## Run windowed: godot --path . -s tools/play_look.gd -- out_dir alpha bravo seed "step;step;..."
## Steps: hold:KEY+KEY:seconds  tap:KEY  look:yaw,pitch (degrees)  wait:seconds  shot:name  fire:n
extends SceneTree

var _out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameFlow
	root.add_child(main)
	main.mission_seed = int(args[3])
	await _wait(0.6)
	if args[4].begins_with("board"):
		await _shot("board")
	main.launch(args[1], args[2])
	await _wait(1.2)
	for step: String in args[4].split(";"):
		var parts := step.split(":")
		match parts[0]:
			"hold":
				await _hold(parts[1].split("+"), float(parts[2]))
			"tap":
				await _hold(parts[1].split("+"), 0.06)
			"look":
				var turn := parts[1].split(",")
				await _look(main, float(turn[0]), float(turn[1]))
			"wait":
				await _wait(float(parts[1]))
			"aim":
				_mouse(MOUSE_BUTTON_RIGHT, parts[1] == "1")
				await _wait(0.4)
			"fire":
				for i: int in int(parts[1]):
					_mouse(MOUSE_BUTTON_LEFT, true)
					await _wait(0.03)
					if parts.size() > 2:
						await _shot(parts[2])
					_mouse(MOUSE_BUTTON_LEFT, false)
					await _wait(0.12)
			"shot":
				await _shot(parts[1])
		if main.mission != null:
			var p := main.mission.player
			var s := main.mission.battle.state
			print(
				(
					"%s | pos %.1v hp %d alarm %s captors %d phase %d fps %d"
					% [
						step,
						p.global_position,
						int(p.health),
						s.alarm,
						main.mission.battle.captors_left(),
						s.phase,
						int(Engine.get_frames_per_second())
					]
				)
			)
		else:
			print("%s | screen %d" % [step, main.screen])
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _hold(names: PackedStringArray, seconds: float) -> void:
	for key: String in names:
		_key(OS.find_keycode_from_string(key), true)
	await _wait(seconds)
	for key: String in names:
		_key(OS.find_keycode_from_string(key), false)
	await _wait(0.05)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = Vector2(root.size) / 2.0
	Input.parse_input_event(event)


func _look(main: GameFlow, yaw: float, pitch: float) -> void:
	var per := rad_to_deg(main.tuning.mouse_sensitivity)
	for i: int in 10:
		var event := InputEventMouseMotion.new()
		event.relative = Vector2(-yaw, -pitch) / per / 10.0
		event.screen_relative = event.relative
		root.push_input(event, true)
		await process_frame


func _shot(title: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
