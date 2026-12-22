## Registers every key and button once, so nothing else in the game names a physical key.
class_name Controls
extends RefCounted

const KEYS := {
	"forward": KEY_W,
	"back": KEY_S,
	"left": KEY_A,
	"right": KEY_D,
	"hurry": KEY_SHIFT,
	"crouch": KEY_C,
	"lean_left": KEY_Q,
	"lean_right": KEY_E,
	"use": KEY_F,
	"kick": KEY_V,
	"charge": KEY_B,
	"go_code": KEY_T,
	"flash": KEY_G,
	"reload": KEY_R,
	"night_vision": KEY_N,
	"light": KEY_L,
	"fire_mode": KEY_X,
	"hold": KEY_H,
	"order": KEY_Z,
	"toy": KEY_J,
	"grab": KEY_Y,
	"menu": KEY_ESCAPE,
	"debug": KEY_F1,
}


static func install() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var key := InputEventKey.new()
		key.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, key)
	var ctrl := InputEventKey.new()
	ctrl.physical_keycode = KEY_CTRL
	InputMap.action_add_event("crouch", ctrl)
	_button("fire", MOUSE_BUTTON_LEFT)
	_button("aim", MOUSE_BUTTON_RIGHT)


## The key or button currently bound to an action, as a player would name it.
static func key_name(action: String) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			return OS.get_keycode_string(
				key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			)
		if event is InputEventMouseButton:
			return event.as_text()
	return "unbound"


## "[F] Open": a prompt that follows whatever the action is bound to.
static func hint(action: String, words: String) -> String:
	return "[%s] %s" % [key_name(action), words]


static func _button(action: String, index: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = index
	InputMap.action_add_event(action, event)
