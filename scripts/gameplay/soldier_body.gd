## The visible person: rigged soldier mesh dressed as an elf, a captor or Santa, plus its
## animation blending and the carbine in its hands. BodyPoser does the posing on top.
class_name SoldierBody
extends Node3D

enum Role { ELF, CAPTOR, SANTA }

const US := "res://assets/models/people/soldier_us_hq.glb"
const SANTA := "res://assets/models/people/santa.glb"
const RU := "res://assets/models/people/soldier_ru_hq.glb"
const UPPER := [
	"Spine02",
	"Spine01",
	"Spine",
	"LeftShoulder",
	"LeftArm",
	"LeftForeArm",
	"LeftHand",
	"neck",
	"Head",
	"RightShoulder",
	"RightArm",
	"RightForeArm",
	"RightHand"
]

var role := Role.ELF
var skeleton: Skeleton3D
var weapon: Node3D
var muzzle: Node3D
var model: Node3D
var poser: BodyPoser
var aim_point := Vector3.ZERO
var aiming := false
var aim_weight := 0.0
var wrists_tied := false
var in_cuffs := false
var dead := false
var pace := 0.0
var seed_id := 0
var _bands: Array[MeshInstance3D] = []
var _aim := Damped.new()
var _anim: AnimationPlayer
var _tree: AnimationTree
var _legs: AnimationNodeBlendSpace1D


static func create(kind: Role, number: int) -> SoldierBody:
	var body := SoldierBody.new()
	body.role = kind
	body.seed_id = number
	body.poser = BodyPoser.new(body)
	body.poser.relaxed = kind == Role.SANTA
	return body


func _ready() -> void:
	model = (load([US, RU, SANTA][role]) as PackedScene).instantiate() as Node3D
	model.rotation.y = PI
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	var look := SoldierLook.new(self)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		if role == Role.SANTA:
			SantaWear.apply(node as MeshInstance3D)
			node.set("visible", not node.name.contains("Icosphere"))
			node.set("gi_mode", GeometryInstance3D.GI_MODE_DISABLED)
		else:
			look.dress(node as MeshInstance3D)
	_attach_role_parts()
	_build_tree()


func _process(delta: float) -> void:
	aim_weight = _aim.follow(1.0 if aiming else 0.0, 0.07, delta)
	poser.advance(delta)


func set_motion(speed: float, delta: float) -> void:
	pace = lerpf(pace, speed, 1.0 - exp(-delta * (21.0 if speed < pace else 14.0)))
	if _tree != null and not dead:
		_tree.set("parameters/legs/blend_position", pace)
		var cadence := clampf(pace / 1.4, 0.68, 1.0) if pace > 0.06 else 1.0
		_tree.set("parameters/cadence/scale", cadence)


## Lowers the rifle, lets it fall, then raises both hands.
func give_up() -> void:
	aiming = false
	if poser.yielding < 0.0:
		poser.yielding = 0.0


func die() -> void:
	poser.drop()
	dead = true
	show_bands(0.)
	if _tree != null:
		_tree.active = false
	if _anim.has_animation("Death"):
		_anim.play("Death", 0.12, 1.25)


func head_position() -> Vector3:
	var bone := skeleton.find_bone("Head")
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


func _build_tree() -> void:
	for clip: String in ["Idle_Gun", "Idle_Gun_Pointing", "Walk", "Run"]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var graph := AnimationNodeBlendTree.new()
	_legs = AnimationNodeBlendSpace1D.new()
	_legs.min_space = 0.0
	_legs.max_space = 4.0
	for pair: Array in [["Idle_Gun", 0.0], ["Walk", 1.4], ["Run", 3.9]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = pair[0]
		_legs.add_blend_point(clip, pair[1], -1, pair[0])
	var aim := AnimationNodeAnimation.new()
	aim.animation = "Idle_Gun_Pointing"
	var mix_node := AnimationNodeBlend2.new()
	mix_node.filter_enabled = true
	var path := str(_anim.get_node(_anim.root_node).get_path_to(skeleton))
	for bone: String in UPPER:
		mix_node.set_filter_path(NodePath(path + ":" + bone), true)
	graph.add_node("legs", _legs)
	graph.add_node("aim", aim)
	graph.add_node("mix", mix_node)
	graph.add_node("cadence", AnimationNodeTimeScale.new())
	graph.connect_node("cadence", 0, "legs")
	graph.connect_node("mix", 0, "cadence")
	graph.connect_node("mix", 1, "aim")
	graph.connect_node("output", 0, "mix")
	_tree = AnimationTree.new()
	_tree.tree_root = graph
	_anim.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_anim)
	_tree.set("parameters/mix/blend_amount", 0.0 if role == Role.SANTA else 1.0)
	_tree.active = true
	_tree.mixer_applied.connect(poser.apply)


func _attach_role_parts() -> void:
	if role == Role.SANTA:
		return
	if role == Role.ELF:
		var anchor := _attach("Head", "res://assets/models/ears.glb", Vector3(0, 1.655, 0.012))
		anchor.add_child(Headset.make(seed_id))
	if role == Role.CAPTOR:
		ReturnsMask.fit(self)
	weapon = (load("res://assets/models/carbine.glb") as PackedScene).instantiate()
	Look.dress(weapon)
	if role == Role.CAPTOR:
		for node: Node in weapon.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			for i: int in part.mesh.get_surface_count():
				if part.get_surface_override_material(i) is ShaderMaterial:
					part.set_surface_override_material(i, null)
	add_child(weapon)
	muzzle = weapon.find_child("Muzzle", true, false)


## Hangs a model-space part (standing pose, metres, facing +Z) on a bone.
func _attach(bone_name: String, file: String, at: Vector3) -> Node3D:
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone_name
	skeleton.add_child(holder)
	var part := (load(file) as PackedScene).instantiate() as Node3D
	Look.dress(part)
	holder.add_child(part)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone_name))
	var to_model := skeleton_to_model()
	part.transform = (to_model * rest).affine_inverse() * Transform3D(Basis.IDENTITY, at)
	return part


func skeleton_to_model() -> Transform3D:
	var out := Transform3D.IDENTITY
	var node: Node3D = skeleton
	while node != self:
		if node.get_parent() == self:
			break
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out


## Death extends 1.4 m along local +Z. Settle along the run or beside its
## balustrade, moving only the visual rig after the weapon is released.
func fit_stairs(stair: Dictionary) -> void:
	var left := float(stair["x0"])
	var rail := float(stair["x1"])
	var top := float(stair["z_top"])
	var bottom := float(stair["z_bottom"])
	var rise := float(stair["rise"])
	var at := global_position
	if at.z < top - 0.65 or at.z > bottom + 0.3 or at.x < left or at.x > rail + 1.35:
		return
	var slope := atan2(rise, bottom - top)
	var pitch := 0.0
	var yaw := 0.0 if global_basis.z.z >= 0.0 else PI
	if at.x < rail:
		if at.z < top - 0.18 and at.y > rise - 0.2:
			yaw = PI
			at.y = rise
		else:
			var height := (bottom - at.z) * tan(slope)
			if absf(height - at.y) > 0.45:
				return
			yaw = PI if at.z > bottom - 1.6 else 0.0
			pitch = slope if yaw == 0.0 else -slope
			at.z = clampf(at.z, top + 0.04, bottom - 0.12)
			at.y = (bottom - at.z) * tan(slope) + rise / float(stair["steps"]) * 0.82
		at.x = (left + rail) * 0.5 - 0.025
	elif at.y > rise - 0.2:
		at.x = clampf(at.x, rail + 0.58, rail + 0.87)
		at.y = rise
	else:
		return
	var end := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "global_position", at, 0.39)
	tween.tween_property(
		self,
		"quaternion",
		(get_parent_node_3d().global_basis.inverse() * end).get_rotation_quaternion(),
		0.36
	)
	tween.tween_property(model, "position:y", 0.0, 0.28)
	_anim.mixer_applied.connect(_draw_in_arms)


func _draw_in_arms() -> void:
	var weight := smoothstep(0.32, 0.67, _anim.current_animation_position)
	if weight <= 0.0:
		return
	for side: float in [-1.0, 1.0]:
		var arm := BodyPoser.LEFT if side < 0.0 else BodyPoser.RIGHT
		var goal := to_global(Vector3(side * 0.29, 0.16, 0.76))
		ArmReach.solve(skeleton, arm, goal, global_basis * Vector3(side * 0.42, -1, 0), weight)


## The strap closes on the forearm just above the glove. Releasing use
## before the fastener catches removes it on the very next pose.
func show_bands(pull: float) -> void:
	if pull <= 0. or poser.cuffed.value < .81:
		for band: MeshInstance3D in _bands:
			band.hide()
		return
	if _bands.is_empty():
		var buckle := StandardMaterial3D.new()
		buckle.albedo_color = Color("c5b589")
		buckle.roughness = .46
		buckle.metallic = .39
		var strap := CylinderMesh.new()
		strap.top_radius = .056
		strap.bottom_radius = .054
		strap.height = .03
		strap.radial_segments = 20
		strap.material = buckle
		for i: int in 2:
			var band := MeshInstance3D.new()
			band.mesh = strap
			add_child(band)
			_bands.append(band)
	for i: int in 2:
		var arm := BodyPoser.LEFT if i == 0 else BodyPoser.RIGHT
		var hand := _joint(arm[2])
		var axis := hand.direction_to(_joint(arm[1]))
		var basis := Basis(Quaternion(Vector3.UP, axis))
		var radius := 1.18 - .18 * pull
		var shape := Vector3(radius, pull, radius)
		_bands[i].global_transform = Transform3D(basis.scaled_local(shape), hand + axis * .045)
		_bands[i].show()


func _joint(joint: String) -> Vector3:
	return (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(joint)).origin
	)
