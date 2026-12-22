## One thing the player can do right now: what to, which action, and the words on the screen.
## The prompt and the key both read this object, so they cannot disagree.
class_name Interaction
extends RefCounted

var target: Node
var action := ""
var text := ""


static func make(what: Node, does: String, words: String) -> Interaction:
	var out := Interaction.new()
	out.target = what
	out.action = does
	out.text = words
	return out


func same_as(other: Interaction) -> bool:
	return other != null and other.target == target and other.action == action
