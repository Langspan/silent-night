## Fonts, colours and small builders shared by every screen.
class_name UiKit
extends RefCounted

const INK := Color(0.93, 0.92, 0.88)
const DIM := Color(0.93, 0.92, 0.88, 0.58)
const RED := Color(0.78, 0.13, 0.13)
## Information is off-white. The other colours each mean one thing and are used for nothing else.
const TONES := {
	"white": INK,
	"amber": Color(1.0, 0.72, 0.30),
	"red": Color(1.0, 0.42, 0.36),
	"green": Color(0.58, 0.80, 0.62),
	"gold": Color(1.0, 0.82, 0.50),
}
const GREEN := Color(0.56, 0.78, 0.60)
const PANEL := Color(0.025, 0.030, 0.036, 0.86)

static var _fonts: Dictionary[int, SystemFont] = {}


static func font(weight: int = 500) -> SystemFont:
	if not _fonts.has(weight):
		var face := SystemFont.new()
		face.font_names = PackedStringArray(
			["Avenir Next", "Inter", "Segoe UI", "Noto Sans", "sans-serif"]
		)
		face.font_weight = weight
		_fonts[weight] = face
	return _fonts[weight]


static func label(text: String, size: int, color: Color = INK, weight: int = 500) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_override("font", font(weight))
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


static func paragraph(text: String, size: int, color: Color = INK) -> Label:
	var out := label(text, size, color)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.add_theme_constant_override("line_spacing", 5)
	return out


static func button(text: String, primary: bool = false) -> Button:
	var out := Button.new()
	out.text = text
	out.add_theme_font_override("font", font(600))
	out.add_theme_font_size_override("font_size", 20)
	out.add_theme_color_override("font_color", INK)
	out.custom_minimum_size = Vector2(0, 52)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = RED if primary else Color(1, 1, 1, 0.07)
		if state == "hover":
			box.bg_color = box.bg_color.lightened(0.12) if primary else Color(1, 1, 1, 0.14)
		elif state == "pressed":
			box.bg_color = box.bg_color.darkened(0.2)
		elif state == "focus":
			box.bg_color = Color(1, 1, 1, 0.0)
			box.border_color = INK
			box.set_border_width_all(1)
		box.set_corner_radius_all(2)
		box.content_margin_left = 22
		box.content_margin_right = 22
		out.add_theme_stylebox_override(state, box)
	return out


static func panel(margin: int = 28) -> PanelContainer:
	var out := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.set_content_margin_all(margin)
	box.set_corner_radius_all(2)
	out.add_theme_stylebox_override("panel", box)
	return out


## A dark plate behind text that must stay readable over snow, brick or goggles.
static func plate(pad: Vector2 = Vector2(14, 8)) -> PanelContainer:
	var out := PanelContainer.new()
	out.add_theme_stylebox_override("panel", plate_style(pad))
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


static func plate_style(pad: Vector2 = Vector2(14, 8)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.015, 0.018, 0.022, 0.74)
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y
	box.content_margin_bottom = pad.y
	box.set_corner_radius_all(2)
	return box


static func column(gap: int = 10) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", gap)
	return out


static func slider(
	text: String, low: float, high: float, value: float, changed: Callable
) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var name_label := label(text, 16, DIM)
	name_label.custom_minimum_size.x = 190
	var number := label(_short(value), 16)
	number.custom_minimum_size.x = 64
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = (high - low) / 200.0
	bar.value = value
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.x = 190
	bar.value_changed.connect(
		func(v: float) -> void:
			number.text = _short(v)
			changed.call(v)
	)
	row.add_child(name_label)
	row.add_child(bar)
	row.add_child(number)
	return row


static func _short(value: float) -> String:
	return String.num(value, 4 if absf(value) < 0.1 else 2)
