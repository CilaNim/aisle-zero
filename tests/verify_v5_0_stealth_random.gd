extends SceneTree

var _failures: int = 0
var _checks: int = 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("PASS: " + msg)
	else:
		_failures += 1
		printerr("FAIL: " + msg)


func _count_wavs(dir_path: String) -> int:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return 0
	var count: int = 0
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not d.current_is_dir() and fn.ends_with(".wav"):
			count += 1
		fn = d.get_next()
	d.list_dir_end()
	return count


func _count_mi(node: Node) -> int:
	var cnt: int = 0
	if node is MeshInstance3D:
		cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_mi(ch)
	return cnt


func _count_shadows(node: Node, counts: Dictionary) -> void:
	if node is OmniLight3D and (node as OmniLight3D).shadow_enabled:
		counts["omni_sh"] = int(counts.get("omni_sh", 0)) + 1
	elif node is SpotLight3D and (node as SpotLight3D).shadow_enabled:
		counts["spot_sh"] = int(counts.get("spot_sh", 0)) + 1
	for ch: Node in node.get_children():
		_count_shadows(ch, counts)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _contains_banned_token(text: String, token: String) -> bool:
	var re: RegEx = RegEx.new()
	var escaped: String = token.replace(".", "\\.")
	re.compile("(?<![A-Za-zА-Яа-яЁё])" + escaped + "(?![A-Za-zА-Яа-яЁё])")
	return re.search(text) != null


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v5.0 STEALTH + TOTAL RANDOM + HORROR EVOLUTION VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var am: Node = root.get_node_or_null("AudioManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	_check(gm != null and tm != null and am != null and lm != null, "Autoloads available (GM/TM/AM/LM)")

	# 1. Audio (62 wavs >= 60, 5 new sounds > 4 KB, pooled playback)
	var wav_cnt: int = _count_wavs("res://assets/audio")
	_check(wav_cnt >= 60, "assets/audio has >= 60 .wav files (got %d)" % wav_cnt)
	for sname: String in ["monster_rasp_breath", "monster_jaw_click", "monster_apex_screech", "light_switch_clack", "bio_vial_alert"]:
		var f: FileAccess = FileAccess.open("res://assets/audio/%s.wav" % sname, FileAccess.READ)
		var fsz: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		_check(fsz > 4000 and bool(am.call("has_sound", sname)), "%s valid >4KB & loaded (got %d bytes)" % [sname, fsz])
	var ch_before: int = am.get_child_count()
	am.call("play_sfx_3d", "monster_jaw_click", Vector3.ZERO, 20.0, -40.0, 1.0)
	_check(am.get_child_count() == ch_before, "play_sfx_3d allocates 0 new child nodes")

	# 2. InputMap peek_left / peek_right
	_check(InputMap.has_action("peek_left") and InputMap.has_action("peek_right"), "InputMap has peek_left and peek_right")

	# 3. StealthVisibility math & floor surfaces
	var exp_shadow: float = StealthVisibility.compute_exposure(Vector3(15.0, 0.0, 15.0), false, false, true, false, null, false)
	_check(exp_shadow < 0.28 and StealthVisibility.classify_state(exp_shadow) == StealthVisibility.ConcealmentState.HIDDEN_IN_SHADOW, "Shadow crouch exposure < 0.28 -> HIDDEN_IN_SHADOW (got %.3f)" % exp_shadow)
	_check(StealthVisibility.get_vision_multiplier(exp_shadow, true) <= 0.56, "Shadow crouch reduces vision range >= 44%% (mult=%.2f)" % StealthVisibility.get_vision_multiplier(exp_shadow, true))
	var exp_light: float = StealthVisibility.compute_exposure(Vector3(15.0, 0.0, 15.0), true, false, false, false, null, false)
	_check(StealthVisibility.classify_state(exp_light) == StealthVisibility.ConcealmentState.EXPOSED, "Flashlight ON -> EXPOSED (got %.3f)" % exp_light)
	_check(is_equal_approx(StealthVisibility.get_floor_noise_mult(Vector3(23.0, 0.0, 12.0)), 1.35), "Metal grate noise multiplier = 1.35")
	_check(is_equal_approx(StealthVisibility.get_floor_noise_mult(Vector3(4.0, 0.0, 4.0)), 0.70), "Rubber mat noise multiplier = 0.70")
	_check(is_equal_approx(StealthVisibility.get_floor_noise_mult(Vector3(16.0, 0.0, 9.0)), 1.00), "Concrete noise multiplier = 1.00")

	# 4. ShiftRandomizer: 44 anchors, 11 types, Shift 01 fixed, Shift 05 x 5 seeds + Co-op determinism
	var anchor_cnt: int = ShiftRandomizer.get_anchor_count()
	_check(anchor_cnt >= 44, "ShiftRandomizer has >= 44 verified anchors (got %d)" % anchor_cnt)
	var task_types: Array[String] = ShiftRandomizer.get_all_task_types()
	_check(task_types.size() == 11, "ShiftRandomizer supports 11 task types (got %d)" % task_types.size())

	var s1: Dictionary = ShiftRandomizer.generate_shift_layout(1, 12345, [])
	var s1_tasks: Array = s1.get("tasks", []) as Array
	_check(s1_tasks.size() == 6 and str((s1_tasks[0] as Dictionary)["id"]) == "box_a14", "Shift 01 uses fixed 6 starter tasks")

	var seeds: Array[int] = [1001, 2002, 3003, 4004, 5005]
	var signatures: Dictionary = {}
	for sd: int in seeds:
		var lay: Dictionary = ShiftRandomizer.generate_shift_layout(5, sd, [])
		var tlist: Array = lay.get("tasks", []) as Array
		_check(tlist.size() == 6, "Seed %d generates exactly 6 tasks" % sd)
		var counts: Dictionary = {}
		var has_carry: bool = false
		var has_new: bool = false
		var has_loud: bool = false
		var pos_list: Array[Vector3] = []
		var id_sig: PackedStringArray = PackedStringArray()
		for tv: Variant in tlist:
			var t: Dictionary = tv as Dictionary
			var tt: String = str(t["type"])
			counts[tt] = int(counts.get(tt, 0)) + 1
			if tt in ShiftRandomizer.CARRYABLE_TYPES:
				has_carry = true
			if tt in ShiftRandomizer.NEW_STEALTH_TYPES:
				has_new = true
			if tt in ShiftRandomizer.LOUD_RISKY_TYPES:
				has_loud = true
			pos_list.append(t["pos"] as Vector3)
			id_sig.append("%s@%s" % [str(t["id"]), str(t["anchor_id"])])
		var max_per_type: int = 0
		for k: Variant in counts.keys():
			max_per_type = maxi(max_per_type, int(counts[k]))
		_check(max_per_type <= 2 and has_carry and has_new and has_loud, "Seed %d obeys constraints (max=%d, carry=%s, new=%s, loud=%s)" % [sd, max_per_type, str(has_carry), str(has_new), str(has_loud)])
		# Pairwise separation >= 4.5 m
		var min_d: float = 999.0
		for i: int in range(pos_list.size()):
			for j: int in range(i + 1, pos_list.size()):
				var d: float = Vector2(pos_list[i].x - pos_list[j].x, pos_list[i].z - pos_list[j].z).length()
				if d < min_d:
					min_d = d
		_check(min_d >= 4.49, "Seed %d min task separation >= 4.5m (got %.2fm)" % [sd, min_d])
		# Cross-sector check for mag_safe keycard
		var kcards: Array = lay.get("keycards", []) as Array
		for kc_v: Variant in kcards:
			var kc: Dictionary = kc_v as Dictionary
			var cid: String = str(kc["card_id"])
			for tv2: Variant in tlist:
				var t2: Dictionary = tv2 as Dictionary
				if str(t2["id"]) == cid:
					_check(str(kc["sector"]) != str(t2["sector"]), "Seed %d keycard %s in different sector from safe (%s vs %s)" % [sd, cid, str(kc["sector"]), str(t2["sector"])])
		_check((lay.get("roving_lockers", []) as Array).size() == 3, "Seed %d picks 3 roving lockers" % sd)
		signatures[",".join(id_sig)] = true

	_check(signatures.size() == seeds.size(), "All 5 seeds produced unique task/anchor layouts (%d/%d)" % [signatures.size(), seeds.size()])

	# Co-op same-seed determinism
	var det_a: Dictionary = ShiftRandomizer.generate_shift_layout(5, 77777, [])
	var det_b: Dictionary = ShiftRandomizer.generate_shift_layout(5, 77777, [])
	_check(str(det_a.get("tasks")) == str(det_b.get("tasks")), "Same seed produces 100% identical layout for Co-op")

	# 5. Instantiate game.tscn on Shift 01, Shift 05, Shift 10 (MI budget, breakers, UNIT-00 evolution, mobile caps)
	var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	gm.set("mobile_preview_mode", true)
	var settings: Dictionary = gm.get("settings") as Dictionary
	settings["graphics_quality"] = 1
	gm.set("settings", settings)
	var expected_tiers: Dictionary = {1: 1, 5: 3, 10: 5}
	for s_lvl: int in [1, 5, 10]:
		gm.set("shift_level", s_lvl)
		gm.set("current_shift_seed", 3000 + s_lvl * 101)
		var lay_s: Dictionary = ShiftRandomizer.generate_shift_layout(s_lvl, int(gm.get("current_shift_seed")), [])
		gm.set("current_shift_layout", lay_s)
		tm.call("configure_from_layout", lay_s)

		var game_inst: Node = game_scene.instantiate()
		root.add_child(game_inst)
		await _wait_frames(3)

		var wb: Node = game_inst.get_node_or_null("WarehouseBuilder")
		var zlc: Node = game_inst.get_node_or_null("ZoneLightCuller")
		var ent: Node = game_inst.get_node_or_null("Entity")
		var mi_cnt: int = _count_mi(wb) if wb != null else 999
		_check(mi_cnt < 75, "Shift %02d WarehouseBuilder static MIs < 75 (got %d)" % [s_lvl, mi_cnt])

		var br_cnt: int = get_nodes_in_group("light_breaker").size()
		_check(br_cnt == 6, "Shift %02d spawns 6 LocalLightBreakers (got %d)" % [s_lvl, br_cnt])

		if s_lvl == 5 and zlc != null:
			var sup_cnt: int = int(zlc.call("suppress_lights_near", Vector3(10.35, 1.45, 6.4), 35.0, 2))
			_check(sup_cnt >= 1 and bool(zlc.call("is_light_suppressed_near", Vector3(10.35, 1.45, 6.4), 11.5)), "LocalLightBreaker suppresses nearest lights for 35s")

		if zlc != null:
			var vis_l: int = int(zlc.call("update_culling_for_pos", Vector3(23.0, 1.6, 18.0), true))
			_check(vis_l <= 3, "Shift %02d mobile MEDIUM visible lights <= 3 (got %d)" % [s_lvl, vis_l])
		var mob_crt: Node = game_inst.get_node_or_null("CrtLayer/MobileCrtTextureRect")
		_check(mob_crt != null and (mob_crt as Control).visible, "Shift %02d Zero-ALU mobile CRT active" % s_lvl)

		var sh_counts: Dictionary = {"omni_sh": 0, "spot_sh": 0}
		_count_shadows(game_inst, sh_counts)
		_check(int(sh_counts["omni_sh"]) == 0 and int(sh_counts["spot_sh"]) <= 1, "Shift %02d shadow lights ok (omni=%d, spot=%d)" % [s_lvl, int(sh_counts["omni_sh"]), int(sh_counts["spot_sh"])])

		if ent != null:
			var e_mi: int = _count_mi(ent)
			var e_sh: Dictionary = {"omni_sh": 0, "spot_sh": 0}
			_count_shadows(ent, e_sh)
			var tier: int = int(ent.call("get_horror_tier"))
			var stage: float = float(ent.call("get_horror_stage"))
			_check(tier == int(expected_tiers[s_lvl]), "Shift %02d UNIT-00 horror_tier == %d (got %d, stage=%.2f)" % [s_lvl, int(expected_tiers[s_lvl]), tier, stage])
			_check(e_mi <= 16 and int(e_sh["omni_sh"]) == 0 and int(e_sh["spot_sh"]) == 0, "Shift %02d UNIT-00 <= 16 MIs & 0 shadows (MIs=%d)" % [s_lvl, e_mi])

		# Mobile contextual peek buttons
		if s_lvl == 1:
			var mc: Node = game_inst.get_node_or_null("UILayer/MobileControlsUI")
			if mc != null:
				var pl: Button = mc.find_child("PeekLeftBtn", true, false) as Button
				var pr: Button = mc.find_child("PeekRightBtn", true, false) as Button
				_check(pl != null and pr != null, "MobileControlsUI has PeekLeftBtn & PeekRightBtn")
				mc.call("set_context_state", false, false, false, false, 100.0, false, false, 0.0)
				_check(pl != null and not pl.is_visible_in_tree(), "Peek buttons hidden while standing")
				mc.call("set_context_state", false, false, false, false, 100.0, true, false, 0.0)
				_check(pl != null and pl.is_visible_in_tree() and pl.custom_minimum_size.x >= 68.0, "Peek buttons visible while crouching & >= 68px")

		game_inst.free()
		await _wait_frames(2)

	# 6. RU/EN 100% key parity + ZERO banned abbreviations in 8-page manual
	var td_script: GDScript = load("res://scripts/localization/translations_data.gd") as GDScript
	var ru: Dictionary = td_script.get("RU") as Dictionary
	var en: Dictionary = td_script.get("EN") as Dictionary
	var missing_en: Array[String] = []
	var missing_ru: Array[String] = []
	for k: Variant in ru.keys():
		if not en.has(k):
			missing_en.append(str(k))
	for k: Variant in en.keys():
		if not ru.has(k):
			missing_ru.append(str(k))
	_check(missing_en.is_empty() and missing_ru.is_empty(), "RU/EN 100%% parity (missing_en=%s, missing_ru=%s)" % [str(missing_en), str(missing_ru)])

	var banned: Array[String] = ["КД", "ЛКМ", "ПКМ", "УФ", "CR", "dB", "т.д.", "ПТТ", "LMB", "RMB", "etc.", "PTT"]
	var abbr_hits: Array[String] = []
	for p: int in range(1, 9):
		for suffix: String in ["title", "l_hdr", "l_body", "r_hdr", "r_body", "note_author", "note_body"]:
			var key: String = "manual_p%d_%s" % [p, suffix]
			var ru_txt: String = str(ru.get(key, ""))
			var en_txt: String = str(en.get(key, ""))
			for tok: String in banned:
				if _contains_banned_token(ru_txt, tok):
					abbr_hits.append("RU:%s:%s" % [key, tok])
				if _contains_banned_token(en_txt, tok):
					abbr_hits.append("EN:%s:%s" % [key, tok])
	_check(abbr_hits.is_empty(), "Manual pages 1-8 have 0 banned abbreviations (hits=%s)" % str(abbr_hits))

	print("=== SUMMARY: %d/%d checks passed (%d failed) ===" % [_checks - _failures, _checks, _failures])
	quit(1 if _failures > 0 else 0)
