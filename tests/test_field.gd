## Dialogue branches must never gate the escort.
extends TestCase

const Stage := preload("res://tools/stage.gd")


func test_escort_reacts_to_juniper_without_stopping_play() -> void:
	for lost: bool in [false, true]:
		var stage: Stage = await Stage.open(tree)
		stage.clear_captors()
		var battle := stage.battle
		var santa := battle.hostage
		var spoken: Array[String] = []
		battle.subtitle.connect(
			func(who: String, words: String, _priority: Battle.Weight) -> void:
				if who in ["Santa", "Alder"]:
					spoken.append(words)
					var id := (who + "|" + words).sha256_text().left(16)
					check(ResourceLoader.exists("res://assets/sounds/field/" + id + ".wav"), words)
		)
		if lost:
			var elf := battle.elves[0]
			elf.take_hit(200.0, stage.player, elf.chest())
		stage.place(santa.global_position + santa.facing() * 1.62, 0.0)
		await physics_frames(5)
		santa.untie()
		check(battle.state.phase == MissionState.Phase.ESCORT, "escort begins on release")
		await physics_frames(405)
		check(not santa.is_rising(), "free to move")
		check(spoken.has("Where's Juniper?") == lost, "loss question")
		check(spoken.has("I asked you where she is.") == lost, "loss follow-up")
		await stage.close()


func test_contact_uses_target_floor_and_observes_radio_cooldown() -> void:
	var stage: Stage = await Stage.open(tree)
	var battle := stage.battle
	var lines: Array[String] = []
	battle.subtitle.connect(
		func(_who: String, words: String, _weight: Battle.Weight) -> void: lines.append(words)
	)
	var guard := battle.captors[0]
	guard.global_position = Vector3(6.6, 1.3, 5.05)
	battle.state.raise_alarm()
	battle.speech_until = 0.0
	battle.comms.report_contact(battle.elves[1], guard)
	guard.global_position = Vector3(2.0, 3.0, 2.0)
	battle.comms.report_contact(battle.elves[2], guard)
	check(lines.size() == 1 and lines[0] == "Contact. Stairs.", "no echo from the second operator")
	battle.clock += 6.0
	battle.comms.report_contact(battle.elves[2], guard)
	check(lines.back() == "Movement. Second floor.", "upper floor")
	await stage.close()


func test_reload_interrupt_preserves_inventory_on_both_sides_of_seating() -> void:
	var stage: Stage = await Stage.open(tree)
	stage.clear_captors()
	var hands := stage.player.hands
	hands.rounds = 7
	var start := hands.magazines
	hands.reload()
	await physics_frames(35)
	hands.interrupt_reload()
	check(hands.rounds == 7 and hands.magazines == start, "retained partial mag")
	hands.reload()
	await physics_frames(110)
	hands.interrupt_reload()
	check(
		hands.rounds == PlayerHands.MAGAZINE and hands.magazines == start - 1, "new mag seated once"
	)
	check(hands.reloading == 0.0, "no lockout")
	await stage.close()


func test_stale_contact_does_not_interrupt_rescue_reply() -> void:
	var captions := Captions.new(1.0)
	tree.root.add_child(captions)
	var voice: Array[String] = []
	captions.spoken.connect(func(who: String, _line: String) -> void: voice.append(who))
	captions.say("Actual", "Juniper is down.", Battle.Weight.CRITICAL)
	captions.say("Santa", "Where's Juniper?", Battle.Weight.CRITICAL)
	captions.say("Captor", "Body here.", Battle.Weight.ORDER)
	captions._process(2.05)
	captions.say("Alder", "We've got to move.", Battle.Weight.ORDER)
	captions._process(2.05)
	check(voice == ["Actual", "Santa", "Alder"], "one turn at a time")
	check(captions.current().contains("Alder"), "same voice and text")
	captions._process(3.5)
	check(captions.current() == "", "no stale replay")
	captions.queue_free()
