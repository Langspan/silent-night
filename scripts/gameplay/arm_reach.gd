## Two-bone reach: bends one arm so its wrist lands on a point, elbow kept low and outside.
class_name ArmReach
extends RefCounted


static func solve(
	skeleton: Skeleton3D,
	bones: PackedStringArray,
	world: Vector3,
	pole: Vector3,
	weight: float = 1.0
) -> void:
	var upper := skeleton.find_bone(bones[0])
	var fore := skeleton.find_bone(bones[1])
	var hand := skeleton.find_bone(bones[2])
	var into := skeleton.global_transform.affine_inverse()
	var goal := into * world
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(fore).origin
	var wrist := skeleton.get_bone_global_pose(hand).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(wrist)
	var reach := clampf(shoulder.distance_to(goal), absf(a - b) + 0.001, (a + b) * 0.995)
	var along := shoulder.direction_to(goal)
	var side := (into.basis * pole).normalized()
	side = (side - along * side.dot(along)).normalized()
	var lead := (a * a + reach * reach - b * b) / (2.0 * reach)
	var rise := sqrt(maxf(a * a - lead * lead, 0.0))
	var bend := shoulder + along * lead + side * rise
	_swing(skeleton, upper, shoulder.direction_to(elbow), shoulder.direction_to(bend), weight)
	elbow = skeleton.get_bone_global_pose(fore).origin
	wrist = skeleton.get_bone_global_pose(hand).origin
	var end := elbow.direction_to(shoulder + along * reach)
	_swing(skeleton, fore, elbow.direction_to(wrist), end, weight)


static func _swing(
	skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, weight: float
) -> void:
	var turn := Quaternion.IDENTITY.slerp(Quaternion(from.normalized(), to.normalized()), weight)
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis
	var parent := above.orthonormalized().get_rotation_quaternion()
	var now := skeleton.get_bone_pose_rotation(bone)
	# WHY: writing only the rotation keeps the arm its own size; a whole pose grows every frame.
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turn * parent * now).normalized())
