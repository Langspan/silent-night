## Renders the main scene at 1920x1080 and saves gameplay-distance and close-up PNGs.
## Usage:
##   godot --path . -s res://tools/screenshot.gd -- <out_dir> [scene_path] [warmup_frames]
extends SceneTree

const DEFAULT_SCENE := "res://scenes/main.tscn"
const ShotsLib := preload("res://tools/shots.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else OS.get_cache_dir().path_join("game_shots")
	var scene_path := args[1] if args.size() > 1 else DEFAULT_SCENE
	var warmup := int(args[2]) if args.size() > 2 else 6

	var harness: RefCounted = ShotsLib.new(self, out_dir)
	harness.begin()
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("screenshot: failed to load scene '%s'" % scene_path)
		harness.end()
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	await harness.frames(warmup)

	var cam := root.get_camera_3d()
	if cam == null:
		cam = Camera3D.new()
		main.add_child(cam)
		cam.current = true

	await harness.capture_current("gameplay", 2)

	var closeup_cam := Camera3D.new()
	main.add_child(closeup_cam)
	var specs: Array[Dictionary] = [
		ShotsLib.make_spec("closeup", Vector3(0.0, 0.5, 0.0), 4.0, -22.0, 30.0, 48.0, 4),
	]
	await harness.capture_specs(closeup_cam, specs)

	main.queue_free()
	await harness.frames(2)
	harness.end()
	quit(0)
