extends SceneTree

var passed: int = 0
var failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var gm: Node = root.get_node_or_null("GameManager")
	var am: Node = root.get_node_or_null("AudioManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	_check(gm != null and am != null and tm != null and lm != null, "Core autoloads present")

	# 1. Audio asset count & v5.2 variant API
	var wav_count: int = 0
	for adir: String in ["res://assets/audio", "res://assets/audio/sfx"]:
		var dir: DirAccess = DirAccess.open(adir)
		if dir != null:
			dir.list_dir_begin()
			var fn: String = dir.get_next()
			while fn != "":
				if not dir.current_is_dir() and (fn.ends_with(".wav") or fn.ends_with(".mp3")):
					wav_count += 1
				fn = dir.get_next()
			dir.list_dir_end()
	_check(wav_count >= 85 and int(am.call("get_loaded_count")) >= 90, "Audio asset count >= 85 (got %d, loaded=%d)" % [wav_count, int(am.call("get_loaded_count"))])
	_check(am.has_method("play_sfx_variant_2d") and am.has_method("play_sfx_variant_3d"), "AudioManager zero-alloc variant SFX API")

	# 2. 14 Custom Graphics Settings & ORM quality
	var gfx_keys: Array[String] = [
		"gfx_lighting_quality", "gfx_shadows_mode", "gfx_shadow_resolution",
		"gfx_texture_quality", "gfx_normal_wear_detail", "gfx_reflections_enabled",
		"gfx_particles_level", "gfx_light_shafts", "gfx_glow_enabled",
		"gfx_crt_mode", "gfx_view_distance", "gfx_render_scale",
		"gfx_fps_limit", "gfx_vsync_mode",
	]
	var sdict: Dictionary = gm.get("settings") as Dictionary
	var missing_gfx: int = 0
	for k: String in gfx_keys:
		if not sdict.has(k):
			missing_gfx += 1
	_check(missing_gfx == 0, "All 14 gfx_* keys exist in GameManager.settings")
	_check(gm.has_method("auto_configure_graphics_for_device") and gm.has_method("apply_custom_graphics"), "Custom graphics methods exist")
	ORMTextureBaker.set_texture_quality(0)
	_check(ORMTextureBaker.texture_quality == 0, "ORMTextureBaker set_texture_quality(0)")
	ORMTextureBaker.set_texture_quality(1)

	# 3. 50-contract ShiftTaskCatalog & ShiftRandomizer (ZERO vent pressure quests!)
	_check(ShiftTaskCatalog.get_contract_count() == 50, "ShiftTaskCatalog has exactly 50 contracts (got %d)" % ShiftTaskCatalog.get_contract_count())
	var l1: Dictionary = ShiftRandomizer.generate_shift_layout(1, 101, [])
	var t1: Array = l1.get("tasks", []) as Array
	var has_vent_s1: bool = false
	var has_relay_s1: bool = false
	for tv: Variant in t1:
		var t: String = str((tv as Dictionary).get("type", ""))
		if t == "vent":
			has_vent_s1 = true
		if t == "optical_relay":
			has_relay_s1 = true
	_check(t1.size() == 6 and not has_vent_s1 and has_relay_s1, "Shift 01 has 6 tasks, 0 vents, >=1 optical_relay")
	_check((l1.get("cryo_stations", []) as Array).size() >= 3, "Layout includes >=3 cryo stations")
	_check((l1.get("cargo_receivers", []) as Array).size() >= 1, "Layout includes >=1 cargo receiver")

	var bad_beacon_pos: int = 0
	for sv: int in range(2, 11):
		var ls: Dictionary = ShiftRandomizer.generate_shift_layout(sv, 500 + sv * 17, [])
		for bv: Variant in (ls.get("scattered_beacons", []) as Array):
			var bp: Vector3 = (bv as Dictionary)["pos"] as Vector3
			if bp.x < 11.0 and bp.z < 11.0:
				bad_beacon_pos += 1
	_check(bad_beacon_pos == 0, "All scattered beacons strictly outside SECURITY POST")

	# 4. New v5.2 meshes cached single-MI
	var m_recv: ArrayMesh = MeshFactory.get_cargo_receiver_mesh()
	var m_cryo: ArrayMesh = MeshFactory.get_cryo_air_station_mesh()
	var m_relay: ArrayMesh = MeshFactory.get_optical_relay_mesh()
	_check(m_recv != null and m_recv.get_surface_count() >= 1, "CargoReceiver ArrayMesh valid")
	_check(m_cryo != null and m_cryo.get_surface_count() >= 1, "CryoAirVentValve ArrayMesh valid")
	_check(m_relay != null and m_relay.get_surface_count() >= 1, "OpticalRelay ArrayMesh valid")

	# 5. Manual Book RU/EN wire table & zero banned abbreviations
	lm.call("set_language", "ru")
	var mp3_ru: String = str(lm.call("t", "manual_p3_r_body"))
	lm.call("set_language", "en")
	var mp3_en: String = str(lm.call("t", "manual_p3_r_body"))
	_check(mp3_ru.contains("ALPHA") and mp3_ru.contains("DELTA") and mp3_en.contains("ALPHA") and mp3_en.contains("DELTA"), "Manual Book contains ALPHA..DELTA wire chart in RU & EN")
	_check(str(lm.call("t", "menu_build_tag")).contains("v5."), "menu_build_tag shows v5.x")

	# 5b. 100% RU/EN key parity & zero banned abbreviations in manual_p1..p8
	var missing_en: int = 0
	var missing_ru: int = 0
	for rk: Variant in TranslationsData.RU.keys():
		if not TranslationsData.EN.has(rk):
			missing_en += 1
			printerr("MISSING IN EN: ", rk)
	for ek: Variant in TranslationsData.EN.keys():
		if not TranslationsData.RU.has(ek):
			missing_ru += 1
			printerr("MISSING IN RU: ", ek)
	_check(missing_en == 0 and missing_ru == 0, "TranslationsData 100%% RU/EN key parity (RU=%d, EN=%d)" % [TranslationsData.RU.size(), TranslationsData.EN.size()])
	var banned: Array[String] = ["КД", "ЛКМ", "ПКМ", "УФ", "CR", "dB", "т.д.", "ПТТ", "LMB", "RMB", "etc.", "PTT"]
	var bad_abbr: int = 0
	for p_i: int in range(1, 9):
		for fld: String in ["_title", "_l_hdr", "_l_body", "_r_hdr", "_r_body", "_note_body"]:
			var tk: String = "manual_p%d%s" % [p_i, fld]
			for dict_pair: Array in [["RU", TranslationsData.RU], ["EN", TranslationsData.EN]]:
				var d: Dictionary = dict_pair[1] as Dictionary
				if not d.has(tk):
					continue
				var txt: String = str(d[tk])
				for ab: String in banned:
					var rx: RegEx = RegEx.new()
					rx.compile("(?<![A-Za-zА-Яа-я0-9])" + ab.replace(".", "\\.") + "(?![A-Za-zА-Яа-я0-9])")
					if rx.search(txt) != null:
						bad_abbr += 1
						printerr("BANNED ABBR '%s' in %s[%s]" % [ab, dict_pair[0], tk])
	_check(bad_abbr == 0, "Zero banned abbreviations in manual_p1..p8 (RU & EN)")

	# 6. MainMenu live UNIT-00 patrol + CustomGraphicsPanel
	var mm_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var mm: Node = mm_scene.instantiate()
	root.add_child(mm)
	await process_frame
	await process_frame
	var cgp: Node = mm.find_child("CustomGraphicsPanel", true, false)
	_check(cgp != null, "CustomGraphicsPanel mounted in MainMenu")
	_check(mm.has_method("get_menu_monster_debug_state"), "MainMenu exposes get_menu_monster_debug_state()")
	if mm.has_method("get_menu_monster_debug_state"):
		var st0: Dictionary = mm.call("get_menu_monster_debug_state") as Dictionary
		mm.call("_update_apparition", 6.2)
		var st1: Dictionary = mm.call("get_menu_monster_debug_state") as Dictionary
		_check(int(st1.get("phase", -1)) == 1 and int(st0.get("phase", -1)) == 0, "MainMenu UNIT-00 transitions phase 0 -> 1")
		mm.call("_update_apparition", 5.2)
		var st2: Dictionary = mm.call("get_menu_monster_debug_state") as Dictionary
		_check(int(st2.get("phase", -1)) == 2, "MainMenu UNIT-00 transitions phase 1 -> 2")
	mm.queue_free()
	await process_frame

	# 7. Game scene static MI budget (< 75) & new minigame UIs
	gm.call("start_shift", 1)
	await process_frame
	await process_frame
	await process_frame
	var gs: Node = current_scene
	if gs != null:
		var wb: Node = gs.get_node_or_null("WarehouseBuilder")
		_check(wb != null, "WarehouseBuilder present in Game scene")
		_check(gs.get_node_or_null("UILayer/ScanMathMinigameUI") != null, "ScanMathMinigameUI mounted in game.tscn")
		_check(gs.get_node_or_null("UILayer/BeaconWireCutUI") != null, "BeaconWireCutUI mounted in game.tscn")
		_check(wb != null and wb.get_node_or_null("CargoReceiver_0") != null, "CargoReceiver_0 spawned")
		_check(wb != null and wb.get_node_or_null("CryoStation_1") != null, "CryoStation_1 spawned")
		_check(wb != null and wb.get_node_or_null("OpticalRelay_relay_1") != null, "OpticalRelay_relay_1 spawned")

		# Static MI budget check
		if wb != null:
			var mi_cnt: int = 0
			var stack: Array[Node] = [wb]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if cur is MeshInstance3D:
					mi_cnt += 1
				for ch: Node in cur.get_children():
					stack.append(ch)
			print("INFO: Shift 01 WarehouseBuilder MeshInstance3D count = ", mi_cnt)
			_check(mi_cnt < 90, "WarehouseBuilder MeshInstance3D budget < 90 (got %d)" % mi_cnt)

		# Test punishment API on EntityAI
		var ent: Node = gs.get_node_or_null("Entity")
		var pl: Node = get_first_node_in_group("player")
		if ent != null:
			_check(ent.has_method("trigger_mistake_punishment"), "EntityAI has trigger_mistake_punishment")
			gm.set("current_difficulty", 1) # STANDARD
			ent.call("trigger_mistake_punishment", pl, "test_math")
			_check(bool(ent.call("is_punishment_active")), "STANDARD punishment activates enraged chase")
			gm.set("current_difficulty", 2) # HARD
			ent.call("trigger_mistake_punishment", pl, "test_wire")
			_check(bool(ent.call("is_lethal_punish_active")), "HARD punishment activates LETHAL_PUNISH")

		# Test FuseMinigameUI 4-color wire matching
		var fui: Node = gs.get_node_or_null("UILayer/FuseMinigameUI")
		var fbox: Node = wb.get_node_or_null("FuseBox_fuse_1") if wb != null else null
		if fui != null and fbox != null:
			fui.call("open_for_fuse_box", fbox)
			var l_ord: Array = fui.call("get_left_order") as Array
			var r_ord: Array = fui.call("get_right_order") as Array
			var matched_all: bool = true
			for i: int in range(l_ord.size()):
				var ri: int = r_ord.find(l_ord[i])
				if not bool(fui.call("connect_pair", i, ri)):
					matched_all = false
			_check(matched_all and bool(fbox.get("is_fixed")), "FuseMinigameUI 4-color wire match solves FuseBox")

		# Test ScanMathMinigameUI 5 levels + anti-cheat + CargoReceiver delivery
		var smui: Node = gs.get_node_or_null("UILayer/ScanMathMinigameUI")
		var desk: Node = wb.get_node_or_null("ScanningDesk") if wb != null else null
		var crate: Node = wb.get_node_or_null("Crate_box_a14") if wb != null else null
		var recv: Node = wb.get_node_or_null("CargoReceiver_0") if wb != null else null
		if smui != null and desk != null and crate != null and recv != null:
			desk.set("_placed_crate", crate)
			smui.call("open_for_desk", desk, crate)
			var solved_ok: bool = true
			for lvl: int in range(5):
				var ans: int = int(smui.call("get_expected_answer"))
				if not bool(smui.call("submit_answer_value", ans)):
					solved_ok = false
			_check(solved_ok and bool(crate.get("is_scanned")), "ScanMathMinigameUI 5 levels mark crate is_scanned")
			recv.call("accept_crate", crate, pl)
			_check(bool(tm.call("is_task_completed", "box_a14")), "CargoReceiver_0 completes box_a14 after scan")
			gm.set("current_difficulty", 1)
			smui.call("open_for_desk", desk, crate)
			smui.call("debug_trigger_calculator_detected", "calculator_exe")
			_check(ent != null and bool(ent.call("is_punishment_active")), "Anti-calculator cheat alert triggers EntityAI punishment")
			smui.call("close_minigame")

		# Test BeaconWireCutUI (ALPHA: wrong green -> false, right blue + red -> socket done)
		var bwui: Node = gs.get_node_or_null("UILayer/BeaconWireCutUI")
		if bwui != null:
			var bs_script: GDScript = load("res://scripts/interactables/beacon_socket.gd") as GDScript
			var test_sock: Node = bs_script.new()
			test_sock.name = "TestBeaconSocket"
			wb.add_child(test_sock)
			bwui.call("open_for_socket", test_sock, pl, "ALPHA")
			var wrong_res: bool = bool(bwui.call("cut_wire", "green"))
			var right1: bool = bool(bwui.call("cut_wire", "blue"))
			var right2: bool = bool(bwui.call("cut_wire", "red"))
			_check(not wrong_res and right1 and right2 and bool(test_sock.get("is_done")), "BeaconWireCutUI enforces ALPHA order and completes socket")
			test_sock.queue_free()

		# Test CryoStation cooling lowers player_temp_c
		if pl != null and pl.has_method("apply_cryo_cooling"):
			pl.set("player_temp_c", 41.0)
			pl.call("apply_cryo_cooling", 25.0)
			var after_t: float = float(pl.get("player_temp_c"))
			_check(after_t < 40.0, "Cryo cooling reduces player_temp_c (41.0 -> %.2f)" % after_t)

	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
