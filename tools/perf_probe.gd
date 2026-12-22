## Generic 1080p frame-time and render-stats performance probe.
## Usage:
##   godot --path . -s res://tools/perf_probe.gd -- [duration_sec] [scene_path] [target_fps]
##   godot --headless --path . -s res://tools/perf_probe.gd -- --frames 30 --json
extends SceneTree

const DEFAULT_SCENE := "res://scenes/main.tscn"
const DEFAULT_SIZE := Vector2i(1920, 1080)
const WARMUP_FRAMES := 12


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var as_json := args.has("--json")
	var fixed_frames := int(_flag_value(args, "--frames", "0"))
	var pos_args := _positional_args(args)
	var duration_sec := float(pos_args[0]) if pos_args.size() > 0 else 5.0
	var scene_path := pos_args[1] if pos_args.size() > 1 else DEFAULT_SCENE
	var target_fps := float(pos_args[2]) if pos_args.size() > 2 else 60.0

	var prev_save := SaveStore.default_path
	var scratch_save := OS.get_cache_dir().path_join("game_perf_scratch_save.json")
	SaveStore.default_path = scratch_save
	root.size = DEFAULT_SIZE

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("perf_probe: failed to load scene '%s'" % scene_path)
		SaveStore.default_path = prev_save
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	await _frames(WARMUP_FRAMES)

	var samples: Array[float] = []
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us
	var elapsed_sec := 0.0
	while (
		(fixed_frames > 0 and samples.size() < fixed_frames)
		or (fixed_frames <= 0 and elapsed_sec < duration_sec)
	):
		await process_frame
		var now_us := Time.get_ticks_usec()
		samples.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
		elapsed_sec = float(now_us - start_us) / 1000000.0

	var stats := summarize_samples(samples, elapsed_sec, target_fps)
	stats["scene"] = scene_path
	stats["viewport"] = [root.size.x, root.size.y]
	stats["draw_calls"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	stats["primitives"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	stats["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))

	if as_json:
		print(JSON.stringify(stats, "  "))
	else:
		_print_report(stats)

	main.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(scratch_save)
	SaveStore.default_path = prev_save
	quit(0)


## Computes summary frame-time percentiles and target status from raw millisecond samples.
static func summarize_samples(
	samples: Array[float], elapsed_sec: float, target_fps: float
) -> Dictionary:
	if samples.is_empty():
		return {
			"frames": 0,
			"duration_sec": elapsed_sec,
			"avg_ms": 0.0,
			"avg_fps": 0.0,
			"best_ms": 0.0,
			"p50_ms": 0.0,
			"p95_ms": 0.0,
			"p99_ms": 0.0,
			"worst_ms": 0.0,
			"target_fps": target_fps,
			"target_met": false,
		}
	var total := 0.0
	var best := INF
	var worst := 0.0
	for ms: float in samples:
		total += ms
		best = minf(best, ms)
		worst = maxf(worst, ms)
	var sorted := samples.duplicate()
	sorted.sort()
	var n := sorted.size()
	var avg := total / float(n)
	var fps := 1000.0 / maxf(avg, 0.001)
	return {
		"frames": n,
		"duration_sec": snappedf(elapsed_sec, 0.001),
		"avg_ms": snappedf(avg, 0.01),
		"avg_fps": snappedf(fps, 0.1),
		"best_ms": snappedf(best, 0.01),
		"p50_ms": snappedf(sorted[int(floor(float(n) * 0.50))], 0.01),
		"p95_ms": snappedf(sorted[mini(int(floor(float(n) * 0.95)), n - 1)], 0.01),
		"p99_ms": snappedf(sorted[mini(int(floor(float(n) * 0.99)), n - 1)], 0.01),
		"worst_ms": snappedf(worst, 0.01),
		"target_fps": target_fps,
		"target_met": fps >= target_fps,
	}


func _print_report(s: Dictionary) -> void:
	var vp: Array = s["viewport"]
	print("=== PERF PROBE (%dx%d, %s) ===" % [int(vp[0]), int(vp[1]), str(s["scene"])])
	print("  duration         : %.2f s (%d frames)" % [float(s["duration_sec"]), int(s["frames"])])
	print("  avg frame time   : %.2f ms (%.1f fps)" % [float(s["avg_ms"]), float(s["avg_fps"])])
	print("  best / p50       : %.2f ms / %.2f ms" % [float(s["best_ms"]), float(s["p50_ms"])])
	print("  p95 / p99        : %.2f ms / %.2f ms" % [float(s["p95_ms"]), float(s["p99_ms"])])
	var worst_ms := float(s["worst_ms"])
	print("  worst frame time : %.2f ms (%.1f fps)" % [worst_ms, 1000.0 / maxf(worst_ms, 0.001)])
	print(
		(
			"  render stats     : draw_calls=%d  primitives=%d  objects=%d"
			% [int(s["draw_calls"]), int(s["primitives"]), int(s["objects"])]
		)
	)
	var target := float(s["target_fps"])
	var status := (
		"PASS (>= %.0f fps)" % target if bool(s["target_met"]) else "BELOW %.0f FPS" % target
	)
	print("  fps target       : %s" % status)


func _flag_value(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	if idx >= 0 and idx + 1 < args.size():
		return args[idx + 1]
	return fallback


func _positional_args(args: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	var skip := false
	for a: String in args:
		if skip:
			skip = false
			continue
		if a == "--frames":
			skip = true
			continue
		if a.begins_with("--"):
			continue
		out.append(a)
	return out


func _frames(n: int) -> void:
	for _i: int in n:
		await process_frame
