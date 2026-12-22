## A continuous procession. Each pair flies through the same turn a little earlier.
class_name SleighFlight
extends Node3D

signal complete

const DURATION := 7.45
var _sled: Node3D
var _santa: Hostage
var _yard: Grounds
var _team: ReinTeam
var _start: Transform3D
var _positions: Array[Transform3D] = []
var _path := Curve3D.new()
var _camera := Camera3D.new()
var _elapsed := 0.
var _skip := false
var _still := false
var _reins := ImmediateMesh.new()
var _chimes: AudioStreamPlayer


func launch(mission: Mission) -> void:
	_santa = mission.battle.hostage
	_yard = mission.battle.house.grounds
	_sled = _yard.carriage()
	_start = _sled.global_transform
	_team = _sled.get_node("FlightTeam")
	_team.lift_off()
	_stardust()
	_team.harness.mesh = _reins
	_team.shadows.reparent(self)
	for mount: Node3D in _team.animals:
		_positions.append(mount.transform)
	for body: StaticBody3D in _sled.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 0
	_santa.set_physics_process(false)
	_santa.body.poser.driving = true
	_santa.collision_layer = 0
	mission.player.frozen = true
	mission.player.hands.hide()
	mission.player.tools.night_vision = false
	_still = mission.tuning.reduce_motion
	_path.bake_interval = .085
	_path.add_point(_start.origin)
	_path.add_point(_start * Vector3(0, 0, -10.7), Vector3.ZERO, -_start.basis.z * 6.8)
	_path.add_point(Vector3(6, _start.origin.y, 6), Vector3(-8, 0, 7.3), Vector3(13, 0, -11.86))
	_path.add_point(Vector3(65, _start.origin.y, -41))
	var sky := mission.battle.house.environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("moon", Vector3(-.20, .436, -1).normalized())
	add_child(_camera)
	_camera.make_current()
	_chimes = mission.battle.sounds.close("skyward", -6)
	_chimes.pitch_scale = 1.
	_advance()
	await complete


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("use") and _elapsed > .18:
		_skip = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed += delta
	_advance()
	if _elapsed >= DURATION or _skip:
		set_process(false)
		if _skip and is_instance_valid(_chimes):
			create_tween().tween_property(_chimes, "volume_db", -60., .25)
		complete.emit()


func _advance() -> void:
	var t := _elapsed
	var distance := 1.27 * t * t
	_sled.global_transform = _along(distance, 0)
	_santa.global_transform = _yard.seat()
	_team.shadows.transparency = smoothstep(.08, .76, t)
	_reins.clear_surfaces()
	_reins.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1, 1]:
		var last := Vector3(.535 * side, 1.19, -1.56)
		var bones := _santa.body.skeleton
		var wrist := bones.find_bone("LeftHand" if side == -1 else "RightHand")
		var hand := bones.global_transform * bones.get_bone_global_pose(wrist).origin
		_link(_sled.to_local(hand) + Vector3(0, -.015, -.04), last, .072)
		for pair: int in 4:
			var i := pair + (4 if side == 1 else 0)
			var at := _positions[i]
			var offset := -at.origin.z
			var deer := _team.animals[i]
			var beat := t * 10.2 + i * 1.79
			var lift := smoothstep(.58 - .057 * offset, 1.15 - .057 * offset, t)
			var frame := _along(distance + offset, offset)
			frame = frame.translated_local(
				Vector3(at.origin.x, at.origin.y + .106 * lift * sin(beat), 0)
			)
			frame = frame.rotated_local(Vector3.RIGHT, .092 * lift * sin(beat - .47))
			frame.basis *= at.basis
			deer.global_transform = frame
			var stag := deer.get_node("Stag") as MeshInstance3D
			stag.set_instance_shader_parameter("gait", Vector2(beat, lift))
			var head := _team.heads[i]
			head.rotation = head.rotation.lerp(
				Vector3(.18 + .084 * cos(beat), .06 * sin(beat), 0), lift
			)
			var point := deer.transform * Vector3(side * .244, 1.01, -.215)
			_link(last, point, .121 - .095 * smoothstep(0, .86, t))
			last = point
	_reins.surface_end()
	_shoot(t)


func _along(distance: float, offset: float) -> Transform3D:
	var t := maxf(0, _elapsed - .52 + offset * .05)
	var pos := _path.sample_baked(distance)
	var ahead := pos.direction_to(_path.sample_baked(distance + .15))
	var roll := smoothstep(8, 14, distance) * (1. - smoothstep(14, 23, distance))
	pos.y += 6.65 * smoothstep(0, 2.44, t) + 1.57 * t * smoothstep(.1, 2, t)
	pos.y += 1.43 * pow(maxf(t - 4.75, 0), 2)
	var basis_here := Basis.looking_at(ahead)
	basis_here *= Basis(
		Vector3.RIGHT,
		(
			.27 * sin(PI * smoothstep(0, 2.58, t))
			+ .096 * smoothstep(0, 1, t)
			+ .21 * smoothstep(4.75, 7, t)
		)
	)
	basis_here *= Basis(Vector3.BACK, -.19 * roll)
	return Transform3D(basis_here, pos)


func _link(start: Vector3, end: Vector3, sag: float) -> void:
	var a := start
	for k: int in range(1, 7):
		var t := k / 6.
		var b := start.lerp(end, t) - Vector3.UP * sag * sin(PI * t)
		var normal := (b - a).cross(Vector3.UP).normalized()
		_reins.surface_set_normal(normal)
		var edge := Vector3.UP * .018
		for pt: Vector3 in [a - edge, a + edge, b - edge, b - edge, a + edge, b + edge]:
			_reins.surface_add_vertex(pt)
		a = b


func _shoot(t: float) -> void:
	var center := _sled.global_position
	if _still:
		_camera.fov = 57
		_camera.look_at_from_position(Vector3(18, 6, 35), Vector3(4, 7, 14))
	elif t < 1.94:
		_camera.fov = 45. + t * 4.6
		var eye := Vector3(9.61 - .55 * t, .8 + center.y * .62, 21.39 - .95 * t)
		_camera.look_at_from_position(eye, center + Vector3(-2.35, 1.48, -1.28))
	elif t < 4.21:
		var p := (t - 1.94) / 2.27
		_camera.fov = 41. - 3. * p
		var eye := Vector3(6. - p * 7., 7.4 + p * 6.9, 30.0 - 4. * p)
		_camera.look_at_from_position(
			eye, center.lerp(_team.animals[3].global_position, .42) + Vector3.UP * .41
		)
	else:
		var move := smoothstep(4.21, 7.58, t)
		_camera.fov = 45. - move * 5.
		_camera.look_at_from_position(
			Vector3(13, 4.1, 28.4), Vector3(4.2 + move * 12., 10.05 + 5.86 * move, 5)
		)


## Particles stay behind in world space on both runner paths.
func _stardust() -> void:
	for side: int in [-1, 1]:
		var light := OmniLight3D.new()
		_sled.add_child(light)
		light.position = Vector3(1.54 * side, 1.35, .38)
		light.light_energy = .88
		light.light_color = Color(1, .58, .235)
		light.omni_range = 3.75
		light.light_volumetric_fog_energy = 0.
		var dust := GPUParticles3D.new()
		dust.local_coords = false
		dust.amount = 196
		dust.lifetime = 1.52
		dust.fixed_fps = 60
		dust.visibility_aabb = AABB(Vector3(-25, -12, -25), Vector3(50, 25, 50))
		var sparks := ParticleProcessMaterial.new()
		sparks.direction = Vector3(0, .55, 1)
		sparks.spread = 55
		sparks.initial_velocity_min = .55
		sparks.initial_velocity_max = 2.17
		sparks.gravity = Vector3(0, -1.14, 0)
		sparks.scale_min = .32
		sparks.scale_max = 1.08
		var size_curve := CurveTexture.new()
		size_curve.curve = Curve.new()
		size_curve.curve.add_point(Vector2(0, 1))
		size_curve.curve.add_point(Vector2(.55, .51))
		size_curve.curve.add_point(Vector2(1, 0))
		sparks.scale_curve = size_curve
		dust.process_material = sparks
		var pearl := SphereMesh.new()
		pearl.radius = .019
		pearl.height = .038
		pearl.radial_segments = 5
		pearl.rings = 2
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color(4.3, 2.37, .58)
		pearl.material = gold
		dust.draw_pass_1 = pearl
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sled.add_child(dust)
		dust.position = Vector3(.49 * side, .16, 1.29)
