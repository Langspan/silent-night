## Everything anyone says, read from data/dialogue.json. Avoids repeating a line back to back.
class_name ScriptLines
extends RefCounted

const PATH := "res://data/dialogue.json"

var lines: Dictionary
var _last: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(random_seed: int = 0) -> void:
	lines = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_rng.seed = random_seed


func pick(context: String) -> Variant:
	var options: Array = lines.get(context, [])
	if options.is_empty():
		return ""
	var index := _rng.randi_range(0, options.size() - 1)
	if options.size() > 1 and index == int(_last.get(context, -1)):
		index = (index + 1) % options.size()
	_last[context] = index
	return options[index]


## Splits "Name: words" into [name, words], using fallback when no name is written in.
static func split_speaker(line: String, fallback: String) -> PackedStringArray:
	var cut := line.find(": ")
	if cut > 0 and cut < 22:
		return PackedStringArray([line.substr(0, cut), line.substr(cut + 2)])
	return PackedStringArray([fallback, line])
