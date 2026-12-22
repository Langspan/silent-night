## Headless audit of every 3D model under assets/models/ and assets/models/manifest.json.
## Reports triangle count, real AABB size in meters, material count, skeleton bones,
## animation clips, LOD import flags, forbidden *_vehicle nodes, licence metadata, and
## manifest size_m drift (warn > 20%).
## Usage:
##   godot --headless --path . -s res://tools/asset_audit.gd
##   godot --headless --path . -s res://tools/asset_audit.gd -- --manifest-only --strict
##   godot --headless --path . -s res://tools/asset_audit.gd -- --json
extends SceneTree

const MODELS_ROOT := "res://assets/models"
const DEFAULT_MANIFEST := "res://assets/models/manifest.json"
const MAX_SIZE_DRIFT := 0.20


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var manifest_only := args.has("--manifest-only")
	var as_json := args.has("--json")
	var strict := args.has("--strict")
	var manifest_path := _flag_value(args, "--manifest", DEFAULT_MANIFEST)
	var manifest_entries := load_manifest_entries(manifest_path)
	var role_by_path: Dictionary = {}
	for role: String in manifest_entries:
		var entry := manifest_entries[role] as Dictionary
		var p := _entry_file(entry)
		if p != "":
			role_by_path[p] = role
	var paths: Array[String] = []
	if manifest_only:
		for role: String in manifest_entries:
			var p := _entry_file(manifest_entries[role] as Dictionary)
			if p != "" and not paths.has(p):
				paths.append(p)
	else:
		_collect_models(MODELS_ROOT, paths)
		for role: String in manifest_entries:
			var p := _entry_file(manifest_entries[role] as Dictionary)
			if p != "" and not paths.has(p):
				paths.append(p)
	paths.sort()
	var rows: Array[Dictionary] = []
	var total_tris := 0
	var warnings := 0
	for path: String in paths:
		var role := str(role_by_path.get(path, "-"))
		var entry: Dictionary = manifest_entries.get(role, {})
		var row := _audit_model(path, role, entry)
		rows.append(row)
		total_tris += int(row["tris"])
		if _row_has_warning(row):
			warnings += 1
	if as_json:
		print(JSON.stringify(rows, "  "))
	else:
		_print_table(rows, total_tris, warnings)
	quit(1 if strict and warnings > 0 else 0)


## Loads role entries from either {"models": {...}} or flat top-level role dicts.
static func load_manifest_entries(manifest_path: String) -> Dictionary:
	if not FileAccess.file_exists(manifest_path):
		return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not (raw is Dictionary):
		return {}
	var root_dict := raw as Dictionary
	var src: Dictionary = (
		root_dict["models"] as Dictionary
		if root_dict.has("models") and root_dict["models"] is Dictionary
		else root_dict
	)
	var out: Dictionary = {}
	for key: String in src:
		if key.begins_with("_"):
			continue
		var val: Variant = src[key]
		if val is Dictionary:
			var d := val as Dictionary
			if d.has("file") or d.has("path") or d.has("size_m"):
				out[key] = d
	return out


## Measures triangles, meshes, materials, bones, animations, AABBs, and *_vehicle nodes.
static func measure_tree(root_node: Node) -> Dictionary:
	var tris := 0
	var mesh_count := 0
	var mat_ids: Dictionary = {}
	var bones := 0
	var anims: Array[String] = []
	var bad_nodes: Array[String] = []
	var has_box := false
	var total_box := AABB()
	var local_union := AABB()
	var stack: Array = [[root_node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var node := pair[0] as Node
		var xform: Transform3D = pair[1]
		if node.name.to_lower().ends_with("_vehicle"):
			bad_nodes.append(String(node.name))
		if node is Node3D:
			xform = xform * (node as Node3D).transform
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				mesh_count += 1
				var local_box := mi.mesh.get_aabb()
				var mesh_xform := _mesh_world_xform(mi, xform)
				var world_box := _transform_aabb(mesh_xform, local_box)
				total_box = world_box if not has_box else total_box.merge(world_box)
				local_union = local_box if not has_box else local_union.merge(local_box)
				has_box = true
				for surf: int in mi.mesh.get_surface_count():
					tris += _surface_tris(mi.mesh, surf)
					var mat := mi.get_active_material(surf)
					if mat != null:
						mat_ids[mat.get_instance_id()] = true
		elif node is Skeleton3D:
			bones += (node as Skeleton3D).get_bone_count()
		elif node is AnimationPlayer:
			for anim_name: StringName in (node as AnimationPlayer).get_animation_list():
				var s_name := String(anim_name)
				if not anims.has(s_name):
					anims.append(s_name)
		for child: Node in node.get_children():
			stack.append([child, xform])
	anims.sort()
	return {
		"tris": tris,
		"meshes": mesh_count,
		"materials": mat_ids.size(),
		"bones": bones,
		"anims": anims,
		"vehicle_nodes": bad_nodes,
		"aabb": total_box if has_box else AABB(),
		"local_union": local_union if has_box else AABB(),
	}


## Computes the worst per-axis relative size drift between measured and expected AABB.
static func max_drift(actual: Vector3, expected: Vector3) -> float:
	var best := 0.0
	for i: int in 3:
		var denom := maxf(absf(expected[i]), 0.05)
		best = maxf(best, absf(actual[i] - expected[i]) / denom)
	return best


## Returns true if a licence string represents a clear free commercial licence (CC0 or CC BY).
static func is_allowed_licence(licence: String) -> bool:
	var norm := licence.strip_edges().to_upper()
	if norm.is_empty():
		return false
	if norm.contains("NC") or norm.contains("NON-COMMERCIAL") or norm.contains("NONCOMMERCIAL"):
		return false
	return norm.begins_with("CC0") or norm.begins_with("CC BY") or norm.begins_with("CC-BY")


func _audit_model(path: String, role: String, entry: Dictionary) -> Dictionary:
	var licence := str(entry.get("licence", entry.get("license", "")))
	var row := {
		"role": role,
		"file": path,
		"licence": licence,
		"licence_ok": entry.is_empty() or is_allowed_licence(licence),
		"loaded": false,
		"tris": 0,
		"meshes": 0,
		"materials": 0,
		"bones": 0,
		"anims": [],
		"vehicle_nodes": [],
		"size_m": [0.0, 0.0, 0.0],
		"manifest_size_m": entry.get("size_m", []),
		"size_drift": 0.0,
		"size_warn": false,
		"lods_enabled": _import_has_flag(path, "meshes/generate_lods=true"),
		"shadow_meshes": _import_has_flag(path, "meshes/create_shadow_meshes=true"),
	}
	if not ResourceLoader.exists(path):
		return row
	var packed := load(path) as PackedScene
	if packed == null:
		return row
	var instance := packed.instantiate()
	if instance == null:
		return row
	row["loaded"] = true
	var stats := measure_tree(instance)
	row["tris"] = stats["tris"]
	row["meshes"] = stats["meshes"]
	row["materials"] = stats["materials"]
	row["bones"] = stats["bones"]
	row["anims"] = stats["anims"]
	row["vehicle_nodes"] = stats["vehicle_nodes"]
	var box: AABB = stats["aabb"]
	var s := box.size
	row["size_m"] = [_r3(s.x), _r3(s.y), _r3(s.z)]
	if entry.has("size_m") and entry["size_m"] is Array and (entry["size_m"] as Array).size() == 3:
		var m_size: Array = entry["size_m"]
		var expected := Vector3(float(m_size[0]), float(m_size[1]), float(m_size[2]))
		var drift := max_drift(s, expected)
		if int(stats["meshes"]) > 1:
			var local_box: AABB = stats["local_union"]
			drift = minf(drift, max_drift(local_box.size, expected))
		row["size_drift"] = _r3(drift)
		row["size_warn"] = drift > MAX_SIZE_DRIFT
	instance.free()
	return row


func _row_has_warning(row: Dictionary) -> bool:
	return (
		not bool(row["loaded"])
		or bool(row["size_warn"])
		or not bool(row["lods_enabled"])
		or not bool(row["licence_ok"])
		or not (row["vehicle_nodes"] as Array).is_empty()
	)


func _collect_models(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_collect_models(full, out)
			elif name.ends_with(".glb") or name.ends_with(".gltf"):
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()


static func _mesh_world_xform(mi: MeshInstance3D, xform: Transform3D) -> Transform3D:
	# WHY: rest-pose skinning (global_rest * bind_pose) cancels cm-scaled armatures.
	if mi.skin != null and mi.skin.get_bind_count() > 0:
		var skel := mi.get_parent() as Skeleton3D
		if skel != null and skel.get_bone_count() > 0:
			return xform * (skel.get_bone_global_rest(0) * mi.skin.get_bind_pose(0))
	return xform


static func _surface_tris(mesh: Mesh, surface: int) -> int:
	var arrays := mesh.surface_get_arrays(surface)
	if arrays.is_empty():
		return 0
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices is PackedInt32Array and (indices as PackedInt32Array).size() > 0:
		return int(floor(float((indices as PackedInt32Array).size()) / 3.0))
	var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
	if verts is PackedVector3Array:
		return int(floor(float((verts as PackedVector3Array).size()) / 3.0))
	return 0


static func _transform_aabb(xform: Transform3D, box: AABB) -> AABB:
	var out := AABB(xform * box.get_endpoint(0), Vector3.ZERO)
	for i: int in range(1, 8):
		out = out.expand(xform * box.get_endpoint(i))
	return out


func _entry_file(entry: Dictionary) -> String:
	var f := str(entry.get("file", ""))
	return f if f != "" else str(entry.get("path", ""))


func _flag_value(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	if idx >= 0 and idx + 1 < args.size():
		return args[idx + 1]
	return fallback


func _import_has_flag(model_path: String, flag_line: String) -> bool:
	var imp := model_path + ".import"
	if not FileAccess.file_exists(imp):
		return false
	return FileAccess.get_file_as_string(imp).contains(flag_line)


func _r3(v: float) -> float:
	return snappedf(v, 0.001)


func _print_table(rows: Array[Dictionary], total_tris: int, warnings: int) -> void:
	print(
		(
			"%-22s %8s %4s %4s  %-20s %6s %4s %-10s %s"
			% ["ROLE", "TRIS", "MSH", "MAT", "REAL SIZE (m)", "DRIFT", "LOD", "LICENCE", "FILE"]
		)
	)
	print("-".repeat(114))
	for row: Dictionary in rows:
		var sz: Array = row["size_m"]
		var sz_str := "%.2fx%.2fx%.2f" % [float(sz[0]), float(sz[1]), float(sz[2])]
		var drift_str := (
			"%5.1f%%" % [float(row["size_drift"]) * 100.0]
			if not (row["manifest_size_m"] as Array).is_empty()
			else "    -"
		)
		var lod_str := "ok" if bool(row["lods_enabled"]) else "NO"
		var lic_str := str(row["licence"]) if str(row["licence"]) != "" else "-"
		var flag := " !" if _row_has_warning(row) else ""
		var rel_path := str(row["file"]).replace("res://assets/models/", "")
		print(
			(
				"%-22s %8d %4d %4d  %-20s %6s %4s %-10s %s%s"
				% [
					str(row["role"]).substr(0, 22),
					int(row["tris"]),
					int(row["meshes"]),
					int(row["materials"]),
					sz_str,
					drift_str,
					lod_str,
					lic_str.substr(0, 10),
					rel_path,
					flag,
				]
			)
		)
	print("-".repeat(114))
	print("Models: %d | Total triangles: %d | Warnings: %d" % [rows.size(), total_tris, warnings])
