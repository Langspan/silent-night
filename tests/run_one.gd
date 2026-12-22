## Runs the tests whose name contains a word:
## godot --headless --fixed-fps 60 --path . -s tests/run_one.gd -- motion rifle
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SaveStore.default_path = "user://test_one_%s.json" % args[1]
	var script: GDScript = load("res://tests/test_%s.gd" % args[0])
	var failed := false
	for method: Dictionary in script.get_script_method_list():
		var test_name: String = method["name"]
		if not test_name.begins_with("test_") or not test_name.contains(args[1]):
			continue
		var test: TestCase = script.new()
		test.tree = self
		await test.call(test_name)
		failed = failed or not test.failures.is_empty()
		print("%s %s" % ["ok  " if test.failures.is_empty() else "FAIL", test_name])
		for failure: String in test.failures:
			print("      - ", failure)
	await preload("res://tools/playthrough_input.gd").finish_audio(self)
	quit(1 if failed else 0)
