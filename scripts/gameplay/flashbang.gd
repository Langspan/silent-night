## A stun grenade: bounces, then goes off after its fuse.
class_name Flashbang
extends RigidBody3D

const FUSE := 1.35

var battle: Battle
var _age := 0.0
var _touched := false


func launch(from: Vector3, velocity: Vector3) -> void:
	collision_layer = 0
	collision_mask = Layers.WORLD | Layers.PANEL
	mass = 0.4
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = ToyDesign.GLASS_RADIUS
	shape.shape = ball
	add_child(shape)
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 0.35
	bounce.friction = 0.8
	physics_material_override = bounce
	var model := ToyDesign.bauble()
	add_child(model)
	global_position = from
	linear_velocity = velocity
	angular_velocity = Vector3(9, 3, 7)


func _physics_process(delta: float) -> void:
	_age += delta
	if not _touched and get_contact_count() > 0:
		_touched = true
		battle.sounds.at("shell_0", global_position, 2.0)
	if _age > FUSE:
		battle.flash(global_position + Vector3(0, 0.15, 0))
		queue_free()
