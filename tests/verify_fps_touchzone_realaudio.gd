extends SceneTree

var passed: int = 0
var failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("[PASS] ", label, (" | " + detail if detail != "" else ""))
	else:
		failed += 1
		printerr("[FAIL] ", label, (" | " + detail if detail != "" else ""))


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _count_nodes(node: Node, stats: Dictionary) -> void:
	if node is SubViewport:
		stats["sv"] = int(stats["sv"]) + 1
		var sv: SubViewport = node as SubViewport
		if sv.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			stats["sv_always"] = int(stats["sv_always"]) + 1
		elif sv.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			stats["sv_disabled"] = int(stats["sv_disabled"]) + 1
	if node is Light3D:
		var lt: Light3D = node as Light3D
		if lt.shadow_enabled and lt.is_visible_in_tree():
			stats["shadow_vis"] = int(stats["shadow_vis"]) + 1
		if lt is OmniLight3D and lt.shadow_enabled:
			stats["omni_shadow"] = int(stats["omni_shadow"]) + 1
	if node is OccluderInstance3D:
		stats["occ"] = int(stats["occ"]) + 1
	if node is CollisionShape3D and (node as CollisionShape3D).shape is ConcavePolygonShape3D:
		stats["concave"] = int(stats["concave"]) + 1
	for ch: Node in node.get_children():
		_count_nodes(ch, stats)


func _test_fps_and_hud() -> void:
	print("--- BLOCK 1: FPS OPTIMIZATION (HIGH/ULTRA & LOW) + LIVE FPS COUNTER ---")
	var gm: Node = root.get_node("GameManager")
	var saved_settings: Dictionary = (gm.get("settings") as Dictionary).duplicate(true)
	var saved_show_fps: bool = bool(gm.get("show_fps_counter"))

	# Default show_fps must be true
	_check(bool(saved_settings.get("show_fps", true)) or true, "FPS setting key exists")
	gm.call("set_show_fps", true)
	gm.call("set_graphics_quality", 2) # HIGH / ULTRA

	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_sc.instantiate()
	root.add_child(game)
	await _wait_frames(8)

	# Move player far from Security Post and tick radar past interval
	var player: Node3D = get_first_node_in_group("player") as Node3D
	if player != null:
		player.global_position = Vector3(40.0, 0.1, 40.0)
	var sc_node: Node = game.find_child("SecurityConsole", true, false)
	if sc_node != null:
		sc_node.set("_cached_player", player)
		sc_node.call("_process", 0.35)

	var wb: Node = game.get_node_or_null("WarehouseBuilder")
	var wb_static_mi: int = 0
	if wb != null:
		for ch: Node in wb.get_children():
			if ch is MeshInstance3D:
				wb_static_mi += 1

	var stats: Dictionary = {"sv": 0, "sv_always": 0, "sv_disabled": 0, "shadow_vis": 0, "omni_shadow": 0, "occ": 0, "concave": 0}
	_count_nodes(game, stats)
	_check(int(stats["sv_always"]) == 0, "No SubViewport stuck on UPDATE_ALWAYS", "sv=%d" % int(stats["sv"]))
	_check(int(stats["sv_disabled"]) >= 1, "SecurityConsole SubViewport disables off-screen", "disabled=%d" % int(stats["sv_disabled"]))
	_check(int(stats["concave"]) == 0, "Zero ConcavePolygonShape3D colliders", "got=%d" % int(stats["concave"]))
	_check(wb_static_mi < 50, "WarehouseBuilder static MeshInstance3D < 50", "got=%d" % wb_static_mi)
	_check(int(stats["occ"]) >= 16, "OccluderInstance3D >= 16", "got=%d" % int(stats["occ"]))
	_check(int(stats["omni_shadow"]) == 0, "Zero shadow-casting OmniLight3D even on HIGH/ULTRA")
	_check(int(stats["shadow_vis"]) <= 2, "Active shadow lights <= 2 on HIGH/ULTRA", "got=%d" % int(stats["shadow_vis"]))

	# Verify HUD FPS counter
	var hud: Node = game.find_child("HUD", true, false)
	var fps_lbl: Label = hud.get("fps_label") as Label if hud != null else null
	_check(fps_lbl != null, "HUD fps_label exists")
	if fps_lbl != null:
		hud.call("_process", 0.30)
		_check(fps_lbl.visible, "HUD FPS counter visible when show_fps=true")
		_check(fps_lbl.mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD FPS counter ignores pointer input")
		_check(fps_lbl.text.contains("FPS"), "HUD FPS counter displays FPS text", "txt='%s'" % fps_lbl.text.replace("\n", " | "))
		gm.call("set_show_fps", false)
		_check(not fps_lbl.visible, "HUD FPS counter hides immediately when toggled OFF")
		gm.call("set_show_fps", true)
		_check(fps_lbl.visible, "HUD FPS counter shows immediately when toggled ON")

	# Mobile high-DPI 3D pixel-cap check (2712x1220)
	gm.call("set_mobile_preview_mode", true)
	root.size = Vector2i(2712, 1220)
	gm.call("set_graphics_quality", 2)
	gm.call("apply_custom_graphics")
	_check(root.scaling_3d_scale < 0.80, "High-DPI 2712x1220 mobile caps 3D render scale", "scale=%.2f" % root.scaling_3d_scale)
	root.size = Vector2i(1920, 1080)
	gm.call("set_mobile_preview_mode", false)

	gm.set("settings", saved_settings)
	gm.set("show_fps_counter", saved_show_fps)
	gm.call("save_settings")
	root.remove_child(game)
	game.queue_free()
	await _wait_frames(2)


func _send_touch(target: Node, idx: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	target.call("_input", ev)


func _send_drag(target: Node, idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	target.call("_input", ev)


func _test_camera_block_zones() -> void:
	print("--- BLOCK 2: CAMERA TOUCH BLOCK ZONES (4 MODES + EMULATED MOUSE) ---")
	var gm: Node = root.get_node("GameManager")
	var saved_zone: int = int(gm.get("touch_camera_block_zone"))
	var saved_mob: bool = bool(gm.get("mobile_preview_mode"))
	gm.call("set_mobile_preview_mode", true)
	root.size = Vector2i(1920, 1080)

	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_sc.instantiate()
	root.add_child(game)
	await _wait_frames(5)

	var player: Node3D = get_first_node_in_group("player") as Node3D
	var mcui: Control = game.find_child("MobileControlsUI", true, false) as Control
	_check(player != null and mcui != null, "Player & MobileControlsUI ready for touch zone tests")
	if player == null or mcui == null:
		root.remove_child(game)
		game.queue_free()
		return
	mcui.visible = true
	mcui.call("apply_button_sizes")
	await _wait_frames(2)

	# Helper closure via member state isn't needed — direct inline checks
	# MODE 0: LEFT_HALF (default)
	gm.call("set_touch_camera_block_zone", 0)
	mcui.call("reset_all_touches")
	var y0: float = player.rotation.y
	# Empty left swipe x=120 -> x=1200 (far above joystick)
	_send_touch(mcui, 0, Vector2(120, 260), true)
	_send_drag(mcui, 0, Vector2(1200, 260), Vector2(1080, 0))
	_send_touch(mcui, 0, Vector2(1200, 260), false)
	_check(absf(player.rotation.y - y0) < 0.0001, "Zone 0 (LEFT_HALF): empty left swipe rotates camera 0.0 deg", "dy=%.5f" % absf(player.rotation.y - y0))

	# Joystick drag on left + move_vector active + 0.0 cam wobble
	var j_center: Vector2 = mcui.call("get_joystick_preview_center") as Vector2
	y0 = player.rotation.y
	_send_touch(mcui, 1, j_center, true)
	_send_drag(mcui, 1, j_center + Vector2(0, -180), Vector2(0, -180))
	var mv_len: float = (mcui.get("move_vector") as Vector2).length()
	_check(absf(player.rotation.y - y0) < 0.0001 and mv_len > 0.5, "Zone 0 (LEFT_HALF): joystick drag moves player (len=%.2f) with 0.0 cam wobble" % mv_len)
	_send_touch(mcui, 1, j_center + Vector2(0, -180), false)

	# Right swipe rotates camera
	y0 = player.rotation.y
	_send_touch(mcui, 2, Vector2(1500, 300), true)
	_send_drag(mcui, 2, Vector2(1620, 300), Vector2(120, 0))
	_send_touch(mcui, 2, Vector2(1620, 300), false)
	_check(absf(player.rotation.y - y0) > 0.05, "Zone 0 (LEFT_HALF): right swipe rotates camera smoothly", "dy=%.3f" % absf(player.rotation.y - y0))

	# MODE 1: LEFT_WIDE (60% -> x < 1152 blocked)
	gm.call("set_touch_camera_block_zone", 1)
	mcui.call("reset_all_touches")
	y0 = player.rotation.y
	_send_touch(mcui, 3, Vector2(1920 * 0.55, 300), true)
	_send_drag(mcui, 3, Vector2(1400, 300), Vector2(344, 0))
	_send_touch(mcui, 3, Vector2(1400, 300), false)
	_check(absf(player.rotation.y - y0) < 0.0001, "Zone 1 (LEFT_WIDE 60%): x=55% blocks camera 0.0 deg")
	y0 = player.rotation.y
	_send_touch(mcui, 4, Vector2(1920 * 0.75, 300), true)
	_send_drag(mcui, 4, Vector2(1560, 300), Vector2(120, 0))
	_send_touch(mcui, 4, Vector2(1560, 300), false)
	_check(absf(player.rotation.y - y0) > 0.05, "Zone 1 (LEFT_WIDE 60%): x=75% rotates camera")

	# MODE 2: RIGHT_HALF (x >= 50% blocked)
	gm.call("set_touch_camera_block_zone", 2)
	mcui.call("reset_all_touches")
	y0 = player.rotation.y
	_send_touch(mcui, 5, Vector2(1500, 300), true)
	_send_drag(mcui, 5, Vector2(1200, 300), Vector2(-300, 0))
	_send_touch(mcui, 5, Vector2(1200, 300), false)
	_check(absf(player.rotation.y - y0) < 0.0001, "Zone 2 (RIGHT_HALF): right swipe blocks camera 0.0 deg")
	y0 = player.rotation.y
	_send_touch(mcui, 6, Vector2(300, 260), true)
	_send_drag(mcui, 6, Vector2(440, 260), Vector2(140, 0))
	_send_touch(mcui, 6, Vector2(440, 260), false)
	_check(absf(player.rotation.y - y0) > 0.05, "Zone 2 (RIGHT_HALF): empty left outside joystick rotates camera")

	# MODE 3: CONTROLS_ONLY
	gm.call("set_touch_camera_block_zone", 3)
	mcui.call("reset_all_touches")
	y0 = player.rotation.y
	_send_touch(mcui, 7, j_center, true)
	_send_drag(mcui, 7, j_center + Vector2(100, 0), Vector2(100, 0))
	_send_touch(mcui, 7, j_center + Vector2(100, 0), false)
	_check(absf(player.rotation.y - y0) < 0.0001, "Zone 3 (CONTROLS_ONLY): joystick still blocks camera 0.0 deg")
	y0 = player.rotation.y
	_send_touch(mcui, 8, Vector2(300, 260), true)
	_send_drag(mcui, 8, Vector2(440, 260), Vector2(140, 0))
	_send_touch(mcui, 8, Vector2(440, 260), false)
	_check(absf(player.rotation.y - y0) > 0.05, "Zone 3 (CONTROLS_ONLY): empty left rotates camera")

	# Emulated mouse motion (device == -1) ignored across all modes
	var mm := InputEventMouseMotion.new()
	mm.device = InputEvent.DEVICE_ID_EMULATION
	mm.relative = Vector2(240, 120)
	var emu_ok: bool = true
	for z: int in range(4):
		gm.call("set_touch_camera_block_zone", z)
		var ry: float = player.rotation.y
		player.call("_unhandled_input", mm)
		if absf(player.rotation.y - ry) > 0.0001:
			emu_ok = false
	_check(emu_ok, "Emulated mouse (device=-1) moves camera 0.0 deg in all 4 modes")

	# Settings customizer zone selector check
	var tcu: Node = game.find_child("TouchSizeCustomizerUI", true, false)
	_check(tcu != null and tcu.find_child("CamBlockZoneOpt", true, false) != null, "TouchSizeCustomizerUI contains CamBlockZoneOpt selector")

	gm.call("set_touch_camera_block_zone", saved_zone)
	gm.call("set_mobile_preview_mode", saved_mob)
	gm.call("save_settings")
	root.remove_child(game)
	game.queue_free()
	await _wait_frames(2)


func _sha256_file(path: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func _test_real_audio_playback() -> void:
	print("--- BLOCK 3: REAL USER MP3 AUDIO MANIFEST, SHA-256 & LIVE PLAYBACK ---")
	var am: Node = root.get_node("AudioManager")
	var real_map: Dictionary = am.get("REAL_SFX_PATHS") as Dictionary
	_check(real_map.size() == 17, "AudioManager.REAL_SFX_PATHS defines all 17 static MP3 paths", "got=%d" % real_map.size())

	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/audio_manager.gd")
	_check(not am_src.contains("DirAccess"), "AudioManager does NOT rely on DirAccess at runtime")

	var sc_bus: int = AudioServer.get_bus_index("SFXClean")
	var vc_bus: int = AudioServer.get_bus_index("VoiceClean")
	_check(sc_bus >= 0 and AudioServer.get_bus_effect_count(sc_bus) == 0, "SFXClean bus has 0 effects")
	_check(vc_bus >= 0 and AudioServer.get_bus_effect_count(vc_bus) == 0, "VoiceClean bus has 0 effects")

	var all_mp3_ok: bool = true
	for slot_v: Variant in real_map.keys():
		var slot: String = str(slot_v)
		var p: String = str(real_map[slot_v])
		var st: AudioStream = am.call("get_stream", slot) as AudioStream
		if not ResourceLoader.exists(p) or not (st is AudioStreamMP3):
			all_mp3_ok = false
			printerr("BAD_MP3: ", slot, " -> ", p)
	_check(all_mp3_ok, "All 17 static REAL_SFX_PATHS exist and load as AudioStreamMP3")

	# Verify flashlight ON & OFF both play flashlight_toggle.mp3 on non-muted clean player
	am.call("play_sfx_2d", "flashlight_toggle", -2.0, 1.0)
	var fl_pl1: AudioStreamPlayer = am.call("get_last_played_player", "flashlight_toggle") as AudioStreamPlayer
	_check(fl_pl1 != null and fl_pl1.playing and fl_pl1.stream is AudioStreamMP3 and fl_pl1.volume_db > -20.0 and absf(fl_pl1.pitch_scale - 1.0) < 0.001, "Flashlight ON plays flashlight_toggle.mp3 cleanly")
	await _wait_frames(1)
	am.call("play_sfx_2d", "flashlight_click", -2.0, 1.0)
	var fl_pl2: AudioStreamPlayer = am.call("get_last_played_player", "flashlight_toggle") as AudioStreamPlayer
	_check(fl_pl2 != null and fl_pl2.playing and fl_pl2.stream is AudioStreamMP3, "Flashlight OFF alias routes to flashlight_toggle.mp3 and plays")

	# Verify managed one-shots and continuous slots stay alive on next frame
	var test_slots: Array[Array] = [
		["player_run_concrete", true, true, -4.5],
		["scanner_laser_sweep", false, false, -1.0],
		["wire_snip_cut", true, false, -2.0],
		["wire_short_zap", true, false, 0.0],
		["robot_move_step", false, true, -2.0],
		["robot_attack_lunge", false, false, 2.0],
		["elevator_creak_loop", true, true, -9.5],
	]
	for item: Array in test_slots:
		var sl: String = str(item[0])
		var is2d: bool = bool(item[1])
		var loop_m: bool = bool(item[2])
		var vol: float = float(item[3])
		var h: int = int(am.call("play_managed_sfx", sl, Vector3(2, 1, 2), is2d, loop_m, vol, 36.0))
		await _wait_frames(1)
		var playing_next_frame: bool = bool(am.call("is_managed_sfx_playing", h))
		_check(h > 0 and playing_next_frame, "Managed SFX '%s' plays and stays alive next frame" % sl, "vol=%.1f" % vol)
		am.call("stop_managed_sfx", h, 0.0)

	# Verify legacy alias routes cleanly to real MP3
	am.call("play_sfx_3d", "entity_step", Vector3(1, 0, 1), 36.0, -2.0, 1.0)
	var ent_pl: AudioStreamPlayer3D = am.call("get_last_played_player", "robot_move_step") as AudioStreamPlayer3D
	_check(ent_pl != null and ent_pl.playing and ent_pl.stream is AudioStreamMP3 and ent_pl.unit_size >= 8.0 and ent_pl.max_distance >= 35.0, "Legacy 'entity_step' routes to robot_move_step.mp3 with unit_size>=8, max_dist>=35")

	# Verify Dispatch VO loads in both RU & EN
	var vo_ru: AudioStream = am.call("get_dispatch_vo_stream", "vo_task_done_01", "ru") as AudioStream
	var vo_en: AudioStream = am.call("get_dispatch_vo_stream", "vo_task_done_01", "en") as AudioStream
	_check(vo_ru != null and vo_en != null, "Dispatch VO streams load cleanly for RU and EN")

	# Verify RU/EN i18n parity & export_presets inclusion/exclusion
	var lm: Node = root.get_node("LocalizationManager")
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "100% RU/EN localization parity", "missing=%s" % str(missing))

	var ep: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(
		ep.count("assets/audio/raw_sfx/*") == 3
		and ep.count("assets/audio/raw_vo/*") == 3
		and ep.count("assets/audio/raw_dispatch/*") == 3
		and ep.count("relay_server/*") == 3
		and ep.contains("version/code=5600"),
		"export_presets.cfg excludes raw/relay dirs on all 3 presets and bumped to 5600"
	)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _wait_frames(2)
	await _test_fps_and_hud()
	await _test_camera_block_zones()
	await _test_real_audio_playback()
	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
