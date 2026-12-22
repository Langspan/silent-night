## Muzzle flash, bullet holes, dust, sparks, smoke, glass and splinters.
class_name Effects
extends Node3D

const MAX_MARKS := 160

var _marks: Array[Decal] = []
var _hole: ImageTexture
var _puff: ImageTexture
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_hole = _radial(
		64,
		func(r: float, n: float) -> Color:
			var dark := 1.0 - smoothstep(0.16, 0.30, r + n * 0.06)
			var chip := 1.0 - smoothstep(0.42, 0.72, r + n * 0.35)
			return (
				Color(0.03, 0.028, 0.025, 1.0).lerp(Color(0.62, 0.58, 0.52), 1.0 - dark)
				* Color(1, 1, 1, maxf(dark, chip * 0.8))
			)
	)
	_puff = _radial(
		128,
		func(r: float, n: float) -> Color:
			return Color(1, 1, 1, pow(clampf(1.0 - r - n * 0.35, 0.0, 1.0), 1.5))
	)


func muzzle(at: Vector3, direction: Vector3, quiet: bool) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 0.35 if quiet else 3.8
	light.omni_range = 3.0 if quiet else 9.0
	light.shadow_enabled = not quiet
	add_child(light)
	light.global_position = at
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.05)
	tween.tween_callback(light.queue_free)
	_burst(at, direction, 3 if quiet else 7, 0.10, Color(0.75, 0.76, 0.8, 0.10), 1.2, 0.7, -0.15)
	if not quiet:
		_burst(at, direction, 5, 0.035, Color(1.0, 0.62, 0.22, 0.9), 7.0, 0.05, 0.0, true)


func impact(at: Vector3, normal: Vector3, person: bool) -> void:
	if person:
		_burst(at, normal, 9, 0.05, Color(0.20, 0.012, 0.012, 0.5), 1.1, 0.35, 2.0)
		return
	_burst(at, normal, 9, 0.09, Color(0.62, 0.58, 0.52, 0.35), 1.5, 0.9, 0.3)
	_burst(at, normal, 6, 0.012, Color(0.6, 0.55, 0.48, 1.0), 3.2, 0.6, 9.0)
	var mark := Decal.new()
	mark.texture_albedo = _hole
	mark.size = Vector3(0.06, 0.12, 0.06) * _rng.randf_range(0.8, 1.35)
	mark.upper_fade = 0.01
	mark.lower_fade = 0.01
	add_child(mark)
	var side := Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	mark.global_transform = Transform3D(
		(
			Basis(side.cross(normal).normalized(), normal, side.cross(normal).cross(normal))
			. orthonormalized()
		),
		at
	)
	mark.rotate_object_local(Vector3.UP, _rng.randf() * TAU)
	_marks.append(mark)
	if _marks.size() > MAX_MARKS:
		(_marks.pop_front() as Decal).queue_free()


func explosion(at: Vector3, direction: Vector3) -> void:
	_flash_light(at, Color(1.0, 0.72, 0.42), 26.0, 14.0, 0.16)
	_burst(at, direction, 46, 0.7, Color(0.36, 0.34, 0.32, 0.30), 4.5, 3.6, -0.1)
	_burst(at, direction, 40, 0.02, Color(1.0, 0.58, 0.2, 1.0), 9.0, 0.7, 6.0, true)
	debris(at, direction, "walnut", 60, Vector3(0.16, 0.02, 0.035), 6.5)


func flashbang(at: Vector3) -> void:
	_flash_light(at, Color(0.95, 0.97, 1.0), 60.0, 18.0, 0.22)
	_burst(at, Vector3.UP, 22, 0.5, Color(0.85, 0.87, 0.9, 0.26), 2.2, 3.0, -0.1)
	_burst(at, Vector3.UP, 30, 0.014, Color(1.0, 0.9, 0.7, 1.0), 8.0, 0.4, 5.0, true)


func glass(window: WindowUnit, from: Vector3) -> void:
	var inward := window.through(from)
	debris(window.center(), inward, "ice", 90, Vector3(0.07, 0.10, 0.004), 3.4, window)
	debris(window.center(), inward, "trim", 14, Vector3(0.034, 0.30, 0.03), 2.6, window)
	_burst(window.center(), inward, 24, 0.05, Color(0.9, 0.95, 1.0, 0.35), 2.0, 0.8, 1.0)


## Tumbling chunks that land and stay on the floor.
func debris(
	at: Vector3,
	direction: Vector3,
	key: String,
	count: int,
	size: Vector3,
	speed: float,
	window: WindowUnit = null
) -> void:
	var cloud := DebrisCloud.new()
	add_child(cloud)
	cloud.start(at, direction, Look.surface(key), count, size, speed, window)


func casing(at: Vector3, velocity: Vector3) -> void:
	var cloud := DebrisCloud.new()
	add_child(cloud)
	cloud.start(
		at, velocity.normalized(), Look.surface("brass"), 1, Vector3(0.011, 0.011, 0.045), 2.6
	)


func _flash_light(at: Vector3, color: Color, energy: float, reach: float, time: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = true
	add_child(light)
	light.global_position = at
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, time).set_ease(Tween.EASE_IN)
	tween.tween_callback(light.queue_free)


func _burst(
	at: Vector3,
	direction: Vector3,
	count: int,
	size: float,
	color: Color,
	speed: float,
	life: float,
	gravity: float,
	glow: bool = false
) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = count
	puff.lifetime = life
	puff.direction = direction
	puff.spread = 38.0
	puff.initial_velocity_min = speed * 0.25
	puff.initial_velocity_max = speed
	puff.damping_min = speed * 0.7
	puff.damping_max = speed * 1.3
	puff.gravity = Vector3(0, -gravity, 0)
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.5
	puff.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.0 if glow or size < 0.03 else 2.2))
	puff.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	puff.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puff
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(6, 6, 6)
	else:
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = 0.3
	quad.material = mat
	puff.mesh = quad
	add_child(puff)
	puff.global_position = at
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


func _radial(size: int, paint: Callable) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var image := Image.create(size, size, true, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var r := Vector2(x - size / 2.0, y - size / 2.0).length() / (size / 2.0)
			image.set_pixel(x, y, paint.call(r, noise.get_noise_2d(x, y)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func frost(actor: Agent) -> void:
	var at := actor.eye() + actor.facing() * 0.14
	if actor.battle.player == null or at.distance_to(actor.battle.player.eye()) < 1.1:
		return
	if actor.battle.house.surface_at(actor.global_position) == "snow":
		_burst(at, actor.facing(), 6, 0.092, Color(0.81, 0.88, 0.95, 0.18), 0.52, 0.86, -0.24)
