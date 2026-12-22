## The only thing that decides where the first-person rifle is. Every pose is a weight that eases
## from its current value and speed, so no job, cancel or interruption can make the rifle jump.
class_name WeaponPose
extends RefCounted

const READY := Vector3(0.105, -0.185, -0.235)
const EYE_RELIEF := 0.20
const SHOULDER := Vector3(0.0, -0.20, 0.0)
const BREECH := Vector3(0, 0.055, -0.10)
const TIP := Vector3(0, 0.055, -0.84)
const BARREL := 0.035
const STEPS := 8

var aim := 0.0
var aiming := false
var tuck := Damped.new()
var carry := Damped.new()
var stow := Damped.new()
var crowd := Damped.new()
var player: Player
var sights := Vector3.ZERO
var _shoulder := Damped.new()
var _ball := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _init(owner: Player, optic: Vector3) -> void:
	player = owner
	sights = Vector3(-optic.x, -optic.y, -EYE_RELIEF - optic.z)
	_query.shape = _ball
	_query.collision_mask = Layers.BARREL_MASK


## True when the muzzle is where the sights say it is, near enough to shoot.
func on_target() -> bool:
	return crowd.value < 0.3 and tuck.value < 0.35 and carry.value < 0.2 and stow.value < 0.1


## working: both hands are needed. at_ease: the mission is over. stowed: on a rope in the flue.
func advance(delta: float, working: bool, at_ease: bool, stowed: bool) -> Transform3D:
	var raise := aiming and not working and crowd.value < 0.5
	aim = _shoulder.follow(1.0 if raise else 0.0, 0.072, delta)
	tuck.follow(1.0 if working and not stowed else 0.0, 0.10, delta)
	carry.follow(1.0 if at_ease else 0.0, 0.18, delta)
	stow.follow(1.0 if stowed else 0.0, 0.11, delta)
	var pose := _open_pose()
	var need := _needed(pose)
	crowd.follow(need, 0.035 if need > crowd.value else 0.11, delta)
	# WHY: Keep the slung rifle below the eye during rope work and close interactions.
	return pose.interpolate_with(_upright(), crowd.value * (1.0 - maxf(stow.value, tuck.value)))


## Everything except being crowded by a wall.
func _open_pose() -> Transform3D:
	var ready := _make(READY, Vector3(0.0, 0.035, 0.0))
	var pose := ready.interpolate_with(_make(sights, Vector3.ZERO), smoothstep(0.0, 1.0, aim))
	pose = pose.interpolate_with(
		_make(Vector3(0.15, -0.38, -0.14), Vector3(-0.88, 0.32, 0.28)), tuck.value
	)
	pose = pose.interpolate_with(
		_make(Vector3(0.10, -0.30, -0.20), Vector3(-0.42, 0.62, 0.18)), carry.value
	)
	return pose.interpolate_with(_slung(), stow.value)


## Held upright against the chest: the most compact the rifle can be. It is fixed to the body, not
## the eyes, so it stays inside the player's own space while looking up, down or leaning.
func _upright() -> Transform3D:
	var body := player.global_transform
	body.origin.y = player.eye().y
	var chest := body * _make(Vector3(0.10, -0.36, -0.11), Vector3(1.44, 0.0, 0.5))
	return player.camera.global_transform.affine_inverse() * chest


## Behind the right hip, clear of the support arm when looking down the rope.
func _slung() -> Transform3D:
	var body := player.global_transform
	body.origin.y = player.eye().y
	var hip := body * _make(Vector3(0.26, -0.56, 0.20), Vector3(-1.44, 0.0, -0.35))
	return player.camera.global_transform.affine_inverse() * hip


## How far toward upright the rifle must go for the barrel to clear everything near it.
func _needed(pose: Transform3D) -> float:
	var margin := BARREL if crowd.value < 0.02 else BARREL * 2.0
	if _clear(pose, margin):
		return 0.0
	var tight := _upright()
	for i: int in range(1, STEPS):
		var share := float(i) / STEPS
		if _clear(pose.interpolate_with(tight, share), margin):
			return minf(1.0, share + 0.06)
	return 1.0


## Starts from the shoulder, inside the body, so a muzzle already past a thin wall still counts.
func _clear(pose: Transform3D, margin: float) -> bool:
	var eye := player.camera.global_transform
	var breech := eye * (pose * BREECH)
	var tip := eye * (pose * TIP)
	var shoulder := player.global_position
	shoulder.y = (eye * SHOULDER).y
	if player.battle.ray(shoulder, breech, Layers.BARREL_MASK):
		return false
	# WHY: a sweep ignores anything it starts inside, so where it starts is checked on its own.
	if player.battle.ray(breech, tip, Layers.BARREL_MASK):
		return false
	_ball.radius = margin
	_query.transform = Transform3D(Basis(), breech)
	_query.motion = tip - breech
	var safe := player.get_world_3d().direct_space_state.cast_motion(_query)
	return safe.is_empty() or safe[0] >= 0.999


static func _make(at: Vector3, turn: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), at)
