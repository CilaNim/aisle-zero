extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _orig_settings: Dictionary = {}
var _orig_mobile_preview: bool = false
var _orig_dyn_res: bool = true
var _orig_mobile_fps: int = 60
var _orig_skip_intro: bool = false


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s %s" % [label, detail])


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _save_gm(gm: Node) -> void:
	var s: Variant = gm.get("settings")
	if s is Dictionary:
		_orig_settings = (s as Dictionary).duplicate(true)
	_orig_mobile_preview = bool(gm.get("mobile_preview_mode"))
	_orig_dyn_res = bool(gm.get("dynamic_res_enabled"))
	_orig_mobile_fps = int(gm.get("mobile_fps_limit"))
	_orig_skip_intro = bool(gm.get("skip_launch_cutscene"))


func _restore_gm(gm: Node) -> void:
	gm.set("settings", _orig_settings.duplicate(true))
	gm.set("mobile_preview_mode", _orig_mobile_preview)
	gm.set("dynamic_res_enabled", _orig_dyn_res)
	gm.set("mobile_fps_limit", _orig_mobile_fps)
	gm.set("skip_launch_cutscene", _orig_skip_intro)
	gm.call("save_settings")


func _run_all() -> void:
	print("=== VERIFY SCANNER/BOX FSM & MOBILE 60 FPS PIPELINE ===")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var vault: Node = root.get_node_or_null("GlobalAssetVault")
	_check(gm != null and tm != null and vault != null, "Core autoloads ready")
	if gm == null or tm == null or vault == null:
		quit(1)
		return

	_save_gm(gm)
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)
	gm.set("shift_level", 1)
	gm.set("current_shift_seed", 101)
	gm.set("current_shift_layout", {})
	var pr: Node = root.get_node_or_null("PlatformRouter")
	if pr != null:
		pr.call("set_platform_override", 1, true)
	gm.call("set_mobile_preview_mode", true)

	var game_ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var g: Node = game_ps.instantiate()
	root.add_child(g)
	current_scene = g
	await _wait_frames(8)

	var wb: Node = g.get_node_or_null("WarehouseBuilder")
	var pl: Node3D = get_first_node_in_group("player") as Node3D
	var desk: Node = wb.get_node_or_null("ScanningDesk") if wb != null else null
	var crate: Node3D = wb.get_node_or_null("Crate_box_a14") as Node3D if wb != null else null
	var recv: Node = wb.get_node_or_null("CargoReceiver_0") if wb != null else null
	var smui: Node = g.get_node_or_null("UILayer/ScanMathMinigameUI")
	var mcui: Control = g.get_node_or_null("UILayer/MobileControlsUI") as Control

	_check(wb != null and pl != null and desk != null and crate != null and recv != null and smui != null and mcui != null, "All game actors present (wb/pl/desk/crate/recv/smui/mcui)")
	if wb == null or pl == null or desk == null or crate == null or recv == null or smui == null or mcui == null:
		_restore_gm(gm)
		quit(1)
		return

	await _test_part_a_fsm(gm, tm, g, wb, pl, desk, crate, recv, smui, mcui)
	await _test_part_b_mobile60(gm, g, wb, pl)

	root.remove_child(g)
	g.queue_free()
	await _wait_frames(3)
	if pr != null:
		pr.call("set_platform_override", -1, true)
	_restore_gm(gm)
	print("SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_part_a_fsm(gm: Node, tm: Node, g: Node, wb: Node, pl: Node3D, desk: Node, crate: Node3D, recv: Node, smui: Node, mcui: Control) -> void:
	print("--- PART A: CRATE + SCANNER + RECEIVER FSM ---")
	var crate_parent_init: Node = crate.get_parent()
	_check(int(crate.get("crate_id")) > 0, "Crate has stable crate_id > 0", "id=%s" % str(crate.get("crate_id")))
	_check(int(crate.get("state")) == 0, "Initial CrateState == FREE")
	_check(int(desk.get("desk_state")) == 0, "Initial DeskState == IDLE")

	# 1. Pickup -> no reparenting, freeze=true, collision_layer=0
	crate.call("interact", pl)
	_check(int(crate.get("state")) == 1, "Pickup -> CrateState.CARRIED")
	_check(bool(crate.get("freeze")), "Carried crate has freeze == true")
	_check(int(crate.get("collision_layer")) == 0 and int(crate.get("collision_mask")) == 0, "Carried crate has collision_layer/mask == 0")
	_check(crate.get_parent() == crate_parent_init, "Carried crate NOT reparented")

	# Mount onto ScanningDesk
	desk.call("interact", pl)
	_check(int(crate.get("state")) == 2, "Mount -> CrateState.MOUNTED_ON_SCANNER")
	_check(int(desk.get("desk_state")) == 1, "Mount -> DeskState.SCANNING")
	_check(pl.call("get_carried_crate") == null, "Player hands cleared on mount")
	var ia: Area3D = crate.get_node_or_null("InteractArea") as Area3D
	_check(ia != null and ia.collision_layer == 0, "Mounted crate InteractArea disabled (no raycast hijack)")
	_check(crate.get_parent() == crate_parent_init, "Mounted crate NOT reparented")

	# Anti-bounce: immediate second try_interact_now() within 0.15s blocked!
	pl.set("_interact_cooldown", 0.28)
	pl.call("_process", 0.12)
	var bounced: bool = bool(pl.call("try_interact_now"))
	_check(not bounced and int(desk.get("desk_state")) == 1, "Anti-bounce blocks double [E] within 0.15s")

	# Mobile ActionBtn touch dedup: touch pressed + immediate emulated button_down fires ONCE
	var saved_mob: bool = bool(gm.get("mobile_preview_mode"))
	gm.call("set_mobile_preview_mode", true)
	mcui.visible = true
	mcui.call("apply_button_sizes")
	await _wait_frames(2)
	var abtn: Button = mcui.get("action_btn") as Button
	abtn.visible = true
	pl.set("_interact_cooldown", 0.0)
	var touch_pos: Vector2 = abtn.get_global_rect().get_center()
	var ev_t: InputEventScreenTouch = InputEventScreenTouch.new()
	ev_t.index = 7
	ev_t.position = touch_pos
	ev_t.pressed = true
	mcui.call("_input", ev_t)
	var cd_after_touch: float = float(pl.get("_interact_cooldown"))
	# Immediately simulate duplicate button_down signal (must be ignored!)
	abtn.button_down.emit()
	_check(cd_after_touch > 0.20 and int(mcui.get("_action_btn_touch_idx")) == 7, "MobileControlsUI touch-first path guards duplicate button_down")
	var ev_r: InputEventScreenTouch = InputEventScreenTouch.new()
	ev_r.index = 7
	ev_r.position = touch_pos
	ev_r.pressed = false
	mcui.call("_input", ev_r)
	gm.call("set_mobile_preview_mode", saved_mob)

	# 2. Cancel scan after 2.0s -> clean SFX stop, IDLE, crate back in player hands
	desk.call("_process", 2.0)
	_check(int(desk.get("desk_state")) == 1 and float(desk.call("get_scan_progress")) > 0.2, "Scan progresses at 2.0s")
	desk.call("interact", pl)
	_check(int(desk.get("desk_state")) == 0, "Cancel scan -> DeskState.IDLE")
	_check(int(desk.get("_scan_sfx_handle")) == -1, "Cancel scan stops managed SFX handle")
	_check(int(crate.get("state")) == 1 and pl.call("get_carried_crate") == crate, "Cancel scan returns crate to player hands (CARRIED)")
	_check(crate.global_position.y > 0.1, "Returned crate above floor Y > 0.1")

	# 3. Full 5.0+ s scan + minigame cancel & re-open (0 soft-locks!)
	desk.call("interact", pl)
	_check(int(desk.get("desk_state")) == 1, "Re-mount -> DeskState.SCANNING")
	var eff_dur: float = float(desk.call("get_effective_scan_duration"))
	desk.call("_process", 4.5)
	_check(int(desk.get("desk_state")) == 1, "At 4.5s still SCANNING (eff_dur=%.2fs)" % eff_dur)
	desk.call("_process", maxf(1.0, eff_dur - 4.0))
	_check(int(desk.get("desk_state")) == 2, "After 5.0+ s enters DeskState.AWAITING_CONFIRM")
	_check(desk.get("mounted_crate") == crate, "mounted_crate intact in AWAITING_CONFIRM")

	# Simulate player cancelling / closing ScanMathMinigameUI
	smui.call("open_for_desk", desk, crate)
	_check(bool(smui.get("visible")), "ScanMathMinigameUI opened")
	smui.call("close_minigame")
	_check(not bool(smui.get("visible")), "ScanMathMinigameUI closed by cancel")
	_check(int(desk.get("desk_state")) == 2 and desk.get("mounted_crate") == crate, "Closing minigame leaves desk in AWAITING_CONFIRM (0 soft-lock!)")

	# Re-open minigame via [E] without re-scanning 5s -> solve all 5 levels
	desk.call("interact", pl)
	_check(bool(smui.get("visible")), "[E] on AWAITING_CONFIRM immediately re-opens minigame")
	var solved_all: bool = true
	for _lvl: int in range(5):
		var ans: int = int(smui.call("get_expected_answer"))
		if not bool(smui.call("submit_answer_value", ans)):
			solved_all = false
	_check(solved_all and bool(crate.get("is_scanned")), "5-level math confirm marks crate is_scanned")
	_check(int(desk.get("desk_state")) == 3, "Solved minigame -> DeskState.SCANNED_READY")

	# 4. Pickup via crate.interact() redirect + no re-scan + deliver to CargoReceiver
	crate.call("interact", pl)
	_check(int(crate.get("state")) == 1 and pl.call("get_carried_crate") == crate, "crate.interact() delegates to desk and picks up scanned crate")
	_check(int(desk.get("desk_state")) == 0 and desk.get("mounted_crate") == null, "Desk returns to IDLE after pickup")

	# Attempt to place already-scanned crate back on ScanningDesk -> must NOT re-scan!
	desk.call("interact", pl)
	_check(int(desk.get("desk_state")) == 0 and pl.call("get_carried_crate") == crate, "Already-scanned crate NOT re-mounted on desk")

	# Deliver to CargoReceiver
	recv.call("interact", pl)
	_check(int(crate.get("state")) == 3 and bool(crate.get("is_delivered")), "CargoReceiver sets CrateState.DELIVERED")
	_check(bool(tm.call("is_task_completed", "box_a14")), "CargoReceiver completes task box_a14")

	# 5. Death while carrying crate + open minigame, then reset_shift_in_place()
	var decoy: Node3D = wb.get_node_or_null("DecoyCrate_1") as Node3D
	_check(decoy != null, "DecoyCrate_1 exists for death-drop test")
	if decoy != null:
		decoy.call("interact", pl)
		smui.call("open_for_desk", desk, decoy)
		pl.call("start_capture_sequence", null)
		_check(not bool(smui.get("visible")), "Minigame force-closed on player death")
		_check(int(decoy.get("state")) == 0 and decoy.global_position.y > 0.1, "Carried crate safely dropped to FREE above floor on death", "y=%.2f" % decoy.global_position.y)

	# Reset shift in place -> all desks IDLE, all crates FREE, 0 dangling refs
	g.call("reset_shift_in_place", 1, 102)
	await _wait_frames(4)
	_check(int(desk.get("desk_state")) == 0 and desk.get("mounted_crate") == null, "reset_shift_in_place resets desk to IDLE with null ref")
	var all_crates_free: bool = true
	for cc_n: Node in get_nodes_in_group("cargo_crates"):
		if is_instance_valid(cc_n) and not cc_n.is_queued_for_deletion():
			if int(cc_n.get("state")) != 0:
				all_crates_free = false
	_check(all_crates_free, "All crates FREE after reset_shift_in_place")


func _test_part_b_mobile60(gm: Node, g: Node, wb: Node, pl: Node3D) -> void:
	print("--- PART B: MOBILE 60 FPS PIPELINE AUDIT ---")
	# 1. project.godot .mobile overrides
	_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", "")) == "mobile", "rendering_method.mobile == mobile")
	_check(int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size.mobile", 0)) == 512, "atlas_size.mobile == 512")
	_check(bool(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_16_bits.mobile", false)), "atlas_16_bits.mobile == true")
	_check(int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality.mobile", -1)) == 0, "soft_shadow_filter_quality.mobile == 0 (Hard 1-tap)")
	_check(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d.mobile", -1)) == 0, "msaa_3d.mobile == 0")
	_check(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/screen_space_aa.mobile", -1)) == 0, "screen_space_aa.mobile == 0")
	_check(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false)), "import_etc2_astc == true")

	# 2. Simulate Poco X7 Pro 2712x1220 & 2400x1080 on MOBILE_HIGH_60
	gm.call("set_mobile_preview_mode", true)
	root.size = Vector2i(2712, 1220)
	gm.call("set_graphics_quality", 2, true)
	var we: WorldEnvironment = g.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var lc: Node = g.get_node_or_null("LightingController")
	var crt_rect: ColorRect = g.get_node_or_null("CrtLayer/CrtRect") as ColorRect
	var crt_mat: ShaderMaterial = crt_rect.material as ShaderMaterial if crt_rect != null else null
	gm.call("apply_custom_graphics", we, lc, crt_mat)
	pl.call("apply_graphics_quality", 2)
	var zlc: Node = g.get_node_or_null("ZoneLightCuller")
	if zlc != null:
		zlc.call("update_culling_for_pos", pl.global_position, true)
	await _wait_frames(3)

	var sc_2712: float = root.scaling_3d_scale
	var dpm: Node = root.get_node_or_null("DeviceParityManager")
	var math_2712: float = float(dpm.call("get_mobile_target_3d_scale", 2, Vector2(2712, 1220), 1.0)) if dpm != null else sc_2712
	var math_2400: float = float(dpm.call("get_mobile_target_3d_scale", 2, Vector2(2400, 1080), 1.0)) if dpm != null else sc_2712
	_check(math_2712 >= 0.58 and math_2712 <= 0.72 and sc_2712 >= 0.58 and sc_2712 <= 0.72, "2712x1220 MOBILE_HIGH_60 scaling_3d_scale in 0.58..0.72", "math=%.3f vp=%.3f" % [math_2712, sc_2712])
	root.size = Vector2i(2400, 1080)
	gm.call("apply_custom_graphics", we, lc, crt_mat)
	var sc_2400: float = root.scaling_3d_scale
	_check(math_2400 >= 0.58 and math_2400 <= 0.72 and sc_2400 >= 0.58 and sc_2400 <= 0.72, "2400x1080 MOBILE_HIGH_60 scaling_3d_scale in 0.58..0.72", "math=%.3f vp=%.3f" % [math_2400, sc_2400])
	print("SCALE_MATH: 2712x1220=%.3f (vp=%.3f) | 2400x1080=%.3f (vp=%.3f)" % [math_2712, sc_2712, math_2400, sc_2400])
	root.size = Vector2i(2712, 1220)
	gm.call("apply_custom_graphics", we, lc, crt_mat)

	_check(Engine.max_fps >= 60 or Engine.max_fps == 0, "MOBILE_HIGH_60 Engine.max_fps >= 60 (never 30!)", "got=%d" % Engine.max_fps)
	_check(we != null and we.environment != null and not we.environment.glow_enabled, "MOBILE_HIGH_60 glow_enabled == false")
	var crt_src: String = crt_mat.shader.code if (crt_mat != null and crt_mat.shader != null) else ""
	_check(not crt_src.contains("hint_screen_texture"), "Mobile CRT shader has NO hint_screen_texture")

	var bbc_count: int = 0
	var shadow_lights: int = 0
	var omni_vis_zlc: int = int(zlc.call("get_visible_count")) if zlc != null else 0
	var occ_count: int = 0
	var concave_count: int = 0
	var stack: Array[Node] = [g]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BackBufferCopy:
			bbc_count += 1
		if n is OccluderInstance3D:
			occ_count += 1
		if n is CollisionShape3D and (n as CollisionShape3D).shape is ConcavePolygonShape3D:
			concave_count += 1
		if n is Light3D and (n as Light3D).visible and (n as Light3D).shadow_enabled:
			shadow_lights += 1
		for ch: Node in n.get_children():
			stack.append(ch)
	_check(bbc_count == 0, "Zero BackBufferCopy nodes", "got=%d" % bbc_count)
	_check(shadow_lights <= 1, "MOBILE_HIGH_60 active shadow lights <= 1 (flashlight only)", "got=%d" % shadow_lights)
	_check(omni_vis_zlc <= 3, "MOBILE_HIGH_60 ZoneLightCuller active lights <= 3", "got=%d" % omni_vis_zlc)

	# 3. Geometry & HD UNIT-00
	var static_mi: int = 0
	for ch: Node in wb.get_children():
		if ch is MeshInstance3D:
			static_mi += 1
	var nav_r: Node = wb.get_node_or_null("NavigationRegion3D")
	if nav_r != null:
		for ch2: Node in nav_r.get_children():
			if ch2 is MeshInstance3D:
				static_mi += 1
	_check(static_mi < 45, "Static MeshInstance3D < 45", "got=%d" % static_mi)
	_check(occ_count >= 18, "OccluderInstance3D >= 18", "got=%d" % occ_count)
	_check(concave_count == 0, "ConcavePolygonShape3D == 0", "got=%d" % concave_count)

	var mtb_scr: GDScript = load("res://scripts/entity/monster_texture_baker.gd") as GDScript
	var mob_hi_sz: int = int(mtb_scr.call("get_hero_texture_size_for_quality", true, 2))
	var pc_sz: int = int(mtb_scr.call("get_hero_texture_size_for_quality", false, 2))
	_check(mob_hi_sz == 768 and pc_sz == 1024, "HD UNIT-00 sizes: mobile HIGH=768, PC=1024", "mob=%d pc=%d" % [mob_hi_sz, pc_sz])
	var hero_mats: Array = mtb_scr.call("get_all_hero_materials") as Array
	var nearest_cnt: int = 0
	var mipmap_ok: bool = true
	for hm_v: Variant in hero_mats:
		var hm: StandardMaterial3D = hm_v as StandardMaterial3D
		if hm == null:
			continue
		if hm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST or hm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS:
			nearest_cnt += 1
		if hm.albedo_texture != null and hm.albedo_texture.get_image() != null:
			if hm.albedo_texture.get_image().get_width() < 512 or not hm.albedo_texture.get_image().has_mipmaps():
				mipmap_ok = false
	_check(nearest_cnt == 0 and mipmap_ok, "HD UNIT-00: 0 NEAREST materials, all textures >= 512 with mipmaps")

	# 4. Real uncapped per-frame CPU time (< 12.0 ms budget inside 16.6 ms 60 FPS frame)
	var saved_max_fps: int = Engine.max_fps
	Engine.max_fps = 0
	await _wait_frames(10)
	var samples_ms: Array[float] = []
	for _f: int in range(30):
		var ft0: int = Time.get_ticks_usec()
		await process_frame
		samples_ms.append(float(Time.get_ticks_usec() - ft0) / 1000.0)
	Engine.max_fps = saved_max_fps
	samples_ms.sort()
	var med_cpu_ms: float = samples_ms[samples_ms.size() / 2]
	_check(med_cpu_ms < 12.0, "CPU frame time (uncapped median) < 12.0 ms", "median=%.3f ms" % med_cpu_ms)
	print("MOBILE_HIGH_60: scale_2712=%.3f scale_2400=%.3f max_fps=%d sh=%d zlc=%d cpu_ms=%.3f" % [sc_2712, sc_2400, Engine.max_fps, shadow_lights, omni_vis_zlc, med_cpu_ms])
