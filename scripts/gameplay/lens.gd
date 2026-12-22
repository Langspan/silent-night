## Drives the full-screen goggles shader and matches the exposure to night vision.
class_name Lens
extends CanvasLayer

var player: Player
var house: House
var tuning: Tuning
var fade := 1.0
var fade_goal := 0.0
var _rect: ColorRect
var _mat: ShaderMaterial
var _goggles := 0.0
var _flash := 0.0
var _hurt := 0.0


func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/gameplay/goggles.gdshader")
	_rect.material = _mat
	add_child(_rect)
	player.dazzled.connect(func(amount: float) -> void: _flash = maxf(_flash, amount * 2.2))
	player.hurt.connect(func(amount: float) -> void: _hurt = minf(1.0, _hurt + amount / 45.0))


func _process(delta: float) -> void:
	var on := player.tools.night_vision
	_goggles = move_toward(_goggles, 1.0 if on else 0.0, delta * 6.0)
	_flash = move_toward(_flash, 0.0, delta * (0.55 if _flash < 1.0 else 0.8))
	var wound := clampf(1.0 - player.health / 100.0, 0.0, 1.0) * 0.75
	_hurt = move_toward(_hurt, wound, delta * 0.7)
	fade = move_toward(fade, fade_goal, delta * 1.2)
	house.environment.tonemap_exposure = lerpf(
		House.EXPOSURE, 1.5 * tuning.night_vision_gain, _goggles
	)
	_mat.set_shader_parameter("goggles", _goggles)
	_mat.set_shader_parameter("flash", pow(clampf(_flash, 0.0, 1.0), 0.7))
	_mat.set_shader_parameter("hurt", 0.0 if player.at_ease and player.frozen else _hurt)
	_mat.set_shader_parameter("fade", fade)
