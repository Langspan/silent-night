## Four pairs, connected at the breast straps and clear of the boarding step.
class_name ReinTeam
extends Node3D

## The harness light only reaches the team and snow. Keep the lodge out of its shadow map.
const TEAM_LIGHT := 1 << 10
const TEAM := preload("res://assets/models/winter_team.glb")
const FUR := preload("res://scripts/gameplay/winter_coat.gdshader")
const FOG := preload("res://scripts/gameplay/cold_air.gdshader")

var heads: Array[Node3D] = []
var animals: Array[Node3D] = []
var harness := MeshInstance3D.new()
var shadows := MeshInstance3D.new()
var _puffs: Array[MeshInstance3D] = []
var _time := 0.0
var _tack := SurfaceTool.new()
var _breath := QuadMesh.new()


func hitch(sleigh: Node3D, grounds: Grounds) -> void:
	sleigh.add_child(self)
	name = "FlightTeam"
	_breath.size = Vector2(.54, .34)
	var vapour := ShaderMaterial.new()
	vapour.shader = FOG
	_breath.material = vapour
	_tack.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prints := SurfaceTool.new()
	prints.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1, 1]:
		var last := Vector3(side * .535, 1.19, -1.56)
		for pair: int in 4:
			var animal := TEAM.instantiate() as Node3D
			var index := heads.size()
			add_child(animal)
			animals.append(animal)
			animal.name = "Reindeer%d" % index
			var at := Vector3(
				side * (.661 + .052 * sin(index)), 0, -3.27 - pair * 2.37 + .12 * sin(index * 2.0)
			)
			var world := global_transform * at
			at.y = grounds.height(world.x, world.z) - sleigh.global_position.y - .025
			animal.position = at
			animal.rotation.y = .065 * sin(index * 4.3)
			var size := .942 + sin(4.7 * index) * .045
			animal.scale = Vector3.ONE * size
			_fit(animal, index)
			var point := animal.transform * Vector3(side * .244, 1.01, -.215)
			_shade(prints, animal, grounds, Vector3.ZERO, Vector2(.58, 1.16), .37)
			for leg: int in [-1, 1]:
				for end: int in [-1, 1]:
					var z := .478 + .068 * leg if end == 1 else -.43 - .06 * leg
					_shade(
						prints, animal, grounds, Vector3(.146 * leg, 0, z), Vector2(.175, .21), .64
					)
			_trace(last, point)
			last = point
	shadows.mesh = prints.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	shadows.material_override = mat
	shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadows)
	_tack.generate_normals()
	harness.mesh = _tack.commit()
	harness.layers |= TEAM_LIGHT
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("622219")
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	harness.material_override = leather
	leather.roughness = .48
	add_child(harness)
	_light(Vector3(2.45, 2.75, -8.15), Color(1, .64, .35), 2.7, true)
	_light(Vector3(-2.9, 3.45, -11.9), Color(.49, .68, 1), 1.88, false)


func _fit(animal: Node3D, index: int) -> void:
	var coat := ShaderMaterial.new()
	coat.shader = FUR
	coat.set_shader_parameter("shade", .82 + .34 * sin(4.2 * index))
	for part: Node in animal.get_children():
		if part is MeshInstance3D:
			var mesh := part as MeshInstance3D
			mesh.material_override = coat
			mesh.layers |= TEAM_LIGHT
			if mesh.name == "Stag":
				mesh.extra_cull_margin = .65
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var head := animal.get_node("Crown") as Node3D
	heads.append(head)
	for id: String in ["EarL", "EarR"]:
		var ear := animal.get_node(id) as Node3D
		ear.reparent(head)
	var puff := MeshInstance3D.new()
	puff.mesh = _breath
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(puff)
	_puffs.append(puff)
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.WORLD
	var form := BoxShape3D.new()
	form.size = Vector3(.52, 1.31, 1.63)
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position = Vector3(0, .65, -.06)
	solid.add_child(shape)
	animal.add_child(solid)


func _light(at: Vector3, tint: Color, energy: float, casts: bool) -> void:
	var light: Light3D = SpotLight3D.new() if casts else OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.light_volumetric_fog_energy = 0
	if light is SpotLight3D:
		light.spot_range = 7.6
		light.spot_angle = 66.
		light.spot_angle_attenuation = .42
	else:
		(light as OmniLight3D).omni_range = 6.55
	light.shadow_enabled = casts
	light.light_cull_mask = TEAM_LIGHT
	light.shadow_caster_mask = TEAM_LIGHT
	light.shadow_blur = 1.35
	light.light_size = .12
	light.distance_fade_enabled = true
	light.distance_fade_begin = 22.
	light.distance_fade_shadow = 16.
	light.distance_fade_length = 7.
	light.position = at
	add_child(light)
	if casts:
		light.look_at(to_global(Vector3(0., .57, -8.2)), Vector3.UP)


func _trace(first: Vector3, last: Vector3) -> void:
	var a := first
	for i: int in range(1, 13):
		var t := i / 12.0
		var b := first.lerp(last, t) - Vector3.UP * sin(PI * t) * .121
		for off: Vector3 in [Vector3.UP * .014, Vector3.RIGHT * .01]:
			for v: Vector3 in [a - off, a + off, b - off, b - off, a + off, b + off]:
				_tack.add_vertex(v)
		a = b


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(global_position) > 625:
		return
	for i: int in heads.size():
		var head := heads[i]
		var t := _time * (.93 + .08 * sin(i)) + i * 3.61
		var snort := fposmod(t, 3.48)
		var bend := pow(maxf(0, sin(.91 * t)), 5)
		head.rotation.x = -.26 * bend + .028 * sin(t * 2.2)
		head.rotation.y = .18 * sin(t * .83) + .13 * sin(t * .45) + .22 * bend
		head.rotation.z = .06 * sin(t * 1.3)
		for side: int in 2:
			var twitch := maxf(0, cos(2.64 * t + side * .82))
			(head.get_child(side) as Node3D).rotation.x = .52 * pow(twitch, 16)
		var puff := _puffs[i]
		puff.visible = snort < 1.15
		if puff.visible:
			puff.position = Vector3(.026 * sin(t), -.112 + .074 * snort, -.477 - .29 * snort)
			puff.scale = Vector3.ONE * (.25 + .94 * snort)
			puff.set_instance_shader_parameter("density", .36 * sin(PI * snort / 1.15))


## Batch the hoof contact shadows and conform them to the uneven snow.
func _shade(
	tool: SurfaceTool,
	animal: Node3D,
	grounds: Grounds,
	offset: Vector3,
	radii: Vector2,
	opacity: float
) -> void:
	for i: int in 18:
		for ring: int in 3:
			for step: Vector2 in [
				Vector2(0, 0),
				Vector2(1, 0),
				Vector2(0, 1),
				Vector2(0, 1),
				Vector2(1, 0),
				Vector2(1, 1)
			]:
				var a := (i + step.x) * TAU / 18
				var r := (ring + step.y) / 3.
				var point := offset + Vector3(radii.x * cos(a), 0, radii.y * sin(a)) * r
				var at := animal.to_global(point)
				at.y = grounds.height(at.x, at.z) + .022
				tool.set_color(Color(.006, .012, .024, opacity * pow(1. - r, 1.43)))
				tool.add_vertex(to_local(at))


func lift_off() -> void:
	set_process(false)
	for puff: MeshInstance3D in _puffs:
		puff.hide()
