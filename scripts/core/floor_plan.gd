## The mayor’s lodge as plain data: rooms, walls, openings and entries read from data/plan.json.
## Blender builds the visuals from the same file, so sight lines, cover and collision agree.
class_name FloorPlan
extends RefCounted

const PATH := "res://data/plan.json"

var raw: Dictionary
var rooms: Array
var openings: Array
var entries: Array


static func load_plan() -> FloorPlan:
	var plan := FloorPlan.new()
	plan.raw = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	plan.rooms = plan.raw["rooms"]
	plan.openings = plan.raw["openings"]
	plan.entries = plan.raw["entries"]
	return plan


static func vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func level_of(y: float) -> int:
	return 1 if y > 2.2 else 0


func base_y(level: int) -> float:
	return float((raw["levels"] as Array)[level])


func room_at(pos: Vector3) -> String:
	for data: Dictionary in rooms:
		var r: Array = data["rect"]
		if (
			int(data["level"]) == level_of(pos.y)
			and pos.x > float(r[0])
			and pos.x < float(r[2])
			and pos.z > float(r[1])
			and pos.z < float(r[3])
		):
			return data["id"]
	return ""


func room(id: String) -> Dictionary:
	return _by_id(rooms, id)


func room_name(id: String) -> String:
	return str(room(id).get("name", "Outside"))


func room_center(id: String) -> Vector3:
	var data := room(id)
	var r: Array = data["rect"]
	return Vector3(
		(float(r[0]) + float(r[2])) / 2.0,
		base_y(int(data["level"])),
		(float(r[1]) + float(r[3])) / 2.0
	)


func opening(id: String) -> Dictionary:
	return _by_id(openings, id)


func entry(id: String) -> Dictionary:
	return _by_id(entries, id)


func opening_center(data: Dictionary) -> Vector3:
	var y := base_y(int(data["level"]))
	if data["axis"] == "x":
		return Vector3(float(data["center"]), y, float(data["at"]))
	return Vector3(float(data["at"]), y, float(data["center"]))


## Every solid wall box as {center, size, soft}. Bullets pass soft (interior) ones.
func wall_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var height := float(raw["wall_height"])
	for wall: Dictionary in raw["walls"]:
		var spans: Array = []
		for data: Dictionary in openings:
			if (
				data["level"] == wall["level"]
				and data["axis"] == wall["axis"]
				and is_equal_approx(float(data["at"]), float(wall["at"]))
				and float(data["center"]) > float(wall["from"])
				and float(data["center"]) < float(wall["to"])
			):
				spans.append(data)
		spans.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				return float(a["center"]) < float(b["center"])
		)
		var from := float(wall["from"])
		for data: Dictionary in spans:
			var left := float(data["center"]) - float(data["width"]) / 2.0
			var right := left + float(data["width"])
			_piece(out, wall, from, left, 0.0, height + 0.3)
			_piece(out, wall, left, right, 0.0, float(data["sill"]))
			_piece(out, wall, left, right, float(data["top"]), height + 0.3)
			from = right
		_piece(out, wall, from, float(wall["to"]), 0.0, height + 0.3)
	return out


## Lamp light reaching a point, 0 (dark) to 1 (well lit), ignoring walls between rooms on a level.
func lamp_level(pos: Vector3) -> float:
	var level := 0.0
	for lamp: Dictionary in raw["lights"]:
		var at := vec(lamp["pos"])
		if level_of(at.y) != level_of(pos.y):
			continue
		var reach := float(lamp["range"])
		var fall := clampf(1.0 - at.distance_to(pos) / reach, 0.0, 1.0)
		level = maxf(level, fall * float(lamp["energy"]))
	return clampf(level, 0.0, 1.0)


func _piece(
	out: Array[Dictionary], wall: Dictionary, a: float, b: float, y0: float, y1: float
) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	var exterior := bool(wall["ext"])
	var thick := float(raw["ext_thickness"] if exterior else raw["int_thickness"])
	var y := base_y(int(wall["level"])) + (y0 + y1) / 2.0
	var along: bool = wall["axis"] == "x"
	var mid := (a + b) / 2.0
	var at := float(wall["at"])
	(
		out
		. append(
			{
				"center": Vector3(mid, y, at) if along else Vector3(at, y, mid),
				"size": Vector3(b - a, y1 - y0, thick) if along else Vector3(thick, y1 - y0, b - a),
				"soft": not exterior,
			}
		)
	)


func _by_id(list: Array, id: String) -> Dictionary:
	for item: Dictionary in list:
		if item["id"] == id:
			return item
	return {}
