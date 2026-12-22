## Six fixed views of a live mission, with a picture and frame times for each.
## Every build is measured from the same places, so a change can be compared with what it replaced.
## godot --path . --disable-vsync -s tools/views.gd -- out_dir [seconds]
extends SceneTree

const Stage := preload("res://tools/stage.gd")
const SIZE := Vector2i(1920, 1080)
## Name: where the player stands, yaw, pitch, and whether the rifle is aimed.
const VIEWS := {
	"hearth": [Vector3(0.8, 0, 7.0), -90.0, 0.0, false],
	"sight": [Vector3(3.0, 0, 8.4), 0.0, 0.0, true],
	"stairs": [Vector3(7.75, 0, 8.6), 12.0, 0.12, false],
	"landing": [Vector3(7.7, 3, 2.2), 180.0, 0.0, false],
	"guest": [Vector3(9.3, 3, 1.7), -140.0, 0.0, false],
	"sleigh": [Vector3(7.3, 0, 15.5), 180.0, 0.0, false],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var seconds := float(args[1]) if args.size() > 1 else 3.0
	DirAccess.make_dir_recursive_absolute(out)
	SaveStore.default_path = OS.get_cache_dir().path_join("views_scratch.json")
	root.mode = Window.MODE_WINDOWED
	root.always_on_top = true
	root.size = SIZE
	var stage: Stage = await Stage.open(self)
	root.size = SIZE
	await _shoot(out, "")
	for view: String in VIEWS:
		var spot: Array = VIEWS[view]
		var captor := stage.captor_in_front(4.0) if view == "sight" else null
		if captor == null:
			stage.clear_captors()
		stage.place(spot[0], float(spot[1]))
		stage.player.set("_pitch", float(spot[2]))
		stage.bot.button(MOUSE_BUTTON_RIGHT, bool(spot[3]))
		await stage.wait(100)
		print("VIEW %-8s %s" % [view, await _measure(seconds)])
		await _shoot(out, view)
	quit()


func _measure(seconds: float) -> String:
	var times: Array[float] = []
	var began := Time.get_ticks_usec()
	var last := began
	while last - began < int(seconds * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var count := times.size()
	return (
		"p50 %5.2f ms   p95 %5.2f ms   worst %5.2f ms   frames %d"
		% [times[int(count * 0.5)], times[int(count * 0.95)], times[-1], count]
	)


func _shoot(out: String, view: String) -> void:
	if view == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(view + ".png"))
