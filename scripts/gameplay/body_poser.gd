## Everything a person's body does on top of its walking animation: holding a rifle, keeping it out
## of walls, letting it go, raising hands, being cuffed, crouching, sitting and getting up.
## Each is a weight laid over the current pose, so one can start before another has finished.
class_name BodyPoser
extends RefCounted

signal let_go(velocity: Vector3)

const SEAT_DROP := 0.17
const CROUCH_DROP := 0.52
const RELEASE := 0.26
const LEFT := ["LeftArm", "LeftForeArm", "LeftHand"]
const RIGHT := ["RightArm", "RightForeArm", "RightHand"]

var body: SoldierBody
## Seconds since giving up, or -1.
var yielding := -1.0
var sit := 0.0
var cuffed := Damped.new()
var pin_target: Captor
var snatch := 0.
var fasten := 0.
var crouch := Damped.new()
var crouch_goal := 0.0
var tuck := Damped.new()
var tuck_goal := 0.0
var recognition := 0.0
var glance := 0.0
var driving := false
var relaxed := false
var hold_signal := 0.0
var look_ahead := 0.0
var reading := false
var peering := false
var _inspect := Damped.new()
var _check := Damped.new()
var _track := Damped.new()
var _flinch := Damped.new()
var _side := 1.0
var _signal_pose := Damped.new()
var _attention := Damped.new()
var _look := Damped.new()
var _joined := Damped.new()
var _time := 0.0
var _stride := 0.0
var _was := Vector3.ZERO
var _speed := Vector3.ZERO


func _init(owner: SoldierBody) -> void:
	body = owner
	_time = owner.seed_id * 1.7


func is_disarmed() -> bool:
	return body.weapon == null


func advance(delta: float) -> void:
	_time += delta
	_inspect.follow(1.0 if peering and not body.aiming and yielding < 0 else 0.0, .26, delta)
	_check.follow(1.0 if reading and not body.aiming and yielding < 0 else 0.0, .24, delta)
	_track.follow(look_ahead, 0.065, delta)
	look_ahead = move_toward(look_ahead, 0.0, delta * 4)
	_flinch.follow(0.0, 0.145, delta)
	if hold_signal > 0.0 or _signal_pose.value > 0.001:
		hold_signal = maxf(0.0, hold_signal - delta) if not body.aiming else 0.0
		_signal_pose.follow(1.0 if hold_signal > 0.0 else 0.0, 0.105, delta)
	if relaxed:
		_attention.follow(recognition, 0.32, delta)
		_look.follow(glance, 0.20, delta)
		_joined.follow(1.0 if body.wrists_tied else 0.0, 0.14, delta)
	_stride += body.pace * delta
	crouch.follow(crouch_goal, 0.10, delta)
	cuffed.follow(
		(
			1.0
			if (
				body.in_cuffs
				or (body.get_parent() is Captor and (body.get_parent() as Captor).secured)
			)
			else 0.0
		),
		0.22,
		delta
	)
	tuck.follow(tuck_goal, 0.07 if tuck_goal > tuck.value else 0.16, delta)
	if yielding >= 0.0:
		yielding += delta
	if body.weapon != null:
		var at := body.weapon.global_position
		if delta > 0.0 and _was != Vector3.ZERO:
			_speed = _speed.lerp((at - _was) / delta, 0.5)
		_was = at
		if yielding >= RELEASE:
			drop()


## The rifle leaves the hands once, from where it was last drawn.
func drop() -> void:
	if body.weapon != null:
		let_go.emit(_speed.limit_length(1.5) - body.global_basis.z * 0.35)


func apply() -> void:
	if body.dead:
		return
	body.model.position.y = -SEAT_DROP * sit - CROUCH_DROP * crouch.value * (1.0 - sit)
	if crouch.value > 0.001:
		_crouch(crouch.value * (1.0 - sit))
	if not relaxed:
		_alert_pose()
	if relaxed:
		_loose_arms(1.0 - sit)
	if sit > 0.001:
		_seat(sit)
	if is_instance_valid(pin_target):
		_restrain()
	elif body.weapon != null:
		_hold_rifle()
	if yielding >= 0.0:
		_hands_up()
		body.show_bands(1. if body.in_cuffs else smoothstep(.47, .89, fasten))


func _hold_rifle() -> void:
	var skeleton := body.skeleton
	var facing := -body.global_basis.z
	var hand := _bone("RightHand")
	var give := smoothstep(0.0, RELEASE, yielding) if yielding > 0.0 else 0.0
	var at := hand.origin + facing * 0.07 + Vector3(0, 0.03, 0)
	var low := at + facing * 3.0 + Vector3(0, -1.5 - 4.0 * _inspect.value, 0)
	var target := low.lerp(body.aim_point, body.aim_weight * (1.0 - give))
	if at.distance_squared_to(target) < 0.05:
		target = at + facing
	var held := Transform3D(Basis.IDENTITY, at).looking_at(target, Vector3.UP)
	if give > 0.0:
		held = held.interpolate_with(_across_chest(0.20), give * 0.55)
	if tuck.value > 0.001:
		held = held.interpolate_with(_across_chest(0.12), tuck.value)
		var wrist := held.origin - facing * 0.05 - Vector3(0, 0.03, 0)
		var out := body.global_basis.x * 0.8 + Vector3.DOWN
		ArmReach.solve(skeleton, RIGHT, wrist, out, tuck.value)
	body.weapon.global_transform = held
	var support := 1.0 - smoothstep(0.04, 0.20, yielding) if yielding > 0.0 else 1.0
	if support > 0.001:
		var grip := held * Vector3(-0.035, -0.015, -0.27)
		var outside := -body.global_basis.x * 0.6 + Vector3.DOWN
		if _check.value > .001:
			var consult := body.head_position() + body.global_basis * Vector3(-.08, -.25, -.37)
			grip = grip.lerp(consult, _check.value)
		if _signal_pose.value > 0.001:
			var palm := body.head_position() + body.global_basis * Vector3(-0.29, -0.04, -0.22)
			grip = grip.lerp(palm, _signal_pose.value)
		ArmReach.solve(skeleton, LEFT, grip, outside, support)
		if _signal_pose.value > 0.001:
			_turn("LeftHand", Vector3(-0.36, 0.0, 1.52), _signal_pose.value)


## Muzzle down across the body, short enough to stand in a doorway.
func _across_chest(ahead: float) -> Transform3D:
	var facing := -body.global_basis.z
	var side := body.global_basis.x
	var drop_to := -CROUCH_DROP * crouch.value
	var at := body.global_position + facing * (ahead + 0.12) + side * 0.12
	at.y += 1.16 + drop_to
	var along := Vector3.DOWN - side * 0.34 + facing * 0.10
	return Transform3D(Basis.IDENTITY, at).looking_at(at + along, facing)


## Hands go up after the rifle is gone, the left a little before the right, and never hold still.
func _hands_up() -> void:
	var down := 1.0 - cuffed.value
	var left := smoothstep(0.24, 0.80, yielding)
	var right := smoothstep(0.31, 0.94, yielding)
	var shift := sin(smoothstep(0.12, 0.96, yielding) * PI) * down
	_turn("Spine01", Vector3(0.13, -0.12, 0.08), shift)
	var tired := sin(_time * 1.3) * 0.035
	var shake := sin(_time * 2.1 + 1.0) * 0.022
	_turn("LeftShoulder", Vector3(0, 0, 0.16), left * down)
	_turn("RightShoulder", Vector3(0, 0, -0.13), right * down)
	_raise(LEFT, Vector3(-0.31, 0.02 + tired * 0.6, 0.15), left * down)
	_raise(RIGHT, Vector3(0.29, -0.05 - shake, 0.18), right * down)
	_turn("LeftHand", Vector3(-0.36, 0.0, 1.52), left * down)
	_turn("RightHand", Vector3(-0.26, 0.0, -1.44), right * down)
	_turn("Head", Vector3(0.10 + shake, 0.06, 0.03), left * 0.8)
	_turn("Spine01", Vector3(0.05 + tired * 0.4, 0.03, 0.0), left * 0.5)
	if cuffed.value > 0.001:
		_behind_back(cuffed.value)


## Reaches a wrist to a spot beside the head: right, up and forward in metres.
func _raise(arm: PackedStringArray, beside: Vector3, weight: float) -> void:
	if weight <= 0.0:
		return
	var out := body.global_basis.x * signf(beside.x)
	var at := body.head_position() + body.global_basis * Vector3(beside.x, beside.y, -beside.z)
	ArmReach.solve(body.skeleton, arm, at, out + Vector3.DOWN * 0.7, weight)


func _behind_back(weight: float) -> void:
	if not body.in_cuffs:
		var recoil := sin(PI * smoothstep(.025, .43, yielding))
		var dip := sin(PI * smoothstep(.12, .63, yielding))
		_turn(
			"Spine01", Vector3(.056 + .24 * dip, -.145 - .32 * recoil, .035 + .18 * recoil), weight
		)
		_bend("RightShoulder", Vector3(.2, -.26, .12), recoil * weight)
		_bend(
			"Head",
			Vector3(.14 + .18 * dip, .38 + sin(_time * 1.7) * .065, -.11 - .17 * recoil),
			weight
		)
	else:
		_bend("Head", Vector3(0.34, 0, 0.04), weight)
	_cross_wrists(weight, 0.17)


## Both wrists together at the small of the back, or behind the back of the chair.
func _cross_wrists(weight: float, gap: float) -> void:
	var hips := _bone("Hips").origin
	var aft := body.global_basis.z
	for side: int in [-1, 1]:
		var across := body.global_basis.x * side
		var at := hips + aft * gap + across * 0.045 + Vector3(0, 0.07 + side * 0.012, 0)
		var arm := LEFT if side < 0 else RIGHT
		ArmReach.solve(body.skeleton, arm, at, across + aft * 0.8, weight)


func _seat(weight: float) -> void:
	var breathe := sin(_time * 1.6) * 0.02
	_bend("LeftUpLeg", Vector3(-1.42, 0, 0.12), weight)
	_bend("RightUpLeg", Vector3(-1.42, 0, -0.12), weight)
	_bend("LeftLeg", Vector3(1.5, 0, 0), weight)
	_bend("RightLeg", Vector3(1.5, 0, 0), weight)
	var lean := sin(clampf(1.0 - weight, 0.0, 1.0) * PI) * 0.45
	_bend("Spine01", Vector3(0.16 + breathe + lean + _attention.value * 0.13, 0, 0), weight)
	_bend(
		"Head",
		Vector3(
			0.36 - breathe * 1.7 - _attention.value * 0.60,
			_look.value + 0.045 * sin(_time * 1.4),
			0.10 - _attention.value * .08
		),
		weight
	)
	var lift := _attention.value * _joined.value
	var lap := _bone("Hips").origin + body.global_basis * Vector3(0, 0.14, -0.32)
	lap += body.global_basis * Vector3(0, 0.16, -0.13) * lift
	if driving:
		lap += body.global_basis * Vector3(0, .185 + .028 * sin(6.4 * _time), -.125)
		_turn("Head", Vector3(-.14, .048 * sin(2 * _time), 0), .93)
	var spacing := lerpf(0.19, 0.045, _joined.value)
	for side: int in [-1, 1]:
		var across := body.global_basis.x * side
		var arm := LEFT if side < 0 else RIGHT
		ArmReach.solve(body.skeleton, arm, lap + across * spacing, across + Vector3.DOWN, weight)


func _crouch(weight: float) -> void:
	for side: String in ["Left", "Right"]:
		var lead := 0.16 if side == "Left" else -0.16
		_turn(side + "UpLeg", Vector3(-1.42 + lead, 0, 0), weight)
		_turn(side + "Leg", Vector3(0.88 + lead, 0, 0), weight)
		_turn(side + "Foot", Vector3.ZERO, weight)
	_lean("Spine02", 0.34 * weight)
	_lean("Spine01", 0.30 * weight)


## Arms that hang and swing with the stride, for someone who is not carrying a rifle.
func _loose_arms(weight: float) -> void:
	var reach := clampf(body.pace / 2.0, 0.0, 1.0) * 0.42
	var beat := sin(_stride * 4.4)
	var breathe := sin(_time * 1.5) * 0.015
	for sign_x: float in [1.0, -1.0]:
		var side := "Left" if sign_x > 0.0 else "Right"
		var swing := beat * reach * sign_x
		_turn(side + "Shoulder", Vector3(0, 0, -0.03 * sign_x), weight)
		_turn(side + "Arm", Vector3(swing, 0, (-1.12 + breathe) * sign_x), weight)
		var bend := swing - 0.20 - maxf(-swing, 0.0) * 0.6
		_turn(side + "ForeArm", Vector3(bend, 0, -1.20 * sign_x), weight)
		_turn(side + "Hand", Vector3(bend - 0.05, 0, -1.24 * sign_x), weight)


## Sets a bone to an angle measured from its rest pose in the model's own axes.
func _turn(bone_name: String, angles: Vector3, weight: float) -> void:
	if weight <= 0.0:
		return
	var skeleton := body.skeleton
	var bone := skeleton.find_bone(bone_name)
	var rest := skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	var parent := skeleton.get_bone_parent(bone)
	var above := skeleton.get_bone_global_pose(parent).basis.orthonormalized()
	var wanted := (above.inverse() * Basis.from_euler(angles) * rest).get_rotation_quaternion()
	var now := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, now.slerp(wanted, clampf(weight, 0.0, 1.0)))


## Bends a bone from its rest pose, on top of whatever its parent is doing.
func _bend(bone_name: String, angles: Vector3, weight: float) -> void:
	var skeleton := body.skeleton
	var bone := skeleton.find_bone(bone_name)
	var above := skeleton.get_bone_parent(bone)
	var parent := skeleton.get_bone_global_rest(above).basis.orthonormalized()
	var rest := skeleton.get_bone_rest(bone).basis.orthonormalized()
	var wanted := parent.inverse() * Basis.from_euler(angles) * parent * rest
	var now := skeleton.get_bone_pose_rotation(bone)
	var goal := wanted.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, now.slerp(goal, clampf(weight, 0.0, 1.0)))


func _lean(bone_name: String, angle: float) -> void:
	var bone := body.skeleton.find_bone(bone_name)
	var pose := body.skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.RIGHT, angle) * pose.basis
	body.skeleton.set_bone_global_pose(bone, pose)


func _bone(bone_name: String) -> Transform3D:
	var skeleton := body.skeleton
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))


func hit(at: Vector3) -> void:
	_side = signf(body.to_local(at).x)
	_flinch.speed = 32.0
	for node: Node in body.model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var mat := mesh.get_surface_override_material(0) as ShaderMaterial
		if mat and mat.shader.resource_path == SoldierLook.GEAR:
			mat.set_shader_parameter("hit_side", 1.0 if _side < 0.0 else -1.0)


func _alert_pose() -> void:
	var alert := 1.0 - smoothstep(0.0, 0.6, yielding)
	var twist := _track.value * alert
	var scan := sin(_time * 1.63 + body.seed_id * 2.0) * 0.1 * (1.0 - body.aim_weight)
	var jolt := _flinch.value
	var dip := .39 * _inspect.value + tuck.value * 0.13 + minf(body.pace, 3.6) * 0.027
	_lean("Spine01", dip - jolt * 0.17)
	_turn(
		"Head",
		Vector3(
			dip * .32 - jolt * .16 + .37 * _check.value + 1.05 * _inspect.value,
			twist + scan,
			twist * 0.17 + jolt * _side * 0.17
		),
		0.79 * alert
	)


## Reach to the other skeleton only after its arms start to fold. The fixed
## upper-arm lengths matter especially when a guard backs up against a wall.
func _restrain() -> void:
	var turn := sin(PI * smoothstep(.0, .46, snatch))
	var tie := smoothstep(.1, .54, fasten)
	var draw := sin(PI * smoothstep(.54, .95, fasten))
	_bend("Spine01", Vector3(.21 + turn * .18 + tie * .2, -.20 * turn, .08), 1.)
	_bend("Head", Vector3(.16 + .37 * tie, .11, -.1), 1.)
	var rig := pin_target.body.skeleton
	for side: int in [-1, 1]:
		var first := side < 0
		var across := body.global_basis.x * side
		var side_name := "Left" if first else "Right"
		var from := rig.get_bone_global_pose(rig.find_bone(side_name + "Arm"))
		var to := rig.get_bone_global_pose(rig.find_bone(side_name + "Hand"))
		var collar := rig.global_transform * from.origin + pin_target.global_basis.z * .062
		collar.y += .026 if first else -.049
		var wrist := rig.global_transform * to.origin + pin_target.global_basis.z * .036
		var handoff := smoothstep(.19, .49, snatch) if not first else tie
		var at := (
			collar.lerp(wrist, handoff)
			+ across * (.032 + draw * .095)
			+ Vector3.UP * (.072 * draw if first else .018)
		)
		ArmReach.solve(
			body.skeleton, LEFT if first else RIGHT, at, across * 1.2 + Vector3.DOWN * .52
		)
