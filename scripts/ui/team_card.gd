## One team's order: who they are, where they go in and what that costs them.
class_name TeamCard
extends Button

const TITLE := 24
const BODY := 21

var compact := false
var _tone := Color.WHITE
var _team := 0
var _active := false
var _state: Label
var _way: Label
var _traits: Label
var _note: Label


func _init(who: String, tone: Color, team: int) -> void:
	_tone = tone
	_team = team
	name = "Team%d" % team
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	pad.add_theme_constant_override("margin_left", 60)
	add_child(pad)
	var rows := UiKit.column(3)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(rows)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := UiKit.label(who, TITLE, UiKit.INK, 600)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state = UiKit.label("", BODY, UiKit.INK, 500)
	top.add_child(title)
	top.add_child(_state)
	rows.add_child(top)
	_way = UiKit.label("", TITLE, UiKit.INK, 700)
	_traits = UiKit.label("", BODY, UiKit.INK, 600)
	_note = UiKit.paragraph("", BODY, Color(UiKit.INK, 0.86))
	for line: Label in [_way, _traits, _note]:
		rows.add_child(line)
	pad.minimum_size_changed.connect(
		func() -> void: custom_minimum_size.y = pad.get_combined_minimum_size().y
	)


func show_order(entry: Dictionary, active: bool) -> void:
	_active = active
	_state.text = "First in" if _team == 0 else "On go / alarm"
	_state.add_theme_color_override("font_color", UiKit.INK if active else UiKit.DIM)
	_way.text = entry["name"]
	var floor_name := "Ground" if int(entry["level"]) == 0 else "Upper"
	var traits := (entry["traits"] as Array).duplicate()
	traits.erase(floor_name + " floor")
	_traits.text = floor_name + "   /   " + ", ".join(traits)
	_note.text = entry["note"]
	if _team == 1:
		match str(entry["kind"]):
			"door":
				_note.text = "Bravo blows the door on entry. Expect an immediate alarm."
			"rope", "window":
				_note.text = "Bravo breaks the glass and throws a flashbang. Keep clear."
			"chimney":
				_note.text = "Bravo descends in single file. Leave the hearth clear."
	_note.visible = not compact
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.09 if active else (0.06 if state == "hover" else 0.025))
		box.set_border_width_all(2 if active or state == "focus" else 1)
		box.border_color = _tone if active else Color(1, 1, 1, 0.25)
		box.set_corner_radius_all(3)
		add_theme_stylebox_override(state, box)
	queue_redraw()


func _draw() -> void:
	PlanView.draw_badge(self, Vector2(31, 34), _team, 16.0)
