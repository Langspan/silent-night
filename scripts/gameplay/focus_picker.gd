## Chooses the one thing the player is working with: near enough, in plain sight, most looked at.
class_name FocusPicker
extends RefCounted

const REACH := 1.75
## Leaving is a little harder than arriving, so small movements do not flip the choice.
const KEEP_REACH := 1.95
const KEEP_BONUS := 0.07
const LOWEST := 0.62
## Looking this straight at a door handle means the door, whoever is standing behind it.
const ON_THE_HANDLE := 0.992

var player: Player


func _init(owner: Player) -> void:
	player = owner


func pick(current: Node) -> Node:
	var best: Node = null
	var score := LOWEST
	for spot: Node in _spots():
		if not can_reach(spot, spot == current):
			continue
		var worth := _worth(spot) + (KEEP_BONUS if spot == current else 0.0)
		if worth > score:
			score = worth
			best = spot
	return best


## Still close enough and visible. Used both to choose and to keep working on something.
func can_reach(node: Node, held: bool) -> bool:
	if not is_instance_valid(node):
		return false
	var at := _spot(node)
	if at == Vector3.INF:
		return false
	var eye := player.eye()
	var flat := Vector2(at.x - eye.x, at.z - eye.z).length()
	if flat > (KEEP_REACH if held else REACH) or absf(at.y - eye.y) > 1.7:
		return false
	var hit := player.battle.ray(eye, at, Layers.SIGHT_MASK)
	if hit.is_empty():
		return true
	var seen := hit["collider"] as Node
	return seen.has_meta("door") and seen.get_meta("door") == node


func _worth(node: Node) -> float:
	var eye := player.eye()
	var look := player.look_direction()
	var aim := look.dot(eye.direction_to(_spot(node)))
	if node is DoorUnit:
		var grip := look.dot(eye.direction_to((node as DoorUnit).handle()))
		return aim + 1.0 if grip > ON_THE_HANDLE else aim
	return aim + (0.30 if node is Agent and aim > 0.72 else 0.0)


func _spots() -> Array[Node]:
	var battle := player.battle
	var out: Array[Node] = []
	out.append_array(battle.house.doors.values())
	out.append_array(battle.house.windows.values())
	out.append_array(battle.captors)
	out.append(battle.hostage)
	return out


func _spot(node: Node) -> Vector3:
	if node is DoorUnit:
		var door := node as DoorUnit
		return Vector3.INF if door.destroyed else door.center() + Vector3(0, 0.3, 0)
	if node is WindowUnit:
		return (node as WindowUnit).center()
	if node is Captor:
		var captor := node as Captor
		return captor.chest() if captor.can_be_cuffed() else Vector3.INF
	var santa := node as Hostage
	return (
		santa.eye()
		if santa.is_alive() and not santa.is_rising() and not santa.boarding
		else Vector3.INF
	)
