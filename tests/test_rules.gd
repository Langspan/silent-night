## The rules of being seen and heard, the floor plan, and how a mission is scored.
extends TestCase


func test_darkness_and_crouching_hide_you() -> void:
	var lit := Awareness.sight_gain(5.0, 0.0, 1.0, false, 1.9)
	var dark := Awareness.sight_gain(5.0, 0.0, 0.05, false, 1.9)
	var low := Awareness.sight_gain(5.0, 0.0, 1.0, true, 1.9)
	check(dark < lit * 0.3, "darkness cuts detection by more than two thirds")
	check(low < lit, "crouching helps")
	check_eq(Awareness.sight_gain(5.0, PI, 1.0, false, 1.9), 0.0, "nobody sees behind them")
	check(1.0 / lit < 1.0, "a lit person in front is noticed within a second")
	var outside := dark * Awareness.THROUGH_GLASS
	check(1.0 / outside > 5.0, "someone in the dark behind glass has time to work")


func test_walls_and_floors_swallow_sound() -> void:
	check(Awareness.hearing(20.0, 5.0, 0, 0) > Awareness.hearing(20.0, 5.0, 2, 0), "walls")
	check(Awareness.hearing(20.0, 5.0, 0, 0) > Awareness.hearing(20.0, 5.0, 0, 1), "floors")
	check_eq(Awareness.hearing(3.0, 5.0, 0, 0), 0.0, "too far to hear")
	var creep := Awareness.step_radius(1.0, true, "carpet")
	check(creep < Awareness.step_radius(3.9, false, "wood") * 0.2, "crouched on carpet is quiet")


func test_every_way_in_leads_somewhere_real() -> void:
	var plan := FloorPlan.load_plan()
	check_eq(plan.entries.size(), 7, "seven ways in")
	for entry: Dictionary in plan.entries:
		var inside := FloorPlan.vec(entry["in"])
		check_eq(plan.room_at(inside), str(entry["room"]), "%s lands in its room" % entry["id"])
		check(str(entry["note"]).length() > 20, "%s has a briefing note" % entry["id"])
	for spot: Dictionary in plan.raw["hostage_rooms"]:
		check_eq(plan.room_at(FloorPlan.vec(spot["pos"])), str(spot["room"]), "Santa's chair")


func test_mission_state_scores_only_real_wins() -> void:
	var state := MissionState.new()
	state.extract()
	check_eq(state.phase, MissionState.Phase.FIND, "no win without Santa")
	state.free_hostage()
	state.extract()
	check_eq(state.phase, MissionState.Phase.WON, "win with Santa")
	check_eq(state.verdict(), "Nobody woke up. Silent night.", "a quiet win")
	state.fail("late")
	check_eq(state.phase, MissionState.Phase.WON, "a finished mission cannot be lost")


func test_every_dialogue_context_has_lines() -> void:
	var lines := ScriptLines.new(1)
	for context: String in lines.lines:
		check(lines.pick(context) != null, "%s has something to say" % context)
