## Whole missions played with real key, mouse button and mouse motion events.
extends TestCase

const InputLib := preload("res://tools/playthrough_input.gd")
const Bot := preload("res://tools/mission_bot.gd")
const LIMIT := 150.0


func test_board_click_starts_the_chosen_mission() -> void:
	var flow := await _open()
	var io: RefCounted = InputLib.new(tree, "", true)
	var board := flow.find_children("*", "PlanView", true, false)[0] as PlanView
	await io.push_click(board.get_global_transform() * board.marker("dining_window"))
	check_eq(board.alpha, "dining_window", "clicking the plan moves Alpha")
	check(await io.click_button(flow, "Go in"), "the go button exists")
	check(flow.mission != null, "the mission starts")
	if flow.mission != null:
		check_eq(str(flow.mission.alpha["id"]), "dining_window", "through the chosen window")
	await _close(flow)


func test_escape_pauses_and_resumes() -> void:
	var flow := await _open()
	flow.launch("front_door", "kitchen_door")
	await physics_frames(5)
	var io: RefCounted = InputLib.new(tree, "", true)
	await io.push_key(KEY_ESCAPE)
	check(tree.paused, "escape pauses")
	var clock := flow.mission.battle.clock
	await io.frames(20)
	check_eq(flow.mission.battle.clock, clock, "nothing moves while paused")
	await io.push_key(KEY_ESCAPE)
	check(not tree.paused, "escape again resumes")
	await _close(flow)


func test_people_can_walk_between_all_rooms() -> void:
	var flow := await _open()
	var map := flow.house.get_world_3d().navigation_map
	var nudge := flow.plan.room_center("living")
	for i: int in 300:
		await tree.physics_frame
		if NavigationServer3D.map_get_path(map, nudge, nudge + Vector3.RIGHT, true).size() > 1:
			break
	for a: Dictionary in flow.plan.rooms:
		var from := flow.plan.room_center(a["id"])
		var to := FloorPlan.vec(flow.plan.raw["extraction"]["pos"])
		var path := NavigationServer3D.map_get_path(map, from, to, true)
		check(path.size() > 1, "a path leads out of the %s" % a["name"])
		if path.size() > 1:
			check(path[-1].distance_to(to) < 0.6, "%s reaches the sleigh" % a["name"])
	await _close(flow)


func test_leaving_by_a_locked_door_is_a_quick_unbolt() -> void:
	var flow := await _open()
	flow.launch("front_door", "kitchen_door")
	await physics_frames(3)
	var player := flow.mission.player
	var door := flow.house.doors["front_door"]
	check(door.locked, "locked at the start")
	player.global_position = door.global_position + Vector3(0, 0, -0.9)
	player.face_yaw(180.0)
	var bot := Bot.new(tree, flow)
	await physics_frames(3)
	bot.key(KEY_F, true)
	await physics_frames(50)
	bot.release_all()
	check(not door.locked, "unbolts from inside in under a second")
	await _close(flow)


func test_rescue_down_the_chimney() -> void:
	await _rescue("chimney", "guest_window", 11)


func test_rescue_through_the_window() -> void:
	await _rescue("living_window", "guest_window", 12)


func test_rescue_through_the_front_door() -> void:
	await _rescue("front_door", "kitchen_door", 11)


func test_rescue_by_rope() -> void:
	await _rescue("master_window", "front_door", 12)


func _rescue(alpha: String, bravo: String, seed_id: int) -> void:
	var spy: RefCounted = InputLib.ErrorSpy.new()
	OS.add_logger(spy)
	var flow := await _open()
	flow.mission_seed = seed_id
	var won := false
	var tries := 0
	# WHY: a firefight can go wrong for anyone; the route itself must be winnable within three goes.
	while not won and tries < 3:
		flow.launch(alpha, bravo)
		var bot := Bot.new(tree, flow)
		won = await bot.play(LIMIT)
		if flow.mission != null:
			var santa := flow.mission.battle.hostage
			bot.note(
				(
					"leader %s escort %s boarding %s"
					% [flow.mission.player.position, santa.position, santa.boarding]
				)
			)
		check(flow.mission == null, "the mission ends by itself: %s" % " | ".join(bot.log_lines))
		check_eq(flow.screen, GameFlow.Screen.DEBRIEF, "the debrief follows")
		if flow.mission != null:
			break
		tries += 1
		flow.mission_seed += 1
	check(won, "Santa gets out through %s" % alpha)
	check(flow.save.missions_won > 0, "the win is saved")
	await _close(flow)
	OS.remove_logger(spy)
	check_eq(spy.errors, [] as Array[String], "no engine errors")


func _open() -> GameFlow:
	tree.root.size = InputLib.VIEWPORT_SIZE
	var flow := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameFlow
	tree.root.add_child(flow)
	await physics_frames(10)
	return flow


func _close(flow: GameFlow) -> void:
	flow.queue_free()
	await physics_frames(3)
