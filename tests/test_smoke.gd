## Integration checks: the real main scene loads and survives simulated play.
extends TestCase

const MAIN_SCENE := "res://scenes/main.tscn"
const SIM_FRAMES := 180
const FELL_OUT_Y := -50.0


func test_main_scene_runs_without_falling_out_of_world() -> void:
	var packed: PackedScene = load(MAIN_SCENE)
	check(packed != null, "main scene loads")
	if packed == null:
		return
	var main := packed.instantiate()
	tree.root.add_child(main)
	await physics_frames(SIM_FRAMES)
	check(main.get_viewport().get_camera_3d() != null, "an active Camera3D exists")
	for body in _bodies(main):
		check(body.global_position.y > FELL_OUT_Y, "%s stayed above y=%s" % [body.name, FELL_OUT_Y])
		check(body.global_position.is_finite(), "%s position is finite" % body.name)
	main.queue_free()
	await tree.process_frame


func _bodies(root: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in root.find_children("*", "PhysicsBody3D", true, false):
		if not node is StaticBody3D:
			out.append(node as Node3D)
	return out
