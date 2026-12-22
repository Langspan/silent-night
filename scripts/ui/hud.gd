## The in-mission display. Quiet until something matters, then impossible to miss. Colour carries
## meaning: off-white informs, amber warns, red is danger, green confirms.
class_name Hud
extends Control

const FADE := 5.0
const SMALL_WINDOW := 760.0
const EDGE := 36.0

var mission: Mission
var text_scale := 1.0
var _objective: Label
var _note: Label
var _deadline: Label
var _ammo: Label
var _gear: Label
var _squad: SquadPanel
var _prompt: Label
var _progress: ProgressBar
var _captions: Captions
var _order: Label
var _callout: Label
var _callout_left := 0.0
var _dark_time := 0.0
var _goggle_tips := 2
var _combat: Array[Control] = []


func _init(running: Mission, chosen_scale: float = 0.0) -> void:
	mission = running
	text_scale = chosen_scale


## Small windows get larger text, because the whole screen is shrunk to fit them.
static func scale_for(window_height: float) -> float:
	return 1.3 if window_height < SMALL_WINDOW else 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text_scale <= 0.0:
		text_scale = scale_for(get_window().size.y)
	_build_tracker()
	_build_status()
	_build_middle()
	_captions.spoken.connect(mission.battle.comms.voice)
	mission.battle.subtitle.connect(_captions.say)
	mission.notice.connect(_on_notice)
	mission.player.tools.prompt_changed.connect(_on_prompt)


func _build_tracker() -> void:
	var stack := UiKit.column(6)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stack)
	stack.position = Vector2(EDGE, EDGE)
	_objective = _text(stack, 30, 600)
	_deadline = _text(stack, 30, 700)
	_note = _text(stack, 25, 500)


func _build_status() -> void:
	_squad = SquadPanel.new(mission, text_scale)
	_pin(_squad, PRESET_BOTTOM_LEFT)
	var plate := UiKit.plate()
	_pin(plate, PRESET_BOTTOM_RIGHT)
	var rows := UiKit.column(0)
	plate.add_child(rows)
	_ammo = _label(44, 700)
	_gear = _label(24, 500)
	for side: Label in [_ammo, _gear]:
		side.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rows.add_child(side)
	_combat = [_squad, plate]


## Sits a panel in a bottom corner at exactly the size of its contents.
func _pin(panel: Control, corner: LayoutPreset) -> void:
	add_child(panel)
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	panel.grow_horizontal = (
		GROW_DIRECTION_END if corner == PRESET_BOTTOM_LEFT else GROW_DIRECTION_BEGIN
	)
	panel.set_anchors_and_offsets_preset(corner, PRESET_MODE_MINSIZE, int(EDGE))


func _build_middle() -> void:
	_callout = _band(0.17, 34, 700)
	_prompt = _band(0.62, 27, 600)
	_order = _band(0.90, 26, 600)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.custom_minimum_size = Vector2(280, 6) * text_scale
	for state: String in ["background", "fill"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.6) if state == "background" else UiKit.INK
		_progress.add_theme_stylebox_override(state, box)
	add_child(_progress)
	_captions = Captions.new(text_scale)
	add_child(_captions)


func _process(delta: float) -> void:
	var state := mission.battle.state
	_fill(
		_objective, state.objective(), "green" if state.phase == MissionState.Phase.WON else "white"
	)
	_objective.get_parent_control().get_parent_control().visible = (
		not mission.player.at_ease or not mission.player.frozen
	)
	var left := mission.deadline_left()
	var tone := "red" if left < Mission.TRACE_WARNING else "amber"
	_fill(
		_deadline, "" if left < 0.0 else "Time to free Santa  %s" % MissionState.clock(left), tone
	)
	var note := mission.escort_note()
	_fill(_note, note, "green" if note == "Santa following" else "amber")
	_update_weapon()
	_update_order()
	_update_goggle_tip(delta)
	if mission.player.insertion.active:
		_on_prompt(mission.player.insertion.prompt, 0.0)
	_callout_left -= delta
	_fade(_callout, _callout_left > 0.0, delta)
	var done := state.is_over()
	for part: Control in _combat:
		_fade(part, not done, delta * 0.4)
	var row := _prompt.get_parent_control().get_parent_control()
	var center := 0.25 if _progress.visible and mission.player.tools.focus is Hostage else 0.5
	if mission.player.tools.hold.held != null:
		center = .72
	row.anchor_left = maxf(0., center * 2. - 1.)
	row.anchor_right = minf(1., center * 2.0)
	_progress.position = Vector2(
		size.x * center - _progress.size.x * 0.5, row.position.y + row.size.y + 4.0
	)


func _update_weapon() -> void:
	var player := mission.player
	var hands := player.hands
	_ammo.text = "%d" % hands.rounds
	var tone := "white"
	if hands.reloading > 0.0 or hands.rounds <= 8:
		tone = "red" if hands.rounds == 0 else "amber"
	_ammo.add_theme_color_override("font_color", UiKit.TONES[tone])
	_gear.text = (
		"%s   %d mags\n%d flash   %d charges"
		% [
			"Auto" if hands.automatic else "Semi",
			hands.magazines,
			player.tools.flashbangs,
			player.tools.charges
		]
	)
	var toy := player.tools.drummer
	var moving := toy != null and not toy.playing
	var words := "Ring now" if moving else "Drummer ×%d" % player.tools.toys
	if (
		not player.insertion.active
		and (moving or player.tools.toys > 0)
		and player.tools.hold.held == null
		and not player.tools.is_working()
	):
		_gear.text += "\n" + Controls.hint("toy", words)


## The go order is offered only while it would do something.
func _update_order() -> void:
	var words := ""
	if not mission.battle.state.is_over():
		if not mission.player.tools.armed.is_empty():
			words = Controls.hint("go_code", "Blow the charge")
			if mission.bravo_waiting():
				words = Controls.hint("go_code", "Blow the charge and send Bravo in")
		elif mission.bravo_waiting():
			words = "Bravo ready   " + Controls.hint("go_code", "Send them in")
	_fill(_order, words, "white")


## Offers the goggles only to someone who has been standing in the dark without them.
func _update_goggle_tip(delta: float) -> void:
	var player := mission.player
	if player.tools.night_vision or player.insertion.active or _goggle_tips <= 0:
		_dark_time = 0.0
		return
	var dark := mission.battle.light_at(player.eye()) < 0.12
	_dark_time = _dark_time + delta if dark and _indoors() else 0.0
	if _dark_time > 2.5 and _callout_left < -1.0:
		_goggle_tips -= 1
		_dark_time = -30.0
		_on_notice(Controls.hint("night_vision", "Night vision"), "white")


func _indoors() -> bool:
	return mission.battle.plan.room_at(mission.player.global_position) != ""


func _on_notice(text: String, tone: String) -> void:
	_fill(_callout, text, tone)
	_callout.get_parent_control().modulate.a = 1.0
	_callout_left = 3.0 if tone in ["red", "gold"] else 2.2


func _on_prompt(text: String, progress: float) -> void:
	_fill(_prompt, text, "white")
	_progress.visible = progress > 0.0
	_progress.value = progress


## Fills a plated label, and hides the plate when there is nothing to say.
func _fill(label: Label, text: String, tone: String) -> void:
	label.get_parent_control().visible = text != ""
	if label.text != text:
		label.text = text
	label.add_theme_color_override("font_color", UiKit.TONES[tone])


func _fade(node: Control, shown: bool, delta: float) -> void:
	var target := node.get_parent_control() if node is Label else node
	target.modulate.a = move_toward(target.modulate.a, 1.0 if shown else 0.0, delta * FADE)


func _label(points: float, weight: int) -> Label:
	return UiKit.label("", roundi(points * text_scale), UiKit.INK, weight)


func _text(parent: Control, points: float, weight: int) -> Label:
	var plate := UiKit.plate()
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(plate)
	var label := _label(points, weight)
	plate.add_child(label)
	return label


func _band(height: float, points: float, weight: int) -> Label:
	var row := CenterContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.anchor_right = 1.0
	row.anchor_top = height
	row.anchor_bottom = height
	return _text(row, points, weight)
