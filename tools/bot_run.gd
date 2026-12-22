## Plays missions with the bot and prints how they went. With an output folder it saves pictures.
## godot --headless --fixed-fps 60 --path . -s tools/bot_run.gd -- entry bravo seed count [dir]
extends SceneTree

const Bot := preload("res://tools/mission_bot.gd")

var _shots := ""
var _next := 1.5
var _count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SaveStore.default_path = OS.get_cache_dir().path_join("silent_night_bot.json")
	if args.size() > 4:
		_shots = args[4]
	var flow := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameFlow
	root.add_child(flow)
	await create_timer(0.5).timeout
	for i: int in int(args[3]):
		flow.mission_seed = int(args[2]) + i
		flow.launch(args[0], args[1])
		var state := flow.mission.battle.state
		var bot := Bot.new(self, flow)
		if _shots != "":
			bot.timeline = _picture
		var won: bool = await bot.play(170.0)
		print(
			(
				"%s %s seed %d: %s in %.0f s, captors %d/%d, elves lost %d, alarm %s, fired %d (%s)"
				% [
					args[0],
					args[1],
					flow.mission_seed,
					"WON" if won else "lost",
					state.elapsed,
					state.captors_down,
					state.captors_total,
					state.elves_down,
					state.alarm,
					state.shots_fired,
					state.fail_reason
				]
			)
		)
		if not won:
			print("   ", " | ".join(bot.log_lines))
		if flow.mission != null:
			print("   stopped at ", flow.mission.player.global_position)
			flow.call("_abandon")
		await create_timer(0.3).timeout
	flow.queue_free()
	await process_frame
	await preload("res://tools/playthrough_input.gd").finish_audio(self)
	quit()


func _picture(spent: float) -> void:
	if spent < _next:
		return
	_next = spent + 3.0
	_count += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d.png" % [_shots, _count])
