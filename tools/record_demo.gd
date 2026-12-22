## Films the live game for demo videos, one take per run, with the game's own sound.
## The player is driven only by real key and mouse events. Nothing is relit or restaged.
## godot --path . --windowed --resolution 1920x1080 --fixed-fps 60 --write-movie out.avi \
##   -s tools/record_demo.gd -- take [alpha bravo seed]
extends SceneTree

const InputLib := preload("res://tools/playthrough_input.gd")
const Operator := preload("res://tools/demo_operator.gd")
const FPS := 60.0

## Each: alpha, bravo, seed, seconds, seconds until the go code (0 = never), camera from, to,
## look from, look to.
const VIEWS := {
	"house":
	[
		"kitchen_door",
		"guest_window",
		5,
		9.0,
		0.0,
		Vector3(1.5, 1.5, 23.5),
		Vector3(3.2, 1.6, 20.0),
		Vector3(7, 3.6, 6),
		Vector3(7, 3.4, 6)
	],
	"ropes":
	[
		"chimney",
		"guest_window",
		5,
		7.0,
		0.0,
		Vector3(7.2, 1.5, -6.2),
		Vector3(8.6, 1.9, -5.4),
		Vector3(11.8, 3.6, -0.6),
		Vector3(11.8, 3.9, -0.6)
	],
	"santa":
	[
		"front_door",
		"kitchen_door",
		9,
		12.0,
		0.0,
		Vector3(5.2, 4.35, 3.2),
		Vector3(4.2, 4.3, 2.7),
		Vector3(2.7, 3.95, 1.7),
		Vector3(2.7, 4.05, 1.7)
	],
	"face":
	[
		"front_door",
		"kitchen_door",
		9,
		7.0,
		0.0,
		Vector3(1.2, 4.3, 0.75),
		Vector3(1.45, 4.3, 0.95),
		Vector3(2.65, 4.1, 1.75),
		Vector3(2.65, 4.15, 1.7)
	],
	"breach":
	[
		"front_door",
		"kitchen_door",
		3,
		9.0,
		2.5,
		Vector3(12.9, 1.35, 4.6),
		Vector3(12.5, 1.4, 4.3),
		Vector3(9.8, 1.2, 0.0),
		Vector3(9.9, 1.2, 0.6)
	],
	"glass":
	[
		"front_door",
		"guest_window",
		3,
		8.0,
		2.5,
		Vector3(9.3, 4.3, 5.0),
		Vector3(9.4, 4.4, 4.8),
		Vector3(11.8, 4.1, 0.0),
		Vector3(11.7, 4.1, 0.6)
	],
}

var _frame := 0
var _flow: GameFlow


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SaveStore.default_path = OS.get_cache_dir().path_join("silent_night_demo.json")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	# WHY: macOS stops drawing a window that is fully covered, which freezes the recording.
	root.always_on_top = true
	root.position = Vector2i(80, 80) + Vector2i(420, 260) * int(OS.get_environment("DEMO_SLOT"))
	process_frame.connect(func() -> void: _frame += 1)
	_flow = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameFlow
	root.add_child(_flow)
	await _frames(20)
	if args[0] == "board":
		await _board()
	elif args[0] == "play":
		await _play(args[1], args[2], int(args[3]))
	else:
		await _view(args[0], int(args[1]) if args.size() > 1 else 0)
	if DisplayServer.get_name() == "headless":
		_flow.queue_free()
		await process_frame
		await InputLib.finish_audio(self)
	quit()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _cue(text: String) -> void:
	print("CUE %.2f %s" % [_frame / FPS, text])


func _watch() -> void:
	var battle := _flow.mission.battle
	battle.subtitle.connect(
		func(who: String, line: String, _weight: Battle.Weight) -> void: _cue(who + ": " + line)
	)
	battle.alarm_raised.connect(func() -> void: _cue("ALARM"))
	battle.go_given.connect(func() -> void: _cue("GO"))


func _board() -> void:
	var io: RefCounted = InputLib.new(self, "", true)
	var board := _flow.find_children("*", "PlanView", true, false)[0] as PlanView
	_cue("BOARD")
	await _frames(70)
	for id: String in ["living_window", "master_window", "chimney"]:
		await io.push_click(board.get_global_transform() * board.marker(id))
		await _frames(38)
	await _frames(30)
	_cue("GO IN")
	await io.click_button(_flow, "Go in")
	await _frames(60)


func _play(alpha: String, bravo: String, seed_id: int) -> void:
	seed(seed_id)
	_flow.mission_seed = seed_id
	_flow.launch(alpha, bravo)
	_watch()
	var bot := Operator.new(self, _flow)
	bot.cue = _cue
	if OS.get_environment("DEMO_ESCORT") != "":
		_film_escort()
	var won: bool = await bot.play(100.0)
	_cue("WON" if won else "LOST")
	await _frames(60)


## Watches from the snow, out of the way, as Santa is walked to the tree line.
func _film_escort() -> void:
	var santa := _flow.mission.battle.hostage
	while is_instance_valid(santa) and santa.global_position.z < 10.4:
		await process_frame
	if not is_instance_valid(santa):
		return
	(_flow.find_children("*", "Hud", true, false)[0] as Hud).modulate.a = 0.0
	var camera := Camera3D.new()
	camera.fov = 42.0
	_flow.add_child(camera)
	camera.make_current()
	# WHY: the player has no body, so from outside their first-person rifle would float in the air.
	_flow.mission.player.hands.visible = false
	_cue("ESCORT")
	var aim := santa.global_position + Vector3(0, 1.1, 0)
	var spot := Vector3(3.6, 1.15, 18.6)
	while is_instance_valid(santa) and _flow.mission != null:
		aim = aim.lerp(santa.global_position + Vector3(0, 1.1, 0), 0.05)
		spot.x -= 0.002
		camera.look_at_from_position(spot, aim)
		await process_frame
	camera.queue_free()


func _view(take: String, seed_id: int) -> void:
	var shot: Array = VIEWS[take]
	var pick := seed_id if seed_id > 0 else int(shot[2])
	seed(pick)
	_flow.mission_seed = pick
	_flow.launch(shot[0], shot[1])
	_watch()
	var hud := _flow.find_children("*", "Hud", true, false)[0] as Hud
	hud.modulate.a = 0.0
	var camera := Camera3D.new()
	camera.fov = 50.0
	camera.near = 0.03
	_flow.add_child(camera)
	camera.make_current()
	_cue("VIEW hostage in " + str(_flow.plan.room_at(_flow.mission.battle.hostage.global_position)))
	var total := int(float(shot[3]) * FPS)
	for f: int in total:
		var u := smoothstep(0.0, 1.0, f / float(total))
		var look := (shot[7] as Vector3).lerp(shot[8], u)
		camera.look_at_from_position((shot[5] as Vector3).lerp(shot[6], u), look)
		if float(shot[4]) > 0.0 and f == int(float(shot[4]) * FPS):
			_flow.mission.battle.give_go()
		await process_frame
