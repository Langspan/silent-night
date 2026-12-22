## The first-person carbine: holding, sights, recoil, reloads, light, laser and trigger.
class_name PlayerHands
extends Node3D

## Channel through the curled glove from little finger to thumb, measured in rifle space.
const PALM := Vector3(-0.02283, 0.02819, -0.21599)
const GRIP_AXIS := Vector3(-0.45578, 0.33979, -0.84457)
const PALM_NORMAL := Vector3(0.01508, 0.93824, 0.34566)
const MAGAZINE := 30
const DAMAGE := 48.0
const FILL_LAYER := 1 << 9

var player: Player
var rounds := MAGAZINE
var chambered := true
var magazines := 4
var automatic := false
var aim_amount := 0.0
var lamp: SpotLight3D
var infrared: SpotLight3D
var laser: MeshInstance3D
var laser_dot: MeshInstance3D
var reloading := 0.0
var lowered := false
var carbine: Node3D
var pose: WeaponPose
var _rig: Node3D
var _hand_left: MeshInstance3D
var _magazine: Node3D
var _muzzle: Node3D
var _optic := Vector3.ZERO
var _cooldown := 0.0
var _back := 0.0
var _rise := 0.0
var _momentum := Vector3.ZERO
var _cutting := false
var _cut_target := Vector3(0, -0.12, -0.56)
var _hook: RescueHook
var _shoulder := Vector3.ZERO
var _restraining := false
var _work_hand := Damped.new()
var _phase := 0.0
var _sway := Vector2.ZERO
var _hand_shift := Vector3.ZERO
var _rope_hand := Transform3D.IDENTITY
var _on_rope := Damped.new()
var _last_yaw := 0.0
var _last_pitch := 0.0
var _swapped := false
var _fill: OmniLight3D
var _ambient := 0.3
var _breath := 0.0


func _ready() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	carbine = (load("res://assets/models/carbine.glb") as PackedScene).instantiate()
	Look.dress(carbine)
	_rig.add_child(carbine)
	var arms := (load("res://assets/models/hands.glb") as PackedScene).instantiate() as Node3D
	Look.dress(arms)
	_rig.add_child(arms)
	_hand_left = arms.find_child("HandL", true, false)
	_hand_left.set_instance_shader_parameter("support_arm", 1.0)
	_magazine = carbine.find_child("Magazine", true, false)
	_muzzle = carbine.find_child("Muzzle", true, false)
	_optic = (carbine.find_child("Optic", true, false) as Node3D).position
	for node: Node in _rig.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as MeshInstance3D).layers = 1 | FILL_LAYER
	_hook = RescueHook.new()
	_hand_left.add_child(_hook)
	_hook.position = PALM
	_hook.basis = Basis.looking_at(-GRIP_AXIS, PALM_NORMAL)
	pose = WeaponPose.new(player, _optic)
	_build_lights()
	_build_reticle()


func can_fire() -> bool:
	return reloading <= 0.0 and not lowered and pose.on_target() and player.is_alive()


func reload() -> void:
	if player.tools.is_working() or reloading > 0.0 or magazines <= 0 or rounds >= MAGAZINE:
		return
	reloading = 2.3
	_swapped = false
	player.battle.sounds.close("mag_out", -8.0)


## Once seated, the new magazine belongs to the weapon even on interruption.
func interrupt_reload() -> void:
	if reloading <= 0.0:
		return
	reloading = 0.0
	_magazine.position = Vector3.ZERO
	_magazine.rotation.z = 0.0
	_hand_shift = Vector3.ZERO


func toggle_mode() -> void:
	automatic = not automatic
	player.battle.sounds.close("dry", -16.0)


func toggle_lamp() -> void:
	lamp.visible = not lamp.visible
	player.battle.sounds.close("dry", -18.0)


## Night vision brings the infrared lamp and laser that only goggles can see.
func set_night_vision(on: bool) -> void:
	infrared.visible = on
	laser.visible = on
	laser_dot.visible = on


func shoot() -> void:
	if _cooldown > 0.0 or not can_fire():
		return
	var battle := player.battle
	if rounds <= 0:
		_cooldown = 0.25
		battle.sounds.close("dry", -8.0)
		return
	rounds -= 1
	_cooldown = 0.085
	battle.state.shots_fired += 1
	var spread := lerpf(1.3, 0.12, aim_amount) + player.speed_now * 0.25
	var direction := (player.look_direction() + battle.jitter(spread)).normalized()
	var from := _muzzle.global_position
	battle.effects.muzzle(from, direction, true)
	battle.sounds.close("shot_quiet", -3.0, 3)
	battle.effects.casing(
		carbine.global_transform * Vector3(0.03, 0.06, -0.06),
		player.global_basis * Vector3(1.6, 1.1, 0.4)
	)
	_send_bullet(direction)
	battle.noise(player.global_position, 8.5)
	_back = 0.035
	_rise += 0.030
	player.recoil(lerpf(0.017, 0.010, aim_amount), randf_range(-0.006, 0.006))


## The sights choose the point; the bullet then has to get there from the muzzle. Anything standing
## between the shoulder and the muzzle is hit first, so a barrel past a wall gains nothing.
func _send_bullet(direction: Vector3) -> void:
	var battle := player.battle
	var eye := player.eye()
	var far := eye + direction * 60.0
	var mask := Layers.BULLET_MASK & ~Layers.PLAYER
	var seen := battle.ray(eye, far, mask)
	var goal: Vector3 = seen["position"] if seen else far
	var tip := _muzzle.global_position
	var shoulder := player.global_position
	shoulder.y = eye.y - 0.2
	var near := battle.ray(shoulder, tip, mask)
	if near:
		battle.fire(player, shoulder, shoulder.direction_to(tip), DAMAGE, true)
		return
	var along := tip.direction_to(goal)
	if along.dot(direction) < 0.9:
		along = direction
	battle.fire(player, tip, along, DAMAGE, true)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	var free := not player.frozen and not player.at_ease and not player.insertion.hands_busy()
	lowered = not free or player.tools.is_working()
	if free:
		if Input.is_action_just_pressed("reload"):
			reload()
		if Input.is_action_just_pressed("fire_mode"):
			toggle_mode()
		if Input.is_action_just_pressed("light"):
			toggle_lamp()
		if Input.is_action_just_pressed("fire") or (automatic and Input.is_action_pressed("fire")):
			shoot()
	_update_reload(delta)
	_update_fill(delta)


func _process(delta: float) -> void:
	pose.aiming = Input.is_action_pressed("aim") and not lowered and reloading <= 0.0
	var held := pose.advance(
		delta, player.tools.is_working(), player.at_ease, player.insertion.hands_busy()
	)
	aim_amount = pose.aim
	var steady := smoothstep(0.0, 1.0, aim_amount)
	_back *= exp(-delta * 20.0)
	_rise = lerpf(_rise, 0.0, 1.0 - exp(-delta * 11.0))
	var yaw := player.rotation.y
	var pitch := player.camera.rotation.x
	var turn := Vector2(wrapf(yaw - _last_yaw, -PI, PI), pitch - _last_pitch)
	_last_yaw = yaw
	_last_pitch = pitch
	var loose := (1.0 - 0.85 * pose.stow.value) * (1.0 - pose.crowd.value)
	var motion := 0.15 if player.battle.tuning.reduce_motion else 1.0
	var drift := turn / maxf(delta * 60.0, 0.01) * motion * lerpf(0.9, 0.12, steady) * loose
	_sway = _sway.lerp(drift.limit_length(0.06), 1.0 - exp(-delta * 10.0))
	var tilt := Vector3.ZERO
	var shift := Vector3.ZERO
	if reloading > 0.0:
		var lift := sin(clampf(1.0 - reloading / 2.3, 0.0, 1.0) * PI)
		tilt = Vector3(0.18, 0.10, 0.42) * lift
		shift = Vector3(-0.03, 0.03, 0.02) * lift
	_breath += delta
	var idle := Vector3(sin(_breath * 0.9) * 0.0016, sin(_breath * 1.7) * 0.0022, 0.0)
	var stride := 1.15 if player.speed_now > 2.6 else 0.72
	_phase = fmod(_phase + delta * PI * player.speed_now / stride, TAU)
	var walk := sin(_phase) * minf(player.speed_now, 3.0) * 0.0028
	idle += Vector3(walk, absf(walk) * -0.8, walk * 0.26)
	tilt.z += walk * 1.5 * loose * motion * (1.0 - steady)
	var travel := player.global_basis.inverse() * player.velocity
	travel.y = 0.0
	_momentum = _momentum.lerp(travel, 1.0 - exp(-delta * 9.0))
	var lag := (_momentum - travel).limit_length(2.0)
	idle += lag * 0.006
	tilt += Vector3(-lag.z, 0.0, lag.x) * 0.012 * motion * loose * (1.0 - steady)
	idle *= motion * lerpf(1.0, 0.25, steady) * loose
	tilt += Vector3(_sway.y + _rise * 0.5, _sway.x, _sway.x * 0.6)
	held.origin += shift + idle + Vector3(0, 0, _back)
	_rig.transform = Transform3D(held.basis * Basis.from_euler(tilt), held.origin)
	_place_left_hand(delta)
	_update_laser()


## The rope takes precedence over the working hand and reload.
func _place_left_hand(delta: float) -> void:
	var rope := player.insertion.rope_grip()
	if rope != Vector3.INF:
		_on_rope.value = 1.
	else:
		_on_rope.follow(0., .105, delta)
	if rope != Vector3.INF or _on_rope.value > .01:
		_hand_left.set_instance_shader_parameter("rappel", 1. if rope != Vector3.INF else 0.)
	var pressure := 0.002 * aim_amount + minf(0.002, _back * 0.12)
	var home := Transform3D(Basis(), _hand_shift + Vector3(pressure, pressure, 0.0))
	var working := player.tools.is_working() and rope == Vector3.INF
	var weight := _work_hand.follow(
		1.0 if working else 0.0, .060 if player.tools.hold.held != null else .124, delta
	)
	if working:
		_restraining = player.tools.hold.held != null
		_cutting = not _restraining and player.tools.focus is Hostage
	_hook.visible = _cutting and weight > 0.33
	if weight > 0.001:
		var reach := Vector3(-0.145, -0.252 + sin(_breath * 13.0) * 0.009, -0.432)
		var wrist := Basis.from_euler(Vector3(0.24, -0.14, -0.63))
		if _cutting:
			if working:
				var point := player.camera.to_local((player.tools.focus as Hostage).restraint())
				if point.z < -0.35:
					_cut_target = point * (-0.56 / point.z)
					_cut_target.x = clampf(_cut_target.x, -0.12, 0.125)
					_cut_target.y = clampf(_cut_target.y, -0.27, 0.12)
			var axis := Vector3(0.55, 0.63 + sin(_breath * 13.0) * 0.07, -0.60).normalized()
			reach = _cut_target - axis * 0.198
			wrist = Basis(Quaternion((wrist * GRIP_AXIS).normalized(), axis)) * wrist
		if _restraining:
			if working:
				_shoulder = (player.tools.hold.shoulder())
			reach = player.camera.to_local(_shoulder).limit_length(.62)
			wrist = (
				player.camera.global_basis.inverse()
				* player.global_basis
				* Basis.from_euler(Vector3(-.14, -.32, -.94))
			)
		var hand := Transform3D(wrist, reach - wrist * PALM)
		home = home.interpolate_with(_rig.transform.affine_inverse() * hand, weight)
	if rope != Vector3.INF:
		var grip := Basis.looking_at(-PALM_NORMAL, GRIP_AXIS)
		# WHY: Looking around turns the head, even when the gripping hand is off screen.
		var upright := player.insertion.rope_basis * Basis(Vector3.UP, .52) * grip.inverse()
		var fist := Transform3D(upright, rope) * Transform3D(Basis(), -PALM)
		_rope_hand = _rig.global_transform.affine_inverse() * fist
	_hand_left.transform = home.interpolate_with(_rope_hand, _on_rope.value)


func _update_reload(delta: float) -> void:
	if reloading <= 0.0:
		return
	reloading -= delta
	var t := 1.0 - reloading / 2.3
	var out := smoothstep(0.08, 0.30, t) * (1.0 - smoothstep(0.52, 0.72, t))
	var drop := Vector3(-0.05, -0.34, 0.13) * out
	var reach := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.82, 0.97, t))
	var seat := smoothstep(0.63, 0.69, t) * (1.0 - smoothstep(0.69, 0.76, t))
	drop.y += 0.012 * seat
	_magazine.rotation.z = -out * 0.16
	_magazine.position = drop
	_hand_shift = Vector3(0.012, -0.115, 0.17) * reach + drop
	if t > 0.68 and not _swapped:
		_swapped = true
		magazines -= 1
		rounds = MAGAZINE
		player.battle.sounds.close("mag_in", -6.0)
	if reloading <= 0.0:
		_magazine.position = Vector3.ZERO
		_hand_shift = Vector3.ZERO
		player.battle.sounds.close("bolt", -8.0)


func _build_lights() -> void:
	lamp = _spot(Color(1.0, 0.95, 0.86), 4.5, 17.0, 21.0)
	lamp.visible = false
	infrared = _spot(Color(0.8, 1.0, 0.9), 0.30, 14.0, 34.0)
	infrared.visible = false
	laser = MeshInstance3D.new()
	var beam := CylinderMesh.new()
	beam.top_radius = 0.0014
	beam.bottom_radius = 0.0014
	beam.height = 1.0
	beam.radial_segments = 6
	laser.mesh = beam
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(0.10, 0.2, 0.14, 0.05)
	laser.material_override = glow
	laser_dot = MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.005
	dot.height = 0.010
	laser_dot.mesh = dot
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(0.12, 0.16, 0.13)
	laser_dot.material_override = hot
	for node: MeshInstance3D in [laser, laser_dot]:
		node.top_level = true
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _build_reticle() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0085, 0.0085)
	var mark := MeshInstance3D.new()
	mark.mesh = quad
	mark.position = _optic
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/gameplay/reticle.gdshader")
	mark.material_override = mat
	carbine.add_child(mark)
	# WHY: the weapon sits in the player's own shadow; a faint light only it can see keeps it legible.
	_fill = OmniLight3D.new()
	_fill.light_color = Color(0.80, 0.87, 1.0)
	_fill.omni_range = 1.6
	_fill.light_cull_mask = FILL_LAYER
	_fill.light_volumetric_fog_energy = 0.0
	_fill.position = Vector3(-0.35, 0.42, 0.15)
	add_child(_fill)


func _update_fill(delta: float) -> void:
	var goal := 0.30 + 0.9 * player.battle.light_at(player.eye())
	if player.tools.night_vision:
		goal *= 0.12
	_ambient = lerpf(_ambient, goal, clampf(delta * 3.0, 0.0, 1.0))
	_fill.light_energy = _ambient * 0.43


func _spot(color: Color, energy: float, reach: float, angle: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 0.8
	light.shadow_enabled = true
	light.position = (carbine.find_child("Lamp", true, false) as Node3D).position
	carbine.add_child(light)
	return light


func _update_laser() -> void:
	if not laser.visible:
		return
	var from := (carbine.find_child("Laser", true, false) as Node3D).global_position
	var end := player.eye() + player.look_direction() * 30.0
	var hit := player.battle.ray(player.eye(), end, Layers.SIGHT_MASK | Layers.PERSON)
	if hit:
		end = hit["position"]
	laser_dot.global_position = end
	var length := from.distance_to(end)
	if length < 0.05:
		return
	var along := from.direction_to(end)
	var side := along.cross(Vector3.UP).normalized()
	laser.global_transform = Transform3D(
		Basis(side, along * length, side.cross(along)), (from + end) / 2.0
	)
