## The yard: drifted snow, the spruce line, falling snow and the sleigh that takes Santa home.
class_name Grounds
extends Node3D

const SIZE := 84.0
const STEP := 0.7
const TREES := [
	"res://assets/models/nature/conifer_spruce_01.glb",
	"res://assets/models/nature/conifer_spruce_02.glb",
	"res://assets/models/nature/conifer_pine_01.glb",
]

var snowfall: GPUParticles3D
var _sleigh: Node3D
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.seed = 24
	_noise.frequency = 0.06
	_build_snow()
	_build_trees()
	_build_snowfall()
	_build_sleigh(Vector3(7.3, 0.0, 26.8))


## Visible drift height. Flat where people walk so feet stay on the snow.
func height(x: float, z: float) -> float:
	var out := maxf(maxf(-x, x - 14.0), maxf(-z, z - 10.0))
	if out < 0.0:
		return -0.12
	var path := minf(absf(x - 7.3) - 1.0, 99.0) if z > 10.0 else 99.0
	var drift := _noise.get_noise_2d(x * 3.0, z * 3.0) * 0.05
	var far := smoothstep(15.0, 30.0, out) * (0.5 + _noise.get_noise_2d(x, z) * 1.6)
	var bank := 0.10 * exp(-out * 2.4)
	var worn := 0.04 * (1.0 - smoothstep(-0.2, 0.5, path))
	return drift * 0.6 + bank + far - worn


func _build_snow() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := int(SIZE / STEP)
	for j: int in count + 1:
		for i: int in count + 1:
			var x := 7.0 - SIZE / 2.0 + i * STEP
			var z := 9.0 - SIZE / 2.0 + j * STEP
			tool.set_uv(Vector2(x, z))
			tool.add_vertex(Vector3(x, height(x, z), z))
	for j: int in count:
		for i: int in count:
			var a := j * (count + 1) + i
			for k: int in [a, a + 1, a + count + 1, a + 1, a + count + 2, a + count + 1]:
				tool.add_index(k)
	tool.generate_normals()
	tool.generate_tangents()
	var snow := MeshInstance3D.new()
	snow.mesh = tool.commit()
	snow.layers |= ReinTeam.TEAM_LIGHT
	snow.material_override = Look.surface("snow")
	snow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(snow)


func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1224
	var placed := 0
	while placed < 130:
		var a := rng.randf() * TAU
		var r := rng.randf_range(19.0, 40.0)
		var at := Vector3(7.0 + cos(a) * r, 0, 7.0 + sin(a) * r)
		if at.z > 11.5 and at.z < 21.5 and at.x > -5.0 and at.x < 20.0:
			continue
		if at.z > 19.0 and at.z < 29.0 and at.x > -6.5 and at.x < 6.2:
			continue
		if absf(at.x - 7.3) < 3.4 and at.z > 0.0 and at.z < 32.0:
			continue
		var tree := (load(TREES[placed % 3]) as PackedScene).instantiate() as Node3D
		at.y = height(at.x, at.z) - 0.1
		tree.position = at
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.7)
		for node: Node in tree.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(tree)
		placed += 1


func _build_snowfall() -> void:
	snowfall = GPUParticles3D.new()
	snowfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snowfall.amount = 5200
	snowfall.lifetime = 9.0
	snowfall.preprocess = 9.0
	snowfall.position = Vector3(7, 9.5, 8)
	snowfall.visibility_aabb = AABB(Vector3(-24, -12, -24), Vector3(48, 24, 48))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(22, 1, 22)
	motion.direction = Vector3(0.35, -1, 0.1)
	motion.spread = 9.0
	motion.initial_velocity_min = 0.8
	motion.initial_velocity_max = 1.3
	motion.gravity = Vector3.ZERO
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.5
	motion.turbulence_noise_scale = 2.0
	motion.scale_min = 0.5
	motion.scale_max = 1.4
	motion.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	snowfall.process_material = motion
	var flake := QuadMesh.new()
	flake.size = Vector2(0.018, 0.018)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.20, 0.25, 0.36, 0.7)
	flake.material = mat
	snowfall.draw_pass_1 = flake
	add_child(snowfall)
	for box: AABB in [
		AABB(Vector3(-0.7, -0.5, -0.7), Vector3(15.4, 7.6, 11.4)),
		AABB(Vector3(5.8, -0.5, 10), Vector3(3.0, 3.2, 1.9))
	]:
		var roof := GPUParticlesCollisionBox3D.new()
		roof.size = box.size
		roof.position = box.get_center()
		add_child(roof)


## Where Santa sits, facing forward.
func seat() -> Transform3D:
	return _sleigh.global_transform.translated_local(Vector3(0, 0.49, 0.42)).orthonormalized()


## Turned three-quarters to the path so the curl of the runners reads from the porch.
func _build_sleigh(at: Vector3) -> void:
	_sleigh = (load("res://assets/models/sleigh.glb") as PackedScene).instantiate() as Node3D
	_sleigh.position = at + Vector3(0, height(at.x, at.z) - 0.02, 0)
	_sleigh.rotation.y = deg_to_rad(62.0)
	add_child(_sleigh)
	Look.dress(_sleigh)
	for node: Node in _sleigh.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.WORLD
	for box: AABB in [
		AABB(Vector3(-0.66, 0, -1.3), Vector3(1.32, 1.0, 2.5)),
		AABB(Vector3(-0.66, 0, 0.85), Vector3(1.32, 1.6, 0.5)),
		AABB(Vector3(-0.56, 0, -1.95), Vector3(1.12, 1.1, 0.7)),
	]:
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = box.size
		shape.shape = form
		shape.position = box.get_center()
		solid.add_child(shape)
	_sleigh.add_child(solid)
	_light_sleigh()
	ReinTeam.new().hitch(_sleigh, self)
	for side: float in [-0.5, 0.5]:
		_build_track(side)


func _light_sleigh() -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.68, 0.34)
	lamp.light_energy = 1.85
	lamp.omni_range = 7.0
	lamp.omni_attenuation = 1.3
	lamp.light_volumetric_fog_energy = 2.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, 1.36, -1.72)
	_sleigh.add_child(lamp)
	_stand_lantern(Vector3(1.55, 0, -0.95), 1.1)
	_stand_lantern(Vector3(1.75, 0, 1.35), 0.8)


## Two lanterns on the snow light the side people walk up to, and show where to bring him.
func _stand_lantern(beside: Vector3, strength: float) -> void:
	var at := _sleigh.global_transform * beside
	at.y = height(at.x, at.z)
	var lantern := House.prop_model("lantern_01", Vector3(0.16, 0.34, 0.16))
	add_child(lantern)
	lantern.global_position = at
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.64, 0.30)
	glow.light_energy = strength
	glow.omni_range = 5.5
	glow.omni_attenuation = 1.2
	# WHY: The two low pools are fills. The prow lantern casts the runner shadow.
	glow.shadow_enabled = false
	add_child(glow)
	glow.global_position = at + Vector3(0, 0.42, 0)


## A groove with a pushed-up lip either side, running back from one runner.
func _build_track(side: float) -> void:
	var profile: Array[Vector2] = [
		Vector2(-0.13, -0.01),
		Vector2(-0.075, 0.032),
		Vector2(-0.04, 0.006),
		Vector2(0.04, 0.006),
		Vector2(0.075, 0.032),
		Vector2(0.13, -0.01),
	]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 60
	for i: int in count + 1:
		var along := lerpf(-1.0, 13.0, i / float(count))
		for point: Vector2 in profile:
			var at := _sleigh.global_transform * Vector3(side + point.x, 0, along)
			at.y = height(at.x, at.z) + point.y
			tool.set_uv(Vector2(at.x, at.z))
			tool.add_vertex(at)
	var wide := profile.size()
	for i: int in count:
		for k: int in wide - 1:
			var a := i * wide + k
			for n: int in [a, a + 1, a + wide, a + 1, a + wide + 1, a + wide]:
				tool.add_index(n)
	tool.generate_normals()
	tool.generate_tangents()
	var track := MeshInstance3D.new()
	track.mesh = tool.commit()
	track.material_override = Look.surface("snow")
	track.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(track)


func carriage() -> Node3D:
	return _sleigh
