## The rules for being seen and heard. Pure math so tests can pin the balance down.
class_name Awareness
extends RefCounted

const SIGHT_RANGE := 22.0
const HALF_VIEW := deg_to_rad(68.0)
## A window at night is a mirror from inside: someone out in the dark is hard to make out.
const THROUGH_GLASS := 0.30
const WALL_LOSS := 2.6
const FLOOR_LOSS := 4.0


## How fast a watcher notices a visible target, in awareness per second. 1.0 means fully seen.
static func sight_gain(
	distance: float, angle: float, light: float, crouched: bool, speed: float
) -> float:
	if distance > SIGHT_RANGE or absf(angle) > HALF_VIEW:
		return 1.4 if distance < 0.9 else 0.0
	var near := pow(1.0 - distance / SIGHT_RANGE, 1.6)
	var center := 1.0 - 0.65 * absf(angle) / HALF_VIEW
	var lit := 0.10 + 0.90 * clampf(light, 0.0, 1.0)
	var motion := 0.75 + 0.25 * clampf(speed / 2.0, 0.0, 2.0)
	return 3.6 * near * center * lit * motion * (0.62 if crouched else 1.0)


## Loudness left at the listener, 0 when unheard. Walls and floors swallow part of the radius.
static func hearing(radius: float, distance: float, walls: int, floors: int) -> float:
	var left := radius - distance - walls * WALL_LOSS - floors * FLOOR_LOSS
	return clampf(left / maxf(radius, 0.001), 0.0, 1.0)


## Footstep noise radius in metres for a movement speed.
static func step_radius(speed: float, crouched: bool, surface: String) -> float:
	var base := 0.9 if crouched else (3.2 if speed < 2.4 else 8.5)
	match surface:
		"carpet":
			base *= 0.55
		"tile":
			base *= 1.2
	return base
