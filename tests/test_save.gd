## Property-style checks: any data round-trips, and junk input never crashes or corrupts.
extends TestCase

const PATH := "user://test_save.json"
const RUNS := 200


func test_round_trip_random_data() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in RUNS:
		var data := SaveData.new()
		data.missions_won = rng.randi_range(0, 1_000_000)
		check_eq(SaveStore.save_data(data, PATH), OK, "save succeeds")
		var loaded := SaveStore.load_data(PATH)
		check_eq(loaded.missions_won, data.missions_won, "missions won survives")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_junk_input_gives_safe_defaults() -> void:
	var junk: Array = [
		{},
		{"missions_won": "lots"},
		{"missions_won": null},
		{"missions_won": -5},
		{"missions_won": INF},
		{"missions_won": NAN},
		{"missions_won": [1, 2]},
		{"version": 999, "surprise": true},
	]
	for raw: Dictionary in junk:
		var data := SaveData.from_dict(raw)
		check(data.missions_won >= 0, "missions won never negative for %s" % raw)


func test_corrupt_or_missing_file_loads_defaults() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	check_eq(SaveStore.load_data(PATH).missions_won, 0, "corrupt file gives fresh save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	check_eq(SaveStore.load_data(PATH).missions_won, 0, "missing file gives fresh save")


func test_default_path_is_not_the_players_save() -> void:
	check(SaveStore.default_path != SaveStore.DEFAULT_PATH, "tests use their own save file")
