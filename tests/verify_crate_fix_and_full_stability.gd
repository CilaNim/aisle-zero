extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _orig_settings: Dictionary = {}
var _orig_mob: bool = false
var _orig_tut: bool = false
var _orig_skip: bool = false
var _orig_locale: String = "ru"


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


func _save_state(gm: Node, lm: Node) -> void:
	var s: Variant = gm.get("settings")
	if s is Dictionary:
		_orig_settings = (s as Dictionary).duplicate(true)
	_orig_mob = bool(gm.get("mobile_preview_mode"))
	_orig_tut = bool(gm.get("tutorial_completed"))
	_orig_skip = bool(gm.get("skip_launch_cutscene"))
	if lm != null:
		_orig_locale = str(lm.get("current_locale"))


func _restore_state(gm: Node, pr: Node, lm: Node) -> void:
	if pr != null:
		pr.call("set_platform_override", -1, true)
	gm.set("settings", _orig_settings.duplicate(true))
	gm.set("mobile_preview_mode", _orig_mob)
	gm.set("tutorial_completed", _orig_tut)
	gm.set("skip_launch_cutscene", _orig_skip)
	if lm != null:
		lm.call("set_language", _orig_locale)
	gm.call("save_settings")


func _reset_to_shift_1_with_box(gm: Node, tm: Node, g: Node, seed_val: int) -> void:
	gm.set("shift_level", 1)
	gm.set("current_shift_seed", seed_val)
	var layout: Dictionary = ShiftRandomizer.generate_shift_layout(1, seed_val, [])
	gm.set("current_shift_layout", layout)
	tm.call("configure_from_layout", layout)
	g.call("reset_shift_in_place", 1, seed_val)
	gm.call("set_state", 1) # PLAYING


func _run_all() -> void:
	print("=== VERIFY CRATE FIX & FULL STABILITY (PC + ANDROID + iOS) ===")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var pr: Node = root.get_node_or_null("PlatformRouter")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var stm: Node = root.get_node_or_null("SceneTransitionManager")
	var am: Node = root.get_node_or_null("AudioManager")
	_check(gm != null and tm != null and pr != null and lm != null and stm != null and am != null, "All core autoloads ready")
	if gm == null or tm == null or pr == null or lm == null or stm == null or am == null:
		quit(1)
		return

	_save_state(gm, lm)
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)

	await _test_1_ten_crate_cycles(gm, tm, pr, lm)
	await _test_2_edge_cases_and_ios_resume(gm, tm, pr, am)
	await _test_3_five_shifts_and_menu_roundtrips(gm, tm, pr, stm)
	_test_4_ios_readiness_audit(gm)

	_restore_state(gm, pr, lm)
	print("SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_1_ten_crate_cycles(gm: Node, tm: Node, pr: Node, lm: Node) -> void:
	print("--- TEST 1: 10 FULL CRATE/SCANNER/RECEIVER CYCLES (5 PC + 5 MOBILE) ---")
	var game_ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	for plat: int in [0, 1]:
		var plat_name: String = "PC" if plat == 0 else "MOBILE"
		pr.call("set_platform_override", plat, true)
		gm.call("set_mobile_preview_mode", plat == 1)
		gm.set("tutorial_completed", false)
		gm.set("shift_level", 1)
		gm.set("current_shift_seed", 500 + plat * 100)
		var init_layout: Dictionary = ShiftRandomizer.generate_shift_layout(1, 500 + plat * 100, [])
		gm.set("current_shift_layout", init_layout)
		tm.call("configure_from_layout", init_layout)

		var g: Node = game_ps.instantiate()
		root.add_child(g)
		current_scene = g
		await _wait_frames(8)

		var wb: Node = g.get_node_or_null("WarehouseBuilder")
		var pl: Node3D = get_first_node_in_group("player") as Node3D
		var desk: Node = wb.get_node_or_null("ScanningDesk") if wb != null else null
		var recv: Node = wb.get_node_or_null("CargoReceiver_0") if wb != null else null
		var smui: Node = g.get_node_or_null("UILayer/ScanMathMinigameUI")
		var mcui: Control = g.get_node_or_null("UILayer/MobileControlsUI") as Control
		var tut: Node = g.get_node_or_null("Shift1TutorialController")
		var ray: RayCast3D = pl.get_node_or_null("Head/Camera3D/InteractRayCast") as RayCast3D if pl != null else null

		_check(g.is_in_group("game_controller"), "%s: game root in game_controller group" % plat_name)
		_check(ray != null and ray.hit_from_inside, "%s: InteractRayCast.hit_from_inside == true" % plat_name)
		_check(smui != null and smui.has_signal("minigame_completed") and smui.has_signal("minigame_cancelled") and smui.has_method("close_safely"), "%s: ScanMathUI satisfies unified contract" % plat_name)

		var completed_sig: Array[int] = [0]
		var cancelled_sig: Array[int] = [0]
		var delivered_sig: Array[int] = [0]
		var ready_sig: Array[int] = [0]
		smui.connect("minigame_completed", func(_d: Node) -> void: completed_sig[0] += 1)
		smui.connect("minigame_cancelled", func(_d: Node) -> void: cancelled_sig[0] += 1)
		recv.connect("crate_delivered", func(_c: Node, _t: String) -> void: delivered_sig[0] += 1)
		desk.connect("crate_scanned_ready", func(_d: Node, _c: Node) -> void: ready_sig[0] += 1)

		var all_cycles_ok: bool = true
		var fail_detail: String = ""
		for ci: int in range(5):
			_reset_to_shift_1_with_box(gm, tm, g, 1000 + plat * 50 + ci)
			await _wait_frames(3)
			var crate: Node3D = wb.get_node_or_null("Crate_box_a14") as Node3D
			if crate == null:
				all_cycles_ok = false
				fail_detail = "cycle %d: Crate_box_a14 missing" % ci
				break

			# Verify Shift1TutorialController progression on cycle 0
			if ci == 0 and tut != null:
				tut.call("start_tutorial")
				tut.set("current_step", 1) # PICKUP_CRATE

			# Pickup crate
			crate.call("interact", pl)
			if int(crate.get("state")) != 1 or pl.call("get_carried_crate") != crate:
				all_cycles_ok = false
				fail_detail = "cycle %d: pickup failed" % ci
				break

			# Tutorial advances to SCAN_CRATE on pickup
			if ci == 0 and tut != null:
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				if int(tut.get("current_step")) != 2:
					all_cycles_ok = false
					fail_detail = "tutorial did not advance PICKUP->SCAN_CRATE (got %d)" % int(tut.get("current_step"))
					break

			# Mobile verb while carrying unscanned crate at desk
			if plat == 1 and ci == 0 and mcui != null:
				var vk_place: String = str(pl.call("_resolve_interact_verb", desk, true, ""))
				if vk_place != "mob_act_place_scan":
					all_cycles_ok = false
					fail_detail = "mobile verb at IDLE desk expected mob_act_place_scan got %s" % vk_place
					break

			# Mount onto desk
			desk.call("interact", pl)
			if int(desk.get("desk_state")) != 1 or float(desk.get("_action_debounce_timer")) < 0.25:
				all_cycles_ok = false
				fail_detail = "cycle %d: mount or debounce failed" % ci
				break

			# 0.30s anti-bounce blocks immediate cancel
			desk.call("interact", pl)
			if int(desk.get("desk_state")) != 1:
				all_cycles_ok = false
				fail_detail = "cycle %d: desk anti-bounce failed" % ci
				break

			# Mobile verb during scanning must be mob_act_cancel_scan (NOT mob_act_scan!)
			if plat == 1 and ci == 0 and mcui != null:
				var vk_scan: String = str(pl.call("_resolve_interact_verb", desk, true, ""))
				pl.call("_emit_interact_button_state", true, vk_scan)
				mcui.call("set_action_button_state", true, vk_scan)
				mcui.call("set_prompt_text", "СКАН [A-14]: 40% — [E] Забрать")
				if vk_scan != "mob_act_cancel_scan" or (mcui.get("action_btn") as Button).text != str(lm.call("t", "mob_act_cancel_scan")):
					all_cycles_ok = false
					fail_detail = "mobile verb during scan wrong: key=%s txt=%s" % [vk_scan, (mcui.get("action_btn") as Button).text]
					break

			# Tutorial MUST stay in SCAN_CRATE while SCANNING (state 1)
			if ci == 0 and tut != null:
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				if int(tut.get("current_step")) != 2:
					all_cycles_ok = false
					fail_detail = "tutorial prematurely exited SCAN_CRATE during SCANNING (got %d)" % int(tut.get("current_step"))
					break

			# Cancel scan after 2.0s
			desk.call("_process", 2.0)
			desk.call("interact", pl)
			if int(desk.get("desk_state")) != 0 or pl.call("get_carried_crate") != crate:
				all_cycles_ok = false
				fail_detail = "cycle %d: cancel at 2.0s failed" % ci
				break

			# Re-mount & run full 5.0+ s scan
			desk.call("interact", pl)
			var eff_dur: float = float(desk.call("get_effective_scan_duration"))
			desk.call("_process", 4.5)
			if int(desk.get("desk_state")) != 1:
				all_cycles_ok = false
				fail_detail = "cycle %d: finished before 5.0s" % ci
				break
			desk.call("_process", maxf(1.0, eff_dur - 4.0))
			if int(desk.get("desk_state")) != 2:
				all_cycles_ok = false
				fail_detail = "cycle %d: did not enter AWAITING_CONFIRM" % ci
				break

			# Tutorial MUST still stay in SCAN_CRATE during AWAITING_CONFIRM (state 2)
			if ci == 0 and tut != null:
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				if int(tut.get("current_step")) != 2:
					all_cycles_ok = false
					fail_detail = "tutorial prematurely exited SCAN_CRATE during AWAITING_CONFIRM"
					break

			# Open via game_controller facade, cancel via close_minigame -> clears _active_minigame_player
			var opened: bool = bool(g.call("open_scan_minigame", desk, crate))
			if not opened or not bool(smui.get("visible")):
				all_cycles_ok = false
				fail_detail = "cycle %d: open_scan_minigame failed" % ci
				break
			var prev_cancel: int = cancelled_sig[0]
			smui.call("close_minigame")
			if bool(smui.get("visible")) or cancelled_sig[0] != prev_cancel + 1 or desk.get("_active_minigame_player") != null:
				all_cycles_ok = false
				fail_detail = "cycle %d: minigame cancel contract failed" % ci
				break

			# Re-open without re-scan & solve 5 levels
			desk.call("interact", pl)
			if not bool(smui.get("visible")):
				all_cycles_ok = false
				fail_detail = "cycle %d: re-open minigame failed" % ci
				break
			for _lvl: int in range(5):
				var ans: int = int(smui.call("get_expected_answer"))
				smui.call("submit_answer_value", ans)
			if int(desk.get("desk_state")) != 3 or not bool(crate.get("is_scanned")):
				all_cycles_ok = false
				fail_detail = "cycle %d: solve 5 levels failed" % ci
				break

			# Tutorial advances to DELIVER_CRATE once desk_state == 3
			if ci == 0 and tut != null:
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				tut.call("_process", 0.05)
				if int(tut.get("current_step")) != 3:
					all_cycles_ok = false
					fail_detail = "tutorial did not advance SCAN_CRATE->DELIVER_CRATE at SCANNED_READY (got %d)" % int(tut.get("current_step"))
					break

			# Mobile verb at SCANNED_READY
			if plat == 1 and ci == 0 and mcui != null:
				if str(pl.call("_resolve_interact_verb", desk, true, "")) != "mob_act_pickup":
					all_cycles_ok = false
					fail_detail = "mobile verb at SCANNED_READY expected mob_act_pickup"
					break

			# Pickup alternately via desk.interact() and crate.interact()
			if ci % 2 == 0:
				desk.call("interact", pl)
			else:
				crate.call("interact", pl)
			if int(desk.get("desk_state")) != 0 or pl.call("get_carried_crate") != crate:
				all_cycles_ok = false
				fail_detail = "cycle %d: pickup scanned crate failed" % ci
				break

			# Reject re-scan & mobile verb empty on already-scanned crate at IDLE desk
			if plat == 1 and ci == 0:
				if str(pl.call("_resolve_interact_verb", desk, false, "")) != "":
					all_cycles_ok = false
					fail_detail = "mobile verb on already-scanned crate at desk should be empty"
					break
			desk.call("interact", pl)
			if int(desk.get("desk_state")) != 0 or pl.call("get_carried_crate") != crate:
				all_cycles_ok = false
				fail_detail = "cycle %d: already-scanned crate re-mounted!" % ci
				break

			# Deliver to CargoReceiver_0
			if plat == 1 and ci == 0:
				if str(pl.call("_resolve_interact_verb", recv, true, "")) != "mob_act_deliver":
					all_cycles_ok = false
					fail_detail = "mobile verb at receiver expected mob_act_deliver"
					break
			recv.call("interact", pl)
			if int(crate.get("state")) != 3 or not bool(tm.call("is_task_completed", "box_a14")):
				all_cycles_ok = false
				fail_detail = "cycle %d: delivery failed" % ci
				break

		_check(all_cycles_ok, "%s: 5 full crate/scanner/receiver cycles passed" % plat_name, fail_detail)
		_check(completed_sig[0] == 5 and cancelled_sig[0] == 5 and delivered_sig[0] == 5 and ready_sig[0] == 5,
			"%s: all signals fired 5x (comp=%d canc=%d del=%d ready=%d)" % [plat_name, completed_sig[0], cancelled_sig[0], delivered_sig[0], ready_sig[0]])

		root.remove_child(g)
		g.queue_free()
		await _wait_frames(3)


func _test_2_edge_cases_and_ios_resume(gm: Node, tm: Node, pr: Node, am: Node) -> void:
	print("--- TEST 2: EDGE CASES (THROW, DEATH, iOS PAUSE/RESUME DELTA CLAMP) ---")
	pr.call("set_platform_override", 1, true)
	gm.call("set_mobile_preview_mode", true)
	gm.set("shift_level", 1)
	var layout: Dictionary = ShiftRandomizer.generate_shift_layout(1, 777, [])
	gm.set("current_shift_layout", layout)
	tm.call("configure_from_layout", layout)
	var g: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(g)
	current_scene = g
	await _wait_frames(6)

	var wb: Node = g.get_node_or_null("WarehouseBuilder")
	var pl: Node3D = get_first_node_in_group("player") as Node3D
	var desk: Node = wb.get_node_or_null("ScanningDesk")
	var crate: Node3D = wb.get_node_or_null("Crate_box_a14") as Node3D
	var decoy: Node3D = wb.get_node_or_null("DecoyCrate_1") as Node3D
	var smui: Node = g.get_node_or_null("UILayer/ScanMathMinigameUI")
	var mcui: Control = g.get_node_or_null("UILayer/MobileControlsUI") as Control

	# Throw crate stays above floor Y > 0.1
	decoy.call("interact", pl)
	pl.call("_throw_crate")
	await _wait_frames(6)
	_check(int(decoy.get("state")) == 0 and decoy.global_position.y > 0.1, "Thrown crate stays FREE above floor Y > 0.1", "y=%.2f" % decoy.global_position.y)

	# iOS pause/focus-out -> resume clamps delta and resets touch indices
	crate.call("interact", pl)
	desk.call("interact", pl)
	mcui.set("_joystick_touch_idx", 3)
	mcui.set("_look_touch_idx", 4)
	mcui.set("_action_btn_touch_idx", 5)
	mcui.set("move_vector", Vector2(0.8, -0.5))
	var handle: int = int(am.call("play_managed_sfx", "scanner_laser_sweep", Vector3.ZERO, true, false, -6.0))
	am.call("_notification", Node.NOTIFICATION_APPLICATION_PAUSED)
	desk.call("_notification", Node.NOTIFICATION_APPLICATION_PAUSED)
	mcui.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(int(mcui.get("_joystick_touch_idx")) == -1 and int(mcui.get("_look_touch_idx")) == -1 and int(mcui.get("_action_btn_touch_idx")) == -1 and (mcui.get("move_vector") as Vector2) == Vector2.ZERO,
		"OS FOCUS_OUT resets all mobile touch indices & move_vector")
	am.call("_notification", Node.NOTIFICATION_APPLICATION_RESUMED)
	desk.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	desk.call("_process", 10.0) # Huge post-resume delta MUST be clamped to 0.05s!
	_check(int(desk.get("desk_state")) == 1 and float(desk.get("scan_timer")) <= 0.10,
		"Post-resume huge delta=10.0s clamped on ScanningDesk", "state=%d timer=%.3f" % [int(desk.get("desk_state")), float(desk.get("scan_timer"))])
	if handle != -1:
		am.call("stop_managed_sfx", handle, 0.0)

	# Cancel desk -> pickup -> death while carrying + minigame open
	desk.call("_process", 1.0)
	desk.call("interact", pl)
	g.call("open_scan_minigame", desk, crate)
	pl.call("start_capture_sequence", null)
	_check(not bool(smui.get("visible")), "Player death force-closes ScanMathUI via game_controller")
	_check(int(crate.get("state")) == 0 and crate.global_position.y > 0.1, "Player death drops carried crate FREE above floor", "y=%.2f" % crate.global_position.y)

	root.remove_child(g)
	g.queue_free()
	await _wait_frames(3)


func _test_3_five_shifts_and_menu_roundtrips(gm: Node, tm: Node, pr: Node, stm: Node) -> void:
	print("--- TEST 3: 5 CONSECUTIVE SHIFTS + 2 MENU ROUND-TRIPS & ORPHAN ZERO ---")
	pr.call("set_platform_override", 0, true)
	gm.call("set_mobile_preview_mode", false)
	gm.set("tutorial_completed", true)

	# Warm up first game scene to isolate static caches from per-shift leaks
	var game_ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	gm.set("shift_level", 1)
	var layout1: Dictionary = ShiftRandomizer.generate_shift_layout(1, 2001, [])
	gm.set("current_shift_layout", layout1)
	tm.call("configure_from_layout", layout1)
	var g: Node = game_ps.instantiate()
	root.add_child(g)
	current_scene = g
	await _wait_frames(6)

	var wb: Node = g.get_node_or_null("WarehouseBuilder")
	var intro: Node = g.get_node_or_null("IntroScareController")
	var dvo: Node = g.get_node_or_null("DispatchVoiceSystem")
	var base_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var all_resets_ok: bool = true
	var detail: String = ""
	for s: int in range(1, 6):
		gm.set("shift_level", s)
		var ly: Dictionary = ShiftRandomizer.generate_shift_layout(s, 3000 + s * 17, [])
		gm.set("current_shift_layout", ly)
		tm.call("configure_from_layout", ly)
		if dvo != null:
			dvo.set("_shift_end_fired", true)
		g.call("reset_shift_in_place", s, 3000 + s * 17)
		await _wait_frames(4)
		var lockers_mmi: Node = wb.get_node_or_null("MultiMesh_LockerBodies")
		var cw_grate: Node = wb.get_node_or_null("CrawlwayGrate_cw_sec_west")
		var shutter: Node3D = wb.get("security_shutter") as Node3D
		if lockers_mmi == null or cw_grate == null:
			all_resets_ok = false
			detail = "shift %d missing MultiMesh_LockerBodies or CrawlwayGrate" % s
			break
		if shutter == null or absf(shutter.position.y) > 0.01:
			all_resets_ok = false
			detail = "shift %d shutter not reset to Y=0" % s
			break
		if intro != null and (not bool(intro.get("_started")) or int(intro.get("_phase")) != 0):
			all_resets_ok = false
			detail = "shift %d intro_scare did not restart cleanly" % s
			break
		if dvo != null and bool(dvo.get("_shift_end_fired")):
			all_resets_ok = false
			detail = "shift %d dispatch_vo._shift_end_fired not reset" % s
			break
		# Check zero duplicate crate_ids
		var seen_ids: Dictionary = {}
		for cc_n: Node in get_nodes_in_group("cargo_crates"):
			if not is_instance_valid(cc_n) or cc_n.is_queued_for_deletion():
				continue
			var cid: int = int(cc_n.get("crate_id"))
			if seen_ids.has(cid):
				all_resets_ok = false
				detail = "shift %d duplicate crate_id=%d" % [s, cid]
				break
			seen_ids[cid] = true
		if not all_resets_ok:
			break
		if s >= 2:
			var ped_mmi: Node = wb.get_node_or_null("MultiMesh_TaskPedestals")
			if ped_mmi != null and wb.get_node_or_null("TaskPedestalCol_0") == null:
				all_resets_ok = false
				detail = "shift %d extra_pedestals missing TaskPedestalCol_0" % s
				break
	_check(all_resets_ok, "5 consecutive shifts reset cleanly (lockers/grates/shutter/intro/VO/crates/pedestals)", detail)

	# 2 full Game -> MainMenu -> Game round-trips via SceneTransitionManager
	var base_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for rt: int in range(2):
		stm.call("transition_to", "main_menu")
		var guard: int = 0
		while bool(stm.call("is_transitioning")) and guard < 180:
			await process_frame
			guard += 1
		await _wait_frames(3)
		stm.call("transition_to", "game")
		guard = 0
		while bool(stm.call("is_transitioning")) and guard < 180:
			await process_frame
			guard += 1
		await _wait_frames(5)
		if rt == 0:
			base_nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			base_orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var final_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var final_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var orphan_delta: int = final_orphans - base_orphans
	_check(orphan_delta == 0, "Orphan node delta == 0 after 5 shifts + 2 menu round-trips", "base=%d final=%d delta=%d" % [base_orphans, final_orphans, orphan_delta])
	_check(abs(final_nodes - base_nodes) <= 20, "Total OBJECT_NODE_COUNT bounded across round-trips", "base=%d final=%d" % [base_nodes, final_nodes])
	_check(not paused, "SceneTree.paused == false after round-trips")

	if current_scene != null and is_instance_valid(current_scene):
		var cs: Node = current_scene
		root.remove_child(cs)
		cs.queue_free()
	await _wait_frames(4)


func _test_4_ios_readiness_audit(gm: Node) -> void:
	print("--- TEST 4: iOS READINESS AUDIT ---")
	var relay_url: String = str(gm.get("DEFAULT_RELAY_URL"))
	_check(relay_url.begins_with("wss://"), "DEFAULT_RELAY_URL uses wss:// (iOS ATS safe)", relay_url)
	_check(ResourceLoader.exists("res://assets/branding/mobile/ios_icon_1024.png") or FileAccess.file_exists("res://assets/branding/mobile/ios_icon_1024.png"), "ios_icon_1024.png exists")

	var ep: ConfigFile = ConfigFile.new()
	var err: Error = ep.load("res://export_presets.cfg")
	_check(err == OK, "export_presets.cfg readable")
	if err == OK:
		var ios_ex: String = str(ep.get_value("preset.2", "exclude_filter", ""))
		_check(
			ios_ex.contains("scenes/ui/pc/*")
			and ios_ex.contains("scripts/ui/pc/*")
			and ios_ex.contains("assets/audio/raw_vo/*")
			and ios_ex.contains("assets/audio/raw_dispatch/*")
			and ios_ex.contains("assets/audio/raw_sfx/*")
			and ios_ex.contains("relay_server/*")
			and ios_ex.contains("tests/*"),
			"iOS [preset.2] excludes PC UI, raw_vo/dispatch/sfx, relay_server/*, tests/*",
			ios_ex
		)
		_check(not ios_ex.contains("scenes/ui/mobile/*") and not ios_ex.contains("assets/audio/sfx/*"),
			"iOS [preset.2] keeps mobile UI & user SFX")
		var bundle_id: String = str(ep.get_value("preset.2.options", "application/bundle_identifier", ""))
		_check(bundle_id.contains(".") and bundle_id.length() >= 5, "iOS bundle_identifier valid", bundle_id)
		var port: bool = bool(ep.get_value("preset.2.options", "landscape/portrait", false))
		var ll: bool = bool(ep.get_value("preset.2.options", "landscape/landscape_left", false))
		var lr: bool = bool(ep.get_value("preset.2.options", "landscape/landscape_right", false))
		var p_alt: bool = bool(ep.get_value("preset.2.options", "orientation/portrait", false))
		var ll_alt: bool = bool(ep.get_value("preset.2.options", "orientation/landscape_left", false))
		var lr_alt: bool = bool(ep.get_value("preset.2.options", "orientation/landscape_right", false))
		var ori_ok: bool = (not port and not p_alt) and ((ll and lr) or (ll_alt and lr_alt))
		_check(ori_ok, "iOS orientation is landscape-only")
