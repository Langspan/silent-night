## What the screen says always matches what the game will do.
extends TestCase

const Stage := preload("res://tools/stage.gd")


func test_the_key_does_what_the_prompt_said() -> void:
	for ticks: int in [30, 60, 120]:
		var before := Engine.physics_ticks_per_second
		var stage: Stage = await Stage.open(tree)
		var door := stage.flow.house.doors["guest_door"]
		door.angle = 0.98
		door.target = 1.0
		var captor := stage.captor_in_front(1.5)
		captor.global_position = Vector3(8.95, 3, 1.75)
		stage.place(Vector3(7.75, 3, 1.6), -90.0)
		captor.surrender()
		await physics_frames(90)
		check(stage.prompt().contains("cuff him"), "%d fps: the man comes first" % ticks)
		Engine.physics_ticks_per_second = ticks
		await _sweep_and_press(stage, door, ticks)
		Engine.physics_ticks_per_second = before
		await stage.close()


## Looks back and forth across the man and the door, and presses the key on the very frame the
## prompt changes, which is when a separate picker for the key would disagree with the screen.
func _sweep_and_press(stage: Stage, door: DoorUnit, ticks: int) -> void:
	var wrong := ""
	var seen := {}
	var shown := stage.prompt()
	for i: int in 150:
		stage.turn(0.05 * cos(i * 0.07))
		await tree.process_frame
		var now := stage.prompt()
		seen[now] = true
		if now == shown or now == "":
			shown = now
			continue
		shown = now
		var was := door.target
		stage.bot.key(KEY_F, true)
		stage.turn(0.05 * cos(i * 0.07))
		await physics_frames(2)
		var job := str(stage.player.tools.get("_job"))
		stage.bot.key(KEY_F, false)
		await physics_frames(2)
		if now.contains("cuff") and (job != "cuff" or door.target != was):
			wrong = "said %s, did %s" % [now, job]
		elif now.contains("door") and (job != "" or door.target == was):
			wrong = "said %s, did %s" % [now, job]
		door.angle = 0.98
		door.target = 1.0
		shown = stage.prompt()
	check_eq(wrong, "", "%d fps: the key does what was shown" % ticks)
	check(seen.size() > 1, "%d fps: the sweep crosses both choices" % ticks)


func test_objective_follows_what_the_team_knows() -> void:
	var stage: Stage = await Stage.open(tree)
	check_eq(stage.objective(), "Find Santa", "nothing known yet")
	var room := stage.flow.plan.room_at(stage.battle.hostage.global_position)
	stage.battle.eyes_on_hostage.emit(room)
	await physics_frames(3)
	check(stage.objective().contains("Reach the"), "a call-out names the room")
	await stage.beside_santa()
	await physics_frames(5)
	check_eq(stage.objective(), "Free Santa", "seeing him changes the job")
	stage.battle.raise_alarm()
	await physics_frames(5)
	check(stage.hud_text().contains("Time to free Santa"), "the deadline is labelled")
	stage.bot.key(KEY_F, true)
	await physics_frames(40)
	stage.bot.key(KEY_F, false)
	await physics_frames(5)
	check_eq(stage.objective(), "Free Santa", "cancelling does not change it")
	stage.bot.key(KEY_F, true)
	await physics_frames(200)
	check(not stage.hud_text().contains("Time to free"), "the deadline goes when he is free")
	check(stage.objective().contains("sleigh"), "the destination is named")
	await stage.close()


func test_only_santa_and_alder_together_win() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	await stage.beside_santa()
	var state := stage.battle.state
	var sleigh := FloorPlan.vec(stage.flow.plan.raw["extraction"]["pos"])
	stage.place(sleigh, 0.0)
	await physics_frames(10)
	check(not state.is_over(), "arriving without freeing him is not a win")
	await stage.beside_santa()
	stage.bot.key(KEY_F, true)
	await physics_frames(320)
	stage.bot.key(KEY_F, false)
	var santa := stage.battle.hostage
	santa.waiting = true
	stage.place(sleigh, 0.0)
	await physics_frames(20)
	check(not state.is_over(), "arriving alone is not a win")
	check(stage.hud_text().contains("Waiting for Santa"), "and the screen says why")
	santa.global_position = sleigh
	stage.place(Vector3(7.3, 0, 14.0), 180.0)
	await physics_frames(20)
	check(not state.is_over(), "Santa alone at the sleigh is not a win")
	stage.place(sleigh + Vector3(1.0, 0, -1.0), 180.0)
	await physics_frames(20)
	check(santa.boarding and not state.is_over(), "meeting at the sleigh starts boarding")
	check(not stage.player.at_ease, "keep control until he is seated")
	check(
		not FocusPicker.new(stage.player).can_reach(santa, true), "no wait command while boarding"
	)
	var seat := stage.flow.house.grounds.seat().origin
	for i: int in 420:
		await physics_frames(1)
		if santa.aboard and santa.body.poser.sit > 0.9:
			break
	check_eq(state.phase, MissionState.Phase.WON, "he reached his seat alive")
	check(
		stage.player.at_ease and stage.hud_text().contains("Santa extracted"),
		"visible confirmation"
	)
	check(santa.global_position.distance_to(seat) < 0.05, "Santa climbs into the sleigh")
	check(santa.body.poser.sit > 0.9, "and sits down")
	await stage.close()


func test_board_shows_both_orders_and_launch_matches() -> void:
	var stage: Stage = await Stage.open(tree, "", "")
	var text := stage.panel_text()
	check(text.contains("Chimney") and text.contains("Guest room, by rope"), "both routes listed")
	check(text.to_lower().contains("go order"), "and who waits for the go order")
	await stage.close()


func test_critical_text_is_large_enough_on_a_small_screen() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.battle.raise_alarm()
	await physics_frames(5)
	for label: Label in stage.hud().find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text != "" and label.modulate.a > 0.1:
			var size := label.get_theme_font_size("font_size")
			check(size >= 24, "'%s' is %d px, needs 24" % [label.text.left(30), size])
	await stage.close()


func test_the_view_stays_clear_of_panels() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.battle.raise_alarm()
	await physics_frames(10)
	var screen := stage.hud().size
	for plate: PanelContainer in stage.hud().find_children("*", "PanelContainer", true, false):
		var share := plate.size.x * plate.size.y / (screen.x * screen.y)
		check(share < 0.05, "%s covers %.0f%% of the view" % [plate.name, share * 100.0])
		check(Rect2(Vector2.ZERO, screen).encloses(plate.get_global_rect()), "and stays on screen")
	await stage.close()


func test_broken_window_has_one_draft_and_clear_sill() -> void:
	var stage: Stage = await Stage.open(tree)
	var house := stage.flow.house
	var window := house.windows["guest_window"]
	window.smash()
	window.smash()
	await physics_frames(3)
	check(window.gap_height() == window.height, "full opening after smash")
	check_eq(window.find_children("*", "CPUParticles3D", true, false).size(), 1, "one draft")
	check_eq(house.surface_at(Vector3(2.1, 0, 7)), "carpet", "rug absorbs steps")
	check_eq(house.surface_at(Vector3(5.1, 0, 7)), "wood", "bare boards beyond it")
	await stage.close()


func test_bravo_waits_for_go_with_a_contact_in_view() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	var wing := stage.battle.elves[2]
	var guard := stage.battle.captors[0]
	guard.global_position = wing.global_position + wing.facing() * 2.0
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	guard.awareness = 1.0
	stage.battle.last_friendly_shot = stage.battle.clock
	await physics_frames(6)
	check(wing.target == null and not stage.battle.went, "a contact does not send Bravo")
	stage.battle.elves[1].take_hit(500.0, guard, wing.eye())
	check(wing.leader, "Hale takes over after Birch falls")
	for context: String in ["bravo_ready", "bravo_go", "bravo_set"]:
		var words := str(stage.battle.lines.pick(context))
		for caller: String in ["Birch", "Hale"]:
			check_eq(ScriptLines.split_speaker(words, caller)[0], caller, "only the caller speaks")
	stage.battle.give_go()
	check_eq(wing.order, Elf.Order.ENTER, "remaining operator answers the go order")
	await stage.close()


func test_breach_hint_disappears_when_partner_falls() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.place(Vector3(7.3, 0, 11.2), 0.0)
	var door := stage.flow.house.doors["front_door"]
	door.unlock()
	await physics_frames(5)
	check(stage.prompt().contains("Juniper breaches"), "partner can breach")
	var partner := stage.battle.elves[0]
	partner.take_hit(200.0, stage.player, partner.chest())
	await physics_frames(5)
	check(not stage.prompt().contains("Juniper"), "no order for a fallen partner")
	check(stage.prompt().contains("Crack"), "personal choice still available")
	stage.bot.key(KEY_Z, true)
	await physics_frames(3)
	check(partner.order != Elf.Order.BREACH, "unavailable command does nothing")
	await stage.close()


func test_escort_gap_does_not_flicker_or_outlive_a_reunion() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	stage.clear_elves()
	var santa := stage.battle.hostage
	santa.untie()
	await physics_frames(130)
	santa.set_physics_process(false)
	santa.position = Vector3(7.3, 0, 12)
	for distance: float in [7.1, 6.99, 7.02, 6.8, 5.0, 3.2]:
		stage.place(Vector3(7.3, 0, 12 + distance), 0.0)
		await physics_frames(15)
		check(stage.hud_text().contains("fallen behind"), "stable gap warning at %.2f" % distance)
	stage.place(Vector3(7.3, 0, 14), 0.0)
	await physics_frames(2)
	check_eq(stage.flow.mission.escort_note(), "Santa following", "rejoined immediately")
	check(not stage.hud_text().contains("fallen behind"), "no stale warning after reunion")
	stage.place(Vector3(7.3, 0, 20), 0.0)
	await physics_frames(3)
	santa.waiting = true
	await physics_frames(3)
	check(stage.hud_text().contains("Santa is waiting"), "a deliberate wait takes priority")
	await stage.close()


func test_extraction_reports_the_actual_roster() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	var battle := stage.battle
	check(battle.extraction_report().contains("four"), "all elves made it")
	for index: int in 3:
		var fallen := battle.elves[index]
		fallen.health = 0.0
		check(battle.extraction_report().contains(fallen.call_sign), "Alder names the lost elf")
		fallen.health = 100.0
	battle.elves[0].health = 0.0
	battle.elves[1].health = 0.0
	check(battle.extraction_report().contains("two"), "two teammates lost")
	battle.elves[2].health = 0.0
	check(battle.extraction_report().contains("just him and me"), "Alder and Santa alone")
	await stage.close()


func test_the_opening_order_reaches_the_hud() -> void:
	var stage: Stage = await Stage.open(tree, "chimney", "guest_window")
	var captions: Captions = stage.hud().get("_captions")
	var order := captions.current()
	check(order.contains("North Pole Actual") and order.contains("Santa"), "opening call visible")
	stage.battle.raise_alarm()
	check(captions.current().contains("blown"), "the alert replaces the opening order")
	await stage.close()
