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


func _count_horror_buttons(node: Node) -> int:
	var cnt: int = 0
	var scr: Script = node.get_script() as Script
	if scr != null and scr.resource_path.ends_with("horror_menu_button.gd"):
		cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_horror_buttons(ch)
	return cnt


func _count_static_mi(node: Node) -> int:
	var cnt: int = 0
	if node is MeshInstance3D:
		cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_static_mi(ch)
	return cnt


func _check_decor_particles(node: Node, max_amt: Array) -> void:
	if node is GPUParticles3D and node.is_in_group("decor_particles"):
		var gp: GPUParticles3D = node as GPUParticles3D
		if gp.amount > int(max_amt[0]):
			max_amt[0] = gp.amount
	for ch: Node in node.get_children():
		_check_decor_particles(ch, max_amt)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v4.5 POLISH & OPTIMIZATION VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var am: Node = root.get_node_or_null("AudioManager")
	_check(gm != null and lm != null and am != null, "Autoloads available (GM/LM/AM)")

	# 1. Boot splash & shaders
	_check(not bool(ProjectSettings.get_setting("application/boot_splash/show_image", true)), "boot_splash/show_image == false")
	for sh_path: String in [
		"res://shaders/aisle_zero_crt.gdshader",
		"res://shaders/biomech_monster.gdshader",
		"res://shaders/guide_line.gdshader",
		"res://shaders/soft_light_shaft.gdshader",
		"res://shaders/uv_fluoresce.gdshader",
		"res://shaders/world_wear_pbr.gdshader",
		"res://shaders/ui_horror_button.gdshader",
	]:
		_check(load(sh_path) is Shader, "Shader loads: " + sh_path)

	var ww_src: String = FileAccess.get_file_as_string("res://shaders/world_wear_pbr.gdshader")
	_check(ww_src.contains("varying") and ww_src.contains("v_world_uv") and ww_src.contains("v_contact_ao"), "world_wear_pbr moved UV & contact AO to vertex()")
	var bm_src: String = FileAccess.get_file_as_string("res://shaders/biomech_monster.gdshader")
	_check(bm_src.contains("varying") and bm_src.contains("v_tear_edge") and bm_src.contains("v_beat"), "biomech_monster moved tear/beat math to vertex()")

	# 2. Audio (>= 47 .wav files; v4.7 adds 4 elevator WAVs -> 51 total)
	var wav_cnt: int = _count_wavs("res://assets/audio")
	_check(wav_cnt >= 47, "assets/audio has >= 47 .wav files (got %d)" % wav_cnt)
	var snames: Variant = am.get("SOUND_NAMES")
	if snames is Array:
		_check((snames as Array).size() >= 47, "AudioManager.SOUND_NAMES has >= 47 entries (got %d)" % (snames as Array).size())
	else:
		_check(false, "AudioManager.SOUND_NAMES unreadable")
	for fpath: String in ["res://assets/audio/ui_horror_hover.wav", "res://assets/audio/ui_horror_press.wav"]:
		var f: FileAccess = FileAccess.open(fpath, FileAccess.READ)
		var fsz: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		_check(fsz > 1000, "%s size > 1000 bytes (got %d)" % [fpath, fsz])

	# 3. RU/EN 100% parity
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "RU/EN localization 100%% parity (missing=%s)" % str(missing))
	for req_key: String in [
		"tcustom_title", "tcustom_preset_compact", "tcustom_preset_standard", "tcustom_preset_large", "tcustom_preset_max",
		"tcustom_ctrl_scale", "tcustom_joy_scale", "tcustom_act_scale", "tcustom_opacity",
		"tcustom_reset", "tcustom_done", "set_touch_customizer_btn",
		"menu_term_header", "menu_term_status", "menu_build_tag",
	]:
		var ru_t: String = str(lm.call("t", req_key))
		_check(ru_t != req_key and ru_t != "", "Key present & translated: " + req_key)

	# 4. MainMenu dark overhaul + HorrorMenuButton + live UNIT-00 + TouchSizeCustomizerUI
	var menu_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var menu: Node = menu_scene.instantiate()
	root.add_child(menu)
	await _wait_frames(3)
	var hmb_menu: int = _count_horror_buttons(menu)
	_check(hmb_menu >= 6, "MainMenu has >= 6 HorrorMenuButtons (got %d)" % hmb_menu)
	var app_rig: Node3D = menu.find_child("ApparitionUnit00", true, false) as Node3D
	_check(app_rig != null and app_rig.visible, "MainMenu ApparitionUnit00 exists and visible=true")
	var cables: Node = menu.find_child("MenuSwayCables", true, false)
	_check(cables != null and cables.get_child_count() == 3, "MainMenu MenuSwayCables has 3 cables")
	_check(menu.find_child("ScreenAtmosphereLayer", true, false) != null, "MainMenu ScreenAtmosphereLayer exists")
	_check(menu.find_child("MenuOscilloscope", true, false) != null, "MainMenu MenuOscilloscope exists")
	_check(menu.find_child("TouchSizeCustomizerUI", true, false) != null, "MainMenu TouchSizeCustomizerUI mounted")
	root.remove_child(menu)
	menu.queue_free()
	await _wait_frames(2)

	# Verify modal screens have HorrorMenuButton
	for sc_path: String in ["res://scenes/ui/pause_menu.tscn", "res://scenes/ui/end_screen.tscn", "res://scenes/ui/coop_lobby_ui.tscn"]:
		var ps: PackedScene = load(sc_path) as PackedScene
		var inst: Node = ps.instantiate()
		root.add_child(inst)
		await _wait_frames(1)
		var mc: int = _count_horror_buttons(inst)
		_check(mc >= 3, "%s has >= 3 HorrorMenuButtons (got %d)" % [sc_path, mc])
		root.remove_child(inst)
		inst.queue_free()

	# 5. Game scene in Mobile Preview Mode (MEDIUM) — budgets, ZoneLightCuller, TouchSizeCustomizerUI, Governor
	gm.set("shift_level", 1)
	gm.call("set_mobile_preview_mode", true)
	var s_dict: Dictionary = gm.get("settings") as Dictionary
	s_dict["graphics_quality"] = 1
	gm.set("settings", s_dict)

	var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_scene.instantiate()
	root.add_child(game)
	await _wait_frames(4)

	var wb: Node = game.find_child("WarehouseBuilder", true, false)
	if wb != null:
		var static_mi: int = _count_static_mi(wb)
		_check(static_mi < 110, "WarehouseBuilder static MeshInstance3D < 110 (got %d)" % static_mi)
	else:
		_check(false, "WarehouseBuilder not found in game.tscn")

	var player: Node = game.get_node_or_null("PlayersRoot/1")
	var p_cam: Camera3D = player.find_child("Camera3D", true, false) as Camera3D if player != null else null
	_check(p_cam != null and p_cam.far <= 36.0, "Mobile Camera3D.far <= 36.0 (got %.1f)" % (p_cam.far if p_cam != null else -1.0))

	var max_decor: Array = [0]
	_check_decor_particles(game, max_decor)
	_check(int(max_decor[0]) <= 12, "Mobile MEDIUM decor_particles <= 12 (got %d)" % int(max_decor[0]))

	# ZoneLightCuller test from SECURITY POST (11.0, 1.5, 6.0)
	var culler: Node = game.find_child("ZoneLightCuller", true, false)
	_check(culler != null, "ZoneLightCuller mounted in game.tscn")
	if culler != null:
		culler.call("update_culling_for_pos", Vector3(11.0, 1.5, 6.0), true)
		var any_culled: bool = false
		var far_light_on: bool = false
		var reg_lights: Array = culler.get("_lights") as Array
		for l_node: Variant in reg_lights:
			var l3d: Light3D = l_node as Light3D
			if l3d == null or not is_instance_valid(l3d):
				continue
			var d: float = l3d.global_position.distance_to(Vector3(11.0, 1.5, 6.0))
			if d > 24.0:
				if not l3d.visible:
					any_culled = true
				else:
					far_light_on = true
		_check(any_culled and not far_light_on, "ZoneLightCuller culls distant (>24m) registered lights from SECURITY POST (reg=%d, any_culled=%s, far_on=%s)" % [reg_lights.size(), str(any_culled), str(far_light_on)])

	# TouchSizeCustomizerUI + 4 presets + 155% bounds
	var tcu: Node = game.find_child("TouchSizeCustomizerUI", true, false)
	var mcui: Node = get_first_node_in_group("mobile_controls_ui")
	_check(tcu != null and mcui != null, "TouchSizeCustomizerUI and MobileControlsUI present in game.tscn")
	if tcu != null and mcui != null:
		tcu.call("open_customizer")
		await _wait_frames(2)
		for pid: String in ["compact", "standard", "large", "max"]:
			gm.call("apply_touch_size_preset", pid)
			await _wait_frames(1)
			var cs: float = float(gm.get("touch_controls_scale"))
			_check(cs >= 0.65 and cs <= 1.55, "Preset %s scale clamped in [0.65, 1.55] (got %.2f)" % [pid, cs])
		gm.call("set_touch_layout", 1.55, 1.50, 1.60, 0.90)
		await _wait_frames(2)
		var rects: Dictionary = mcui.call("get_active_button_rects") as Dictionary
		_check(not rects.is_empty(), "MobileControlsUI reports active button rects at 155%%")
		tcu.call("close_customizer")
		gm.call("reset_touch_layout")

	# Two-stage MobilePerfGovernor
	var gov: Node = game.find_child("MobilePerfGovernor", true, false)
	_check(gov != null, "MobilePerfGovernor mounted in game.tscn")
	if gov != null:
		var base_sc: float = float(gov.call("get_current_scale"))
		for _f: int in range(110):
			gov.call("_process", 0.032)  # ~31 FPS sustained -> Stage 1
		var st1: int = int(gov.call("get_stage"))
		var sc1: float = float(gov.call("get_current_scale"))
		_check(st1 >= 1 and sc1 < base_sc, "MobilePerfGovernor Stage 1 lowers scaling_3d_scale (stage=%d, base=%.2f, scale=%.2f)" % [st1, base_sc, sc1])
		for _f: int in range(400):
			gov.call("_process", 0.036)  # ~27 FPS sustained -> Stage 2
		var st2: int = int(gov.call("get_stage"))
		var lod2: float = float(gov.call("get_lod_threshold"))
		var pr2: float = float(gov.call("get_particle_ratio"))
		_check(st2 == 2 and lod2 > 1.0 and pr2 < 1.0, "MobilePerfGovernor Stage 2 adjusts LOD/particles (stage=%d, lod=%.2f, pr=%.2f)" % [st2, lod2, pr2])

	# Cleanup S01 before S10 NavMesh test
	gm.call("set_mobile_preview_mode", false)
	root.remove_child(game)
	game.queue_free()
	await _wait_frames(3)

	# 6. Shift 10 NavMesh sanity check
	gm.set("shift_level", 10)
	var game10: Node = game_scene.instantiate()
	root.add_child(game10)
	await _wait_frames(4)
	var map10: RID = root.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map10)
	NavigationServer3D.map_force_update(map10)
	var path10: PackedVector3Array = NavigationServer3D.map_get_path(map10, Vector3(11.0, 0.2, 6.0), Vector3(-11.0, 0.2, -16.0), true)
	_check(path10.size() >= 2, "Shift 10 NavMesh path valid (points=%d)" % path10.size())
	root.remove_child(game10)
	game10.queue_free()
	await _wait_frames(2)

	print("=== VERIFY_V4_5_POLISH %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
