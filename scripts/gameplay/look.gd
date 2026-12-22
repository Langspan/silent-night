## The one place that decides what every surface is made of. Meshes from Blender carry only
## material names; this maps those names to real materials.
class_name Look
extends RefCounted

const TEX := "res://assets/textures/"
## name -> [texture set, tint, metres per tile, roughness scale]
const SURFACES := {
	"oak": ["oak", Color(1, 1, 1), 1.15, 1.0],
	"walnut": ["walnut", Color(1.25, 1.2, 1.15), 0.7, 0.95],
	"panel": ["panel", Color(1.2, 1.15, 1.1), 1.0, 1.0],
	"siding": ["siding", Color(1, 1, 1), 1.4, 1.0],
	"paper_green": ["paper_green", Color(1.15, 1.15, 1.15), 0.9, 1.0],
	"paper_red": ["paper_red", Color(1.1, 1.1, 1.1), 0.9, 1.0],
	"paper_blue": ["paper_blue", Color(0.9, 0.9, 0.9), 0.9, 1.0],
	"plaster": ["plaster", Color(0.95, 0.93, 0.9), 2.0, 1.0],
	"trim": ["plaster", Color(1.12, 1.1, 1.04), 1.1, 0.62],
	"brick": ["brick", Color(1, 1, 1), 0.9, 1.0],
	"brick_soot": ["brick", Color(0.42, 0.38, 0.36), 0.9, 1.0],
	"stone": ["tile", Color(0.55, 0.55, 0.56), 3.6, 1.0],
	"tile": ["tile", Color(1, 1, 1), 1.8, 1.0],
	"carpet": ["carpet", Color(0.95, 0.9, 0.85), 0.8, 1.0],
	"rug": ["carpet", Color(1.7, 0.42, 0.36), 0.5, 1.0],
	"rug_border": ["carpet", Color(1.9, 1.5, 0.9), 0.5, 1.0],
	"runner": ["carpet", Color(1.5, 0.36, 0.32), 0.5, 1.0],
	"snow": ["snow", Color(1, 1, 1), 2.6, 1.0],
	"shingle": ["shingle", Color(1, 1, 1), 1.6, 1.0],
	"steel": ["steel", Color(1, 1, 1), 0.4, 1.0],
	"brass": ["steel", Color(1.35, 0.95, 0.42), 0.3, 0.85],
	"leather_brown": ["leather", Color(0.15, 0.065, 0.034), 0.45, 1.0],
	"belt": ["leather", Color(0.025, 0.022, 0.02), 0.2, 0.9],
	"glove": ["leather", Color(0.045, 0.046, 0.05), 0.12, 1.15],
	"knuckle": ["leather", Color(0.022, 0.022, 0.024), 0.05, 0.68],
	"rubber": ["leather", Color(0.022, 0.022, 0.023), 0.05, 1.5],
	"polymer": ["leather", Color(0.03, 0.03, 0.032), 0.05, 1.15],
	"polymer_tan": ["leather", Color(0.23, 0.18, 0.115), 0.05, 1.3],
	"gun_black": ["steel", Color(0.055, 0.056, 0.06), 0.1, 0.83],
	"gun_steel": ["steel", Color(0.5, 0.5, 0.52), 0.1, 0.8],
	"gear_black": ["leather", Color(0.03, 0.031, 0.034), 0.2, 1.1],
	"enamel": ["plaster", Color(1.15, 1.14, 1.08), 1.5, 0.35],
	"cab_paint": ["plaster", Color(0.62, 0.72, 0.64), 0.9, 0.6],
	"door_red": ["plaster", Color(0.36, 0.045, 0.04), 1.0, 0.55],
	"ceramic": ["plaster", Color(1.2, 1.18, 1.1), 1.0, 0.22],
	"wool_red": ["fabric", Color(0.36, 0.022, 0.026), 0.14, 1.0],
	"wool_white": ["fabric", Color(0.82, 0.8, 0.76), 0.14, 1.0],
	"wool_grey": ["fabric", Color(0.1, 0.105, 0.115), 0.14, 1.0],
	"fabric_red": ["fabric", Color(0.3, 0.02, 0.022), 0.2, 1.0],
	"santa_red": ["fabric", Color(0.34, 0.012, 0.018), 0.16, 1.0],
	"sleeve": ["fabric", Color(0.60, 0.62, 0.63), 0.11, 1.0],
	"strap": ["fabric", Color(0.06, 0.085, 0.06), 0.05, 1.0],
	"canvas_green": ["fabric", Color(0.12, 0.14, 0.085), 0.2, 1.0],
	"linen": ["fabric", Color(0.72, 0.7, 0.66), 0.3, 1.0],
	"quilt": ["fabric", Color(0.2, 0.26, 0.33), 0.35, 1.0],
	"case_green": ["leather", Color(0.1, 0.12, 0.075), 0.3, 1.2],
	"cardboard": ["fabric", Color(0.42, 0.29, 0.17), 0.5, 1.0],
	"tape": ["leather", Color(0.45, 0.33, 0.2), 0.4, 0.6],
	"paper": ["plaster", Color(1.35, 1.32, 1.22), 1.0, 1.0],
	"wax": ["plaster", Color(1.3, 1.24, 1.08), 1.0, 0.55],
	"book_a": ["fabric", Color(0.24, 0.05, 0.04), 0.1, 0.9],
	"book_b": ["fabric", Color(0.05, 0.12, 0.09), 0.1, 0.9],
	"book_c": ["fabric", Color(0.06, 0.08, 0.17), 0.1, 0.9],
	"book_d": ["fabric", Color(0.33, 0.24, 0.13), 0.1, 0.9],
	"wrap_red": ["leather", Color(0.4, 0.02, 0.025), 0.4, 0.55],
	"wrap_green": ["leather", Color(0.025, 0.14, 0.06), 0.4, 0.55],
	"wrap_cream": ["leather", Color(0.66, 0.57, 0.4), 0.4, 0.8],
	"ribbon_gold": ["steel", Color(1.1, 0.75, 0.25), 0.1, 0.8],
	"ribbon_red": ["leather", Color(0.45, 0.015, 0.02), 0.1, 0.4],
	"coal": ["shingle", Color(0.35, 0.35, 0.37), 0.1, 0.7],
}
const PLAIN := {
	"ornament_red": [Color(0.42, 0.01, 0.015), 0.85, 0.16],
	"ornament_gold": [Color(0.75, 0.5, 0.17), 1.0, 0.2],
	"ornament_silver": [Color(0.72, 0.73, 0.76), 1.0, 0.16],
	"beard": [Color(0.66, 0.65, 0.62), 0.0, 0.62],
	"fur": [Color(0.80, 0.79, 0.76), 0.0, 0.95],
	"skin_ear": [Color(0.48, 0.31, 0.245), 0.0, 0.52],
}
## Gloves and sleeves keep their real folds and stitching but lose the woodland camouflage.
const DYED := {
	"glove_black": [Color(0.075, 0.075, 0.08), 0.35],
	"sleeve_snow": [Color(0.72, 0.74, 0.75), 0.45],
}
const GLOWS := {
	"parchment": [Color(1.0, 0.54, 0.19), 1.45],
	"amber_pane": [Color(0.85, 0.34, 0.105), 0.46],
	"winter_glass": [Color(0.11, 0.22, 0.30), 0.22],
	"lamp_glow": [Color(1.0, 0.72, 0.42), 3.2],
	"ember_glow": [Color(1.0, 0.26, 0.05), 2.4],
	"screen_glow": [Color(0.38, 0.55, 1.0), 0.9],
	"tree_bulb": [Color(1.0, 0.55, 0.2), 7.0],
	"laser_glow": [Color(1.0, 0.05, 0.03), 8.0],
}

## Rifle parts that get the unit's paint: [stripes from z, stripes to z].
const PAINTED := {
	"m4_body": [-0.36, 0.09],
	"m4_khafe_kon_2": [-0.9, -0.5],
	"m4_magzine_1": [-1.0, 1.0],
	"m4_butts_2": [0.20, 0.27],
}

## A zone no part reaches: bare metal and polymer with the same calm highlights as the paint.
const BARE := [50.0, 51.0]

static var _cache: Dictionary[String, Material] = {}


static func texture(file: String) -> Texture2D:
	return load(TEX + file) as Texture2D


## Replaces every named Blender material below root with the real one.
static func dress(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i)
			if source == null:
				continue
			var key := source.resource_name
			if key == "m4_sight_light":
				mesh.set_surface_override_material(i, glass(Color(0, 0, 0, 0), 1.0))
			elif PAINTED.has(key):
				mesh.set_surface_override_material(
					i, painted(source as BaseMaterial3D, PAINTED[key])
				)
			elif DYED.has(key):
				mesh.set_surface_override_material(i, dyed(source as BaseMaterial3D, DYED[key]))
			elif key.begins_with("m4_") and not is_known(key):
				var part := source as BaseMaterial3D
				if part != null and part.albedo_texture != null:
					mesh.set_surface_override_material(i, painted(part, BARE))
			elif is_known(key):
				mesh.set_surface_override_material(i, surface(key))


static func is_known(key: String) -> bool:
	return (
		SURFACES.has(key)
		or PLAIN.has(key)
		or GLOWS.has(key)
		or key in ["candy", "candy_band", "optic_glass", "m4_glass", "ice", "needles", "bark"]
	)


static func surface(key: String) -> Material:
	if not _cache.has(key):
		_cache[key] = _make(key)
	return _cache[key]


static func clear() -> void:
	_cache.clear()


static func _make(key: String) -> Material:
	var special := _special(key)
	if special != null:
		return special
	if SURFACES.has(key):
		return _textured(SURFACES[key])
	var mat := StandardMaterial3D.new()
	if GLOWS.has(key):
		var glow: Array = GLOWS[key]
		mat.albedo_color = glow[0]
		mat.emission_enabled = true
		mat.emission = glow[0]
		mat.emission_energy_multiplier = glow[1]
		if key in ["amber_pane", "winter_glass"]:
			mat.albedo_texture = texture("frost.jpg")
			mat.emission_texture = mat.albedo_texture
			mat.uv1_scale = Vector3(1.7, 1.7, 1.7)
			mat.roughness = 0.24
	elif PLAIN.has(key):
		var plain: Array = PLAIN[key]
		mat.albedo_color = plain[0]
		mat.metallic = plain[1]
		mat.roughness = plain[2]
		if key == "skin_ear":
			mat.subsurf_scatter_enabled = true
			mat.subsurf_scatter_strength = 0.35
			mat.subsurf_scatter_skin_mode = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## Materials with their own shader or transparency; null for everything else.
static func _special(key: String) -> Material:
	var out: Material = null
	match key:
		"candy":
			out = candy(1.0)
		"candy_band":
			out = candy(1.0, 0.05)
		"optic_glass", "m4_glass":
			out = glass(Color(0.30, 0.36, 0.36, 0.05), 0.06)
		"ice":
			out = glass(Color(0.72, 0.85, 0.95, 0.45), 0.08)
		"needles":
			out = _foliage()
		"bark":
			out = _bark()
	return out


static func dyed(source: BaseMaterial3D, spec: Array) -> Material:
	if _cache.has(source.resource_name):
		return _cache[source.resource_name]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/gameplay/dyed_cloth.gdshader")
	mat.set_shader_parameter("albedo_tex", source.albedo_texture)
	mat.set_shader_parameter("orm_tex", source.roughness_texture)
	mat.set_shader_parameter("normal_tex", source.normal_texture)
	mat.set_shader_parameter("dye", spec[0])
	mat.set_shader_parameter("pattern", spec[1])
	_cache[source.resource_name] = mat
	return mat


## Candy-cane enamel over a textured rifle part, keeping its real wear, grooves and engraving.
static func painted(source: BaseMaterial3D, zone: Array) -> Material:
	if _cache.has(source.resource_name):
		return _cache[source.resource_name]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/gameplay/rifle_paint.gdshader")
	mat.set_shader_parameter("albedo_tex", source.albedo_texture)
	mat.set_shader_parameter("orm_tex", source.roughness_texture)
	mat.set_shader_parameter("normal_tex", source.normal_texture)
	mat.set_shader_parameter("grain", texture("steel_orm.jpg"))
	mat.set_shader_parameter("zone", Vector2(zone[0], zone[1]))
	_cache[source.resource_name] = mat
	return mat


static func candy(stripes: float, pitch: float = 0.105) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/gameplay/candy_finish.gdshader")
	mat.set_shader_parameter("grain", texture("steel_orm.jpg"))
	mat.set_shader_parameter("stripe_amount", stripes)
	mat.set_shader_parameter("pitch", pitch)
	return mat


static func glass(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic_specular = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _textured(spec: Array) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var set_name: String = spec[0]
	var tint: Color = spec[1]
	mat.albedo_texture = texture(set_name + "_albedo.jpg")
	mat.albedo_color = Color(tint.r, tint.g, tint.b)
	mat.normal_enabled = true
	mat.normal_texture = texture(set_name + "_normal.jpg")
	var orm := texture(set_name + "_orm.jpg")
	mat.ao_enabled = true
	mat.ao_texture = orm
	mat.roughness_texture = orm
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness = spec[3]
	mat.normal_scale = 0.25 if set_name == "plaster" and float(spec[3]) < 0.7 else 1.0
	mat.metallic_texture = orm
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.metallic = 1.0
	mat.uv1_scale = Vector3.ONE / float(spec[2])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static func _foliage() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture("conifer_needles_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = texture("conifer_needles_normal.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8
	mat.backlight_enabled = true
	mat.backlight = Color(0.05, 0.09, 0.04)
	return mat


static func _bark() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture("conifer_bark_albedo.jpg")
	mat.normal_enabled = true
	mat.normal_texture = texture("conifer_bark_normal.jpg")
	mat.roughness = 0.95
	mat.uv1_scale = Vector3(4, 4, 4)
	return mat
