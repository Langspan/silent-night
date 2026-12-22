## Getting in: down the chimney on a rope, off the eaves through glass, or over a sill.
class_name Insertion
extends Node

signal entered

enum Mode { NONE, CHIMNEY, ROPE, GLIDE }

const SLOW := 1.25
const FAST := 3.1
const FLUE_FLOOR := 0.06
## Low enough to come out under the breast of the chimney.
const HEARTH_EYE := 0.84

var player: Player
var active := false
var rope_basis := Basis.IDENTITY
var prompt := ""
var entry: Dictionary
var _mode := Mode.NONE
var _path: Climb
var _rope_at := Vector3.INF
var _tight := false
var _speed := 2.0
var _scrape := 0.0
var _announced := false
var _glow: OmniLight3D


## Puts the player at the start of the chosen way in.
func begin(data: Dictionary) -> void:
	entry = data
	player.global_position = FloorPlan.vec(data["out"])
	player.face_yaw(float(data["yaw"]))
	match str(data["kind"]):
		"chimney":
			_mode = Mode.CHIMNEY
			rope_basis = player.global_basis
			active = true
			var down := Controls.key_name("back")
			var fast := "%s + %s" % [Controls.key_name("hurry"), down]
			prompt = "[%s] Rope down slowly   [%s] Fast and loud" % [down, fast]
			_light_flue()
			_rope_at = player.global_position + Vector3(0.27, 0, -0.13)
			var top := _rope_at.y + Player.STAND + 0.8
			var foot := 0.6
			var line := _hang_rope(
				Vector3(_rope_at.x, (top + foot) * 0.5, _rope_at.z), top - foot, 0.010
			)
			var harness := RappelRig.new()
			player.battle.add_child(harness)
			harness.fit(player, line, rope_basis)
		"rope":
			_mode = Mode.ROPE
			active = true
			prompt = Controls.hint("use", "Swing through the glass")
			_drop_rope()


func hands_busy() -> bool:
	return active and (_mode == Mode.CHIMNEY or _tight)


## Where the support hand holds the rope, or Vector3.INF when there is none to hold.
func rope_grip() -> Vector3:
	if not active or _mode != Mode.CHIMNEY:
		return Vector3.INF
	return Vector3(_rope_at.x, player.eye().y - 0.11, _rope_at.z)


## How tall the player stands on this part of the way in.
func eye_height() -> float:
	if _mode == Mode.CHIMNEY:
		return HEARTH_EYE if player.global_position.y < 1.3 else Player.STAND
	return _path.height() - 0.09 if _path != null and not _path.is_done() else Player.STAND


func climb(window: WindowUnit) -> void:
	var through := window.through(player.global_position)
	var sill := window.global_position
	var level := player.battle.plan.base_y(FloorPlan.level_of(sill.y))
	var landing := Vector3(sill.x, level, sill.z) + through * 0.85
	player.battle.sounds.close("cloth", -8.0)
	player.battle.noise(window.center(), 1.25 if window.pried else 3.5)
	_glide(Climb.over_sill(window, player.global_position, landing, 0.0), 1.5)


func _physics_process(delta: float) -> void:
	if not active or player.frozen:
		return
	match _mode:
		Mode.CHIMNEY:
			_descend(delta)
		Mode.ROPE:
			if Input.is_action_just_pressed("use") or Input.is_action_just_pressed("kick"):
				_swing()
		Mode.GLIDE:
			_slide(delta)


func _descend(delta: float) -> void:
	var down := Input.is_action_pressed("back") or Input.is_action_pressed("forward")
	if not down:
		return
	var fast := Input.is_action_pressed("hurry")
	prompt = ""
	var speed := FAST if fast else SLOW
	player.global_position.y -= speed * delta
	_scrape += speed * delta
	if _scrape > (0.7 if fast else 1.1):
		_scrape = 0.0
		var here := player.global_position
		player.battle.sounds.close("rope" if fast else "brick", -19.0, 0 if fast else 2)
		player.battle.sounds.close(
			"brick" if fast else "rope", -7.0 if fast else -15.0, 2 if fast else 0
		)
		player.battle.noise(Vector3(0.4, maxf(here.y, 0.5), here.z), 9.0 if fast else 0.85)
	if player.global_position.y <= FLUE_FLOOR:
		_glow.queue_free()
		prompt = ""
		player.battle.sounds.close("cloth", -10.0)
		var inside := FloorPlan.vec(entry["in"])
		player.battle.sounds.close("step_wood", -12.0, 4)
		var path := Climb.new()
		path.add(Vector3(0.82, 0.02, inside.z), HEARTH_EYE + 0.09)
		path.add(inside + Vector3(0.3, 0, 0), 1.75)
		_glide(path, 1.15)
		_tight = true


func _swing() -> void:
	var window := player.battle.house.windows[entry["opening"]]
	var out := player.global_position
	player.battle.smash_window(window, out)
	player.battle.noise(window.center(), 19.0, true)
	player.jolt(0.8)
	_glide(Climb.over_sill(window, out, FloorPlan.vec(entry["in"]), 0.0), 4.2)


func _glide(path: Climb, speed: float) -> void:
	_mode = Mode.GLIDE
	active = true
	prompt = ""
	_path = path
	_speed = speed


func _slide(delta: float) -> void:
	var fits := player.get_height() <= _path.height() + 0.02
	# WHY: ducking or rising first keeps the head clear of the lintel and the floor above.
	if fits and not _path.step(player, _speed, delta):
		_path = Climb.new()
	if _tight and player.global_position.x > 0.8:
		_tight = false
	if _path.is_done():
		active = false
		_mode = Mode.NONE
		player.velocity = Vector3.ZERO
		if not _announced:
			_announced = true
			entered.emit()


## A dim red helmet light: enough to read the brickwork, not enough to give anyone away.
func _light_flue() -> void:
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.61, 0.39)
	_glow.light_energy = 0.42
	_glow.omni_range = 3.4
	_glow.position = Vector3(-0.16, 0.16, -0.06)
	player.camera.add_child(_glow)


func _drop_rope() -> void:
	_hang_rope(FloorPlan.vec(entry["out"]) + Vector3(0.24, 2.4, 0), 7.0)


func _hang_rope(middle: Vector3, length: float, radius: float = 0.009) -> MeshInstance3D:
	var rope := MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = radius
	line.bottom_radius = radius
	line.height = length
	rope.mesh = line
	rope.material_override = Look.surface("gear_black")
	player.battle.add_child(rope)
	rope.global_position = middle
	return rope
