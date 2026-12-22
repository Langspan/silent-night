## A value that eases toward a goal from wherever it is and however fast it is already moving.
class_name Damped
extends RefCounted

var value := 0.0
var speed := 0.0


func _init(start: float = 0.0) -> void:
	value = start


## Critically damped: about 90% of the way after twice the given time, and it never overshoots.
func follow(goal: float, time: float, delta: float) -> float:
	var omega := 2.0 / maxf(time, 0.0001)
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var gap := value - goal
	var pull := (speed + omega * gap) * delta
	speed = (speed - omega * pull) * decay
	value = goal + (gap + pull) * decay
	return value
