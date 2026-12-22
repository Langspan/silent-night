## A frosted sash window: pried up quietly or smashed. Bullets go straight through it.
class_name WindowUnit
extends Node3D

signal noise(at: Vector3, radius: float)
signal shattered(window: WindowUnit)

static var _frost_texture: ImageTexture

var id := ""
var data: Dictionary
var broken := false
var pried := false
var width := 1.5
var height := 1.4
var _lower: Node3D
var _panes: Array[MeshInstance3D] = []
var _sashes: Array[Node3D] = []
var _body: StaticBody3D
var _slide := 0.0


func setup(plan: FloorPlan, opening: Dictionary) -> void:
	data = opening
	id = opening["id"]
	name = id
	width = float(opening["width"])
	height = float(opening["top"]) - float(opening["sill"])
	position = plan.opening_center(opening) + Vector3(0, float(opening["sill"]), 0)
	rotation.y = 0.0 if opening["axis"] == "x" else -PI / 2.0
	_lower = _sash(0.0, 0.02)
	_sash(height / 2.0, -0.03)
	_body = StaticBody3D.new()
	_body.collision_layer = Layers.BLOCKER
	_body.collision_mask = 0
	_body.set_meta("window", self)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.1)
	shape.shape = box
	shape.position.y = height / 2.0
	_body.add_child(shape)
	add_child(_body)


func center() -> Vector3:
	return global_position + Vector3(0, height / 2.0, 0)


func is_open() -> bool:
	return broken or pried


## Clear height of the opening above the sill as it is now.
func gap_height() -> float:
	return height if broken else height * 0.47


func through(from: Vector3) -> Vector3:
	var normal := global_basis.z
	return normal if normal.dot(global_position - from) > 0.0 else -normal


func pry() -> void:
	if is_open():
		return
	pried = true
	_body.collision_layer = Layers.GAP
	noise.emit(center(), 3.0)


func smash() -> void:
	if broken:
		return
	broken = true
	for pane: MeshInstance3D in _panes:
		pane.visible = false
	# WHY: a body goes through the whole opening, so no rail may be left hanging across it.
	for sash: Node3D in _sashes:
		sash.visible = false
	_body.collision_layer = Layers.GAP
	noise.emit(center(), 19.0)
	shattered.emit(self)
	_draft()


func _process(delta: float) -> void:
	if pried and _slide < 1.0:
		_slide = minf(1.0, _slide + delta * 1.4)
		_lower.position.y = smoothstep(0.0, 1.0, _slide) * height * 0.47


func _sash(y: float, z: float) -> Node3D:
	var sash := (
		(load("res://assets/models/window_frame.glb") as PackedScene).instantiate() as Node3D
	)
	Look.dress(sash)
	sash.scale = Vector3(width, height / 2.0, 1.0)
	sash.position = Vector3(0, y, z)
	add_child(sash)
	_sashes.append(sash)
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.92, 0.92)
	pane.mesh = quad
	pane.position.y = 0.5
	var mat := Look.glass(Color(0.62, 0.72, 0.82, 1.0), 0.12)
	mat.albedo_texture = _frost()
	pane.material_override = mat
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sash.add_child(pane)
	_panes.append(pane)
	return sash


## Frost creeps in from the edges of the glass and leaves the middle nearly clear.
static func _frost() -> ImageTexture:
	if _frost_texture != null:
		return _frost_texture
	var noise_image := Look.texture("frost.jpg").get_image()
	noise_image.decompress()
	noise_image.resize(256, 256)
	var out := Image.create(256, 256, true, Image.FORMAT_RGBA8)
	for y: int in 256:
		for x: int in 256:
			var edge := maxf(absf(x / 127.5 - 1.0), absf(y / 127.5 - 1.0))
			var n := noise_image.get_pixel(x, y).r
			var frost := smoothstep(0.55, 1.15, edge * 0.72 + n * 0.62)
			out.set_pixel(x, y, Color(1, 1, 1, 0.05 + 0.58 * frost))
	out.generate_mipmaps()
	_frost_texture = ImageTexture.create_from_image(out)
	return _frost_texture


func _draft() -> void:
	var flakes := CPUParticles3D.new()
	flakes.amount = 24
	flakes.lifetime = 1.35
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(width * 0.43, height * 0.34, 0.02)
	flakes.position.y = height * 0.57
	var inward := through(Vector3(7, global_position.y, 5)) * -1.0
	flakes.direction = inward
	flakes.spread = 22.0
	flakes.initial_velocity_min = 0.45
	flakes.initial_velocity_max = 1.45
	flakes.gravity = Vector3.DOWN * 1.5
	var ice := SphereMesh.new()
	ice.radial_segments = 6
	ice.rings = 3
	ice.radius = 0.008
	ice.height = 0.016
	flakes.mesh = ice
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flakes)
