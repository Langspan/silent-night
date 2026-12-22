## A handful of small rigid chunks simulated by hand, so one breach can throw dozens cheaply.
class_name DebrisCloud
extends MultiMeshInstance3D

const SETTLE := 6.0

var _velocity: PackedVector3Array = []
var _spin: PackedVector3Array = []
var _floor: PackedFloat32Array = []
var _age := 0.0


func start(
	at: Vector3,
	direction: Vector3,
	material: Material,
	count: int,
	size: Vector3,
	speed: float,
	window: WindowUnit = null
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 977.0 + at.z * 331.0) + Engine.get_physics_frames()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var prism := PrismMesh.new()
	prism.size = size
	multimesh.mesh = prism
	multimesh.instance_count = count
	material_override = material
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(at - Vector3.ONE * 9.0, Vector3.ONE * 18.0)
	var space := get_world_3d().direct_space_state
	for i: int in count:
		var spot := at
		if window != null:
			spot += window.global_basis.x * rng.randf_range(-0.48, 0.48) * window.width
			spot += Vector3.UP * rng.randf_range(-0.48, 0.48) * window.height
		var scatter := Vector3(rng.randfn(0, 0.45), rng.randfn(0.1, 0.4), rng.randfn(0, 0.45))
		var velocity := (direction + scatter) * speed * rng.randf_range(0.25, 1.0)
		_velocity.append(velocity)
		_spin.append(Vector3(rng.randfn(0, 9), rng.randfn(0, 9), rng.randfn(0, 9)))
		var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		var grow := rng.randf_range(0.35, 1.4)
		if count == 1:
			grow = 1.0
		multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * grow), spot))
		var land := spot + velocity * 0.45
		var query := PhysicsRayQueryParameters3D.create(
			spot, Vector3(land.x, spot.y - 4.0, land.z), Layers.WORLD
		)
		var hit := space.intersect_ray(query)
		_floor.append((hit["position"] as Vector3).y + 0.006 if hit else 0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age > SETTLE:
		set_process(false)
		return
	for i: int in multimesh.instance_count:
		var velocity := _velocity[i]
		if velocity == Vector3.ZERO:
			continue
		var place := multimesh.get_instance_transform(i)
		velocity.y -= 9.8 * delta
		place.origin += velocity * delta
		var spin := _spin[i] * delta
		place.basis = Basis.from_euler(spin) * place.basis
		if place.origin.y < _floor[i]:
			place.origin.y = _floor[i]
			if absf(velocity.y) < 0.9:
				velocity = Vector3.ZERO
				var flat := place.basis.get_scale()
				place.basis = Basis.from_euler(Vector3(PI / 2.0, spin.y * 90.0, 0)).scaled(flat)
			else:
				velocity = Vector3(velocity.x * 0.45, -velocity.y * 0.28, velocity.z * 0.45)
				_spin[i] *= 0.5
		_velocity[i] = velocity
		multimesh.set_instance_transform(i, place)
