## Everything the game remembers between sessions. Plain data, no nodes.
## To add a field: add the var, write it in to_dict(), read it in from_dict(),
## bump VERSION and add a step in migrate().
class_name SaveData
extends RefCounted

const VERSION := 2

var missions_won: int = 0
var best_time: float = 0.0
var mouse_sensitivity: float = 0.0
## How large mission text is drawn. 0 picks a size for the window.
var text_scale: float = 0.0


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"missions_won": missions_won,
		"best_time": best_time,
		"mouse_sensitivity": mouse_sensitivity,
		"text_scale": text_scale,
	}


static func from_dict(raw: Dictionary) -> SaveData:
	var d := migrate(raw)
	var data := SaveData.new()
	data.missions_won = maxi(_as_int(d.get("missions_won"), 0), 0)
	data.best_time = _as_float(d.get("best_time"), 0.0, 1e6)
	data.mouse_sensitivity = _as_float(d.get("mouse_sensitivity"), 0.0, 0.05)
	data.text_scale = _as_float(d.get("text_scale"), 0.0, 2.0)
	return data


static func migrate(raw: Dictionary) -> Dictionary:
	var d := raw.duplicate(true)
	d["version"] = VERSION
	return d


static func _as_int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float and is_finite(value) and absf(value) < 1e15:
		return int(value)
	return fallback


static func _as_float(value: Variant, fallback: float, limit: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0.0, limit)
	return fallback
