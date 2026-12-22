## The planning board: both teams' orders side by side, the house plan, and the go order.
class_name Planning
extends Control

signal launched(alpha: String, bravo: String)

const BRIEF := (
	"ARREST WARRANT    /    1224\nKlaus, Nicholas. Breaking and entering. "
	+ "Two billion counts. Seize the sleigh. Milk and cookies do not constitute consent."
	+ "\nSigned by the Burgermeister\n\n"
	+ "Alder, send the drummer past a guard and ring it. Slip by or grab him "
	+ "from behind [%s]. Hold [%s] to cuff."
)
const SUMMARY := (
	"MAYOR’S LODGE    /    24 DEC    /    02:00\nThe Burgermeister arrested Santa."
	+ "\nFour elves. Eight guns. Bring him home."
)
const WHO: Array[String] = ["Alpha: you and Juniper", "Bravo: Birch and Hale"]

var view: PlanView
var plan: FloorPlan
var _team := 0
var _cards: Array[TeamCard] = []
var _brief: Label
var _more: Button
var _order: Label


func _init(floor_plan: FloorPlan) -> void:
	plan = floor_plan


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.014, 0.02, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 40)
	add_child(frame)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	frame.add_child(columns)
	columns.add_child(_orders_column())
	var board := UiKit.panel(12)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view = PlanView.new(plan)
	view.alpha = "chimney"
	view.bravo = "guest_window"
	view.chosen.connect(_on_chosen)
	board.add_child(view)
	columns.add_child(board)
	_select_team(0)


func _orders_column() -> Control:
	var side := UiKit.panel(26)
	side.custom_minimum_size.x = 540
	var rows := UiKit.column(14)
	side.add_child(rows)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 13)
	var patch := AtlasTexture.new()
	patch.atlas = preload("res://assets/textures/unit.png")
	patch.region = Rect2(0, 0, 512, 512)
	var badge := TextureRect.new()
	badge.texture = patch
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(58, 58)
	title.add_child(badge)
	title.add_child(UiKit.label("Silent Night", 46, UiKit.INK, 700))
	rows.add_child(title)
	_brief = UiKit.paragraph(SUMMARY, 22)
	rows.add_child(_brief)
	_more = UiKit.button("Read the arrest warrant")
	_more.pressed.connect(_toggle_brief)
	rows.add_child(_more)
	for i: int in 2:
		var card := TeamCard.new(WHO[i], PlanView.TEAM_TONES[i], i)
		card.pressed.connect(_select_team.bind(i))
		rows.add_child(card)
		_cards.append(card)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(gap)
	_order = UiKit.paragraph("", 22)
	rows.add_child(_order)
	var go := UiKit.button("Go in", true)
	go.name = "GoIn"
	go.pressed.connect(func() -> void: launched.emit(view.alpha, view.bravo))
	rows.add_child(go)
	return side


func _toggle_brief() -> void:
	var opening := _brief.text == SUMMARY
	_brief.text = (
		BRIEF % [Controls.key_name("grab"), Controls.key_name("use")] if opening else SUMMARY
	)
	_more.text = "Close the briefing" if opening else "Read the arrest warrant"
	for card: TeamCard in _cards:
		card.compact = opening
	_refresh()


func _select_team(index: int) -> void:
	_team = index
	_refresh()


## Picking the other team's way in swaps the two, so they never share one.
func _on_chosen(id: String) -> void:
	var old := view.alpha if _team == 0 else view.bravo
	if _team == 0:
		view.bravo = old if id == view.bravo else view.bravo
		view.alpha = id
	else:
		view.alpha = old if id == view.alpha else view.alpha
		view.bravo = id
	_refresh()


func _refresh() -> void:
	view.active = _team
	view.queue_redraw()
	var ways: Array[String] = [view.alpha, view.bravo]
	for i: int in 2:
		_cards[i].show_order(plan.entry(ways[i]), i == _team)
	_order.text = (
		(
			"Go order   /   Alpha moves first. Bravo waits at %s. "
			+ "Press %s to send them in. An alarm sends them automatically."
		)
		% [_place(plan.entry(view.bravo)), Controls.key_name("go_code")]
	)


func _place(entry: Dictionary) -> String:
	var words := str(entry["name"]).to_lower()
	return "the " + words.trim_suffix(", by rope") + (" rope" if words.ends_with("rope") else "")
