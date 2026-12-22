## Films one repeatable situation with real input, so an old build and a new one can be compared.
## godot --path . --fixed-fps 60 --write-movie out.avi -s tools/evidence.gd -- rescue [debug]
## The log gives the frame the action starts on, and every change of state after it.
extends SceneTree

const Stage := preload("res://tools/stage.gd")
const ROUTES := {
	"chimney": ["chimney", "guest_window"],
	"chimney_fast": ["chimney", "guest_window"],
	"entry": ["front_door", "guest_window"],
	"entry_low": ["front_door", "living_window"],
	"board": ["", ""],
}

var stage: Stage
var _debug := false
var _text: Label
var _dots: Array[MeshInstance3D] = []
var _last := {}
var _start := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	await _settle_window(args)
	var what := args[0]
	_debug = args.has("debug")
	debug_collisions_hint = _debug and what != "board"
	SaveStore.default_path = OS.get_cache_dir().path_join("evidence_%s.json" % what)
	var route: Array = ROUTES.get(what, ["front_door", "kitchen_door"])
	stage = await Stage.open(self, route[0], route[1])
	if _debug:
		_build_overlay()
	process_frame.connect(_watch)
	await call("_film_" + what)
	print("END ", Engine.get_process_frames())
	quit()


## Fixes the window's size and place, because a covered or resized window films frozen frames.
func _settle_window(args: PackedStringArray) -> void:
	root.always_on_top = true
	root.mode = Window.MODE_WINDOWED
	for i: int in 3:
		await process_frame
		root.size = Vector2i(1280, 720)
		for word: String in args:
			if word.begins_with("at="):
				var place := word.trim_prefix("at=").split(",")
				root.position = Vector2i(int(place[0]), int(place[1]))


func _begin() -> void:
	await stage.wait(20)
	_start = Engine.get_process_frames()
	print("START ", _start)


func _hold(code: Key, count: int) -> void:
	stage.bot.key(code, true)
	await stage.wait(count)
	stage.bot.key(code, false)


func _film_rescue() -> void:
	stage.clear_captors()
	await stage.beside_santa()
	await _begin()
	await stage.wait(60)
	stage.battle.raise_alarm()
	await stage.wait(60)
	await _hold(KEY_F, 40)
	await stage.wait(50)
	stage.bot.button(MOUSE_BUTTON_RIGHT, true)
	await stage.wait(30)
	await _hold(KEY_F, 230)
	stage.bot.button(MOUSE_BUTTON_RIGHT, false)
	await stage.wait(60)
	for i: int in 80:
		stage.bot._look_at(stage.player, stage.battle.hostage.eye(), 0.05)
		await stage.wait(1)


func _film_cover() -> void:
	stage.clear_captors()
	stage.clear_elves()
	stage.place(Vector3(7.75, 3, 1.35), 0.0)
	await _begin()
	await stage.wait(30)
	for i: int in 480:
		stage.bot.button(MOUSE_BUTTON_RIGHT, i > 240)
		stage.turn(TAU / 240.0)
		await stage.wait(1)


func _film_chimney(hurry: bool = false) -> void:
	stage.clear_captors()
	await _begin()
	await stage.wait(60)
	stage.bot.key(KEY_SHIFT, hurry)
	stage.bot.key(KEY_S, true)
	var spent := 0
	while stage.player.insertion.active and spent < 900:
		stage.turn(sin(spent * 0.03) * 0.03)
		await stage.wait(1)
		spent += 1
	stage.bot.key(KEY_S, false)
	stage.bot.key(KEY_SHIFT, false)
	await stage.wait(120)


func _film_chimney_fast() -> void:
	await _film_chimney(true)


func _film_entry() -> void:
	await _observe(Vector3(9.5, 4.75, 3.6), Vector3(11.9, 3.9, 0.2))


func _film_entry_low() -> void:
	await _observe(Vector3(5.4, 1.75, 6.4), Vector3(3.1, 0.9, 10.0))


## A second camera and a lamp, which only exist for filming, watch Bravo come in.
func _observe(from: Vector3, at: Vector3) -> void:
	stage.clear_captors()
	var camera := Camera3D.new()
	camera.fov = 70.0
	root.add_child(camera)
	camera.global_position = from
	camera.look_at(at)
	camera.make_current()
	var lamp := _film_lamp(from + Vector3(0, 0.4, 0))
	await _begin()
	await stage.wait(90)
	stage.bot._tap(KEY_T)
	await stage.wait(330)
	camera.queue_free()
	lamp.queue_free()


func _film_lamp(at: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.9
	lamp.omni_range = 9.0
	root.add_child(lamp)
	lamp.global_position = at
	return lamp


func _film_surrender() -> void:
	var captor := stage.captor_in_front(2.3)
	stage.clear_elves()
	for i: int in 30:
		stage.bot._look_at(stage.player, captor.chest(), 0.1)
		await stage.wait(1)
	_film_lamp(Vector3(1.6, 2.2, 7.4))
	await _begin()
	await stage.wait(120)
	captor.surrender()
	await stage.wait(150)
	stage.bot.key(KEY_W, true)
	await stage.wait(24)
	stage.bot.key(KEY_W, false)
	await stage.wait(30)
	await _hold(KEY_F, 130)
	await stage.wait(60)


func _film_interact() -> void:
	var door := stage.flow.house.doors["guest_door"]
	door.angle = 0.98
	door.target = 1.0
	var captor := stage.captor_in_front(1.5)
	stage.clear_elves()
	captor.global_position = Vector3(8.95, 3, 1.75)
	stage.place(Vector3(7.75, 3, 1.6), -90.0)
	captor.surrender()
	await stage.wait(90)
	await _begin()
	for i: int in 420:
		stage.turn(0.017 * cos(i * 0.025))
		if i % 105 == 80:
			_hold(KEY_F, 30)
		await stage.wait(1)


func _film_sight() -> void:
	var captor := stage.captor_in_front(5.0)
	stage.clear_elves()
	stage.place(Vector3(1.6, 0, 8.6), -90.0)
	captor.global_position = Vector3(6.9, 0, 8.3)
	captor.rotation.y = PI / 2.0
	await _begin()
	await stage.wait(60)
	stage.bot.button(MOUSE_BUTTON_RIGHT, true)
	for i: int in 200:
		stage.bot._look_at(stage.player, captor.chest(), 0.03)
		await stage.wait(1)


func _film_sleigh() -> void:
	stage.clear_captors()
	stage.clear_elves()
	stage.place(Vector3(7.3, 0, 13.0), 180.0)
	await _begin()
	await stage.wait(60)
	await _hold(KEY_W, 360)
	await stage.wait(60)


func _film_extraction() -> void:
	stage.clear_captors()
	stage.clear_elves()
	await stage.beside_santa()
	var santa := stage.battle.hostage
	santa.untie()
	await stage.wait(140)
	santa.waiting = true
	santa.global_position = Vector3(7.0, 0, 15.5)
	stage.place(Vector3(7.6, 0, 21.0), 180.0)
	await _begin()
	await _hold(KEY_W, 100)
	await stage.wait(110)
	santa.waiting = false
	for i: int in 760:
		if stage.flow.mission == null:
			break
		stage.bot._look_at(stage.player, santa.eye(), 0.04)
		await stage.wait(1)


func _film_board() -> void:
	var view := stage.flow.find_children("*", "PlanView", true, false)[0] as PlanView
	await _begin()
	await stage.wait(60)
	for id: String in ["kitchen_door", "dining_window", "master_window"]:
		var event := InputEventMouseMotion.new()
		event.position = view.get_global_transform() * view.marker(id)
		event.global_position = event.position
		stage.flow.get_viewport().push_input(event, true)
		await stage.wait(60)


func _watch() -> void:
	if stage == null or stage.battle == null or stage.flow.mission == null or _start == 0:
		return
	var player := stage.player
	var pose: Variant = player.hands.get("pose")
	var santa := stage.battle.hostage
	var focus: Variant = player.tools.get("focus")
	var now := {
		"objective": stage.battle.state.objective(),
		"prompt": stage.prompt(),
		"focus": str((focus as Node).name) if is_instance_valid(focus) else "none",
		"job": str(player.tools.get("_job")),
		"santa": "tied" if santa.bound else ("waiting" if santa.waiting else "free"),
		"phase": str(MissionState.Phase.keys()[stage.battle.state.phase]),
		"alarm": str(stage.battle.state.alarm),
	}
	for key: String in now:
		if _last.get(key) != now[key]:
			print("f%04d %s: %s" % [Engine.get_process_frames() - _start, key, now[key]])
	_last = now
	if not _debug:
		return
	var lines := PackedStringArray(["frame %d" % (Engine.get_process_frames() - _start)])
	for key: String in now:
		lines.append("%s: %s" % [key, now[key]])
	lines.append("barrel past a surface: %.2f m" % stage.barrel_depth())
	if pose is Object:
		for part: String in ["tuck", "carry", "stow", "crowd"]:
			lines.append("%s %.2f" % [part, float((pose as Object).get(part).value)])
	_text.text = "\n".join(lines)
	_place_dots()


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	root.add_child(layer)
	_text = Label.new()
	_text.position = Vector2(1330, 40)
	_text.add_theme_font_size_override("font_size", 24)
	_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_text.add_theme_constant_override("outline_size", 8)
	layer.add_child(_text)
	for tone: Color in [Color.RED, Color.YELLOW, Color.CYAN]:
		var dot := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.012
		ball.height = 0.024
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = tone
		paint.no_depth_test = true
		ball.material = paint
		dot.mesh = ball
		root.add_child(dot)
		_dots.append(dot)


## Red is the muzzle, yellow the breech, cyan the optic.
func _place_dots() -> void:
	var gun: Node3D = stage.player.hands.carbine
	var muzzle: Node3D = stage.player.hands.get("_muzzle")
	_dots[0].global_position = muzzle.global_position
	_dots[1].global_position = gun.global_transform * Vector3(0, 0.055, -0.1)
	_dots[2].global_position = (gun.find_child("Optic", true, false) as Node3D).global_position
