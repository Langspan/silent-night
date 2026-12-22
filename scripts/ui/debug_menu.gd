## F1: live sliders for every tuning value, built from the Tuning resource itself.
class_name DebugMenu
extends Control

var tuning: Tuning


func _init(settings: Tuning) -> void:
	tuning = settings


func _ready() -> void:
	var card := UiKit.panel(18)
	card.position = Vector2(20, 20)
	card.custom_minimum_size = Vector2(520, 0)
	add_child(card)
	var rows := UiKit.column(4)
	card.add_child(rows)
	rows.add_child(UiKit.label("Tuning (F1 closes)", 18, UiKit.INK, 600))
	for info: Dictionary in tuning.get_property_list():
		if int(info["hint"]) != PROPERTY_HINT_RANGE:
			continue
		if not int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var key := str(info["name"])
		var limits := str(info["hint_string"]).split(",")
		rows.add_child(
			UiKit.slider(
				key.capitalize(),
				float(limits[0]),
				float(limits[1]),
				float(tuning.get(key)),
				func(v: float) -> void: tuning.set(key, v)
			)
		)
