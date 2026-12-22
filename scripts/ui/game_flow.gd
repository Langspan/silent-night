## The whole game in order: planning board, mission, debrief, and back again.
class_name GameFlow
extends Node3D

enum Screen { PLANNING, MISSION, DEBRIEF }

var screen := Screen.PLANNING
var tuning := Tuning.new()
var plan: FloorPlan
var house: House
var mission: Mission
var save: SaveData
var mission_seed := 0
var _ui: CanvasLayer
var _panel: Control
var _pause: PauseMenu
var _debug: DebugMenu
var _view: Camera3D
var _drift := 0.0


func _ready() -> void:
	Controls.install()
	save = SaveStore.load_data()
	if save.mouse_sensitivity > 0.0:
		tuning.mouse_sensitivity = save.mouse_sensitivity
	plan = FloorPlan.load_plan()
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	_view = Camera3D.new()
	_view.fov = 48.0
	add_child(_view)
	get_viewport().size_changed.connect(_fit_resolution)
	_fit_resolution()
	_rebuild_house()
	open_planning()


func open_planning() -> void:
	screen = Screen.PLANNING
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_view.make_current()
	var board := Planning.new(plan)
	board.launched.connect(launch)
	_show(board)


func launch(alpha: String, bravo: String) -> void:
	screen = Screen.MISSION
	mission = Mission.new()
	add_child(mission)
	mission.start(house, tuning, alpha, bravo, mission_seed if mission_seed > 0 else randi())
	mission.finished.connect(_on_finished)
	_show(Hud.new(mission, save.text_scale))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if screen == Screen.MISSION:
		return
	_drift += delta * 0.04
	_view.position = Vector3(7.3 + sin(_drift) * 1.4, 2.6, 23.9)
	_view.look_at(Vector3(7.3, 4.1, 7.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug"):
		_toggle_debug()
	elif event.is_action_pressed("menu") and screen == Screen.MISSION and _pause == null:
		_open_pause()


## WHY: a Retina screen has four times the pixels; drawing about 1250 lines and upscaling keeps
## the frame rate high with no visible loss.
func _fit_resolution() -> void:
	var view := get_viewport()
	var tall := float(get_window().size.y)
	if tall <= 1300.0:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = 1.0
		return
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	view.scaling_3d_scale = clampf(1250.0 / tall, 0.5, 1.0)


func _open_pause() -> void:
	_pause = PauseMenu.new(tuning, save.text_scale)
	_pause.text_scale_changed.connect(_on_text_scale)
	_pause.resumed.connect(_close_pause)
	_pause.abandoned.connect(_abandon)
	_ui.add_child(_pause)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_text_scale(value: float) -> void:
	save.text_scale = value
	_show(Hud.new(mission, value))


func _close_pause() -> void:
	get_tree().paused = false
	if _pause != null:
		_pause.queue_free()
		_pause = null
	save.mouse_sensitivity = tuning.mouse_sensitivity
	SaveStore.save_data(save)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _abandon() -> void:
	_close_pause()
	_clear_mission()
	open_planning()


func _toggle_debug() -> void:
	if _debug != null:
		_debug.queue_free()
		_debug = null
		if screen == Screen.MISSION:
			mission.player.menu_open = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	_debug = DebugMenu.new(tuning)
	_ui.add_child(_debug)
	if mission != null:
		mission.player.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_finished(state: MissionState) -> void:
	if state.phase == MissionState.Phase.WON:
		save.missions_won += 1
		if save.best_time <= 0.0 or state.elapsed < save.best_time:
			save.best_time = state.elapsed
		SaveStore.save_data(save)
	screen = Screen.DEBRIEF
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var card := Debrief.new(state, save.best_time)
	card.closed.connect(open_planning)
	_clear_mission()
	_view.make_current()
	_show(card)


func _clear_mission() -> void:
	mission.queue_free()
	mission = null
	_rebuild_house()


## WHY: doors, glass and lamps are left broken by a mission, so every mission gets a new house.
func _rebuild_house() -> void:
	if house != null:
		house.queue_free()
	house = House.new()
	add_child(house)
	house.build(plan)


func _show(panel: Control) -> void:
	if _panel != null:
		_panel.queue_free()
	_panel = panel
	_ui.add_child(panel)
	_ui.move_child(panel, 0)
