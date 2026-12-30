extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _orig_settings: Dictionary = {}
var _orig_dyn_res: bool = true
var _orig_mobile_fps: int = 60
var _orig_skip_intro: bool = false
var _boot_done_flag: bool = false
var _boot_stats: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s %s" % [label, detail])


func _save_gm(gm: Node) -> void:
	var s: Variant = gm.get("settings")
	if s is Dictionary:
		_orig_settings = (s as Dictionary).duplicate(true)
	_orig_dyn_res = bool(gm.get("dynamic_res_enabled"))
	_orig_mobile_fps = int(gm.get("mobile_fps_limit"))
	_orig_skip_intro = bool(gm.get("skip_launch_cutscene"))


func _restore_gm(gm: Node) -> void:
	gm.set("settings", _orig_settings.duplicate(true))
	gm.set("dynamic_res_enabled", _orig_dyn_res)
	gm.set("mobile_fps_limit", _orig_mobile_fps)
	gm.set("skip_launch_cutscene", _orig_skip_intro)
	gm.call("save_settings")


func _on_boot_done(stats: Dictionary) -> void:
	_boot_stats = stats
	_boot_done_flag = true


func _run_boot_cycle(boot_ps: PackedScene) -> Dictionary:
	_boot_done_flag = false
	_boot_stats = {}
	var bp: Node = boot_ps.instantiate()
	bp.set("auto_transition_on_complete", false)
	bp.connect("boot_completed", _on_boot_done)
	root.add_child(bp)
	var guard: int = 0
	while not _boot_done_flag and guard < 600:
		await process_frame
		guard += 1
	var out: Dictionary = _boot_stats.duplicate(true)
	bp.queue_free()
	for _i: int in range(3):
		await process_frame
	return out


func _run_all() -> void:
	print("=== VERIFY INSTANT SHIFT & BOOT PRECOMPILE (v5.7.3) ===")
	var gm: Node = root.get_node_or_null("GameManager")
	var vault: Node = root.get_node_or_null("GlobalAssetVault")
	var stm: Node = root.get_node_or_null("SceneTransitionManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	_check(gm != null and vault != null and stm != null and lm != null, "All v5.7.3 autoloads present")
	if gm == null or vault == null or stm == null or lm == null:
		quit(1)
		return

	_save_gm(gm)
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)
	gm.call("set_graphics_quality", 1, true)
	gm.call("set_mobile_preview_mode", false)

	# 0. Version & project.godot main_scene
	_check(str(gm.get("APP_VERSION")) == "5.7.3", "APP_VERSION == 5.7.3", str(gm.get("APP_VERSION")))
	_check(int(gm.get("APP_VERSION_CODE")) == 5730, "APP_VERSION_CODE == 5730", str(gm.get("APP_VERSION_CODE")))
	_check(str(ProjectSettings.get_setting("application/run/main_scene", "")) == "res://scenes/boot_preloader.tscn", "main_scene == boot_preloader.tscn")

	var boot_ps: PackedScene = load("res://scenes/boot_preloader.tscn") as PackedScene
	_check(boot_ps != null, "boot_preloader.tscn loaded")

	# TEST 1: Cold Boot (no disk cache)
	vault.call("clear_disk_cache")
	var cold_stats: Dictionary = await _run_boot_cycle(boot_ps)
	var cold_ms: float = float(cold_stats.get("boot_ms", 99999.0))
	_check(not bool(cold_stats.get("cache_hit", true)), "Cold boot reports cache_hit == false")
	_check(bool(vault.get("is_precompiled")), "GlobalAssetVault.is_precompiled == true after cold boot")
	_check(int(cold_stats.get("compiled_shaders", 0)) >= 25, "ShaderPrewarmer compiled >= 25 shaders/materials", "got %d" % int(cold_stats.get("compiled_shaders", 0)))
	var c_mats: Dictionary = vault.get("cached_materials") as Dictionary
	var c_meshes: Dictionary = vault.get("cached_meshes") as Dictionary
	var c_scenes: Dictionary = vault.get("cached_scenes") as Dictionary
	_check(c_mats.size() >= 25, "Vault cached_materials >= 25", "got %d" % c_mats.size())
	_check(c_meshes.size() >= 25, "Vault cached_meshes >= 25", "got %d" % c_meshes.size())
	_check(c_scenes.size() >= 3, "Vault cached_scenes >= 3", "got %d" % c_scenes.size())
	_check(vault.get("cached_nav_mesh") != null, "Vault cached_nav_mesh prepared")
	var ck: String = str(vault.call("get_cache_key"))
	var mf_path: String = "user://baked_cache/%s/manifest.json" % ck
	_check(FileAccess.file_exists(mf_path), "Disk cache manifest.json created", mf_path)

	# TEST 2: Warm Boot (reads from disk cache)
	var orm_scr: GDScript = load("res://scripts/world/orm_texture_baker.gd") as GDScript
	var mtb_scr: GDScript = load("res://scripts/entity/monster_texture_baker.gd") as GDScript
	var orm_b0: int = int(orm_scr.get("bake_count"))
	var mtb_b0: int = int(mtb_scr.get("bake_count"))
	var warm_stats: Dictionary = await _run_boot_cycle(boot_ps)
	var warm_ms: float = float(warm_stats.get("boot_ms", 99999.0))
	_check(bool(warm_stats.get("cache_hit", false)), "Warm boot reports cache_hit == true")
	_check(int(orm_scr.get("bake_count")) == orm_b0 and int(mtb_scr.get("bake_count")) == mtb_b0, "Warm boot skips ALL CPU noise baking (0 rebakes!)")
	_check(warm_ms < cold_ms * 0.65, "Warm boot significantly faster than cold boot", "cold=%.1fms warm=%.1fms" % [cold_ms, warm_ms])
	print("BOOT_TIMING: cold=%.1fms warm=%.1fms (speedup=%.2fx, shaders=%d)" % [cold_ms, warm_ms, cold_ms / maxf(1.0, warm_ms), int(warm_stats.get("compiled_shaders", 0))])

	# TEST 3: Shift Launch from Vault (< 1500 ms, max single frame < 250 ms, 0 rebakes)
	var orm_s0: int = int(orm_scr.get("bake_count"))
	var mtb_s0: int = int(mtb_scr.get("bake_count"))
	var launch_t0: int = Time.get_ticks_usec()
	var game_ps: PackedScene = vault.call("get_cached_scene", "game") as PackedScene
	var g: Node = game_ps.instantiate()
	var f_t0: int = Time.get_ticks_usec()
	root.add_child(g)
	current_scene = g
	var max_frame_ms: float = float(Time.get_ticks_usec() - f_t0) / 1000.0
	for _i: int in range(3):
		var ft: int = Time.get_ticks_usec()
		await process_frame
		max_frame_ms = maxf(max_frame_ms, float(Time.get_ticks_usec() - ft) / 1000.0)
	var launch_ms: float = float(Time.get_ticks_usec() - launch_t0) / 1000.0
	_check(launch_ms < 1500.0, "Shift launch < 1500 ms", "got %.1f ms" % launch_ms)
	_check(max_frame_ms < 300.0, "Max single frame block < 300 ms", "got %.1f ms" % max_frame_ms)
	_check(int(orm_scr.get("bake_count")) == orm_s0 and int(mtb_scr.get("bake_count")) == mtb_s0, "0 texture rebakes during shift launch")
	print("SHIFT_LAUNCH: total=%.1fms max_frame=%.1fms" % [launch_ms, max_frame_ms])

	# TEST 4: Instant In-Place Shift Reset (< 350 ms, stable node count across 3 resets, ScanningDesk 5.0s)
	var base_nodes: int = 0
	var reset_times: Array[float] = []
	for ri: int in range(3):
		var tr0: int = Time.get_ticks_usec()
		g.call("reset_shift_in_place", 2 + ri, 9000 + ri * 77)
		var r_ms: float = float(Time.get_ticks_usec() - tr0) / 1000.0
		reset_times.append(r_ms)
		for _w: int in range(3):
			await process_frame
		if ri == 0:
			base_nodes = get_node_count()
	var final_nodes: int = get_node_count()
	var max_reset_ms: float = maxf(reset_times[0], maxf(reset_times[1], reset_times[2]))
	_check(max_reset_ms < 350.0, "reset_shift_in_place < 350 ms (3x)", "times=%s" % str(reset_times))
	_check(abs(final_nodes - base_nodes) <= 25, "Node count stable across 3 in-place resets (no leak)", "base=%d final=%d" % [base_nodes, final_nodes])
	var desk: Node = g.find_child("ScanningDesk", true, false)
	_check(desk != null and float(desk.call("get_effective_scan_duration")) >= 5.0, "ScanningDesk 5.0s ready after reset")
	print("IN_PLACE_RESET: times=%s base_nodes=%d final_nodes=%d" % [str(reset_times), base_nodes, final_nodes])

	# TEST 5: Debounced settings save (50 rapid requests -> 1 actual disk write) & Prebuilt UI reuse
	var w0: int = int(gm.get("settings_disk_write_count"))
	for _s: int in range(50):
		gm.call("request_save_settings")
	_check(int(gm.get("settings_disk_write_count")) == w0, "50 rapid request_save_settings() do not write synchronously")
	gm.call("flush_settings_now")
	_check(int(gm.get("settings_disk_write_count")) == w0 + 1, "50 rapid requests coalesce into EXACTLY 1 disk write", "delta=%d" % (int(gm.get("settings_disk_write_count")) - w0))

	var book: Node = g.find_child("ManualBookUI", true, false)
	if book != null:
		var bt0: int = Time.get_ticks_usec()
		for _bi: int in range(5):
			book.call("open_manual", 0)
			book.call("set_page", 3, false)
			book.call("close_manual")
		var b_ms: float = float(Time.get_ticks_usec() - bt0) / 1000.0
		_check(b_ms < 40.0, "ManualBookUI 5x open/flip/close instant (< 40ms)", "got %.2f ms" % b_ms)
	else:
		_check(false, "ManualBookUI found in game.tscn")

	# TEST 6: RU/EN Parity & export_presets.cfg
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "RU/EN translation parity 100% (0 missing)", str(missing))
	var ep_f: FileAccess = FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	var ep_txt: String = ep_f.get_as_text() if ep_f != null else ""
	_check(ep_txt.contains("version/code=5730") and ep_txt.contains("raw_sfx") and ep_txt.contains("relay_server"), "export_presets.cfg v5.7.3 exclusions verified")

	g.queue_free()
	for _c: int in range(3):
		await process_frame
	_restore_gm(gm)
	print("=== SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
