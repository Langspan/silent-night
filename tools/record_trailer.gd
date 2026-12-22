## Generic fixed-fps Godot Movie Maker shot capture core (1920x1080 @ 60 fps).
## Never commit video outputs to the repository; write raw captures to an external directory
## and assemble/verify with tools/video_assemble.py.
## Usage:
##   godot --path . --disable-vsync --fixed-fps 60 --write-movie /tmp/demo_orbit.avi \
##     -s res://tools/record_trailer.gd -- demo_orbit [/tmp/review] [res://scenes/main.tscn]
extends SceneTree

const DEFAULT_SCENE := "res://scenes/main.tscn"
const VIEWPORT_SIZE := Vector2i(1920, 1080)
const FPS := 60.0

var _review_dir := ""
var _frames_drawn := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shot_id := args[0] if args.size() > 0 else "demo_orbit"
	if args.size() > 1 and args[1] != "-":
		_review_dir = args[1]
		DirAccess.make_dir_recursive_absolute(_review_dir)
	var scene_path := args[2] if args.size() > 2 and args[2] != "-" else DEFAULT_SCENE

	var prev_save := SaveStore.default_path
	var scratch_save := OS.get_cache_dir().path_join("game_trailer_scratch_save.json")
	SaveStore.default_path = scratch_save
	# WHY: raw video clips are captured silent so music and synced SFX can be mixed cleanly in post.
	AudioServer.set_bus_mute(0, true)
	root.size = VIEWPORT_SIZE

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("record_trailer: failed to load scene '%s'" % scene_path)
		SaveStore.default_path = prev_save
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	await step_frames(2)

	var ok := await _dispatch_shot(main, shot_id)
	if not ok:
		push_error("record_trailer: unknown shot_id '%s'" % shot_id)

	main.queue_free()
	await step_frames(2)
	DirAccess.remove_absolute(scratch_save)
	SaveStore.default_path = prev_save
	Engine.time_scale = 1.0
	quit(0 if ok else 1)


func _dispatch_shot(main: Node, shot_id: String) -> bool:
	match shot_id:
		"demo_orbit":
			await _shot_demo_orbit(main, 2.0)
			return true
		"demo_short":
			await _shot_demo_orbit(main, 0.25)
			return true
		_:
			return false


## Example scripted shot: smoothly orbits the main scene's active camera around origin.
func _shot_demo_orbit(main: Node, duration_s: float) -> void:
	var cam := root.get_camera_3d()
	if cam == null:
		cam = Camera3D.new()
		main.add_child(cam)
		cam.current = true
	var total := maxi(int(roundf(duration_s * FPS)), 1)
	var target := Vector3(0.0, 0.5, 0.0)
	begin_shot("demo_orbit", total)
	for f: int in total:
		var u := smooth(float(f) / float(maxi(total - 1, 1)))
		var yaw := lerpf(-0.55, 0.55, u)
		var dist := lerpf(8.5, 5.5, u)
		var pos := target + Vector3(sin(yaw) * dist, lerpf(3.2, 2.1, u), cos(yaw) * dist)
		cam.look_at_from_position(pos, target, Vector3.UP)
		await tick_record_frame("demo_orbit", f, total)


## Emits machine-readable Movie Maker start-frame metadata for frame-accurate ffmpeg trimming.
func begin_shot(shot_id: String, frame_count: int) -> void:
	print(
		(
			'TRAILER_CLIP_META {"shot":"%s","start_frame":%d,"frames":%d,"fps":%d}'
			% [shot_id, _frames_drawn, frame_count, int(FPS)]
		)
	)


## Advances one recorded Movie Maker frame and saves 0/33/66/100% review PNGs when windowed.
func tick_record_frame(shot_id: String, frame_idx: int, total_frames: int) -> void:
	await process_frame
	_frames_drawn += 1
	if _review_dir == "" or DisplayServer.get_name() == "headless":
		return
	var marks: Array[int] = [
		0,
		int(floor(float(total_frames) / 3.0)),
		int(floor(float(total_frames) * 2.0 / 3.0)),
		maxi(total_frames - 1, 0),
	]
	var tags: Array[String] = ["00", "33", "66", "end"]
	for m_idx: int in marks.size():
		if frame_idx == marks[m_idx]:
			await RenderingServer.frame_post_draw
			var out_p := _review_dir.path_join("%s_%s.png" % [shot_id, tags[m_idx]])
			var img := root.get_texture().get_image()
			if img != null:
				img.save_png(out_p)
			break


## Advances `n` rendered frames while keeping the Movie Maker frame counter accurate.
func step_frames(n: int) -> void:
	for _i: int in n:
		await process_frame
		_frames_drawn += 1


## Evaluates deterministic smoothstep fade from a sequence frame range.
static func seq_fade(frame_idx: int, start_f: int, end_f: int, fade_out: bool) -> float:
	var span := float(maxi(end_f - start_f, 1))
	var s := smooth(clampf(float(frame_idx - start_f) / span, 0.0, 1.0))
	return (1.0 - s) if fade_out else s


## Smooth cubic ease-in-out helper.
static func smooth(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
