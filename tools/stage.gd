## Puts the live game into a known situation for tests and evidence films, then measures it.
## Placing people is allowed here; everything the player does goes through real input events.
extends RefCounted

const Bot := preload("res://tools/mission_bot.gd")

var tree: SceneTree
var flow: GameFlow
var battle: Battle
var player: Player
var bot: RefCounted


static func open(
	scene_tree: SceneTree, alpha: String = "front_door", bravo: String = "kitchen_door"
) -> RefCounted:
	var stage: RefCounted = (load("res://tools/stage.gd") as GDScript).new()
	await stage.call("begin", scene_tree, alpha, bravo, 9)
	return stage


func begin(scene_tree: SceneTree, alpha: String, bravo: String, seed_id: int) -> void:
	tree = scene_tree
	if DisplayServer.get_name() == "headless":
		tree.root.size = Vector2i(1920, 1080)
	seed(seed_id)
	flow = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameFlow
	tree.root.add_child(flow)
	await wait(5)
	bot = Bot.new(tree, flow)
	if alpha == "":
		return
	flow.mission_seed = seed_id
	flow.launch(alpha, bravo)
	battle = flow.mission.battle
	player = flow.mission.player
	await wait(5)


func close() -> void:
	bot.release_all()
	flow.queue_free()
	await wait(3)


func wait(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


## Takes the captors out of the picture so a movement test is only about movement.
func clear_captors() -> void:
	for captor: Captor in battle.captors:
		captor.global_position = Vector3(40, 0, 40)
		captor.process_mode = Node.PROCESS_MODE_DISABLED


func clear_elves() -> void:
	for elf: Elf in battle.elves:
		elf.global_position = Vector3(-40, 0, 40)
		elf.process_mode = Node.PROCESS_MODE_DISABLED


func place(at: Vector3, yaw: float) -> void:
	player.insertion.active = false
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.face_yaw(yaw)


func beside_santa() -> void:
	clear_captors()
	var santa := battle.hostage
	place(santa.global_position + santa.facing() * 1.35, 0.0)
	await look_at_node(santa)


func look_at_node(node: Agent) -> void:
	for i: int in 40:
		bot._look_at(player, node.eye(), 0.2)
		await tree.physics_frame


func turn(radians: float) -> void:
	var scale := flow.tuning.mouse_sensitivity * lerpf(1.0, 0.62, player.hands.aim_amount)
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(-radians / scale, 0)
	event.screen_relative = event.relative
	flow.get_viewport().push_input(event, true)


## One armed captor stands in open floor facing the player; everyone else is away.
func captor_in_front(gap: float) -> Captor:
	clear_captors()
	var captor := battle.captors[1]
	captor.process_mode = Node.PROCESS_MODE_INHERIT
	place(Vector3(3.0, 0, 8.4), 0.0)
	captor.place([Vector3(3.0, 0, 8.4 - gap)] as Array[Vector3], PI)
	captor.set_physics_process(false)
	captor.body.aiming = true
	captor.body.aim_point = player.chest()
	return captor


## Largest move (metres) and turn (radians) of a node inside its parent between drawn frames.
func largest_step(node: Node3D, count: int) -> Vector2:
	var worst := Vector2.ZERO
	var last := node.transform
	for i: int in count:
		await tree.process_frame
		var now := node.transform
		var spin := now.basis.get_rotation_quaternion().angle_to(
			last.basis.get_rotation_quaternion()
		)
		worst = worst.max(Vector2(now.origin.distance_to(last.origin), spin))
		last = now
	return worst


## How much of the barrel, from the receiver to the end of the suppressor, is past a surface.
func barrel_depth() -> float:
	var gun: Node3D = player.hands.carbine
	var muzzle: Node3D = player.hands.get("_muzzle")
	var tip := muzzle.global_position
	var points: Array[Vector3] = [
		player.global_position + Vector3(0, player.eye().y - player.global_position.y - 0.2, 0),
		gun.global_transform * Vector3(0, 0.055, -0.1),
		tip
	]
	for i: int in 2:
		var hit := battle.ray(points[i], points[i + 1], Layers.WORLD | Layers.PANEL)
		if hit:
			var rest := (hit["position"] as Vector3).distance_to(points[i + 1])
			return rest + (points[1].distance_to(tip) if i == 0 else 0.0)
	return 0.0


## Name of any house surface closer to the camera than the given distance, or "".
func near_camera(reach: float) -> String:
	var eye := player.eye()
	for mesh: MeshInstance3D in _shell():
		var shape := _triangles(mesh)
		var local := mesh.global_transform.affine_inverse()
		for side: Vector3 in _around():
			var from := local * eye
			if not shape.intersect_segment(from, local * (eye + side * reach)).is_empty():
				return mesh.name
	return ""


func moving_bodies() -> Array[CharacterBody3D]:
	var out: Array[CharacterBody3D] = []
	for elf: Elf in battle.elves:
		if elf.is_traversing() or elf.speed_now > 0.2:
			out.append(elf)
	if player.insertion.active:
		out.append(player)
	return out


## How far a person's real collision capsule overlaps walls or window frames.
func solid_depth(body: CharacterBody3D) -> float:
	var shape: CollisionShape3D = body.get("_shape")
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = Layers.WORLD
	var points := body.get_world_3d().direct_space_state.collide_shape(query, 8)
	var depth := 0.0
	for i: int in range(0, points.size(), 2):
		var gap := points[i] - points[i + 1]
		depth = maxf(depth, gap.length())
	return depth


func bone_at(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var pose := skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))
	return skeleton.global_transform * pose.origin


func hud() -> Hud:
	return flow.find_children("*", "Hud", true, false)[0] as Hud


func prompt() -> String:
	return (hud().get("_prompt") as Label).text


func objective() -> String:
	return (hud().get("_objective") as Label).text


func hud_text() -> String:
	return _text_under(hud())


func panel_text() -> String:
	return _text_under(flow)


func _text_under(root: Node) -> String:
	var out := PackedStringArray()
	for label: Label in root.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			out.append(label.text)
	return "\n".join(out)


static var _cache: Dictionary[Mesh, TriangleMesh] = {}


func _triangles(node: MeshInstance3D) -> TriangleMesh:
	if not _cache.has(node.mesh):
		_cache[node.mesh] = node.mesh.generate_triangle_mesh()
	return _cache[node.mesh]


func _shell() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in flow.house.get_child(0).find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


func _around() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3.UP, Vector3.DOWN]
	for i: int in 8:
		out.append(Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0))
	return out
