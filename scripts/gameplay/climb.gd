## Moves a body along a set path the way walking does: every step is swept against the world, so
## a scripted entry can never carry anyone through a wall, a rail or a closed door.
class_name Climb
extends RefCounted

## Longest anyone waits, pushed up against something, before giving up on the path.
const PATIENCE := 1.2

var points: Array[Vector3] = []
## Capsule height wanted while heading to each point.
var heights: Array[float] = []
var stuck := 0.0


func add(at: Vector3, tall: float) -> void:
	points.append(at)
	heights.append(tall)


func is_done() -> bool:
	return points.is_empty()


func height() -> float:
	return heights[0] if not heights.is_empty() else 0.0


## Up to the sill outside, through the gap low, and down onto the floor inside.
static func over_sill(window: WindowUnit, from: Vector3, landing: Vector3, side: float) -> Climb:
	var path := Climb.new()
	var inward := window.through(from)
	var across := window.global_basis.x * side
	var sill := window.global_position + across + Vector3(0, 0.05, 0)
	var low := minf(1.15, window.gap_height() - 0.12)
	var outside := sill - inward * 0.62
	if from.y < sill.y - 0.3:
		path.add(Vector3(outside.x, from.y, outside.z), 1.75)
	path.add(outside, low)
	path.add(sill + inward * 0.62, low)
	path.add(landing, 1.75)
	return path


## Moves one tick. Returns false once the way has been blocked for too long.
func step(body: CharacterBody3D, speed: float, delta: float) -> bool:
	if points.is_empty():
		return true
	var mask := body.collision_mask
	body.collision_mask = Layers.CLIMB_MASK
	var before := body.global_position
	var motion := before.move_toward(points[0], speed * delta) - before
	var hit := body.move_and_collide(motion)
	if hit != null:
		body.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	body.collision_mask = mask
	if body.global_position.distance_to(points[0]) < 0.03:
		points.remove_at(0)
		heights.remove_at(0)
		stuck = 0.0
		return true
	var moved := body.global_position.distance_to(before)
	stuck = stuck + delta if moved < motion.length() * 0.2 else 0.0
	return stuck < PATIENCE
