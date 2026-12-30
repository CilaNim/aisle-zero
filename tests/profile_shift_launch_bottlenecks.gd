extends SceneTree

var _orig_settings: Dictionary = {}
var _orig_dyn_res: bool = true
var _orig_mobile_fps: int = 60
var _orig_skip_intro: bool = false
var _boot_done: bool = false


func _on_boot_done(_stats: Dictionary) -> void:
	_boot_done = true


func _initialize() -> void:
	call_deferred("_run_profile")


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


func _run_profile() -> void:
	var gm: Node = root.get_node_or_null("GameManager")
	var am: Node = root.get_node_or_null("AudioManager")
	if gm == null:
		printerr("PROFILE ERROR: GameManager missing")
		quit(1)
		return
	_save_gm(gm)
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)

	var vault: Node = root.get_node_or_null("GlobalAssetVault")
	if vault != null and not bool(vault.get("is_precompiled")):
		var bp_ps: PackedScene = load("res://scenes/boot_preloader.tscn") as PackedScene
		if bp_ps != null:
			_boot_done = false
			var bp: Node = bp_ps.instantiate()
			bp.set("auto_transition_on_complete", false)
			bp.connect("boot_completed", _on_boot_done)
			root.add_child(bp)
			var guard: int = 0
			while not _boot_done and guard < 600:
				await process_frame
				guard += 1
			bp.queue_free()
			for _wf: int in range(3):
				await process_frame

	print("=== SHIFT LAUNCH BOTTLENECK PROFILE ===")
	var max_block_ms: float = 0.0
	var total_t0: int = Time.get_ticks_usec()

	# 1. Audio dispatch VO sample check (active language)
	var t0: int = Time.get_ticks_usec()
	var loaded_vo: int = 0
	if am != null and am.has_method("get_dispatch_vo_stream"):
		var ids: Array[String] = [
			"vo_task_done_01", "vo_task_done_02", "vo_task_done_03",
			"vo_airlock_open_01", "vo_taunt_01", "vo_shift_end_01",
		]
		for vid: String in ids:
			if am.call("get_dispatch_vo_stream", vid) != null:
				loaded_vo += 1
	var t_audio_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_audio_ms)

	# 2. Load game.tscn
	t0 = Time.get_ticks_usec()
	var game_ps: PackedScene = null
	if vault != null and vault.has_method("get_cached_scene") and bool(vault.get("is_precompiled")):
		game_ps = vault.call("get_cached_scene", "res://scenes/game.tscn") as PackedScene
	else:
		game_ps = load("res://scenes/game.tscn") as PackedScene
	var t_load_scene_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_load_scene_ms)

	# 3. ORMTextureBaker direct bake timing
	t0 = Time.get_ticks_usec()
	var orm_scr: GDScript = load("res://scripts/world/orm_texture_baker.gd") as GDScript
	if orm_scr != null:
		orm_scr.call("prebake_all")
	var t_orm_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_orm_ms)

	# 4. MonsterTextureBaker direct bake timing
	t0 = Time.get_ticks_usec()
	var mtb_scr: GDScript = load("res://scripts/entity/monster_texture_baker.gd") as GDScript
	if mtb_scr != null:
		mtb_scr.call("get_all_hero_materials")
	var t_monster_tex_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_monster_tex_ms)

	# 5. Monster mesh build timing
	t0 = Time.get_ticks_usec()
	var mf_scr: GDScript = load("res://scripts/world/mesh_factory.gd") as GDScript
	if mf_scr != null:
		var tmp_rig: Node3D = mf_scr.call("create_unit_00_rig") as Node3D
		if tmp_rig != null:
			tmp_rig.free()
	var t_monster_mesh_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_monster_mesh_ms)

	# 6. Instantiate game.tscn (WarehouseBuilder + NavMesh + UI + Entity + Prewarmer)
	t0 = Time.get_ticks_usec()
	var game_inst: Node = game_ps.instantiate()
	var t_inst_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_inst_ms)

	var t_add0: int = Time.get_ticks_usec()
	root.add_child(game_inst)
	var t_ready_ms: float = float(Time.get_ticks_usec() - t_add0) / 1000.0
	max_block_ms = maxf(max_block_ms, t_ready_ms)

	# Measure 10 frames including ShaderPrewarmer
	var t_pw0: int = Time.get_ticks_usec()
	for _i: int in range(10):
		await process_frame
	var t_pw_ms: float = float(Time.get_ticks_usec() - t_pw0) / 1000.0

	var wb: Node = game_inst.get_node_or_null("WarehouseBuilder")
	var wb_nav_ms: float = 0.0
	var wb_total_ms: float = 0.0
	if wb != null:
		var nm_v: Variant = wb.get("last_navmesh_bake_ms")
		if nm_v != null:
			wb_nav_ms = float(nm_v)
		var wt_v: Variant = wb.get("last_build_total_ms")
		if wt_v != null:
			wb_total_ms = float(wt_v)

	var t_total_ms: float = float(Time.get_ticks_usec() - total_t0) / 1000.0

	# Check reset_shift_in_place if available
	var t_reset_ms: float = -1.0
	if game_inst.has_method("reset_shift_in_place"):
		var tr0: int = Time.get_ticks_usec()
		await game_inst.call("reset_shift_in_place", 2, 12345)
		t_reset_ms = float(Time.get_ticks_usec() - tr0) / 1000.0

	print("t_load_game_scene_ms=%.2f" % t_load_scene_ms)
	print("t_orm_textures_ms=%.2f" % t_orm_ms)
	print("t_monster_textures_ms=%.2f" % t_monster_tex_ms)
	print("t_monster_mesh_ms=%.2f" % t_monster_mesh_ms)
	print("t_audio_load_ms=%.2f (vo_loaded=%d)" % [t_audio_ms, loaded_vo])
	print("t_instantiate_ms=%.2f" % t_inst_ms)
	print("t_add_child_ready_ms=%.2f" % t_ready_ms)
	print("t_warehouse_build_ms=%.2f (navmesh_bake_ms=%.2f)" % [wb_total_ms, wb_nav_ms])
	print("t_shader_prewarm_10frames_ms=%.2f" % t_pw_ms)
	print("t_total_shift_start_ms=%.2f" % t_total_ms)
	print("t_reset_shift_in_place_ms=%.2f" % t_reset_ms)
	print("max_single_blocking_call_ms=%.2f" % max_block_ms)
	print("vault_precompiled=%s" % str(bool(vault.get("is_precompiled")) if vault != null else false))

	game_inst.queue_free()
	for _k: int in range(3):
		await process_frame
	_restore_gm(gm)
	print("=== PROFILE DONE ===")
	quit(0)
