## Verifies assets/models/manifest.json, every listed model's AABB/LODs/licence,
## and the static audit helpers in tools/asset_audit.gd.
extends TestCase

const MANIFEST_PATH := "res://assets/models/manifest.json"
const MAX_SIZE_DRIFT := 0.20
const AuditLib := preload("res://tools/asset_audit.gd")


func test_manifest_json_is_valid_and_entries_pass_audit() -> void:
	check(FileAccess.file_exists(MANIFEST_PATH), "assets/models/manifest.json exists")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	check(raw is Dictionary, "manifest.json parses as a Dictionary")
	var entries: Dictionary = AuditLib.load_manifest_entries(MANIFEST_PATH)
	for role: String in entries:
		var entry := entries[role] as Dictionary
		var file_path := str(entry.get("file", entry.get("path", "")))
		var licence := str(entry.get("licence", entry.get("license", "")))
		check(
			file_path != "" and ResourceLoader.exists(file_path),
			"manifest[%s] file exists: %s" % [role, file_path]
		)
		check(
			AuditLib.is_allowed_licence(licence),
			"manifest[%s] has allowed CC0/CC BY licence: '%s'" % [role, licence]
		)
		var sz: Variant = entry.get("size_m", [])
		check(sz is Array and (sz as Array).size() == 3, "manifest[%s] has 3-axis size_m" % role)
		if ResourceLoader.exists(file_path) and sz is Array and (sz as Array).size() == 3:
			_check_model_file(role, file_path, sz as Array)


func test_audit_helpers_measure_aabb_drift_and_flag_pitfalls() -> void:
	var root_node := Node3D.new()
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 1.5, 4.0)
	hull.mesh = box
	root_node.add_child(hull)
	var bad_node := Node3D.new()
	bad_node.name = "bad_vehicle"
	root_node.add_child(bad_node)

	var stats: Dictionary = AuditLib.measure_tree(root_node)
	root_node.free()
	check_eq(int(stats["meshes"]), 1, "counted 1 mesh")
	check(int(stats["tris"]) == 12, "BoxMesh has 12 triangles")
	var aabb: AABB = stats["aabb"]
	check(AuditLib.max_drift(aabb.size, Vector3(2.0, 1.5, 4.0)) < 0.001, "exact AABB has ~0 drift")
	check(
		AuditLib.max_drift(aabb.size, Vector3(2.0, 1.5, 8.0)) > MAX_SIZE_DRIFT, "2x drift flagged"
	)
	var bad_list: Array = stats["vehicle_nodes"]
	check(bad_list.has("bad_vehicle"), "flags *_vehicle Godot import pitfall")

	check(AuditLib.is_allowed_licence("CC0 1.0"), "CC0 allowed")
	check(AuditLib.is_allowed_licence("CC BY 4.0"), "CC BY allowed")
	check(not AuditLib.is_allowed_licence("CC BY-NC 4.0"), "non-commercial rejected")
	check(not AuditLib.is_allowed_licence(""), "empty licence rejected")


func _check_model_file(role: String, path: String, size_arr: Array) -> void:
	var imp := path + ".import"
	if FileAccess.file_exists(imp):
		var txt := FileAccess.get_file_as_string(imp)
		check(txt.contains("meshes/generate_lods=true"), "manifest[%s] LODs enabled" % role)
	var packed := load(path) as PackedScene
	check(packed != null, "manifest[%s] loads as PackedScene" % role)
	if packed == null:
		return
	var inst := packed.instantiate()
	var stats: Dictionary = AuditLib.measure_tree(inst)
	inst.free()
	check(
		(stats["vehicle_nodes"] as Array).is_empty(), "manifest[%s] has no *_vehicle nodes" % role
	)
	var expected := Vector3(float(size_arr[0]), float(size_arr[1]), float(size_arr[2]))
	var drift: float = AuditLib.max_drift((stats["aabb"] as AABB).size, expected)
	check(drift <= MAX_SIZE_DRIFT, "manifest[%s] size_m drift <= 20%%" % role)
