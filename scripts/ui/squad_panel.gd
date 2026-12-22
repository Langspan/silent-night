## Who is with you and what they are doing. Fades back when all is well; a casualty stays lit.
class_name SquadPanel
extends PanelContainer

const ORDERS := {
	Elf.Order.HOLD: ["Holding", "white"],
	Elf.Order.WAIT_FOR_GO: ["Ready", "green"],
	Elf.Order.FOLLOW: ["With you", "white"],
}

var mission: Mission
var _rows: Dictionary[Elf, Array] = {}
var _scale := 1.0
var _quiet := 0.0
var _last := ""


func _init(running: Mission, text_scale: float) -> void:
	mission = running
	_scale = text_scale


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiKit.plate_style())
	var column := UiKit.column(2)
	add_child(column)
	for elf: Elf in mission.battle.elves:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", roundi(12 * _scale))
		var mark := StatusMark.new(16.0 * _scale)
		var who := UiKit.label(elf.call_sign, roundi(25 * _scale), UiKit.INK, 600)
		who.custom_minimum_size.x = 100 * _scale
		var what := UiKit.label("", roundi(25 * _scale), UiKit.INK, 500)
		for part: Control in [mark, who, what]:
			row.add_child(part)
		column.add_child(row)
		_rows[elf] = [mark, who, what, row]


func _process(delta: float) -> void:
	var all := ""
	for elf: Elf in _rows:
		var state := _state_of(elf)
		all += str(state[0])
		var tone: Color = UiKit.TONES[state[1]]
		(_rows[elf][0] as StatusMark).show_state(str(state[0]), tone)
		(_rows[elf][1] as Label).add_theme_color_override("font_color", _strong(state, tone))
		(_rows[elf][2] as Label).add_theme_color_override("font_color", tone)
		(_rows[elf][2] as Label).text = state[0]
	_quiet = 0.0 if all != _last else _quiet + delta
	_last = all
	var rest := 0.72 if _quiet > 4.0 else 1.0
	for elf: Elf in _rows:
		var row: Control = _rows[elf][3]
		row.modulate.a = move_toward(row.modulate.a, rest if elf.is_alive() else 1.0, delta * 2.0)


func _strong(state: Array, tone: Color) -> Color:
	return tone if state[1] == "red" else UiKit.INK


func _state_of(elf: Elf) -> Array:
	if not elf.is_alive():
		return ["Down", "red"]
	if elf.target != null:
		return ["Engaging", "amber"]
	if elf.health < 60.0:
		return ["Wounded", "amber"]
	if elf.covering:
		return ["Covering", "green"]
	return ORDERS.get(elf.order, ["Moving", "white"])


## A small shape as well as a colour, so the state reads without either one alone.
class StatusMark:
	extends Control

	var _state := ""
	var _tone := Color.WHITE

	func _init(extent: float) -> void:
		custom_minimum_size = Vector2(extent, extent)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func show_state(state: String, tone: Color) -> void:
		if state != _state:
			_state = state
			_tone = tone
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0
		match _state:
			"Down":
				draw_line(c - Vector2(r, r), c + Vector2(r, r), _tone, r * 0.5, true)
				draw_line(c + Vector2(-r, r), c + Vector2(r, -r), _tone, r * 0.5, true)
			"Engaging", "Wounded":
				var points := [c + Vector2(0, -r), c + Vector2(r, r), c + Vector2(-r, r)]
				draw_colored_polygon(PackedVector2Array(points), _tone)
			"Holding", "Ready":
				draw_rect(Rect2(c - Vector2(r, r) * 0.75, Vector2(r, r) * 1.5), _tone)
			_:
				draw_circle(c, r * 0.7, _tone)
