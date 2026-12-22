## Draws both floors of the house as an architect's plan with clickable ways in.
class_name PlanView
extends Control

signal chosen(entry_id: String)

const MARGIN := 46.0
const GAP := 34.0
## Alpha is always a red disc and Bravo a green square, on the cards and on the plan.
const TEAM_TONES: Array[Color] = [Color(0.80, 0.16, 0.15), Color(0.27, 0.55, 0.37)]
const LEGEND := 20
const LEGEND_WORDS: Array[String] = ["Alpha", "Bravo", "Open way in", "Window"]

var plan: FloorPlan
var alpha := ""
var bravo := ""
var hovered := ""
var active := 0
var _scale := 30.0
var _top := MARGIN


func _init(floor_plan: FloorPlan) -> void:
	plan = floor_plan
	mouse_filter = Control.MOUSE_FILTER_STOP


## A team's marker. The shape and the letter say who it is, not only the colour.
static func draw_badge(on: CanvasItem, at: Vector2, team: int, radius: float) -> void:
	if team == 0:
		on.draw_circle(at, radius, TEAM_TONES[0], true, -1.0, true)
	else:
		var half := Vector2(radius, radius) * 0.9
		on.draw_rect(Rect2(at - half, half * 2.0), TEAM_TONES[1])
	var face := UiKit.font(700)
	var points := roundi(radius * 1.35)
	var letter := "AB"[team]
	var wide := face.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var spot := at + Vector2(-wide / 2.0, radius * 0.48)
	on.draw_string(face, spot, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, points, UiKit.INK)


func marker(id: String) -> Vector2:
	var data := plan.entry(id)
	var level := int(data["level"])
	var out := FloorPlan.vec(data["out"])
	var x := clampf(out.x, -0.9, 14.9)
	var z := clampf(out.z, -0.95, 10.95)
	return _to_screen(level, x, z)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		hovered = _nearest((event as InputEventMouse).position)
		queue_redraw()
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT and hovered != "":
			chosen.emit(hovered)


func _nearest(at: Vector2) -> String:
	for data: Dictionary in plan.entries:
		if marker(data["id"]).distance_to(at) < 26.0:
			return data["id"]
	return ""


func _to_screen(level: int, x: float, z: float) -> Vector2:
	var origin := Vector2(MARGIN + level * (14.0 * _scale + MARGIN + GAP), _top)
	return origin + Vector2(x, z) * _scale


func _draw() -> void:
	_scale = minf((size.x - MARGIN * 3.0 - GAP) / 28.0, (size.y - MARGIN * 2.0 - 34.0) / 10.0)
	_top = maxf(120.0, (size.y - 10.0 * _scale) * 0.37)
	_draw_manifest()
	_draw_estate()
	var face := UiKit.font(600)
	for level: int in 2:
		var title := _to_screen(level, 0, 0) - Vector2(0, 85)
		draw_string(
			face,
			title,
			["01    Ground floor     /     0 m", "02    Upper floor     /     +3 m"][level],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			20,
			UiKit.INK
		)
		draw_rect(Rect2(_to_screen(level, 0, 0), Vector2(14, 10) * _scale), Color(1, 1, 1, 0.035))
	for team: int in 2:
		_draw_landing(team)
	for prop: Dictionary in plan.raw["props"]:
		if bool(prop["solid"]):
			_draw_prop(prop)
	for wall: Dictionary in plan.wall_boxes():
		_draw_wall(wall)
	for data: Dictionary in plan.openings:
		if data["kind"] in ["window", "door"]:
			_draw_opening(data)
	_draw_stairs()
	for data: Dictionary in plan.rooms:
		var middle := plan.room_center(data["id"])
		var text := str(data["name"])
		var width := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var at := _to_screen(int(data["level"]), middle.x, middle.z) - Vector2(width / 2.0, -4)
		draw_string(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.85))
	for data: Dictionary in plan.entries:
		_draw_marker(data)
	_draw_legend()


func _draw_prop(prop: Dictionary) -> void:
	var at := _to_screen(int(prop["level"]), float(prop["x"]), float(prop["z"]))
	var box: Array = prop["size"]
	draw_set_transform(at, -deg_to_rad(float(prop["rot"])))
	var extent := Vector2(float(box[0]), float(box[2])) * _scale
	draw_rect(Rect2(-extent / 2.0, extent), Color(1, 1, 1, 0.10), false, 1.0)
	draw_set_transform(Vector2.ZERO)


func _draw_wall(wall: Dictionary) -> void:
	var center: Vector3 = wall["center"]
	var extent: Vector3 = wall["size"]
	# WHY: lintels and sills are left out so gaps in the wall read as doors and windows.
	if extent.y < 2.4:
		return
	var level := 1 if center.y > 3.0 else 0
	var corner := _to_screen(level, center.x - extent.x / 2.0, center.z - extent.z / 2.0)
	draw_rect(Rect2(corner, Vector2(extent.x, extent.z) * _scale), Color(0.86, 0.86, 0.83, 0.92))


func _draw_opening(data: Dictionary) -> void:
	var half := float(data["width"]) / 2.0
	var along := Vector2(1, 0) if data["axis"] == "x" else Vector2(0, 1)
	var at := Vector2(float(data["center"]), float(data["at"]))
	if data["axis"] == "z":
		at = Vector2(float(data["at"]), float(data["center"]))
	var level := int(data["level"])
	var a := _to_screen(level, at.x - along.x * half, at.y - along.y * half)
	var b := _to_screen(level, at.x + along.x * half, at.y + along.y * half)
	if data["kind"] == "window":
		draw_line(a, b, Color(0.55, 0.78, 0.95, 0.9), 2.5)
		return
	var side := along.orthogonal() * half * 2.0 * _scale * float(data["swing"])
	draw_line(a, a + side, Color(1, 1, 1, 0.45), 1.5)


func _draw_stairs() -> void:
	var st: Dictionary = plan.raw["stairs"]
	for level: int in 2:
		var x := (float(st["x0"]) + float(st["x1"])) * 0.5
		var tip := _to_screen(level, x, float(st["z_top"]) + 0.48)
		var direction := 1.0 if level == 0 else -1.0
		if level == 1:
			tip = _to_screen(level, x, float(st["z_bottom"]) - 0.48)
		var tail := tip + Vector2(0, 34 * direction)
		draw_line(tail, tip, UiKit.INK, 2.5, true)
		for side: float in [-1.0, 1.0]:
			draw_line(tip, tip + Vector2(side * 7, 10 * direction), UiKit.INK, 2.5, true)
		for i: int in 16:
			var z := lerpf(float(st["z_bottom"]), float(st["z_top"]), i / 15.0)
			draw_line(
				_to_screen(level, float(st["x0"]), z),
				_to_screen(level, float(st["x1"]), z),
				Color(1, 1, 1, 0.22),
				1.0
			)


## Shades the room a team lands in and draws the way they get there.
func _draw_landing(team: int) -> void:
	var id := alpha if team == 0 else bravo
	var data := plan.entry(id)
	var strong := 1.0 if team == active else 0.55
	var tone := TEAM_TONES[team].lightened(0.25)
	var room := plan.room(data["room"])
	var rect: Array = room["rect"]
	var level := int(room["level"])
	var corner := _to_screen(level, float(rect[0]), float(rect[1]))
	var far := _to_screen(level, float(rect[2]), float(rect[3]))
	draw_rect(Rect2(corner, far - corner), Color(tone, 0.22 * strong))
	var inside := FloorPlan.vec(data["in"])
	var from := marker(id)
	var to := _to_screen(level, inside.x, inside.z)
	draw_line(from, to, Color(tone, strong), 3.0, true)
	var along := from.direction_to(to)
	var side := along.orthogonal() * 7.0
	var head := PackedVector2Array(
		[to + along * 6.0, to - along * 8.0 + side, to - along * 8.0 - side]
	)
	draw_colored_polygon(head, Color(tone, strong))


func _draw_marker(data: Dictionary) -> void:
	var id: String = data["id"]
	var at := marker(id)
	var team := [alpha, bravo].find(id)
	if id == hovered:
		draw_circle(at, 24.0, Color(1, 1, 1, 0.22), true, -1.0, true)
	if team < 0:
		draw_circle(at, 10.0, Color(0.05, 0.06, 0.07), true, -1.0, true)
		draw_arc(at, 10.0, 0.0, TAU, 32, UiKit.INK, 2.5, true)
	else:
		draw_badge(self, at, team, 17.0)
		if team == active:
			draw_arc(at, 23.0, 0.0, TAU, 40, UiKit.INK, 2.0, true)
	if id == hovered or team >= 0:
		_draw_label(at, str(data["name"]), id == hovered)


func _draw_label(at: Vector2, text: String, strong: bool) -> void:
	var face := UiKit.font(600)
	var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var below := at.y > _top + _scale * 5.0
	var spot := at + Vector2(-wide / 2.0, 50.0 if below else -34.0)
	spot.x = clampf(spot.x, 8.0, size.x - wide - 8.0)
	var plate := Rect2(spot - Vector2(7, 19), Vector2(wide + 14, 26))
	draw_rect(plate, Color(0.02, 0.024, 0.03, 0.92))
	if strong:
		draw_rect(plate, UiKit.INK, false, 1.5)
	draw_string(face, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.INK)


func _draw_legend() -> void:
	var face := UiKit.font(500)
	var at := Vector2(MARGIN, size.y - 22.0)
	for i: int in LEGEND_WORDS.size():
		if i < 2:
			draw_badge(self, at + Vector2(10, -7), i, 11.0)
		elif i == 2:
			draw_arc(at + Vector2(10, -7), 8.0, 0.0, TAU, 32, UiKit.INK, 2.5, true)
		else:
			draw_line(at + Vector2(0, -7), at + Vector2(22, -7), Color(0.55, 0.78, 0.95), 4.0)
		var words := LEGEND_WORDS[i]
		draw_string(
			face, at + Vector2(32, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, LEGEND, UiKit.INK
		)
		at.x += 70.0 + face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LEGEND).x


## Rotate the exit lane to fit below the two plans. Distances and cover come from
## the same geometry the escort navigates.
func _draw_estate() -> void:
	var top := _top + 10.0 * _scale + 114.0
	var height := size.y - top - 68.0
	if height < 105.0:
		return
	var face := UiKit.font(600)
	var lane := Vector2(size.x * 0.70, top + height * 0.5)
	var unit := minf(height / 23.0, size.x * 0.019)
	var exit := plan.opening_center(plan.opening("front_door"))
	var sleigh := FloorPlan.vec(plan.raw["extraction"]["pos"])
	var start := lane - Vector2((sleigh.z - exit.z) * unit * 0.5, 0)
	var end := Vector2(2.0 * lane.x - start.x, lane.y)
	draw_line(Vector2(MARGIN, top - 12), Vector2(size.x - MARGIN, top - 12), Color(UiKit.INK, 0.25))
	draw_string(
		face,
		Vector2(MARGIN, lane.y - 36),
		"EXTRACTION    /    SOUTH",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		20,
		UiKit.GREEN
	)
	draw_string(
		face,
		Vector2(MARGIN, lane.y + 3),
		"Take Santa through the lit gate.",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		26,
		UiKit.INK
	)
	draw_string(
		face,
		Vector2(MARGIN, lane.y + 37),
		"Stay with him until he boards.",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		22,
		UiKit.DIM
	)
	for feature: Dictionary in plan.raw["estate"]:
		var at := FloorPlan.vec(feature["at"]) - exit
		var span := FloorPlan.vec(feature["size"])
		var extent := Vector2(span.z, span.x) * unit
		var center := start + Vector2(at.z, -at.x) * unit
		var box := Rect2(center - extent * 0.5, extent)
		draw_rect(box, Color(UiKit.INK, 0.10))
		draw_rect(box, Color(UiKit.INK, 0.65), false, 1.5)
		if feature["kind"] in ["glass", "coach"]:
			var title := "Glasshouse" if feature["kind"] == "glass" else "Carriage house"
			var width := face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(
				face,
				Vector2(box.position.x - width - 14, center.y + 6),
				title,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				18,
				UiKit.DIM
			)
	draw_dashed_line(start, end, UiKit.GREEN, 3.0, 7.0)
	draw_circle(start, 5.0, UiKit.INK)
	draw_arc(end, 11.0, 0, TAU, 30, UiKit.GREEN, 2.5, true)
	draw_circle(end, 4.0, UiKit.GREEN)
	draw_string(
		face, start + Vector2(-126, 7), "Front door", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.INK
	)
	draw_string(
		face, end + Vector2(25, 7), "Sleigh", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.GREEN
	)


## A dispatch slip attached to the two plans. Keep it clear of the upper windows.
func _draw_manifest() -> void:
	if _top < 180 or size.x < 1130:
		return
	var gold := Color("f0ca84")
	var cream := Color("fff1d6")
	var red := Color("d34739")
	var green := Color("5dac8a")
	var left := MARGIN
	var width := size.x - 2 * left
	draw_rect(Rect2(left, 16, width, 91), Color("1a2d2c"))
	for i: int in int((width - 10) / 22):
		var x := left + 5 + 22 * i
		draw_line(Vector2(x, 22), Vector2(x + 8, 16), [red, cream, green, cream][i % 4], 5, true)
	var face := UiKit.font(700)
	draw_string(face, Vector2(left + 18, 58), "NORTH POLE", 0, -1, 23, cream)
	draw_string(face, Vector2(left + 18, 85), "FIELD ISSUE    24 / 12", 0, -1, 16, gold)
	var stride := (width - 248.0) / 3.0
	var keys := ["toy", "charge", "flash"]
	var labels := ["Little Drummer", "Gift Wrap", "Bauble"]
	var notes := ["March  /  tap again to ring", "Arm  /  go code to breach", "Throw a flashbang"]
	for i: int in 3:
		var at := Vector2(left + 226.0 + stride * i, 65)
		draw_line(at + Vector2(-13, -26), at + Vector2(-13, 26), Color(cream, .28))
		_draw_issue(i, at + Vector2(19, 1), red, gold, cream)
		var key := Controls.key_name(keys[i])
		draw_string(face, at + Vector2(53, -6), "[%s]  %s" % [key, labels[i]], 0, -1, 22, cream)
		draw_string(UiKit.font(500), at + Vector2(53, 20), notes[i], 0, -1, 18, UiKit.GREEN)


func _draw_issue(i: int, at: Vector2, red: Color, gold: Color, cream: Color) -> void:
	draw_set_transform(at, -.12)
	if i == 0:
		draw_rect(Rect2(-12, -10, 24, 23), cream)
		draw_rect(Rect2(-14, -21, 28, 15), red)
		draw_rect(Rect2(-15, -9, 30, 4), gold)
		draw_circle(Vector2(0, -15), 3, gold)
		draw_rect(Rect2(-14, 9, 28, 10), red)
		draw_line(Vector2(0, 9), Vector2(0, 19), gold, 4)
		for side: int in [-1, 1]:
			draw_circle(Vector2(side * 5, 0), 2.2, Color("242326"))
	elif i == 1:
		draw_rect(Rect2(-18, -9, 36, 27), red)
		draw_rect(Rect2(-20, -12, 40, 6), cream)
		draw_rect(Rect2(-3, -12, 6, 30), gold)
		for side: int in [-1, 1]:
			draw_arc(Vector2(side * 6, -16), 6, 0, TAU, 20, gold, 3, true)
	else:
		draw_circle(Vector2(0, 3), 16, red)
		draw_rect(Rect2(-6, -16, 12, 6), gold)
		draw_arc(Vector2(0, -19), 4, 0, TAU, 15, gold, 2, true)
		draw_arc(Vector2(0, 3), 11, 3.5, 4.35, 16, cream, 3, true)
		draw_line(Vector2(-16, 4), Vector2(16, 4), gold, 4)
	draw_set_transform(Vector2.ZERO)
