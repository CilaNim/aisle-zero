extends Node

const CACHE_ROOT: String = "user://baked_cache/"
const CACHE_SCHEMA_VERSION: int = 1
const SCENE_PATHS: Dictionary = {
	"main_menu": "res://scenes/main_menu.tscn",
	"game": "res://scenes/game.tscn",
	"intro_cutscene": "res://scenes/cutscene/engine_intro_cutscene.tscn",
}

var cached_materials: Dictionary = {}
var cached_meshes: Dictionary = {}
var cached_scenes: Dictionary = {}
var cached_nav_mesh: NavigationMesh = null
var is_precompiled: bool = false
var last_cache_hit: bool = false
var last_boot_ms: float = 0.0
var last_compiled_shaders: int = 0
var nav_bake_count: int = 0
var disk_cache_write_task_id: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func get_cache_key() -> String:
	var plat: String = "mob" if (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) else "pc"
	var world_res: int = ORMTextureBaker.get_resolution_for_quality(ORMTextureBaker.texture_quality)
	var hero_res: int = MonsterTextureBaker.get_hero_texture_size()
	return "v%d_%s_world%d_hero%d" % [CACHE_SCHEMA_VERSION, plat, world_res, hero_res]


func get_expected_texture_keys() -> Array[String]:
	var keys: Array[String] = []
	keys.append_array(ORMTextureBaker.get_expected_cache_keys())
	keys.append_array(MonsterTextureBaker.get_expected_cache_keys())
	return keys


static func clear_disk_cache() -> void:
	var dir: DirAccess = DirAccess.open(CACHE_ROOT)
	if dir == null:
		return
	_remove_dir_recursive(CACHE_ROOT)


static func _remove_dir_recursive(path: String) -> void:
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var name: String = d.get_next()
	while name != "":
		if name != "." and name != "..":
			var full: String = path.path_join(name)
			if d.current_is_dir():
				_remove_dir_recursive(full)
			else:
				d.remove(name)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


static func _cleanup_stale_caches(keep_key: String) -> void:
	var root_dir: DirAccess = DirAccess.open(CACHE_ROOT)
	if root_dir == null:
		return
	root_dir.list_dir_begin()
	var entry: String = root_dir.get_next()
	while entry != "":
		if entry != "." and entry != ".." and entry != keep_key and root_dir.current_is_dir():
			_remove_dir_recursive(CACHE_ROOT.path_join(entry))
		entry = root_dir.get_next()
	root_dir.list_dir_end()


# Pure CPU / file I/O: 100% thread-safe inside WorkerThreadPool!
static func save_raw_images_to_disk_cpu(cache_key: String, all_images: Dictionary) -> bool:
	var folder: String = CACHE_ROOT.path_join(cache_key)
	DirAccess.make_dir_recursive_absolute(folder)
	_cleanup_stale_caches(cache_key)

	var files_meta: Dictionary = {}
	for k_v: Variant in all_images.keys():
		var key: String = str(k_v)
		var img: Image = all_images[key] as Image
		if img == null or img.is_empty():
			return false
		var fname: String = key + ".imgbin"
		var fpath: String = folder.path_join(fname)
		var raw: PackedByteArray = img.get_data()
		var f: FileAccess = FileAccess.open(fpath, FileAccess.WRITE)
		if f == null:
			return false
		f.store_32(img.get_width())
		f.store_32(img.get_height())
		f.store_32(int(img.get_format()))
		f.store_8(1 if img.has_mipmaps() else 0)
		f.store_32(raw.size())
		f.store_buffer(raw)
		var written: int = f.get_length()
		f.close()
		files_meta[fname] = written

	var manifest: Dictionary = {
		"version": CACHE_SCHEMA_VERSION,
		"cache_key": cache_key,
		"files": files_meta,
	}
	var mf_tmp: String = folder.path_join("manifest.json.tmp")
	var mf_final: String = folder.path_join("manifest.json")
	var mf: FileAccess = FileAccess.open(mf_tmp, FileAccess.WRITE)
	if mf == null:
		return false
	mf.store_string(JSON.stringify(manifest))
	mf.close()
	if FileAccess.file_exists(mf_final):
		DirAccess.remove_absolute(mf_final)
	DirAccess.rename_absolute(mf_tmp, mf_final)
	return true


# Pure CPU / file I/O: validates manifest.json & byte sizes; returns {} on miss or corruption.
static func load_raw_images_from_disk_cpu(cache_key: String, expected_keys: Array[String]) -> Dictionary:
	var folder: String = CACHE_ROOT.path_join(cache_key)
	var mf_path: String = folder.path_join("manifest.json")
	if not FileAccess.file_exists(mf_path):
		return {}
	var mf: FileAccess = FileAccess.open(mf_path, FileAccess.READ)
	if mf == null:
		return {}
	var txt: String = mf.get_as_text()
	mf.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {}
	var meta: Dictionary = parsed as Dictionary
	if int(meta.get("version", -1)) != CACHE_SCHEMA_VERSION or str(meta.get("cache_key", "")) != cache_key:
		return {}
	var files_meta: Dictionary = meta.get("files", {}) as Dictionary
	if files_meta.size() < expected_keys.size():
		return {}

	var out: Dictionary = {}
	for key: String in expected_keys:
		var fname: String = key + ".imgbin"
		if not files_meta.has(fname):
			return {}
		var fpath: String = folder.path_join(fname)
		if not FileAccess.file_exists(fpath):
			return {}
		var expected_len: int = int(files_meta[fname])
		var f: FileAccess = FileAccess.open(fpath, FileAccess.READ)
		if f == null:
			return {}
		if f.get_length() != expected_len or expected_len < 17:
			f.close()
			return {}
		var w: int = f.get_32()
		var h: int = f.get_32()
		var fmt: int = f.get_32()
		var has_mip: bool = (f.get_8() != 0)
		var data_len: int = f.get_32()
		if w <= 0 or h <= 0 or data_len <= 0 or (17 + data_len) != expected_len:
			f.close()
			return {}
		var buf: PackedByteArray = f.get_buffer(data_len)
		f.close()
		if buf.size() != data_len:
			return {}
		var img: Image = Image.create_from_data(w, h, has_mip, fmt as Image.Format, buf)
		if img == null or img.is_empty():
			return {}
		out[key] = img
	return out


static func duplicate_image_dict_for_save(src: Dictionary) -> Dictionary:
	var copy: Dictionary = {}
	for k_v: Variant in src.keys():
		var img: Image = src[k_v] as Image
		if img != null:
			copy[str(k_v)] = img.duplicate()
	return copy


func wait_for_disk_write() -> void:
	if disk_cache_write_task_id != -1:
		WorkerThreadPool.wait_for_task_completion(disk_cache_write_task_id)
		disk_cache_write_task_id = -1


func get_cached_scene(key_or_path: String) -> PackedScene:
	var path: String = str(SCENE_PATHS.get(key_or_path, key_or_path))
	var pr: Node = get_node_or_null("/root/PlatformRouter")
	if pr != null and key_or_path == "main_menu" and pr.has_method("get_ui_scene_path"):
		var routed: String = str(pr.call("get_ui_scene_path", "main_menu"))
		if routed != "":
			path = routed
	if cached_scenes.has(path):
		return cached_scenes[path] as PackedScene
	var ps: PackedScene = load(path) as PackedScene
	if ps != null:
		cached_scenes[path] = ps
	return ps


func register_core_materials() -> void:
	var mat_keys: Array[String] = [
		"concrete_floor", "concrete_wall", "corrugated_metal", "ceiling_dark",
		"rack_upright_steel", "rack_beam_orange_rust", "pipe_industrial",
		"hazard_trim", "wood_pallet", "cardboard_worn", "locker_metal",
		"dark_steel_trim", "hazard_yellow_black", "glass_booth", "red_valve",
		"emissive_red", "emissive_green", "emissive_cyan", "emissive_amber",
		"emissive_fluorescent",
		"entity_biomech_carapace", "entity_wet_tissue", "entity_face_mask",
		"entity_chrome_piston", "entity_face_lens", "entity_eye",
	]
	for mk: String in mat_keys:
		cached_materials[mk] = ProceduralMaterials.get_material(mk)
	for hm: StandardMaterial3D in MonsterTextureBaker.get_all_hero_materials():
		cached_materials[hm.resource_name] = hm


func prebuild_unit00_meshes() -> void:
	var rig: Node3D = MeshFactory.create_unit_00_rig()
	if rig != null:
		rig.free()


func prebuild_warehouse_meshes() -> void:
	cached_meshes["rack_metal_7"] = MeshFactory.get_rack_metal_mesh(7.0)
	cached_meshes["rack_trim_7"] = MeshFactory.get_rack_trim_mesh(7.0)
	cached_meshes["pallet"] = MeshFactory.get_pallet_mesh()
	cached_meshes["decor_crate"] = MeshFactory.get_decor_crate_mesh()
	cached_meshes["plastic_crate"] = MeshFactory.get_plastic_crate_mesh()
	cached_meshes["industrial_drum"] = MeshFactory.get_industrial_drum_mesh()
	cached_meshes["i_beam_col"] = MeshFactory.get_i_beam_column_mesh()
	cached_meshes["ceiling_truss"] = MeshFactory.get_ceiling_truss_mesh(47.4)
	cached_meshes["cable_tray"] = MeshFactory.get_cable_tray_mesh(46.8)
	cached_meshes["flanged_pipe"] = MeshFactory.get_flanged_pipe_mesh(28.0)
	cached_meshes["lamp_fixture"] = MeshFactory.get_lamp_fixture_mesh()
	cached_meshes["bollard"] = MeshFactory.get_bollard_mesh()
	cached_meshes["floor_grate"] = MeshFactory.get_floor_grate_mesh()
	cached_meshes["wall_conduit"] = MeshFactory.get_wall_conduit_box_mesh()
	cached_meshes["crawlway_frame"] = MeshFactory.get_crawlway_frame_mesh()
	cached_meshes["sec_post_props"] = MeshFactory.create_security_post_props_mesh()
	cached_meshes["light_breaker"] = MeshFactory.get_light_breaker_mesh()
	cached_meshes["signal_tap"] = MeshFactory.get_signal_tap_mesh()
	cached_meshes["mag_lock_safe"] = MeshFactory.get_mag_lock_safe_mesh()
	cached_meshes["keycard"] = MeshFactory.get_keycard_mesh()
	cached_meshes["bio_canister"] = MeshFactory.get_bio_canister_mesh()
	cached_meshes["black_box_wipe"] = MeshFactory.get_black_box_wipe_mesh()
	cached_meshes["cargo_receiver"] = MeshFactory.get_cargo_receiver_mesh()
	cached_meshes["cryo_air_station"] = MeshFactory.get_cryo_air_station_mesh()
	cached_meshes["optical_relay"] = MeshFactory.get_optical_relay_mesh()


func get_cached_mesh(key: String) -> Mesh:
	return cached_meshes.get(key) as Mesh


func set_cached_mesh(key: String, mesh: Mesh) -> void:
	if mesh != null:
		cached_meshes[key] = mesh


func ensure_ready_sync() -> void:
	if is_precompiled:
		return
	if not ORMTextureBaker.is_fully_uploaded():
		ORMTextureBaker.prebake_all()
	if not MonsterTextureBaker.is_fully_uploaded():
		MonsterTextureBaker.get_all_hero_materials()
	register_core_materials()
	prebuild_warehouse_meshes()
	prebuild_unit00_meshes()
	var pr: Node = get_node_or_null("/root/PlatformRouter")
	var preload_paths: Array[String] = []
	if pr != null and pr.has_method("get_preload_scene_paths"):
		for rp_v: Variant in pr.call("get_preload_scene_paths"):
			preload_paths.append(str(rp_v))
	else:
		for p_v: Variant in SCENE_PATHS.values():
			preload_paths.append(str(p_v))
	for p: String in preload_paths:
		if not cached_scenes.has(p) and ResourceLoader.exists(p):
			cached_scenes[p] = load(p) as PackedScene
	is_precompiled = true
