## Assembles the mayor’s lodge: visuals, colliders, doors, windows, lamps, sky, snow and nav mesh.
class_name House
extends Node3D

const EXPOSURE := 2.3
const GI_PATH := "res://assets/gi/house_gi.res"

var plan: FloorPlan
var doors: Dictionary[String, DoorUnit] = {}
var windows: Dictionary[String, WindowUnit] = {}
var lamps: Dictionary[String, OmniLight3D] = {}
var environment: Environment
var moon: DirectionalLight3D
var gi: VoxelGI
var nav: NavigationRegion3D
var grounds: Grounds


func build(floor_plan: FloorPlan) -> void:
	plan = floor_plan
	var model := (load("res://assets/models/house.glb") as PackedScene).instantiate()
	Look.dress(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_STATIC
	add_child(model)
	var estate := (load("res://assets/models/estate.glb") as PackedScene).instantiate()
	Look.dress(estate)
	for trim: String in ["WinterCeiling", "StairGarland"]:
		var ornament := estate.find_child(trim, true, false) as MeshInstance3D
		ornament.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(estate)
	_build_props()
	_interrupted_christmas()
	_build_colliders()
	for data: Dictionary in plan.openings:
		if data["kind"] == "door":
			var door := DoorUnit.new()
			door.setup(plan, data)
			doors[door.id] = door
			add_child(door)
		elif data["kind"] == "window":
			var window := WindowUnit.new()
			window.setup(plan, data)
			windows[window.id] = window
			add_child(window)
	var wreath := model.find_child("FrontWreath", true, false) as MeshInstance3D
	doors["front_door"].hang_wreath(wreath)
	_build_lights()
	_build_sky()
	grounds = Grounds.new()
	add_child(grounds)
	_build_gi()
	_build_nav()


## Which floor material is under a position, for footsteps.
func surface_at(pos: Vector3) -> String:
	var id := plan.room_at(pos)
	if id == "":
		return "snow"
	if id == "living" and absf(pos.x - 2.6) < 1.3 and absf(pos.z - 7.0) < 1.7:
		return "carpet"
	if id == "hall" and absf(pos.x - 7.8) < 0.5 and absf(pos.z - 5.6) < 3.0:
		return "carpet"
	var kind := str(plan.room(id)["floor"])
	return "wood" if kind == "oak" else kind


func _build_props() -> void:
	for prop: Dictionary in plan.raw["props"]:
		if not prop.has("model"):
			continue
		var node := prop_model(prop["model"], FloorPlan.vec(prop["size"]))
		var y := plan.base_y(int(prop["level"])) + float(prop.get("y", 0.0))
		node.position = Vector3(float(prop["x"]), y, float(prop["z"]))
		node.rotation.y = deg_to_rad(float(prop["rot"]))
		add_child(node)


## A furniture model stretched to the exact size the floor plan gives it.
static func prop_model(model: String, size: Vector3) -> Node3D:
	var path := "res://assets/models/props/%s.glb" % model
	var node := (load(path) as PackedScene).instantiate() as Node3D
	var bounds := AABB()
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		mesh.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		var box := mesh.transform * mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	node.scale = size / bounds.size
	return node


func _build_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "Colliders"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	var soft := StaticBody3D.new()
	soft.name = "SoftWalls"
	soft.collision_layer = Layers.WORLD
	soft.collision_mask = 0
	soft.set_meta("soft", true)
	add_child(soft)
	for box: Dictionary in plan.wall_boxes():
		_box(soft if box["soft"] else body, box["center"], box["size"])
	for feature: Dictionary in plan.raw["estate"]:
		var at := FloorPlan.vec(feature["at"])
		_box(body, at, FloorPlan.vec(feature["size"]))
		if feature["kind"] == "wall":
			for i: int in 17:
				_box(body, at + Vector3((i - 8) * 0.19, 1.1, 0), Vector3(0.032, 0.9, 0.032))
	_box(body, Vector3(7, -0.5, 7), Vector3(90, 1, 90))
	var st: Dictionary = plan.raw["stairs"]
	var x0 := float(st["x0"])
	var x1 := float(st["x1"])
	var top := float(st["z_top"])
	var bottom := float(st["z_bottom"])
	for rect: Rect2 in [
		Rect2(0, 0, 6, 10),
		Rect2(x1, 0, 14 - x1, 10),
		Rect2(6, 0, x1 - 6, top),
		Rect2(6, bottom, x1 - 6, 10 - bottom)
	]:
		var mid := rect.get_center()
		_box(body, Vector3(mid.x, 2.85, mid.y), Vector3(rect.size.x, 0.3, rect.size.y))
	_box(body, Vector3(7, 5.8, 5), Vector3(14, 0.2, 10))
	_ramp(body, x0, x1, bottom, top, float(st["rise"]))
	_box(body, Vector3(x1 - 0.02, 3.5, (top + bottom) / 2.0), Vector3(0.06, 1.0, bottom - top))
	_box(body, Vector3((6 + x1) / 2.0, 3.5, bottom), Vector3(x1 - 6, 1.0, 0.06))
	_box(body, Vector3(x1 - 0.03, 1.0, (top + bottom) / 2.0 - 0.6), Vector3(0.05, 2.0, 2.9))
	var ch: Dictionary = plan.raw["chimney"]
	var s: Array = ch["stack"]
	var f: Array = ch["flue"]
	var tall := float(ch["top"])
	for r: Array in [[s[0], s[1], f[0], s[3]], [f[0], s[1], f[2], f[1]], [f[0], f[3], f[2], s[3]]]:
		var size := Vector3(float(r[2]) - float(r[0]), tall, float(r[3]) - float(r[1]))
		_box(body, Vector3(float(r[0]) + size.x / 2, tall / 2, float(r[1]) + size.z / 2), size)
	_box(body, Vector3(-0.07, (1.3 + tall) / 2, 7), Vector3(0.13, tall - 1.3, 1.9))
	for prop: Dictionary in plan.raw["props"]:
		if not bool(prop["solid"]):
			continue
		var size: Array = prop["size"]
		var height := float(size[1])
		var y := plan.base_y(int(prop["level"])) + float(prop.get("y", 0.0)) + height / 2.0
		var shape := _box(
			body,
			Vector3(float(prop["x"]), y, float(prop["z"])),
			Vector3(float(size[0]), height, float(size[2]))
		)
		shape.rotation.y = deg_to_rad(float(prop["rot"]))


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	return shape


## WHY: a smooth ramp under the visible steps keeps walking and nav clean on the stairs.
func _ramp(
	body: StaticBody3D, x0: float, x1: float, bottom: float, top: float, rise: float
) -> void:
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var lead := (bottom - top) / 15.0
	hull.points = PackedVector3Array(
		[
			Vector3(x0, 0, bottom + lead),
			Vector3(x1, 0, bottom + lead),
			Vector3(x0, rise, top),
			Vector3(x1, rise, top),
			Vector3(x0, rise - 0.35, top),
			Vector3(x1, rise - 0.35, top),
			Vector3(x0, -0.2, bottom - 0.4),
			Vector3(x1, -0.2, bottom - 0.4)
		]
	)
	shape.shape = hull
	body.add_child(shape)


func _build_lights() -> void:
	for data: Dictionary in plan.raw["lights"]:
		add_lamp(data)


## The mayor's lantern, set on the floor beside the chair he tied Santa to.
func light_hostage(spot: Dictionary) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(float(spot["yaw"])))
	var at := FloorPlan.vec(spot["pos"]) + turn * Vector3(0.62, 0.0, -0.95)
	var model := prop_model("lantern_01", Vector3(0.13, 0.31, 0.1))
	add_child(model)
	model.global_position = at
	add_lamp(
		{
			"id": "mayor_lantern",
			"pos": [at.x, at.y + 0.2, at.z],
			"color": [1.0, 0.62, 0.32],
			"energy": 0.95,
			"range": 5.5
		}
	)


func add_lamp(data: Dictionary) -> void:
	var lamp := OmniLight3D.new()
	var c: Array = data["color"]
	lamp.light_color = Color(float(c[0]), float(c[1]), float(c[2]))
	lamp.light_energy = float(data["energy"])
	if data["id"] == "tree_lights":
		lamp.light_energy *= 1.65
	elif data["id"] == "landing_lantern":
		lamp.light_energy *= 1.25
	lamp.omni_range = float(data["range"])
	lamp.omni_attenuation = (
		1.22 if data["id"] in ["landing_bounce", "study_bounce", "stair_star"] else 1.35
	)
	lamp.light_size = 0.05
	lamp.shadow_enabled = (
		data["id"] not in ["tree_lights", "west_gate", "east_gate", "arch_bulbs"]
	)
	lamp.shadow_blur = 1.6
	lamp.light_volumetric_fog_energy = 0.6
	lamp.position = FloorPlan.vec(data["pos"]) + Vector3(0, 0.14, 0)
	lamps[data["id"]] = lamp
	add_child(lamp)


func _build_sky() -> void:
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.56, 0.69, 1.0)
	moon.light_energy = 0.42
	moon.rotation_degrees = Vector3(-33, 28, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 42.0
	moon.shadow_blur = 1.4
	moon.light_angular_distance = 0.6
	moon.light_volumetric_fog_energy = 1.5
	add_child(moon)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://scripts/gameplay/night_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.52, 0.72)
	environment.ambient_light_energy = 0.19
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = EXPOSURE
	environment.ssao_enabled = true
	environment.ssao_radius = 0.7
	environment.ssao_intensity = 2.4
	environment.ssao_detail = .74
	environment.ssao_light_affect = .22
	environment.ssil_enabled = true
	environment.ssil_radius = 3.0
	environment.ssr_enabled = true
	environment.glow_enabled = true
	environment.glow_intensity = 0.32
	environment.glow_hdr_threshold = 1.5
	environment.glow_bloom = 0.03
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.012
	environment.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
	environment.volumetric_fog_length = 34.0
	environment.volumetric_fog_ambient_inject = 0.0
	environment.volumetric_fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


func _build_gi() -> void:
	gi = VoxelGI.new()
	gi.size = Vector3(16.4, 9.4, 11.4)
	gi.position = Vector3(6.6, 4.2, 5.0)
	gi.subdiv = VoxelGI.SUBDIV_256
	add_child(gi)
	if ResourceLoader.exists(GI_PATH):
		gi.data = load(GI_PATH)


func _build_nav() -> void:
	nav = NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.1
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.3
	mesh.agent_height = 1.7
	mesh.agent_max_climb = 0.2
	mesh.agent_max_slope = 45.0
	# WHY: drops the walkable islands on table and sofa tops that no one can reach.
	mesh.region_min_size = 24.0
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = Layers.WORLD
	mesh.filter_baking_aabb = AABB(Vector3(-9, -0.4, -9), Vector3(32, 5.5, 37))
	nav.navigation_mesh = mesh
	add_child(nav)
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, 0.1)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.1)
	# WHY: a region bakes only its own children, and the walls and floors are its siblings.
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, self)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	nav.navigation_mesh = mesh


## A music box left playing, its wrapping trampled under the living room arch.
func _interrupted_christmas() -> void:
	var red := Color("921e20")
	var gilt := Color("dfa742")
	_piece(Vector3(2.45, 0.49, 7), Vector3(0.24, 0.11, 0.17), red)
	_piece(Vector3(2.45, 0.545, 7), Vector3(0.23, 0.012, 0.16), gilt)
	_piece(Vector3(2.58, 0.62, 7), Vector3(0.016, 0.17, 0.17), red).rotation.z = -0.24
	_piece(Vector3(2.565, 0.62, 7), Vector3(0.018, 0.145, 0.15), gilt).rotation.z = -0.24
	_piece(Vector3(2.8, 0.043, 8.48), Vector3(0.33, 0.04, 0.28), red).rotation.y = 0.4
	for i: int in 7:
		var paper := _piece(
			Vector3(2.94 + i * 0.18, 0.026, 8.76 + sin(i * 4.0) * 0.14),
			Vector3(0.23, 0.005, 0.08),
			gilt if i % 3 == 0 else red
		)
		paper.rotation = Vector3(0.14, i * 0.72, 0.08)
	var letter := MeshInstance3D.new()
	var page := PlaneMesh.new()
	page.size = Vector2(0.34, 0.239)
	letter.name = "Warrant"
	letter.mesh = page
	var paper_stock := StandardMaterial3D.new()
	paper_stock.albedo_texture = Look.texture("warrant.jpg")
	paper_stock.roughness = 0.93
	letter.material_override = paper_stock
	letter.position = Vector3(3.39, 0.023, 8.385)
	letter.rotation.y = -0.15
	letter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(letter)
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.mesh = BoxMesh.new()
	marks.instance_count = 10 * 14
	var trail := MultiMeshInstance3D.new()
	trail.multimesh = marks
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color("31201a")
	wet.roughness = 0.18
	trail.material_override = wet
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	for i: int in 10:
		var turn := clampf((i - 5.0) * 0.52, 0.0, PI / 2.0)
		var basis := Basis(Vector3.UP, turn + sin(i * 3.0) * 0.12)
		var point := Vector3(minf(6.58, 3.88 + i * 0.415), 0.005, 8.72 - maxf(0.0, i - 5.0) * 0.39)
		point += basis * Vector3(0, 0, 0.11 if i % 2 == 0 else -0.11)
		for lug: int in 14:
			var side := -1.0 if lug % 2 == 0 else 1.0
			var row := floori(lug * 0.5)
			var x := row * 0.037 - 0.125 + (0.028 if row > 1 else 0.0)
			var tread := basis * Basis(Vector3.UP, side * 0.34)
			var size := Vector3(0.024, 0.001, 0.034 if row in [0, 6] else 0.048)
			var at := point + basis * Vector3(x, 0, side * 0.024)
			marks.set_instance_transform(i * 14 + lug, Transform3D(tread.scaled_local(size), at))


func _piece(at: Vector3, extent: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = extent
	part.mesh = box
	part.position = at
	var gilt := tint.g > .5
	var finish := Look.surface("ribbon_gold" if gilt else "wrap_red")
	part.material_override = finish
	# WHY: Wrapping scraps touch the rug. Only the solid box and lid need shadow maps.
	if extent.y < .008:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part
