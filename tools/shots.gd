## Reusable 1080p screenshot harness for gameplay-distance and close-up visual inspection.
## Protects the player's real save by redirecting SaveStore.default_path to a scratch file.
extends RefCounted

const DEFAULT_SIZE := Vector2i(1920, 1080)

var tree: SceneTree
var out_dir: String = ""
var viewport_size: Vector2i = DEFAULT_SIZE
var _prev_save_path: String = ""
var _scratch_save_path: String = ""


func _init(scene_tree: SceneTree, output_dir: String = "", size: Vector2i = DEFAULT_SIZE) -> void:
	tree = scene_tree
	out_dir = output_dir
	viewport_size = size


## Redirects SaveStore to a scratch path and configures viewport resolution and output folder.
func begin() -> void:
	_prev_save_path = SaveStore.default_path
	_scratch_save_path = OS.get_cache_dir().path_join("game_shots_scratch_save.json")
	SaveStore.default_path = _scratch_save_path
	tree.root.size = viewport_size
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)


## Restores SaveStore.default_path and removes any temporary scratch save file.
func end() -> void:
	if _scratch_save_path != "":
		DirAccess.remove_absolute(_scratch_save_path)
		_scratch_save_path = ""
	if _prev_save_path != "":
		SaveStore.default_path = _prev_save_path
		_prev_save_path = ""


## Advances `count` rendered frames.
func frames(count: int) -> void:
	for _i: int in count:
		await tree.process_frame


## Builds a shot spec dictionary for a named camera view.
static func make_spec(
	shot_name: String,
	target: Vector3,
	distance: float,
	pitch_deg: float = -30.0,
	yaw_deg: float = 0.0,
	fov: float = 55.0,
	warmup_frames: int = 6
) -> Dictionary:
	return {
		"name": shot_name,
		"target": target,
		"distance": distance,
		"pitch_deg": pitch_deg,
		"yaw_deg": yaw_deg,
		"fov": fov,
		"warmup_frames": warmup_frames,
	}


## Returns the world camera position for an orbit shot spec around `target`.
static func camera_position_for(spec: Dictionary) -> Vector3:
	var target: Vector3 = spec.get("target", Vector3.ZERO)
	var dist: float = maxf(float(spec.get("distance", 10.0)), 0.5)
	var pitch := deg_to_rad(clampf(float(spec.get("pitch_deg", -30.0)), -85.0, 85.0))
	var yaw := deg_to_rad(float(spec.get("yaw_deg", 0.0)))
	var horiz := cos(-pitch) * dist
	var elev := sin(-pitch) * dist
	return target + Vector3(sin(yaw) * horiz, elev, cos(yaw) * horiz)


## Positions `cam` according to `spec` and aims it at `spec["target"]`.
static func apply_spec(cam: Camera3D, spec: Dictionary) -> void:
	var target: Vector3 = spec.get("target", Vector3.ZERO)
	var pos := camera_position_for(spec)
	cam.fov = float(spec.get("fov", cam.fov))
	cam.look_at_from_position(pos, target, Vector3.UP)
	cam.current = true


## Saves a named PNG from the active viewport (skipped cleanly when running headless).
func capture_current(shot_name: String, warmup_frames: int = 4) -> String:
	await frames(warmup_frames)
	if out_dir == "":
		return ""
	var out_path := out_dir.path_join(shot_name + ".png")
	if DisplayServer.get_name() == "headless":
		print("shots (headless dry-run): %s" % out_path)
		return out_path
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	if img != null:
		img.save_png(out_path)
		print("saved " + out_path)
	return out_path


## Captures a list of shot specs using `cam` and returns saved file paths.
func capture_specs(cam: Camera3D, specs: Array[Dictionary]) -> Array[String]:
	var saved: Array[String] = []
	for spec: Dictionary in specs:
		apply_spec(cam, spec)
		var p := await capture_current(str(spec["name"]), int(spec.get("warmup_frames", 6)))
		saved.append(p)
	return saved
