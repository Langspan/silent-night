## The player has a real choice at the hearth, then two ways past a guard.
extends TestCase

const Stage := preload("res://tools/stage.gd")


func test_slow_descent_gives_time_to_observe() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	stage.bot.key(KEY_S, true)
	stage.bot.key(KEY_C, true)
	for frame: int in 560:
		if not stage.player.insertion.active:
			break
		await physics_frames(1)
	stage.bot.key(KEY_S, false)
	check(not stage.player.insertion.active, "landed in hearth")
	await physics_frames(360)
	check(not stage.battle.state.alarm and stage.battle.last_friendly_shot < 0, "six quiet seconds")
	await stage.close()


func test_drummer_investigation_and_alarm() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.clear_elves()
	stage.place(Vector3(7.33, 0, 8.62), 0)
	var guard := stage.battle.captors[1]
	guard.process_mode = Node.PROCESS_MODE_INHERIT
	guard.place([Vector3(7.2, 0, 1.76)] as Array[Vector3], 0)
	var mayor := stage.battle.captors[0]
	mayor.global_position = Vector3(7.31, 0, 5.5)
	await physics_frames(5)
	stage.bot.key(KEY_J, true)
	await physics_frames(3)
	stage.bot.key(KEY_J, false)
	await physics_frames(110)
	var toy := stage.player.tools.drummer
	check(toy != null and not toy.playing and toy.position.z < 6.4, "walk before ringing")
	if toy != null:
		var at := toy.position
		stage.bot.key(KEY_J, true)
		await physics_frames(3)
		stage.bot.key(KEY_J, false)
		check(toy.listener == guard and toy.playing, "patrol responds, the mayor stays")
		await physics_frames(200)
		check(toy.position.distance_to(at) < .05 and guard.position.z > 3.2, "walk to the sound")
		check(not stage.battle.state.alarm, "bells are not gunfire")
		check(stage.battle.state.diversions == 1, "counts the patrol once")
		stage.battle.raise_alarm()
		stage.bot.key(KEY_J, true)
		await physics_frames(5)
		stage.bot.key(KEY_J, false)
		await physics_frames(5)
		stage.bot.key(KEY_J, true)
		await physics_frames(4)
		var second := stage.player.tools.drummer
		check(
			second != toy and second.listener == null and stage.player.tools.toys == 0, "alarm wins"
		)
	await stage.close()


func test_guard_control_release_and_cover() -> void:
	for release: bool in [true, false]:
		var stage: Stage = await Stage.open(tree)
		stage.clear_captors()
		stage.clear_elves()
		stage.place(Vector3(7.72, 0, 8.14), 0)
		var p := stage.player
		var guard := stage.battle.captors[1]
		guard.process_mode = Node.PROCESS_MODE_INHERIT
		guard.place([Vector3(7.72, 0, 7.05)] as Array[Vector3], PI)
		await physics_frames(3)
		check(p.tools.hold.available() == null, "cannot take a facing suspect")
		guard.place([Vector3(7.72, 0, 7.05)] as Array[Vector3], 0)
		await physics_frames(4)
		stage.bot.key(KEY_Y, true)
		await physics_frames(3)
		stage.bot.key(KEY_Y, false)
		stage.bot.key(KEY_W, true)
		await physics_frames(42)
		stage.bot.key(KEY_W, false)
		check(guard.secured and guard.position.z < 6.95, "held while walking")
		check(stage.battle.state.grabs == 1, "one grab")
		var distance := p.position.distance_to(guard.position)
		check(distance > .35 and distance < .51, "restrained against shoulder %.2f" % distance)
		var shooter := stage.battle.captors[2]
		var front := p.chest() + Vector3(0, 0, -2.3)
		stage.battle.fire(shooter, front, Vector3.BACK, 5.0, false)
		check(guard.health < 100 and p.health == 100, "front shot stops at captive")
		stage.battle.fire(shooter, p.chest() + Vector3(-.65, 0, 0), Vector3.RIGHT, 5.0, false)
		check(p.health < 100, "exposed side")
		stage.bot.key(KEY_F, true)
		await physics_frames(36)
		stage.bot.key(KEY_F, false)
		await physics_frames(3)
		check(guard.secured and p.tools.hold.progress == 0, "interrupted cuff")
		stage.bot.key(KEY_Y if release else KEY_F, true)
		await physics_frames(40)
		check(release or guard.secured, "cuff starts over")
		await physics_frames(28)
		check(not guard.secured and p.tools.hold.held == null, "control ends")
		check(guard.body.in_cuffs != release and guard.is_alive(), "chose outcome")
		await stage.close()


func test_safe_release_credits_the_drummer() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	var battle := stage.battle
	battle.state.diversions = 1
	var lines: Array[String] = []
	battle.subtitle.connect(
		func(_who: String, words: String, _weight: Battle.Weight) -> void: lines.append(words)
	)
	var santa := battle.hostage
	stage.place(santa.position + santa.facing() * 1.64, 0)
	await physics_frames(5)
	santa.untie()
	await physics_frames(470)
	check(
		lines.count("I heard the drum. I knew you'd come.") == 1, "Santa recognizes the diversion"
	)
	await stage.close()
	var result := MissionState.new()
	result.free_hostage()
	result.extract()
	result.shots_fired = 1
	check(not result.verdict().contains("Nobody woke up"), "quiet gunfire still counts")


func test_flight_team_and_the_warrant() -> void:
	var stage: Stage = await Stage.open(tree)
	var yard := stage.battle.house.grounds
	var team := yard.find_child("FlightTeam", true, false) as ReinTeam
	check(team != null and team.heads.size() == 8, "four pairs")
	var seat := yard.seat()
	for head: Node3D in team.heads:
		var offset := seat.affine_inverse() * head.global_position
		check(offset.z < -3.5, "clear of the boarding step")
		check(absf(offset.x) < 1, "inside harness")
	var mayor := stage.battle.captors[0]
	check(mayor.is_mayor and mayor.call_sign == "Burgermeister", "mayor guards the chair")
	check(stage.battle.house.has_node("Warrant"), "warrant by the hearth")
	for entry: String in [
		"Burgermeister|Two billion counts of breaking and entering.",
		"Santa|They left me cookies.",
		"Santa|I heard the drum. I knew you'd come.",
		"North Pole Actual|The Burgermeister's got Santa. Bring him home."
	]:
		var filename := entry.sha256_text().left(16)
		check(ResourceLoader.exists("res://assets/sounds/field/" + filename + ".wav"), entry)
	await stage.close()


func test_team_launch_and_skip_after_boarding() -> void:
	for skip: bool in [false, true]:
		var stage: Stage = await Stage.open(tree)
		stage.clear_captors()
		stage.clear_elves()
		stage.battle.tuning.reduce_motion = skip
		var yard := stage.battle.house.grounds
		var team := yard.carriage().get_node("FlightTeam") as ReinTeam
		var santa := stage.battle.hostage
		santa.untie()
		stage.place(Vector3(8.7, 0, 24.48), 180)
		await physics_frames(125)
		santa.position = yard.seat().origin
		santa.board(yard.seat())
		santa.aboard = true
		await physics_frames(111)
		check(stage.player.frozen and stage.player.at_ease, "takeoff after boarding")
		check(team.animals.size() == 8, "four pairs")
		var camera := stage.flow.get_viewport().get_camera_3d()
		if skip:
			var still := camera.global_transform
			await physics_frames(30)
			check(camera.global_transform.is_equal_approx(still), "reduced motion stays wide")
			stage.bot.key(KEY_F, true)
			await physics_frames(3)
			stage.bot.key(KEY_F, false)
		else:
			await physics_frames(253)
			var at := yard.carriage().global_position
			check(at.y > 10 and at.z < 10 and at.x > 0 and at.x < 15, "flies over roof %s" % at)
			check(santa.global_position.distance_to(yard.seat().origin) < .01, "rider in seat")
			for deer: Node3D in team.animals:
				check(deer.global_position.y > 10 and deer.global_position.z < at.z, "team leads")
		await physics_frames(100 if skip else 250)
		check_eq(stage.flow.screen, GameFlow.Screen.DEBRIEF, "departure to debrief")
		check(stage.flow.house.grounds.seat().origin.y < 1, "fresh house")
		await stage.close()


func test_lower_strand_grip_and_release() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	stage.clear_captors()
	var rig: RappelRig
	for child: Node in stage.battle.get_children():
		if child is RappelRig:
			rig = child
	check(rig != null, "brake present")
	var rifle := stage.player.hands.carbine
	stage.bot.key(KEY_S, true)
	for fast: bool in [false, true]:
		stage.bot.key(KEY_SHIFT, fast)
		await physics_frames(36)
		var glove := rig.get_node("Brake") as MeshInstance3D
		var palm := rig.to_local(glove.to_global(PlayerHands.PALM))
		var arm := rig.get_node("BrakeSleeve") as MeshInstance3D
		check(
			(
				glove.to_global(FlightSuit.CUFF).distance_to(arm.to_global(FlightSuit.CUFF_CENTER))
				< .003
			),
			"cuff stays on wrist"
		)
		var rope := glove.global_basis * PlayerHands.GRIP_AXIS
		check(palm.distance_to(RappelRig.BRAKE) < .06, "lower hand by hip")
		check(
			rope.normalized().dot(rig.global_basis * palm.direction_to(RappelRig.OUTLET)) > .999,
			"rope aligned"
		)
		check(not rifle.visible, "no second trigger hand on rappel")
	await physics_frames(182)
	check(not is_instance_valid(rig) and rifle.visible, "rifle returns after descent")
	await stage.close()


func test_gadgets_and_team_receive_the_scene_lighting() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.clear_elves()
	var house := stage.battle.house
	var team := house.grounds.carriage().get_node("FlightTeam") as ReinTeam
	var drum := Node3D.new()
	stage.battle.add_child(drum)
	ToyDesign.drummer(drum)
	var parcel := ToyDesign.parcel()
	var door := house.doors["front_door"]
	door.arm(parcel, door.center() + Vector3.BACK)
	var closed := parcel.global_position
	var globe := ToyDesign.bauble()
	stage.battle.add_child(globe)
	for prop: Node3D in [drum, parcel, globe, team]:
		for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			if mesh == team.shadows or mesh.get_parent() in team.heads:
				continue
			check(mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "prop casts")
			var mat := mesh.get_active_material(0)
			if mat is ShaderMaterial:
				var code := (mat as ShaderMaterial).shader.code
				check(not "unshaded" in code and not "shadows_disabled" in code, "lit shader")
			else:
				check(mat is BaseMaterial3D and not mat.disable_receive_shadows, "lit surface")
	var shell := globe.get_node("RubyGlass") as MeshInstance3D
	var crown := globe.get_node("Crown") as MeshInstance3D
	check(shell.material_override != crown.material_override, "separate glass and cap")
	check(
		is_equal_approx(shell.mesh.get_aabb().size.x, 2 * ToyDesign.GLASS_RADIUS), "sphere radius"
	)
	door.locked = false
	door.use()
	await physics_frames(20)
	check(parcel.global_position.distance_to(closed) > .05, "charge follows the cracked door")
	door.detonate()
	await physics_frames(3)
	check(not is_instance_valid(parcel), "no floating parcel")
	await stage.close()


func test_quiet_restraint_views_and_interrupts() -> void:
	for mode: String in [
		"arrest", "alarm", "reduced", "release", "turn", "walls", "night vision", "crouch"
	]:
		var stage: Stage = await Stage.open(tree)
		stage.clear_elves()
		stage.clear_captors()
		stage.place(Vector3(9.8, 0, 2.4), 180)
		var p := stage.player
		var guard := stage.battle.captors[1]
		guard.process_mode = Node.PROCESS_MODE_INHERIT
		guard.place([Vector3(9.92, 0, 3.31)] as Array[Vector3], PI)
		stage.battle.tuning.reduce_motion = mode == "reduced"
		if mode == "night vision":
			p.tools.toggle_night_vision()
		if mode == "walls":
			for side: int in [-1, 1]:
				var wall := StaticBody3D.new()
				var collision := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = Vector3(.12, 3, 3)
				collision.shape = shape
				wall.add_child(collision)
				stage.battle.add_child(wall)
				wall.global_position = p.global_position + Vector3(side * .75, 1.5, 0)
		if mode == "crouch":
			stage.bot.key(KEY_C, true)
			await physics_frames(20)
			check(p.is_crouched(), "low approach")
		await physics_frames(4)
		stage.bot.key(KEY_Y, true)
		await physics_frames(5)
		stage.bot.key(KEY_Y, false)
		check(guard.secured, "held during " + mode)
		check(
			p.camera.current == (mode in ["reduced", "walls", "night vision"]),
			"side camera for " + mode
		)
		if mode == "alarm":
			stage.battle.raise_alarm()
		elif mode == "release":
			await physics_frames(2)
			stage.bot.key(KEY_Y, true)
		elif mode == "turn":
			stage.turn(1.0)
		elif mode in ["arrest", "crouch"]:
			await physics_frames(45)
			check(p.camera.current and p.hands.visible, "control is first person")
			stage.bot.key(KEY_F, true)
			await physics_frames(35)
			check(not p.camera.current and guard.secured, "wrist shot during fastening")
			stage.bot.key(KEY_F, false)
		await physics_frames(4)
		check(p.camera.current and p.hands.visible, "sight restored on " + mode)
		check(guard.secured == (mode != "release"), "grip independent of view on " + mode)
		if mode in ["arrest", "crouch"]:
			stage.bot.key(KEY_F, true)
			await physics_frames(64)
			check(guard.body.in_cuffs and p.camera.current, "finished quietly")
		await stage.close()


func test_santa_keeps_both_arms_outside_his_coat() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_elves()
	await stage.beside_santa()
	var santa := stage.battle.hostage
	var rig := santa.body.skeleton
	var clearance := 1.
	var width := 1.
	var standing := 0
	santa.untie()
	for tick: int in 206:
		if tick == 152:
			stage.place(santa.global_position + santa.facing() * 3.6, 0)
		await tree.process_frame
		var local := santa.global_transform.affine_inverse() * rig.global_transform
		var hips := local * rig.get_bone_global_pose(rig.find_bone("Hips")).origin
		for side: int in [-1, 1]:
			var arm := "Left" if side < 0 else "Right"
			for joint: String in ["ForeArm", "Hand"]:
				var bone := rig.find_bone(arm + joint)
				var pt := local * rig.get_bone_global_pose(bone).origin - hips
				clearance = minf(clearance, Vector2(pt.x, pt.z).length())
				if santa.body.poser.sit < .1:
					standing += 1
					width = minf(width, pt.x * side)
	check(standing > 0 and not santa.is_rising(), "sampled released pose")
	check(clearance > .256, "wrists and elbows clear the coat during release %.3f" % clearance)
	check(width > .245, "each arm stays on its side while upright %.3f" % width)
	await stage.close()
