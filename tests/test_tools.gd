## Headless tests for reusable GDScript tools: shots.gd, perf_probe.gd, and record_trailer.gd.
extends TestCase

const MAIN_SCENE := "res://scenes/main.tscn"
const ShotsLib := preload("res://tools/shots.gd")
const PerfLib := preload("res://tools/perf_probe.gd")
const TrailerLib := preload("res://tools/record_trailer.gd")


func test_shots_harness_positions_cameras_and_protects_save() -> void:
	var orig_save := SaveStore.default_path
	var out_dir := OS.get_cache_dir().path_join("test_shots_dryrun")
	var harness: RefCounted = ShotsLib.new(tree, out_dir)
	harness.begin()
	check(SaveStore.default_path != orig_save, "shots harness redirects SaveStore.default_path")

	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	tree.root.add_child(main)
	var cam := Camera3D.new()
	main.add_child(cam)
	var specs: Array[Dictionary] = [
		ShotsLib.make_spec("gameplay", Vector3.ZERO, 12.0, -35.0, 0.0, 55.0, 1),
		ShotsLib.make_spec("closeup", Vector3(0.0, 0.5, 0.0), 4.0, -20.0, 35.0, 48.0, 1),
	]
	var gameplay_pos: Vector3 = ShotsLib.camera_position_for(specs[0])
	var close_pos: Vector3 = ShotsLib.camera_position_for(specs[1])
	check(gameplay_pos.distance_to(Vector3.ZERO) > 11.5, "gameplay camera sits at ~12 m")
	check(close_pos.distance_to(Vector3(0.0, 0.5, 0.0)) < 4.5, "closeup camera sits at ~4 m")
	var saved: Array[String] = await harness.capture_specs(cam, specs)
	check_eq(saved.size(), 2, "captured both named specs")
	check(saved[0].ends_with("gameplay.png"), "gameplay output named gameplay.png")
	check(saved[1].ends_with("closeup.png"), "closeup output named closeup.png")

	main.queue_free()
	await tree.process_frame
	harness.end()
	check_eq(SaveStore.default_path, orig_save, "shots harness restores SaveStore.default_path")


func test_perf_probe_and_trailer_math_helpers() -> void:
	var samples: Array[float] = [8.0, 10.0, 12.0, 14.0, 16.0, 20.0]
	var s: Dictionary = PerfLib.summarize_samples(samples, 0.08, 60.0)
	check_eq(int(s["frames"]), 6, "counted 6 samples")
	check(float(s["avg_fps"]) > 70.0, "average fps computed from sample mean")
	check(bool(s["target_met"]), "60 fps target met when avg is ~13.3 ms")
	check(float(s["worst_ms"]) >= float(s["p95_ms"]), "worst >= p95")

	check_eq(TrailerLib.smooth(0.0), 0.0, "smooth(0) == 0")
	check_eq(TrailerLib.smooth(0.5), 0.5, "smooth(0.5) == 0.5")
	check_eq(TrailerLib.smooth(1.0), 1.0, "smooth(1) == 1")
	check_eq(TrailerLib.seq_fade(0, 0, 10, true), 1.0, "fade_out starts at 1")
	check_eq(TrailerLib.seq_fade(10, 0, 10, true), 0.0, "fade_out ends at 0")
	check_eq(TrailerLib.seq_fade(10, 0, 10, false), 1.0, "fade_in ends at 1")
