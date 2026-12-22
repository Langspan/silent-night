## What happened, in plain numbers, and a way back to the board.
class_name Debrief
extends Control

signal closed

var state: MissionState
var best_time := 0.0


func _init(result: MissionState, record: float) -> void:
	state = result
	best_time = record


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.012, 0.018, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var card := UiKit.panel(44)
	card.custom_minimum_size.x = 640
	middle.add_child(card)
	var rows := UiKit.column(14)
	card.add_child(rows)
	var won := state.phase == MissionState.Phase.WON
	rows.add_child(UiKit.label("Santa is out" if won else "Mission failed", 44, UiKit.INK, 700))
	rows.add_child(UiKit.paragraph(state.verdict(), 20, UiKit.INK))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 8)
	rows.add_child(grid)
	_line(grid, "Mission time", MissionState.clock(state.elapsed))
	if best_time > 0.0:
		_line(grid, "Best time", MissionState.clock(best_time))
	_line(grid, "Captors stopped", "%d of %d" % [state.captors_down, state.captors_total])
	_line(grid, "Captors arrested", str(state.captors_arrested))
	if state.diversions > 0:
		_line(grid, "Drummer diversions", str(state.diversions))
	if state.grabs > 0:
		_line(grid, "Guards grabbed", str(state.grabs))
	_line(grid, "Elves lost", str(state.elves_down))
	_line(grid, "Rounds fired", str(state.shots_fired))
	_line(grid, "Alarm raised", "Yes" if state.alarm else "No")
	var again := UiKit.button("Back to the board", true)
	again.name = "Again"
	again.pressed.connect(func() -> void: closed.emit())
	rows.add_child(again)


func _line(grid: GridContainer, title: String, value: String) -> void:
	var left := UiKit.label(title, 18, UiKit.DIM)
	left.custom_minimum_size.x = 280
	grid.add_child(left)
	grid.add_child(UiKit.label(value, 18, UiKit.INK, 600))
