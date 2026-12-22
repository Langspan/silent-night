## Lets a walking body climb a low lip, such as the side of a bottom stair, the way legs would.
class_name StepUp
extends RefCounted

const HEIGHT := 0.24
const REACH := 0.06


## Call after move_and_slide with the velocity the body wanted. Lifts it onto a low ledge ahead.
static func climb(body: CharacterBody3D, want: Vector3) -> void:
	var flat := Vector3(want.x, 0.0, want.z)
	if flat.length() < 0.3 or not body.is_on_floor() or not body.is_on_wall():
		return
	var moved := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if moved.length() > flat.length() * 0.6:
		return
	var ahead := flat.normalized() * REACH
	var up := Vector3(0, HEIGHT, 0)
	if body.test_move(body.global_transform, up):
		return
	var raised := body.global_transform.translated(up)
	if body.test_move(raised, ahead):
		return
	var landing := KinematicCollision3D.new()
	if not body.test_move(raised.translated(ahead), -up, landing):
		return
	if landing.get_normal().y > 0.6:
		body.global_position += up + ahead + landing.get_travel()
