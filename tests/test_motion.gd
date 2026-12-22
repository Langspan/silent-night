## Nothing snaps, nothing passes through walls: rifle, chimney, windows, surrender and Santa.
## Every case drives the live game with real key and mouse events and measures each frame.
extends TestCase

const Stage := preload("res://tools/stage.gd")


func test_rifle_blends_into_and_out_of_every_job() -> void:
	var stage: Stage = await Stage.open(tree)
	await stage.beside_santa()
	var worst := Vector2.ZERO
	var rig: Node3D = stage.player.hands.get("_rig")
	for held: bool in [true, false, true, false]:
		stage.bot.key(KEY_F, held)
		worst = worst.max(await stage.largest_step(rig, 24))
	stage.bot.button(MOUSE_BUTTON_RIGHT, true)
	worst = worst.max(await stage.largest_step(rig, 5))
	stage.bot.key(KEY_F, true)
	worst = worst.max(await stage.largest_step(rig, 30))
	check(worst.x < 0.06, "the rifle moves under 6 cm a frame, moved %.3f" % worst.x)
	check(worst.y < 0.20, "the rifle turns under 0.2 rad a frame, turned %.3f" % worst.y)
	await stage.close()


func test_rifle_stays_out_of_jambs_and_walls() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.clear_elves()
	var deepest := 0.0
	var where := ""
	for spot: Array in [
		[Vector3(6.75, 0, 9.3), "hall corner"],
		[Vector3(7.75, 3, 8.45), "nursery jamb"],
		[Vector3(7.75, 3, 1.35), "guest jamb"],
		[Vector3(5.4, 0, 7.6), "living arch"],
	]:
		stage.place(spot[0], 0.0)
		for lean: Key in [KEY_NONE, KEY_Q, KEY_E]:
			for aim: bool in [false, true]:
				stage.bot.key(KEY_Q, lean == KEY_Q)
				stage.bot.key(KEY_E, lean == KEY_E)
				stage.bot.button(MOUSE_BUTTON_RIGHT, aim)
				for i: int in 24:
					stage.turn(TAU / 24.0)
					await physics_frames(12)
					var depth := stage.barrel_depth()
					if depth > deepest:
						deepest = depth
						where = "%s yaw %d aim %s" % [spot[1], i * 15, aim]
	check(deepest < 0.03, "barrel never enters a wall, went %.2f m at %s" % [deepest, where])
	await stage.close()


## A squad mate waiting with the rifle tucked in keeps arms of the same length.
func test_arms_keep_their_length_while_waiting() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	var elf := stage.battle.elves[0]
	var skeleton := elf.body.skeleton
	var longest := 0.0
	var stretch := 0.0
	elf.set_physics_process(false)
	for i: int in 900:
		elf.body.poser.tuck_goal = 0.0 if i % 300 > 240 else 1.0
		await tree.physics_frame
		for bone_name: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			var size := skeleton.get_bone_pose_scale(skeleton.find_bone(bone_name))
			stretch = maxf(stretch, (size - Vector3.ONE).length())
		for side: String in ["Left", "Right"]:
			var shoulder := stage.bone_at(skeleton, side + "Arm")
			longest = maxf(longest, shoulder.distance_to(stage.bone_at(skeleton, side + "Hand")))
	check(longest < 0.75, "an arm is never longer than an arm, reached %.2f m" % longest)
	check(stretch < 0.02, "arm bones keep their size, off by %.3f" % stretch)
	await stage.close()


func test_flue_is_open_from_rim_to_hearth() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	stage.clear_captors()
	stage.bot.key(KEY_S, true)
	var hit := ""
	var ticks := 0
	while stage.player.insertion.active and ticks < 1200:
		await physics_frames(1)
		ticks += 1
		var found := stage.near_camera(0.12)
		if found != "" and hit == "":
			hit = "%s at %s" % [found, stage.player.eye()]
	check(ticks < 1200, "the descent ends")
	check_eq(hit, "", "nothing solid touches the camera on the way down or out")
	await stage.close()


func test_bodies_do_not_pass_through_solids_on_entry() -> void:
	for pair: Array in [
		["front_door", "guest_window"],
		["front_door", "living_window"],
		["guest_window", "master_window"],
		["chimney", "kitchen_door"]
	]:
		var stage: Stage = await Stage.open(tree, pair[0], pair[1])
		stage.clear_captors()
		await physics_frames(20)
		stage.bot.key(KEY_S, pair[0] == "chimney")
		stage.bot._tap(KEY_T)
		if pair[0] == "guest_window":
			await physics_frames(30)
			stage.bot._tap_wait = 0.0
			stage.bot._tap(KEY_F)
		var bad := ""
		for i: int in 600:
			await physics_frames(1)
			for body: CharacterBody3D in stage.moving_bodies():
				var depth := stage.solid_depth(body)
				if depth > 0.06 and bad == "":
					bad = "%s %.2f m deep at %s" % [body.get("call_sign"), depth, body.position]
		check_eq(bad, "", "%s / %s: every body clears the frame" % pair)
		for elf: Elf in stage.battle.elves:
			if elf.is_bravo:
				var room := stage.flow.plan.room_at(elf.global_position)
				check(room != "", "%s got inside by %s" % [elf.call_sign, pair[1]])
		await stage.close()


func test_surrender_lets_go_of_the_rifle_then_raises_the_hands() -> void:
	var stage: Stage = await Stage.open(tree)
	var captor := stage.captor_in_front(1.5)
	await physics_frames(10)
	var skeleton := captor.body.skeleton
	var held := captor.body.weapon.global_position
	captor.surrender()
	check(not captor.can_fight(), "he stops fighting at once")
	check(captor.body.weapon.visible, "the rifle does not vanish")
	var worst := 0.0
	var last := stage.bone_at(skeleton, "LeftHand")
	var prompt_early := false
	for i: int in 90:
		await tree.process_frame
		var now := stage.bone_at(skeleton, "LeftHand")
		worst = maxf(worst, now.distance_to(last))
		last = now
		if i < 12 and stage.player.tools.focus == captor:
			prompt_early = true
	check(worst < 0.10, "his hand moves under 10 cm a frame, moved %.2f" % worst)
	check(not prompt_early, "he cannot be cuffed while still armed")
	var dropped := stage.battle.find_children("DroppedRifle*", "RigidBody3D", true, false)
	check_eq(dropped.size(), 1, "exactly one rifle is on the floor")
	if dropped.size() == 1:
		var at := (dropped[0] as Node3D).global_position
		check(at.distance_to(held) < 2.0 and at.y < held.y - 0.5, "it fell from his hands")
	check(last.y > captor.global_position.y + 1.45, "his hands are up")
	await stage.close()


func test_santa_stands_once_and_follows() -> void:
	var stage: Stage = await Stage.open(tree)
	await stage.beside_santa()
	var santa := stage.battle.hostage
	stage.bot.key(KEY_F, true)
	await physics_frames(60)
	stage.bot.key(KEY_F, false)
	await physics_frames(10)
	check(santa.bound, "letting go early leaves him tied")
	stage.bot.key(KEY_F, true)
	var worst := 0.0
	var last := santa.body.head_position()
	for i: int in 420:
		await tree.process_frame
		var now := santa.body.head_position()
		worst = maxf(worst, now.distance_to(last))
		last = now
	check(not santa.bound, "holding on frees him")
	check(worst < 0.07, "he rises smoothly, his head jumped %.2f m" % worst)
	check(not santa.waiting, "holding F past the end does not tell him to wait")
	stage.bot.key(KEY_F, false)
	await stage.look_at_node(santa)
	stage.bot.key(KEY_F, true)
	await physics_frames(3)
	check(santa.waiting, "a fresh press does")
	await stage.close()


func test_aim_reversal_at_both_fov_limits() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.place(Vector3(7.3, 0, 16), 0.0)
	for angle: float in [55.0, 95.0]:
		stage.flow.tuning.field_of_view = angle
		stage.flow.tuning.reduce_motion = angle > 80.0
		stage.bot.button(MOUSE_BUTTON_RIGHT, true)
		await physics_frames(4)
		var part := stage.player.hands.aim_amount
		check(part > 0.0 and part < 1.0, "aim in progress before reverse")
		stage.bot.button(MOUSE_BUTTON_RIGHT, false)
		await physics_frames(24)
		check(stage.player.hands.aim_amount < 0.01, "interrupted aim returns to ready")
		check(absf(stage.player.camera.fov - angle) < 0.2, "FOV returns to player setting")
	await stage.close()


func test_courtyard_has_cover_and_a_clear_escort_lane() -> void:
	var stage: Stage = await Stage.open(tree)
	var plan := stage.flow.plan
	var porch := plan.opening_center(plan.opening("front_door"))
	var end := FloorPlan.vec(plan.raw["extraction"]["pos"])
	for side: float in [-1.0, 0.0, 1.0]:
		var offset := Vector3(side, 1.0, 0)
		check(
			stage.battle.clear_line(porch + offset + Vector3.BACK, end + offset),
			"gate clears both flanks"
		)
	for feature: Dictionary in plan.raw["estate"]:
		var at := FloorPlan.vec(feature["at"])
		var above := Vector3(at.x, 5.0, at.z)
		check(not stage.battle.clear_line(above, at), "solid cover at " + str(feature["kind"]))
	await stage.close()


func test_wreath_follows_leaf_and_detonation() -> void:
	var stage: Stage = await Stage.open(tree)
	var door := stage.flow.house.doors["front_door"]
	var wreath := door.find_child("FrontWreath", true, false) as MeshInstance3D
	check(wreath != null, "wreath belongs to the moving leaf")
	if wreath != null:
		var start := wreath.global_position
		stage.place(Vector3(7.3, 0, 13), 0.0)
		door.unlock()
		door.swing_to(DoorUnit.OPEN, 2.0)
		await physics_frames(52)
		check(wreath.global_position.distance_to(start) > 0.5, "wreath cleared the opening")
		door.detonate()
		await physics_frames(4)
		check(not is_instance_valid(wreath), "no decoration left in the breach")
	await stage.close()


func test_boarding_walks_around_camera() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.clear_elves()
	var santa := stage.battle.hostage
	santa.untie()
	await physics_frames(130)
	santa.waiting = true
	santa.global_position = Vector3(7.3, 0, 21.75)
	stage.place(Vector3(7.3, 0, 24.5), 180.0)
	var nearest := 10.0
	for frame: int in 480:
		await physics_frames(1)
		nearest = minf(nearest, santa.eye().distance_to(stage.player.eye()))
		if santa.aboard:
			break
	check(nearest > 0.72, "Santa clears the camera, closest %.2f m" % nearest)
	check(santa.aboard, "passing the player still reaches the seat")
	await stage.close()


func test_walk_past_a_surrender_without_losing_the_lane() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_elves()
	var captor := stage.captor_in_front(1.8)
	stage.place(Vector3(7.3, 0, 17), 0.0)
	captor.global_position = Vector3(7.3, 0, 15.2)
	captor.surrender()
	captor.set_physics_process(true)
	await physics_frames(85)
	stage.bot.key(KEY_W, true)
	var nearest := 10.0
	for tick: int in 85:
		await physics_frames(1)
		nearest = minf(nearest, stage.player.eye().distance_to(captor.eye()))
	check(nearest > 0.58, "camera clears surrendered head, gap %.2f" % nearest)
	check(stage.player.global_position.z < 14.8, "player continues through")
	check(absf(stage.player.global_position.x - 7.3) < 0.08, "no lateral correction to player")
	await stage.close()


func test_point_blank_shot_cannot_skip_a_person_inside_the_barrel_length() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_elves()
	var captor := stage.captor_in_front(0.56)
	stage.bot.button(MOUSE_BUTTON_RIGHT, true)
	await physics_frames(30)
	stage.bot.button(MOUSE_BUTTON_LEFT, true)
	await physics_frames(3)
	check(captor.health < 100.0, "a shot reaches the person between shoulder and muzzle")
	await stage.close()


func test_falls_stay_inside_the_stair_and_landing() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_elves()
	stage.clear_captors()
	var actors: Array[Agent] = [
		stage.battle.captors[0], stage.battle.elves[0], stage.battle.captors[1]
	]
	var places := [Vector3(6.34, 2.55, 3.4), Vector3(6.8, 1.0, 5.7), Vector3(7.41, 3, 4.9)]
	for i: int in actors.size():
		var actor := actors[i]
		actor.process_mode = Node.PROCESS_MODE_INHERIT
		actor.global_position = places[i]
		actor.rotation.y = PI * (0.5 if i == 1 else -0.5)
		actor.take_hit(200, stage.player, actor.chest())
	await physics_frames(100)
	for actor: Agent in actors:
		var lane := actor.position.x < 7.1
		for bone: String in [
			"Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftForeArm", "RightForeArm"
		]:
			var point := stage.bone_at(actor.body.skeleton, bone)
			var inside := (
				point.x > 6.09 and point.x < 7.02 if lane else point.x > 7.16 and point.x < 8.55
			)
			check(inside, "%s clear of wall and rail at %s" % [bone, point])
			var floor_y := (7.0 - point.z) * 3.0 / 4.4 if lane else 3.0
			check(
				point.y >= floor_y and point.y < floor_y + 0.85, "%s on floor at %s" % [bone, point]
			)
	await stage.close()


func test_oncoming_operator_gives_up_the_stair() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_elves()
	stage.clear_captors()
	stage.place(Vector3(6.59, 0.0, 7.18), 0.0)
	var elf := stage.battle.elves[0]
	elf.process_mode = Node.PROCESS_MODE_INHERIT
	elf.global_position = Vector3(6.58, 1.85, 4.4)
	elf.order = Elf.Order.HOLD
	elf.hold_spot = Vector3(6.6, 0, 7.6)
	stage.bot.key(KEY_W, true)
	var nearest := 10.0
	for tick: int in 270:
		await physics_frames(1)
		nearest = minf(nearest, elf.eye().distance_to(stage.player.eye()))
		if stage.player.position.z < 2.5:
			break
	check(
		stage.player.position.y > 2.9,
		"player ascends without interruption, reached %s" % stage.player.position
	)
	check(nearest > 0.78, "operator backs clear, closest %.2f m" % nearest)
	await stage.close()


func test_chimney_rope_runs_inside_the_curled_glove() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	stage.clear_captors()
	var hand := stage.player.hands.find_child("HandL", true, false) as MeshInstance3D
	var line: MeshInstance3D
	for child: Node in stage.battle.get_children():
		if child is MeshInstance3D and child.mesh is CylinderMesh:
			if child.mesh.height > 9.0:
				line = child
	check(line != null, "chimney line present")
	if line != null:
		var cylinder := line.mesh as CylinderMesh
		var vertices: PackedVector3Array = hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for key: Key in [KEY_NONE, KEY_S, KEY_SHIFT]:
			if key != KEY_NONE:
				stage.bot.key(key, true)
			await physics_frames(42)
			var center := line.to_local(hand.to_global(PlayerHands.PALM))
			check(
				absf(center.y) + 0.07 < cylinder.height * 0.5,
				"rope extends past both sides of glove"
			)
			var nearest := INF
			var local := line.global_transform.affine_inverse() * hand.global_transform
			for vertex: Vector3 in vertices:
				var point := local * vertex
				nearest = minf(nearest, Vector2(point.x, point.z).length())
			check(
				absf(nearest - cylinder.top_radius) < 0.002,
				"glove meets rope within 2 mm at radius %f" % nearest
			)
	await stage.close()


func test_free_look_keeps_the_glove_on_the_line() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	stage.clear_captors()
	var hand := stage.player.hands.find_child("HandL", true, false) as MeshInstance3D
	await physics_frames(45)
	var facing := hand.global_basis
	for turn: Vector2 in [Vector2(115, 75), Vector2(-230, -70), Vector2(115, -5)]:
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = turn * deg_to_rad(1.0) / stage.battle.tuning.mouse_sensitivity
		motion.relative = motion.screen_relative
		stage.flow.get_viewport().push_input(motion, true)
		await physics_frames(32)
		var gap := hand.to_global(PlayerHands.PALM).distance_to(stage.player.insertion.rope_grip())
		check(gap < 0.002, "free look shifted the grip by %.3f m" % gap)
		check(facing.x.dot(hand.global_basis.x) > 0.9999, "wrist follows head rotation")
	await stage.close()
