## Generic real-input playthrough harness and Godot error spy for end-to-end tests.
## Injects real InputEvents through the live Viewport and Input singleton so tests exercise
## the same input path as a human player.
extends RefCounted

const VIEWPORT_SIZE := Vector2i(1920, 1080)


class ErrorSpy:
	extends Logger
	var errors: Array[String] = []

	func _log_error(
		function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type != ERROR_TYPE_WARNING:
			errors.append("%s:%d %s (%s) %s" % [file, line, function, code, rationale])

	static func write_summary(out_dir: String, title: String, res: Dictionary) -> bool:
		var lines: Array[String] = [title]
		var failed := 0
		for s: Dictionary in res["steps"]:
			var ok := bool(s["ok"])
			if not ok:
				failed += 1
			var tag := "PASS" if ok else "FAIL"
			lines.append(
				"%s  Step %d: %s — %s" % [tag, int(s["num"]), str(s["title"]), str(s["detail"])]
			)
		var errs: Array = res["errors"]
		lines.append("Errors logged: %d" % errs.size())
		for e: Variant in errs:
			lines.append("  ERROR: %s" % str(e))
		var passed := failed == 0 and errs.is_empty()
		lines.append("RESULT: %s" % ("PASS" if passed else "FAIL"))
		var summary := "\n".join(lines) + "\n"
		if out_dir != "":
			DirAccess.make_dir_recursive_absolute(out_dir)
			var f := FileAccess.open(out_dir.path_join("summary.txt"), FileAccess.WRITE)
			if f != null:
				f.store_string(summary)
				f.close()
		print("\n" + summary)
		return passed


var tree: SceneTree
var out_dir: String = ""
var headless: bool = true
var steps: Array[Dictionary] = []


func _init(scene_tree: SceneTree, capture_dir: String = "", is_headless: bool = true) -> void:
	tree = scene_tree
	out_dir = capture_dir
	headless = is_headless


func _vp() -> Viewport:
	return tree.root.get_viewport()


## Advances `count` rendered frames.
func frames(count: int) -> void:
	for _i: int in count:
		await tree.process_frame


## Advances `count` physics ticks.
func physics_frames(count: int) -> void:
	for _i: int in count:
		await tree.physics_frame


## Records a named step outcome for summary reporting.
func record_step(num: int, title: String, bad: Array[String], ok_msg: String) -> void:
	var ok := bad.is_empty()
	var detail := ok_msg if ok else "; ".join(bad)
	steps.append({"num": num, "title": title, "ok": ok, "detail": detail})


## Saves a screenshot PNG when running windowed with a non-empty `out_dir`.
func shot(shot_name: String) -> void:
	if out_dir == "" or headless:
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))


## Moves the mouse pointer to `pos`.
func push_motion(pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	_vp().push_input(mm)
	await frames(2)


## Clicks a mouse button at `pos`.
func push_click(pos: Vector2, btn: MouseButton = MOUSE_BUTTON_LEFT, shift := false) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	_vp().push_input(mm)
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = btn
		ev.pressed = pressed
		ev.shift_pressed = shift
		ev.position = pos
		ev.global_position = pos
		_vp().push_input(ev)
	await frames(2)


## Drags with a mouse button held from `from` to `to`.
func push_drag(from: Vector2, to: Vector2, btn: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var mm0 := InputEventMouseMotion.new()
	mm0.position = from
	mm0.global_position = from
	_vp().push_input(mm0)
	var down := InputEventMouseButton.new()
	down.button_index = btn
	down.pressed = true
	down.position = from
	down.global_position = from
	_vp().push_input(down)
	var mm1 := InputEventMouseMotion.new()
	mm1.position = to
	mm1.global_position = to
	mm1.relative = to - from
	mm1.button_mask = MOUSE_BUTTON_MASK_LEFT if btn == MOUSE_BUTTON_LEFT else 0
	_vp().push_input(mm1)
	var up := InputEventMouseButton.new()
	up.button_index = btn
	up.pressed = false
	up.position = to
	up.global_position = to
	_vp().push_input(up)
	await frames(2)


## Presses and releases a single key through the viewport.
func push_key(code: Key, ctrl := false, shift := false) -> void:
	for pressed: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.ctrl_pressed = ctrl
		k.shift_pressed = shift
		k.pressed = pressed
		_vp().push_input(k)
	await frames(2)


## Holds a key via Input.parse_input_event so Input.is_physical_key_pressed / get_axis observe it.
func hold_key(code: Key, hold_frames: int) -> void:
	# WHY: Input.get_axis/is_physical_key_pressed read Input state; parse_input_event updates it.
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await frames(hold_frames)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await frames(2)


## Sends `count` mouse wheel clicks at `pos`.
func push_wheel(pos: Vector2, btn: MouseButton, count: int) -> void:
	for _i: int in count:
		for pressed: bool in [true, false]:
			var w := InputEventMouseButton.new()
			w.button_index = btn
			w.pressed = pressed
			w.position = pos
			w.global_position = pos
			_vp().push_input(w)
	await frames(4)


## Sends pinch-magnify and two-finger pan gesture events at `pos`.
func push_gestures(pos: Vector2, factor: float, pan_delta: Vector2) -> void:
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = factor
	pinch.position = pos
	_vp().push_input(pinch)
	await frames(3)
	var pan := InputEventPanGesture.new()
	pan.delta = pan_delta
	pan.position = pos
	_vp().push_input(pan)
	await frames(3)


## Finds the first visible Button matching `label` under `root_node` and clicks its center.
func click_button(root_node: Node, label: String) -> bool:
	for n: Node in root_node.find_children("*", "Button", true, false):
		var btn := n as Button
		if btn.visible and btn.text == label:
			await push_click(btn.get_global_rect().get_center())
			return true
	return false


## Projects a 3D world point to viewport coordinates using `camera`.
static func project_world(camera: Camera3D, world_pos: Vector3) -> Vector2:
	return camera.unproject_position(world_pos)


## Returns true if `world_pos` is in front of `camera` and inside `bounds`.
static func is_on_screen(camera: Camera3D, world_pos: Vector3, bounds: Rect2) -> bool:
	return (
		not camera.is_position_behind(world_pos)
		and bounds.has_point(camera.unproject_position(world_pos))
	)


## Samples wall-clock frame times over `sample_frames` and returns avg_fps / p50 / p95 / worst ms.
func sample_fps(sample_frames: int) -> Dictionary:
	var ms_list: Array[float] = []
	var prev := Time.get_ticks_usec()
	for _i: int in sample_frames:
		await frames(1)
		var now := Time.get_ticks_usec()
		ms_list.append(float(now - prev) / 1000.0)
		prev = now
	if ms_list.is_empty():
		return {"avg_fps": 0.0, "p50_ms": 0.0, "p95_ms": 0.0, "worst_ms": 0.0}
	var sum_ms := 0.0
	for ms: float in ms_list:
		sum_ms += ms
	var avg_fps := 1000.0 / maxf(sum_ms / float(ms_list.size()), 0.001)
	ms_list.sort()
	var n := ms_list.size()
	var p50 := ms_list[int(floor(float(n) * 0.50))]
	var p95 := ms_list[mini(int(floor(float(n) * 0.95)), n - 1)]
	return {"avg_fps": avg_fps, "p50_ms": p50, "p95_ms": p95, "worst_ms": ms_list[n - 1]}


## Fixed-step headless runs can finish before the dummy mixer has released
## stopped playbacks. Advance the main loop while the audio thread catches up.
static func finish_audio(scene_tree: SceneTree) -> void:
	if DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy":
		return
	var deadline := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
		await scene_tree.process_frame
