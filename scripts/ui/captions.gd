## One line for whoever is talking. A line that could get someone killed is never cut off by
## chatter: it stays until it has been read, and routine lines that arrive meanwhile are skipped.
class_name Captions
extends Control

signal spoken(speaker: String, line: String)

var _text: RichTextLabel
var _plate: PanelContainer
var _left := 0.0
var _weight := Battle.Weight.CHATTER
var _waiting: Array[Array] = []


func _init(text_scale: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = UiKit.plate(Vector2(18, 9))
	add_child(_plate)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_override("normal_font", UiKit.font(500))
	_text.add_theme_font_override("bold_font", UiKit.font(700))
	for part: String in ["normal_font_size", "bold_font_size"]:
		_text.add_theme_font_size_override(part, roundi(27 * text_scale))
	_plate.add_child(_text)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.modulate.a = 0.0


func say(speaker: String, line: String, weight: Battle.Weight) -> void:
	if weight == Battle.Weight.CHATTER and _left > 0.4:
		return
	if weight >= Battle.Weight.ORDER:
		# WHY: Only the latest routine call is still current after an urgent line.
		while not _waiting.is_empty() and _waiting.back()[2] == Battle.Weight.ORDER:
			_waiting.pop_back()
	if _left > 0.4 and _weight == Battle.Weight.CRITICAL:
		_waiting.append([speaker, line, weight])
		return
	_show(speaker, line, weight)


func current() -> String:
	return _text.get_parsed_text() if _left > 0.0 else ""


func _show(speaker: String, line: String, weight: Battle.Weight) -> void:
	spoken.emit(speaker, line)
	_weight = weight
	_left = 1.6 + line.length() * 0.05
	var tone: Color = UiKit.TONES["amber" if weight == Battle.Weight.CRITICAL else "white"]
	_text.text = "[color=#%s][b]%s[/b][/color]  %s" % [tone.to_html(false), speaker, line]
	_plate.reset_size()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.4 and not _waiting.is_empty():
		var next: Array = _waiting.pop_front()
		_show(next[0], next[1], next[2])
	var goal := 1.0 if _left > 0.0 else 0.0
	_plate.modulate.a = move_toward(_plate.modulate.a, goal, delta * 6.0)
	_plate.position = Vector2((size.x - _plate.size.x) / 2.0, size.y * 0.80)
