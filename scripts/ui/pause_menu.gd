## Pause: controls list, mouse speed and a way out.
class_name PauseMenu
extends Control

signal resumed
signal abandoned
signal text_scale_changed(value: float)

const CONTROLS := [
	["Move", ["forward", "left", "back", "right"]],
	["Hurry, crouch", ["hurry", "crouch"]],
	["Lean", ["lean_left", "lean_right"]],
	["Fire, aim", ["fire", "aim"]],
	["Reload, fire mode", ["reload", "fire_mode"]],
	["Use, pick, pry, cuff, free", ["use"]],
	["Kick or smash", ["kick"]],
	["Gift wrap (breach)", ["charge"]],
	["Send drummer, tap again to ring", ["toy"]],
	["Grab from behind or release", ["grab"]],
	["Go order", ["go_code"]],
	["Flash ornament", ["flash"]],
	["Night vision, light", ["night_vision", "light"]],
	["Juniper hold or follow", ["hold"]],
	["Juniper breach this door", ["order"]],
]

var tuning: Tuning
var text_scale := 1.0


func _init(settings: Tuning, scale_now: float = 0.0) -> void:
	tuning = settings
	text_scale = scale_now if scale_now > 0.0 else 1.0
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var card := UiKit.panel(36)
	card.custom_minimum_size.x = 560
	middle.add_child(card)
	var rows := UiKit.column(12)
	card.add_child(rows)
	rows.add_child(UiKit.label("Paused", 34, UiKit.INK, 700))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	for pair: Array in CONTROLS:
		var left := UiKit.label(str(pair[0]), 16, UiKit.DIM)
		left.custom_minimum_size.x = 260
		grid.add_child(left)
		grid.add_child(UiKit.label(_keys(pair[1]), 16))
	rows.add_child(grid)
	rows.add_child(
		UiKit.slider(
			"Mouse speed",
			0.4,
			4.0,
			tuning.mouse_sensitivity * 1000.0,
			func(v: float) -> void: tuning.mouse_sensitivity = v / 1000.0
		)
	)
	rows.add_child(
		UiKit.slider(
			"Field of view",
			55.0,
			95.0,
			tuning.field_of_view,
			func(v: float) -> void: tuning.field_of_view = v
		)
	)
	rows.add_child(
		UiKit.slider(
			"Text size", 0.8, 1.6, text_scale, func(v: float) -> void: text_scale_changed.emit(v)
		)
	)
	var motion := UiKit.button("")
	var refresh := func() -> void:
		motion.text = "Reduced motion   " + ("On" if tuning.reduce_motion else "Off")
	refresh.call()
	motion.pressed.connect(
		func() -> void:
			tuning.reduce_motion = not tuning.reduce_motion
			refresh.call()
	)
	rows.add_child(motion)
	var back := UiKit.button("Resume", true)
	back.pressed.connect(func() -> void: resumed.emit())
	rows.add_child(back)
	var leave := UiKit.button("Abandon mission")
	leave.pressed.connect(func() -> void: abandoned.emit())
	rows.add_child(leave)


func _keys(actions: Array) -> String:
	var names := PackedStringArray()
	for action: String in actions:
		names.append(Controls.key_name(action))
	return ", ".join(names)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		resumed.emit()
