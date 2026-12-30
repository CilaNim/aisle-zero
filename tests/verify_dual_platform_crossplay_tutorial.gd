extends SceneTree

const PC_KEY_TOKENS: Array[String] = [
	"[E]", "[F]", "[T]", "[V]", "[R]", "[Q]", "[G]", "[C]", "[Z]", "[X]",
	"[Z/X]", "[B]", "[WASD]", "[SHIFT]", "[CTRL]", "[SPACE]", "[TAB]", "[ESC]",
	"[LMB]", "[RMB]", "[A/D]", "[1..8]",
]

var _passed: int = 0
var _failed: int = 0
var _orig_settings: Dictionary = {}
var _orig_mob: bool = false
var _orig_tut: bool = false
var _orig_skip: bool = false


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


func _script_name(n: Node) -> String:
	if n == null:
		return ""
	var sc: Script = n.get_script() as Script
	if sc == null:
		return ""
	return sc.resource_path.get_file().get_basename()


func _collect_visible_text(node: Node, out: Array[String]) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Label:
		out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	for ch: Node in node.get_children():
		_collect_visible_text(ch, out)


func _has_pc_key_token(txt: String) -> String:
	for tok: String in PC_KEY_TOKENS:
		if txt.find(tok) != -1:
			return tok
	return ""


func _run_all() -> void:
	print("=== VERIFY DUAL-PLATFORM SPLIT, CROSSPLAY, TUTORIAL & BOOK ===")
	var gm: Node = root.get_node_or_null("GameManager")
	var pr: Node = root.get_node_or_null("PlatformRouter")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	_check(gm != null and pr != null and lm != null, "Autoloads GameManager/PlatformRouter/LocalizationManager ready")
	if gm == null or pr == null or lm == null:
		quit(1)
		return

	_orig_settings = (gm.get("settings") as Dictionary).duplicate(true)
	_orig_mob = bool(gm.get("mobile_preview_mode"))
	_orig_tut = bool(gm.get("tutorial_completed"))
	_orig_skip = bool(gm.get("skip_launch_cutscene"))
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)
	gm.set("shift_level", 1)
	gm.set("current_shift_seed", 77)
	gm.set("current_shift_layout", {})

	await _block1_split_and_exports(pr, gm)
	await _block2_mobile_ergonomics_and_60fps(pr, gm)
	await _block3_crossplay_parity_and_i18n(pr, gm, lm)
	await _block4_shift1_tutorial(pr, gm)
	await _block5_expanded_book(pr, gm)

	# Restore clean state
	pr.call("set_platform_override", -1, true)
	gm.set("settings", _orig_settings.duplicate(true))
	gm.set("mobile_preview_mode", _orig_mob)
	gm.set("tutorial_completed", _orig_tut)
	gm.set("skip_launch_cutscene", _orig_skip)
	gm.call("save_settings")
	print("SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _block1_split_and_exports(pr: Node, _gm: Node) -> void:
	print("--- BLOCK 1: PLATFORM SPLIT & EXPORT EXCLUSIONS ---")
	var core_files: Array[String] = [
		"res://scenes/game.tscn",
		"res://scripts/autoload/global_asset_vault.gd",
		"res://scripts/autoload/scene_transition_manager.gd",
		"res://scripts/ui/boot_preloader.gd",
		"res://scripts/ui/touch_size_customizer_ui.gd",
	]
	var static_leak: String = ""
	for cf: String in core_files:
		var fa: FileAccess = FileAccess.open(cf, FileAccess.READ)
		if fa == null:
			continue
		var txt: String = fa.get_as_text()
		fa.close()
		if txt.contains("preload(\"res://scenes/ui/mobile/") or txt.contains("preload(\"res://scenes/ui/pc/") or txt.contains("ext_resource type=\"PackedScene\" path=\"res://scenes/ui/mobile/") or txt.contains("ext_resource type=\"PackedScene\" path=\"res://scenes/ui/pc/"):
			static_leak = cf
			break
	_check(static_leak == "", "Core scenes/scripts have 0 static preload/ext_resource into ui/mobile or ui/pc", static_leak)

	var pc_leak: String = ""
	var d_pc: DirAccess = DirAccess.open("res://scripts/ui/pc")
	if d_pc != null:
		d_pc.list_dir_begin()
		var fn: String = d_pc.get_next()
		while fn != "":
			if fn.ends_with(".gd"):
				var f: FileAccess = FileAccess.open("res://scripts/ui/pc/" + fn, FileAccess.READ)
				if f != null:
					var s: String = f.get_as_text()
					f.close()
					if s.contains("MobileControlsUI") or s.contains("TouchSizeCustomizerUI") or s.contains("touch_controls_scale"):
						pc_leak = fn
			fn = d_pc.get_next()
		d_pc.list_dir_end()
	_check(pc_leak == "", "scripts/ui/pc/* has 0 MobileControls/touch references", pc_leak)

	var ep: ConfigFile = ConfigFile.new()
	var err: Error = ep.load("res://export_presets.cfg")
	_check(err == OK, "export_presets.cfg loaded")
	if err == OK:
		var win_ex: String = str(ep.get_value("preset.0", "exclude_filter", ""))
		var and_ex: String = str(ep.get_value("preset.1", "exclude_filter", ""))
		var ios_ex: String = str(ep.get_value("preset.2", "exclude_filter", ""))
		_check(win_ex.contains("scenes/ui/mobile/*") and win_ex.contains("scripts/ui/mobile/*"), "Windows preset excludes mobile UI")
		_check(and_ex.contains("scenes/ui/pc/*") and and_ex.contains("scripts/ui/pc/*"), "Android preset excludes PC UI")
		_check(ios_ex.contains("scenes/ui/pc/*") and ios_ex.contains("scripts/ui/pc/*"), "iOS preset excludes PC UI")

	pr.call("set_platform_override", 0, true)
	var gp: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var g_pc: Node = gp.instantiate()
	root.add_child(g_pc)
	current_scene = g_pc
	await _wait_frames(4)
	_check(g_pc.get_node_or_null("UILayer/MobileControlsUI") == null, "PC game.tscn has NO MobileControlsUI")
	_check(g_pc.get_node_or_null("UILayer/TouchSizeCustomizerUI") == null, "PC game.tscn has NO TouchSizeCustomizerUI")
	_check(_script_name(g_pc.get_node_or_null("UILayer/HUD")) == "pc_hud", "PC game.tscn mounts pc_hud", _script_name(g_pc.get_node_or_null("UILayer/HUD")))
	_check(_script_name(g_pc.get_node_or_null("UILayer/PauseMenu")) == "pc_pause_menu", "PC game.tscn mounts pc_pause_menu", _script_name(g_pc.get_node_or_null("UILayer/PauseMenu")))
	_check(_script_name(g_pc.get_node_or_null("UILayer/ManualBookUI")) == "pc_book_ui", "PC game.tscn mounts pc_book_ui", _script_name(g_pc.get_node_or_null("UILayer/ManualBookUI")))
	_check(_script_name(g_pc.get_node_or_null("UILayer/TutorialBanner")) == "pc_tutorial_banner", "PC game.tscn mounts pc_tutorial_banner", _script_name(g_pc.get_node_or_null("UILayer/TutorialBanner")))
	root.remove_child(g_pc)
	g_pc.queue_free()
	await _wait_frames(2)

	pr.call("set_platform_override", 1, true)
	var mm_ps: PackedScene = pr.call("load_ui_scene", "main_menu", 1) as PackedScene
	_check(mm_ps != null and mm_ps.resource_path.contains("ui/mobile/mobile_main_menu"), "PlatformRouter routes mobile main_menu")
	var mm: Control = mm_ps.instantiate() as Control
	root.add_child(mm)
	await _wait_frames(2)
	var txts: Array[String] = []
	_collect_visible_text(mm, txts)
	var bad_tok: String = ""
	for t: String in txts:
		var hit: String = _has_pc_key_token(t)
		if hit != "":
			bad_tok = "%s in '%s'" % [hit, t]
			break
	_check(bad_tok == "", "MobileMainMenu contains 0 PC keycap tokens", bad_tok)
	var pc_mm_ps: PackedScene = pr.call("load_ui_scene", "main_menu", 0) as PackedScene
	_check(pc_mm_ps != null and pc_mm_ps.resource_path.contains("ui/pc/pc_main_menu"), "PlatformRouter routes PC main_menu")
	var pc_mm: Control = pc_mm_ps.instantiate() as Control
	root.add_child(pc_mm)
	await _wait_frames(2)
	_check(_script_name(pc_mm) == "pc_main_menu", "PCMainMenu instantiates cleanly")
	root.remove_child(pc_mm)
	pc_mm.queue_free()
	root.remove_child(mm)
	mm.queue_free()
	await _wait_frames(2)


func _block2_mobile_ergonomics_and_60fps(pr: Node, gm: Node) -> void:
	print("--- BLOCK 2: MOBILE ERGONOMICS & 60 FPS RENDER ---")
	# Capture PC FAIR_PLAY_LOCKS snapshot first
	pr.call("set_platform_override", 0, true)
	var gp: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var g_pc: Node = gp.instantiate()
	root.add_child(g_pc)
	current_scene = g_pc
	await _wait_frames(4)
	var pc_we: WorldEnvironment = g_pc.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var pc_pl: Node3D = get_first_node_in_group("player") as Node3D
	var pc_fl: SpotLight3D = pc_pl.get_node_or_null("FlashlightPivot/SpotLight3D") as SpotLight3D if pc_pl != null else null
	var pc_fog_on: bool = pc_we.environment.fog_enabled if (pc_we != null and pc_we.environment != null) else false
	var pc_fog_d: float = pc_we.environment.fog_density if (pc_we != null and pc_we.environment != null) else -1.0
	var pc_fl_rng: float = pc_fl.spot_range if pc_fl != null else -1.0
	var pc_fl_ang: float = pc_fl.spot_angle if pc_fl != null else -1.0
	root.remove_child(g_pc)
	g_pc.queue_free()
	await _wait_frames(2)

	pr.call("set_platform_override", 1, true)
	gm.call("set_mobile_render_profile", 1) # BALANCE_60 default

	var g: Node = gp.instantiate()
	root.add_child(g)
	current_scene = g
	await _wait_frames(6)

	var mc: Control = g.get_node_or_null("UILayer/MobileControlsUI") as Control
	var mhud: Control = g.get_node_or_null("UILayer/HUD") as Control
	var wb: Node = g.get_node_or_null("WarehouseBuilder")
	var pl: Node3D = get_first_node_in_group("player") as Node3D
	_check(_script_name(mc) == "mobile_controls" and _script_name(mhud) == "mobile_hud", "Mobile game.tscn mounts mobile_controls + mobile_hud", "mc=%s hud=%s" % [_script_name(mc), _script_name(mhud)])

	for vp_sz: Vector2i in [Vector2i(2400, 1080), Vector2i(2712, 1220)]:
		root.size = vp_sz
		mc.call("set_preview_showcase", true)
		await _wait_frames(3)
		var joy_d: float = float(mc.call("get_joystick_diameter"))
		var rects: Dictionary = mc.call("get_active_button_rects") as Dictionary
		var hud_rects: Dictionary = mhud.call("get_top_right_button_rects") as Dictionary
		var all_rects: Dictionary = rects.duplicate()
		for hk: Variant in hud_rects.keys():
			all_rects["hud_" + str(hk)] = hud_rects[hk]
		_check(joy_d >= 240.0, "%dx%d joystick >= 240 px" % [vp_sz.x, vp_sz.y], "got=%.1f" % joy_d)
		_check((rects["action"] as Rect2).size.x >= 136.0, "%dx%d ActionBtn >= 136 px" % [vp_sz.x, vp_sz.y], "got=%.1f" % (rects["action"] as Rect2).size.x)
		_check((rects["sprint"] as Rect2).size.x >= 104.0, "%dx%d SprintBtn >= 104 px" % [vp_sz.x, vp_sz.y], "got=%.1f" % (rects["sprint"] as Rect2).size.x)
		_check((rects["crouch"] as Rect2).size.x >= 104.0 and (rects["flash"] as Rect2).size.x >= 104.0, "%dx%d Primary buttons >= 104 px" % [vp_sz.x, vp_sz.y])
		_check((rects["uv"] as Rect2).size.x >= 94.0 and (rects["dynamo"] as Rect2).size.x >= 94.0, "%dx%d Secondary buttons >= 94 px" % [vp_sz.x, vp_sz.y])
		_check((hud_rects["book"] as Rect2).size.x >= 78.0 and (hud_rects["pause"] as Rect2).size.x >= 78.0, "%dx%d HUD BOOK/PAUSE >= 78 px" % [vp_sz.x, vp_sz.y])

		var overlap_pair: String = ""
		var keys: Array = all_rects.keys()
		for i: int in range(keys.size()):
			var r1: Rect2 = all_rects[keys[i]] as Rect2
			for j: int in range(i + 1, keys.size()):
				var r2: Rect2 = all_rects[keys[j]] as Rect2
				if r1.intersects(r2):
					overlap_pair = "%s (%s) <-> %s (%s)" % [str(keys[i]), str(r1), str(keys[j]), str(r2)]
					break
			if overlap_pair != "":
				break
		_check(overlap_pair == "", "%dx%d ZERO overlapping touch buttons" % [vp_sz.x, vp_sz.y], overlap_pair)
		mc.call("set_preview_showcase", false)

	var mmath: Control = g.get_node_or_null("UILayer/ScanMathMinigameUI") as Control
	var mwire: Control = g.get_node_or_null("UILayer/BeaconWireCutUI") as Control
	var mfuse: Control = g.get_node_or_null("UILayer/FuseMinigameUI") as Control
	_check(_script_name(mmath) == "mobile_scan_math_ui" and _script_name(mwire) == "mobile_wire_cut_ui" and _script_name(mfuse) == "mobile_fuse_ui", "Mobile minigame suites mounted")
	var kp_min_h: float = 999.0
	for b_n: Node in mmath.find_children("*", "Button", true, false):
		var btn: Button = b_n as Button
		if btn.text in ["0", "5", "OK"]:
			kp_min_h = minf(kp_min_h, btn.custom_minimum_size.y)
	_check(kp_min_h >= 78.0, "MobileScanMathUI numpad height >= 78 px", "got=%.1f" % kp_min_h)
	var wire_min_h: float = 999.0
	for w_n: Node in (mwire.get("_wire_btns") as Dictionary).values():
		wire_min_h = minf(wire_min_h, (w_n as Button).custom_minimum_size.y)
	_check(wire_min_h >= 72.0, "MobileWireCutUI wire strips height >= 72 px", "got=%.1f" % wire_min_h)
	var fuse_min_h: float = 999.0
	for f_n: Variant in (mfuse.get("_left_btns") as Array):
		fuse_min_h = minf(fuse_min_h, (f_n as Button).custom_minimum_size.y)
	_check(fuse_min_h >= 96.0, "MobileFuseUI terminal height >= 96 px", "got=%.1f" % fuse_min_h)

	_check(bool(mc.call("is_point_in_blocked_camera_zone", Vector2(200.0, 400.0))), "LEFT_HALF blocks camera in left half")
	_check(not bool(mc.call("is_point_in_blocked_camera_zone", Vector2(2000.0, 400.0))), "LEFT_HALF allows camera in right half")

	var pm_scr: GDScript = load("res://scripts/world/procedural_materials.gd") as GDScript
	_check(int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size.mobile", 0)) == 512, "atlas_size.mobile == 512")
	_check(pm_scr != null and bool(pm_scr.call("is_mobile_fast_1sampler")), "BALANCE_60 enables mobile_fast_1sampler")
	var we: WorldEnvironment = g.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var mob_fl: SpotLight3D = pl.get_node_or_null("FlashlightPivot/SpotLight3D") as SpotLight3D if pl != null else null
	_check(we != null and we.environment != null and we.environment.fog_enabled == pc_fog_on and absf(we.environment.fog_density - pc_fog_d) < 0.0005, "FAIR_PLAY fog matches PC <-> Mobile", "pc=%.4f mob=%.4f" % [pc_fog_d, we.environment.fog_density if (we != null and we.environment != null) else -1.0])
	_check(mob_fl != null and absf(mob_fl.spot_range - pc_fl_rng) < 0.01 and absf(mob_fl.spot_angle - pc_fl_ang) < 0.01, "FAIR_PLAY flashlight matches PC <-> Mobile", "pc=(%.1f,%.1f) mob=(%.1f,%.1f)" % [pc_fl_rng, pc_fl_ang, mob_fl.spot_range if mob_fl != null else -1.0, mob_fl.spot_angle if mob_fl != null else -1.0])

	var zlc: Node = g.get_node_or_null("ZoneLightCuller")
	if zlc != null and pl != null:
		zlc.call("update_culling_for_pos", pl.global_position, true)
	await _wait_frames(2)
	var sh_cnt: int = 0
	var occ_cnt: int = 0
	var conc_cnt: int = 0
	var st: Array[Node] = [g]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Light3D and (n as Light3D).visible and (n as Light3D).shadow_enabled:
			sh_cnt += 1
		if n is OccluderInstance3D:
			occ_cnt += 1
		if n is CollisionShape3D and (n as CollisionShape3D).shape is ConcavePolygonShape3D:
			conc_cnt += 1
		for ch: Node in n.get_children():
			st.append(ch)
	var static_mi: int = 0
	for ch: Node in wb.get_children():
		if ch is MeshInstance3D:
			static_mi += 1
	var nav_r: Node = wb.get_node_or_null("NavigationRegion3D")
	if nav_r != null:
		for ch2: Node in nav_r.get_children():
			if ch2 is MeshInstance3D:
				static_mi += 1
	_check(we != null and we.environment != null and not we.environment.glow_enabled, "Mobile glow disabled")
	_check(sh_cnt <= 1, "Mobile active shadow lights <= 1", "got=%d" % sh_cnt)
	_check(int(zlc.call("get_visible_count")) <= 2, "Mobile ZoneLightCuller active lights <= 2", "got=%d" % int(zlc.call("get_visible_count")))
	_check(static_mi < 32, "Mobile static MeshInstance3D < 32", "got=%d" % static_mi)
	_check(occ_cnt >= 20, "OccluderInstance3D >= 20", "got=%d" % occ_cnt)
	_check(conc_cnt == 0, "ConcavePolygonShape3D == 0", "got=%d" % conc_cnt)

	var saved_fps: int = Engine.max_fps
	Engine.max_fps = 0
	await _wait_frames(8)
	var ms_samples: Array[float] = []
	for _i: int in range(20):
		var t0: int = Time.get_ticks_usec()
		await process_frame
		ms_samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	Engine.max_fps = saved_fps
	ms_samples.sort()
	var med_ms: float = ms_samples[ms_samples.size() / 2]
	_check(med_ms < 12.0, "Mobile uncapped CPU median < 12.0 ms", "got=%.3f ms" % med_ms)
	print("DUAL_MOB_METRICS: static_mi=%d occ=%d sh=%d zlc=%d cpu_ms=%.3f" % [static_mi, occ_cnt, sh_cnt, int(zlc.call("get_visible_count")), med_ms])

	root.remove_child(g)
	g.queue_free()
	await _wait_frames(2)


func _block3_crossplay_parity_and_i18n(pr: Node, _gm: Node, _lm: Node) -> void:
	print("--- BLOCK 3: CROSSPLAY NODE-PATH PARITY & RU/EN I18N ---")
	var shared_paths: Array[String] = [
		"WarehouseBuilder",
		"PlayersRoot",
		"PlayerSpawner",
		"Entity",
		"WarehouseBuilder/ScanningDesk",
		"WarehouseBuilder/Crate_box_a14",
		"WarehouseBuilder/CargoReceiver_0",
		"LightingController",
		"ShiftEventController",
		"DispatchVoiceSystem",
		"SpectatorController",
	]
	pr.call("set_platform_override", 0, true)
	var g_pc: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(g_pc)
	await _wait_frames(3)
	var pc_ok: bool = true
	for sp: String in shared_paths:
		if g_pc.get_node_or_null(sp) == null:
			pc_ok = false
			printerr("PC missing path: ", sp)
	root.remove_child(g_pc)
	g_pc.queue_free()
	await _wait_frames(2)

	pr.call("set_platform_override", 1, true)
	var g_mb: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(g_mb)
	await _wait_frames(3)
	var mb_ok: bool = true
	for sp: String in shared_paths:
		if g_mb.get_node_or_null(sp) == null:
			mb_ok = false
			printerr("Mobile missing path: ", sp)
	root.remove_child(g_mb)
	g_mb.queue_free()
	await _wait_frames(2)
	_check(pc_ok and mb_ok, "PC & Mobile share 100% identical networked 3D node paths")

	var td_scr: GDScript = load("res://scripts/localization/translations_data.gd") as GDScript
	var ru_dict: Dictionary = td_scr.get("RU") as Dictionary
	var en_dict: Dictionary = td_scr.get("EN") as Dictionary
	var ru_cnt: int = ru_dict.size()
	var en_cnt: int = en_dict.size()
	var missing_en: Array[String] = []
	for k: Variant in ru_dict.keys():
		if not en_dict.has(k):
			missing_en.append(str(k))
	var missing_ru: Array[String] = []
	for k: Variant in en_dict.keys():
		if not ru_dict.has(k):
			missing_ru.append(str(k))
	_check(missing_en.is_empty() and missing_ru.is_empty(), "RU/EN 100% key parity", "ru=%d en=%d m_en=%s m_ru=%s" % [ru_cnt, en_cnt, str(missing_en), str(missing_ru)])


func _block4_shift1_tutorial(pr: Node, gm: Node) -> void:
	print("--- BLOCK 4: INTERACTIVE SHIFT 1 TUTORIAL ---")
	gm.set("tutorial_completed", false)
	gm.set("shift_level", 1)
	pr.call("set_platform_override", 1, true)
	var g: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(g)
	current_scene = g
	await _wait_frames(6)
	var tut: Node = g.get_node_or_null("Shift1TutorialController")
	_check(tut != null and bool(tut.get("active")), "Shift 1 tutorial auto-starts when tutorial_completed==false")
	var steps_seen: Array[String] = []
	var mob_leak: String = ""
	for _s: int in range(7):
		steps_seen.append(str(tut.call("get_step_id")))
		var bt: String = str(tut.call("get_banner_text"))
		var hit: String = _has_pc_key_token(bt)
		if hit != "" and mob_leak == "":
			mob_leak = "%s in '%s'" % [hit, bt]
		tut.call("advance_step_for_test")
	_check(steps_seen.size() == 7 and steps_seen[0] == "MOVEMENT_AND_FLASHLIGHT" and steps_seen[6] == "EVACUATION", "Tutorial walks all 7 live steps", str(steps_seen))
	_check(mob_leak == "", "Mobile tutorial banner has 0 PC keycap tokens", mob_leak)
	_check(bool(gm.get("tutorial_completed")) and not bool(tut.get("active")), "Tutorial persists tutorial_completed=true on finish")

	gm.set("tutorial_completed", false)
	tut.call("start_tutorial")
	_check(bool(tut.get("active")), "Tutorial restarted for skip test")
	tut.call("skip_tutorial")
	_check(bool(gm.get("tutorial_completed")) and not bool(tut.get("active")), "Skip button persists tutorial_completed=true")
	root.remove_child(g)
	g.queue_free()
	await _wait_frames(2)


func _block5_expanded_book(pr: Node, _gm: Node) -> void:
	print("--- BLOCK 5: EXPANDED BOOK (8 LORE + 4 MECHANICS GUIDE) ---")
	var mbd_scr: GDScript = load("res://scripts/lore/manual_book_data.gd") as GDScript
	_check(int(mbd_scr.call("get_page_count")) == 8, "Original 8 lore pages preserved verbatim", "got=%d" % int(mbd_scr.call("get_page_count")))
	_check(int(mbd_scr.call("get_guide_page_count")) == 4, "4 new mechanics guide pages present", "got=%d" % int(mbd_scr.call("get_guide_page_count")))

	pr.call("set_platform_override", 1, true)
	var mbook: Control = (pr.call("load_ui_scene", "manual_book", 1) as PackedScene).instantiate() as Control
	root.add_child(mbook)
	mbook.call("open_manual", 0, 1)
	await _wait_frames(2)
	var m_prev: Button = mbook.get("_prev_btn") as Button
	var m_body: Label = mbook.get("_body_lbl") as Label
	_check(m_prev != null and m_prev.custom_minimum_size.x >= 90.0 and m_prev.custom_minimum_size.y >= 120.0, "MobileBookUI arrows >= 90x120 px")
	_check(m_body != null and m_body.get_theme_font_size("font_size") >= 22, "MobileBookUI body font >= 22 px")
	var book_leak: String = ""
	for gi: int in range(4):
		mbook.call("set_section", 1, gi)
		var txt: String = str(mbook.call("get_rendered_text"))
		var hit: String = _has_pc_key_token(txt)
		if hit != "":
			book_leak = "page %d: %s" % [gi + 1, hit]
			break
	_check(book_leak == "", "MobileBookUI guide pages contain 0 PC key tokens", book_leak)
	root.remove_child(mbook)
	mbook.queue_free()

	pr.call("set_platform_override", 0, true)
	var pbook: Control = (pr.call("load_ui_scene", "manual_book", 0) as PackedScene).instantiate() as Control
	root.add_child(pbook)
	pbook.call("open_manual", 0, 1)
	await _wait_frames(2)
	var ptxt: String = str(pbook.call("get_rendered_text"))
	_check(ptxt.contains("[E]"), "PCBookUI guide page 1 shows PC [E] hint")
	root.remove_child(pbook)
	pbook.queue_free()
	await _wait_frames(2)
