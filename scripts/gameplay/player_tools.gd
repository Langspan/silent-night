## Hands-on work: doors, windows, charges, cuffs, zip ties, grenades and squad orders.
class_name PlayerTools
extends Node

signal prompt_changed(text: String, progress: float)
signal night_vision_changed(on: bool)
## What was on the screen when the key went down, and what the game then did ("" = refused).
signal acted(shown: String, done: String)

const WORKING := {
	"pick": "Picking the lock",
	"unbolt": "Unbolting",
	"pry": "Prying the sash",
	"cuff": "Cuffing him",
	"untie": "Cutting restraints",
	"charge": "Placing the charge",
}

var player: Player
var hold: GuardHold
var drummer: Clockwork
var toys := 2
var charges := 2
var flashbangs := 3
var night_vision := false
var focus: Node
var armed: Array[DoorUnit] = []
var _block_time := 0.0
var _picker: FocusPicker
var _offer: Interaction
var _job := ""
var _progress := 0.0
var _foley: AudioStreamPlayer
var _needed := 1.0


func _ready() -> void:
	_picker = FocusPicker.new(player)
	hold = GuardHold.new(player)


func is_working() -> bool:
	return _job != "" or (hold != null and hold.held != null)


func toggle_night_vision() -> void:
	night_vision = not night_vision
	if night_vision:
		player.battle.sounds.close("nvg_on", -14.0)
	player.hands.set_night_vision(night_vision)
	night_vision_changed.emit(night_vision)


func _physics_process(delta: float) -> void:
	if player.frozen or player.at_ease:
		hold.release()
		_cancel()
		_offer = null
		focus = null
		prompt_changed.emit("", 0.0)
		return
	_block_time = maxf(0.0, _block_time - delta)
	if hold.held != null:
		hold.move(delta)
		var guide := (
			Controls.hint("use", "Hold to cuff") + "    " + Controls.hint("grab", "Release")
		)
		prompt_changed.emit(guide if hold.held != null else "", hold.progress)
		return
	if Input.is_action_just_pressed("night_vision"):
		toggle_night_vision()
	if Input.is_action_just_pressed("go_code"):
		_go_code()
	if player.insertion.active:
		_offer = null
		focus = null
		return
	# WHY: keys act on what the last drawn frame offered; the next choice is made afterwards.
	if _job == "" and Input.is_action_just_pressed("grab"):
		var behind := hold.available()
		if behind != null:
			hold.take(behind)
			_offer = null
			focus = null
			return
	if _job != "":
		_work(delta)
	else:
		_read_keys()
	if _job == "":
		_offer = _offer_for(_picker.pick(focus))
		focus = _offer.target if _offer != null else null
	_show()


func _read_keys() -> void:
	if Input.is_action_just_pressed("toy"):
		if drummer != null and not drummer.playing:
			drummer.ring()
		elif toys > 0:
			drummer = Clockwork.send(player)
			if drummer != null:
				toys -= 1
			else:
				_block_time = 1.1
		return
	if Input.is_action_just_pressed("flash"):
		_throw()
	if Input.is_action_just_pressed("hold"):
		_squad_hold()
	var ready := _offer != null and _picker.can_reach(_offer.target, true)
	if Input.is_action_just_pressed("use") and _offer != null:
		var now := _offer_for(_offer.target) if ready else null
		var valid := now != null and now.same_as(_offer)
		acted.emit(_offer.text, _offer.action if valid else "")
		if valid:
			_use(_offer)
	if not ready:
		return
	if Input.is_action_just_pressed("order") and focus is DoorUnit:
		_squad_breach(focus as DoorUnit)
	if Input.is_action_just_pressed("kick"):
		_kick()
	if Input.is_action_just_pressed("charge") and focus is DoorUnit and charges > 0:
		var door := focus as DoorUnit
		if not door in armed and not door.destroyed:
			_begin("charge", player.battle.tuning.charge_time, "cloth")


func _show() -> void:
	if _job != "":
		prompt_changed.emit(WORKING[_job] + "...", maxf(0.001, _progress / _needed))
	else:
		var line := _offer.text if _offer != null else ""
		if line == "" and hold.available() != null:
			line = Controls.hint("grab", "Grab from behind")
		if _block_time > 0.0:
			line = "The drummer needs clear floor"
		prompt_changed.emit(line, 0.0)


func _offer_for(node: Node) -> Interaction:
	if node is DoorUnit:
		return _door_offer(node as DoorUnit)
	if node is WindowUnit:
		if (node as WindowUnit).is_open():
			return Interaction.make(node, "climb", Controls.hint("use", "Climb through"))
		var both := Controls.hint("use", "Hold to pry it open") + "   " + _kick_hint("Smash")
		return Interaction.make(node, "pry", both)
	if node is Captor:
		return Interaction.make(node, "cuff", Controls.hint("use", "Hold to cuff him"))
	return _santa_offer(node as Hostage) if node is Hostage else null


func _santa_offer(santa: Hostage) -> Interaction:
	if santa.bound:
		return Interaction.make(santa, "untie", Controls.hint("use", "Hold to free Santa"))
	if santa.waiting:
		return Interaction.make(santa, "follow", Controls.hint("use", "Follow me"))
	return Interaction.make(santa, "wait", Controls.hint("use", "Wait here"))


func _door_offer(door: DoorUnit) -> Interaction:
	if door in armed:
		return Interaction.make(door, "", Controls.hint("go_code", "Blow the charge"))
	var force := _kick_hint("Kick")
	if charges > 0:
		force += "   " + Controls.hint("charge", "Gift wrap")
	if door.locked:
		if _indoors():
			return Interaction.make(door, "unbolt", Controls.hint("use", "Hold to unbolt"))
		var pick := Controls.hint("use", "Hold to pick the lock")
		return Interaction.make(door, "pick", pick + "   " + force)
	if door.target < DoorUnit.CRACK * 0.5:
		var text := Controls.hint("use", "Crack the door") + "   " + force
		var partner := _breacher(door)
		if partner != null:
			text += "   " + Controls.hint("order", partner.call_sign + " breaches")
		return Interaction.make(door, "crack", text)
	if door.target < 0.5:
		return Interaction.make(door, "open", Controls.hint("use", "Open the door"))
	return Interaction.make(door, "close", Controls.hint("use", "Close the door"))


func _kick_hint(words: String) -> String:
	return Controls.hint("kick", words)


## Keeps to the thing it started on. Letting go, stepping away or losing it cancels.
func _work(delta: float) -> void:
	var key := "charge" if _job == "charge" else "use"
	if not Input.is_action_pressed(key) or not _picker.can_reach(focus, true):
		_cancel()
		return
	_progress += delta
	if _progress >= _needed:
		_finish()


func _use(offer: Interaction) -> void:
	var tuning := player.battle.tuning
	match offer.action:
		"unbolt":
			_begin("unbolt", 0.6, "door_latch")
		"pick":
			_begin("pick", tuning.pick_time, "pick")
		"crack", "open", "close":
			var door := offer.target as DoorUnit
			player.battle.sounds.at("door_latch", door.center(), -14.0)
			player.battle.sounds.at("door_creak", door.center(), -20.0)
			door.use()
		"climb":
			player.insertion.climb(offer.target as WindowUnit)
		"pry":
			_begin("pry", tuning.pry_time, "pry")
		"cuff":
			_begin("cuff", 1.4, "zip")
		"untie":
			_begin("untie", tuning.untie_time, "cloth")
		"follow", "wait":
			(offer.target as Hostage).waiting = offer.action == "wait"


func _indoors() -> bool:
	return player.battle.plan.room_at(player.global_position) != ""


func _begin(job: String, seconds: float, sound: String) -> void:
	_job = job
	_needed = seconds
	_progress = 0.0
	player.hands.interrupt_reload()
	_foley = player.battle.sounds.close(sound, -10.0)


func _cancel() -> void:
	if _progress < _needed and is_instance_valid(_foley):
		_foley.queue_free()
	_foley = null
	_job = ""
	_progress = 0.0


func _finish() -> void:
	match _job:
		"pick", "unbolt":
			(focus as DoorUnit).unlock()
			player.battle.sounds.at("door_latch", (focus as DoorUnit).center(), -8.0)
		"pry":
			(focus as WindowUnit).pry()
			player.battle.noise((focus as WindowUnit).center(), 3.0)
		"cuff":
			(focus as Captor).cuff()
		"untie":
			(focus as Hostage).untie()
		"charge":
			_place_charge(focus as DoorUnit)
	_cancel()


func _place_charge(door: DoorUnit) -> void:
	charges -= 1
	armed.append(door)
	var model := ToyDesign.parcel()
	door.arm(model, player.global_position)


func _kick() -> void:
	var battle := player.battle
	if focus is WindowUnit:
		var window := focus as WindowUnit
		if not window.broken:
			battle.smash_window(window, player.eye())
			battle.noise(window.center(), 19.0)
			player.jolt(0.25)
	elif focus is DoorUnit:
		var door := focus as DoorUnit
		player.jolt(0.45)
		battle.sounds.at("door_kick", door.center(), 4.0)
		var opened := door.kick(player.global_position)
		battle.noise(door.center(), 20.0, opened)
		if opened:
			battle.effects.debris(
				door.center(),
				door.through(player.eye()),
				"walnut",
				14,
				Vector3(0.09, 0.012, 0.02),
				3.5
			)


func _throw() -> void:
	if flashbangs <= 0:
		return
	flashbangs -= 1
	var battle := player.battle
	battle.sounds.close("pin", -8.0)
	battle.say("Alder", "elf_flash", player.eye(), true)
	var look := player.look_direction()
	battle.throw_flash(player.eye() + look * 0.35, look * 6.5 + Vector3(0, 1.4, 0))


## One word sets everything off together: every charge you placed, and Bravo's entry.
func _go_code() -> void:
	for door: DoorUnit in armed:
		player.battle.detonate(door, player.eye())
		player.battle.noise(door.center(), 70.0, true)
	armed.clear()
	player.battle.give_go()


func _squad_hold() -> void:
	for elf: Elf in player.battle.elves:
		if not elf.is_bravo and elf.is_alive():
			elf.toggle_hold()


func _squad_breach(door: DoorUnit) -> void:
	var partner := _breacher(door)
	if partner != null:
		partner.breach(door)


func _breacher(door: DoorUnit) -> Elf:
	if door.locked or door.destroyed or door in armed or door.target >= DoorUnit.CRACK * 0.5:
		return null
	for elf: Elf in player.battle.elves:
		if (
			not elf.is_bravo
			and elf.is_alive()
			and not elf.is_traversing()
			and elf.order != Elf.Order.ENTER
		):
			return elf
	return null
