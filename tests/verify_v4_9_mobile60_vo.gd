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


func _count_static_mi(node: Node) -> int:
	var cnt: int = 0
	if node is MeshInstance3D:
		cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_static_mi(ch)
	return cnt


func _count_mmi(node: Node) -> int:
	var cnt: int = 0
	if node is MultiMeshInstance3D:
		cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_mmi(ch)
	return cnt


func _count_occ(node: Node) -> int:
	var cnt: int = 0
	if node is OccluderInstance3D:
		cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_occ(ch)
	return cnt


func _count_shadows(node: Node, counts: Dictionary) -> void:
	if node is OmniLight3D and (node as OmniLight3D).shadow_enabled:
		counts["omni_sh"] = int(counts.get("omni_sh", 0)) + 1
	elif node is SpotLight3D and (node as SpotLight3D).shadow_enabled:
		counts["spot_sh"] = int(counts.get("spot_sh", 0)) + 1
	for ch: Node in node.get_children():
		_count_shadows(ch, counts)


func _check_horror_buttons(node: Node, bad_btns: Array) -> int:
	var total: int = 0
	var scr: Script = node.get_script() as Script
	if scr != null and scr.resource_path.ends_with("horror_menu_button.gd"):
		total += 1
		var btn: Button = node as Button
		if btn.mouse_filter != Control.MOUSE_FILTER_PASS or btn.custom_minimum_size.y < 80.0:
			bad_btns.append("%s(mf=%d,h=%.0f)" % [btn.name, btn.mouse_filter, btn.custom_minimum_size.y])
		for ch: Node in btn.find_children("*", "Control", true, false):
			var cc: Control = ch as Control
			if cc.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				bad_btns.append("%s/%s(mf=%d)" % [btn.name, cc.name, cc.mouse_filter])
	for ch: Node in node.get_children():
		total += _check_horror_buttons(ch, bad_btns)
	return total


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v4.9 MOBILE 60FPS + TOUCH FIX + INTRO VO VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var am: Node = root.get_node_or_null("AudioManager")
	_check(gm != null and lm != null and am != null, "Autoloads available (GM/LM/AM)")

	# 1. Voiceover audio (6 files > 12 KB, >= 55 total wavs, AudioManager pool >= 16)
	var wav_cnt: int = _count_wavs("res://assets/audio")
	_check(wav_cnt >= 55, "assets/audio has >= 55 .wav files (got %d)" % wav_cnt)
	for vid: String in ["vo_intro_01_ru", "vo_intro_02_ru", "vo_intro_03_ru", "vo_intro_01_en", "vo_intro_02_en", "vo_intro_03_en"]:
		var vp_mp3: String = "res://assets/audio/%s.mp3" % vid
		var vp: String = vp_mp3 if FileAccess.file_exists(vp_mp3) else ("res://assets/audio/%s.wav" % vid)
		var f: FileAccess = FileAccess.open(vp, FileAccess.READ)
		var fsz: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		_check(fsz > 12000 and bool(am.call("has_sound", vid)), "%s valid & >12KB (got %d)" % [vid, fsz])
	var pool3d: int = int(am.call("get_pool_3d_count"))
	_check(pool3d >= 16, "AudioManager preallocated 3D pool >= 16 (got %d)" % pool3d)
	var before_ch: int = am.get_child_count()
	am.call("play_sfx_3d", "entity_step", Vector3.ZERO, 20.0, -40.0, 1.0)
	_check(am.get_child_count() == before_ch, "play_sfx_3d creates 0 new child nodes")

	# Cutscene has VoiceOverPlayer
	var cs_scene: PackedScene = load("res://scenes/cutscene/engine_intro_cutscene.tscn") as PackedScene
	var cs_inst: Node = cs_scene.instantiate()
	_check(cs_inst.find_child("VoiceOverPlayer", true, false) is AudioStreamPlayer, "engine_intro_cutscene has VoiceOverPlayer")
	cs_inst.free()

	# 2. MainMenu mobile clickability, ScrollContainer & larger buttons (enforce MEDIUM quality)
	gm.call("set_mobile_preview_mode", true)
	var s_dict: Dictionary = gm.get("settings") as Dictionary
	s_dict["graphics_quality"] = 1
	gm.set("settings", s_dict)
	var menu_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var menu: Node = menu_scene.instantiate()
	root.add_child(menu)
	await _wait_frames(3)
	var m_scroll: ScrollContainer = menu.find_child("MenuScrollContainer", true, false) as ScrollContainer
	if m_scroll == null:
		m_scroll = menu.find_child("MenuScroll", true, false) as ScrollContainer
	_check(m_scroll != null and m_scroll.scroll_deadzone >= 10, "MainMenu has MenuScroll ScrollContainer (deadzone=%d)" % (m_scroll.scroll_deadzone if m_scroll != null else -1))
	var bad_btns: Array = []
	var hmb_cnt: int = _check_horror_buttons(menu.find_child("MainPanel", true, false), bad_btns)
	_check(hmb_cnt >= 8 and bad_btns.is_empty(), "MainMenu HorrorMenuButtons PASS + >=80px + children IGNORE (cnt=%d bad=%s)" % [hmb_cnt, str(bad_btns)])
	var crt_menu: Control = menu.get_node_or_null("CrtLayer/CrtRect") as Control
	var mob_crt_menu: TextureRect = menu.get_node_or_null("CrtLayer/MobileCrtTextureRect") as TextureRect
	_check(crt_menu != null and crt_menu.mouse_filter == Control.MOUSE_FILTER_IGNORE, "MainMenu CrtRect has MOUSE_FILTER_IGNORE")
	_check(mob_crt_menu != null and mob_crt_menu.visible and not crt_menu.visible, "MainMenu mobile uses Zero-ALU MobileCrtTextureRect")
	root.remove_child(menu)
	menu.queue_free()
	await _wait_frames(2)

	# PauseMenu mobile button sizing >= 72px
	var pm_scene: PackedScene = load("res://scenes/ui/pause_menu.tscn") as PackedScene
	var pm: Node = pm_scene.instantiate()
	root.add_child(pm)
	await _wait_frames(1)
	var rbtn: Button = pm.find_child("ResumeButton", true, false) as Button
	_check(rbtn != null and rbtn.custom_minimum_size.y >= 72.0, "PauseMenu ResumeButton >= 72px on mobile (got %.0f)" % (rbtn.custom_minimum_size.y if rbtn != null else 0.0))
	root.remove_child(pm)
	pm.queue_free()

	# 3. ORMTextureBaker 512x512 for biomech_flesh
	var orm_script: Script = load("res://scripts/world/orm_texture_baker.gd") as Script
	var bio_orm: ImageTexture = orm_script.call("get_orm", "biomech_flesh") as ImageTexture
	_check(bio_orm != null and bio_orm.get_width() == 512 and bio_orm.get_height() == 512 and bio_orm.get_image().has_mipmaps(), "ORMTextureBaker biomech_flesh is 512x512 with mipmaps")

	# 4. Game scene Mobile MEDIUM budgets (static MI < 75, ZoneLightCuller <= 3, Zero-ALU CRT, FloorBounceLight OFF, cones OFF)
	gm.set("shift_level", 1)
	s_dict["graphics_quality"] = 1
	gm.set("settings", s_dict)
	var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_scene.instantiate()
	root.add_child(game)
	await _wait_frames(4)

	var wb: Node = game.find_child("WarehouseBuilder", true, false)
	var static_mi: int = _count_static_mi(wb) if wb != null else 999
	var mmi_cnt: int = _count_mmi(wb) if wb != null else 0
	var occ_cnt: int = _count_occ(wb) if wb != null else 0
	_check(static_mi < 75, "WarehouseBuilder static MeshInstance3D < 75 (got %d)" % static_mi)
	_check(mmi_cnt >= 10, "WarehouseBuilder MultiMeshInstance3D >= 10 (got %d)" % mmi_cnt)
	_check(occ_cnt >= 10, "WarehouseBuilder OccluderInstance3D >= 10 (got %d)" % occ_cnt)

	var mcui: Node = get_first_node_in_group("mobile_controls_ui")
	if mcui != null:
		var act_b: Button = mcui.find_child("ActionBtn", true, false) as Button
		var cr_b: Button = mcui.find_child("CrouchBtn", true, false) as Button
		_check(act_b != null and act_b.custom_minimum_size.y >= 104.0, "MobileControlsUI ActionBtn >= 104px (got %.0f)" % (act_b.custom_minimum_size.y if act_b != null else 0.0))
		_check(cr_b != null and cr_b.custom_minimum_size.y >= 76.0, "MobileControlsUI CrouchBtn >= 76px (got %.0f)" % (cr_b.custom_minimum_size.y if cr_b != null else 0.0))

	var crt_game: Control = game.get_node_or_null("CrtLayer/CrtRect") as Control
	var mob_crt_game: TextureRect = game.get_node_or_null("CrtLayer/MobileCrtTextureRect") as TextureRect
	_check(mob_crt_game != null and mob_crt_game.visible and crt_game != null and not crt_game.visible, "Game mobile MEDIUM uses Zero-ALU MobileCrtTextureRect")

	var player: Node = game.get_node_or_null("PlayersRoot/1")
	var fb_light: OmniLight3D = player.find_child("FloorBounceLight", true, false) as OmniLight3D if player != null else null
	_check(fb_light != null and not fb_light.visible, "FloorBounceLight disabled on mobile MEDIUM")

	var culler: Node = game.find_child("ZoneLightCuller", true, false)
	if culler != null:
		var vis_m: int = int(culler.call("update_culling_for_pos", Vector3(20.0, 1.5, 20.0), true))
		_check(vis_m <= 3, "ZoneLightCuller caps visible lights <= 3 on mobile MEDIUM (got %d)" % vis_m)

	var sh_med: Dictionary = {"omni_sh": 0, "spot_sh": 0}
	_count_shadows(game, sh_med)
	_check(int(sh_med["omni_sh"]) == 0 and int(sh_med["spot_sh"]) <= 1, "Game mobile MEDIUM: 0 Omni shadows, <=1 Spot shadow (spot=%d)" % int(sh_med["spot_sh"]))

	# Check UNIT-00 <= 16 MIs & 0 shadow lights
	var ent: Node = game.find_child("Entity", true, false)
	var ent_vis: Node = ent.get_node_or_null("Visuals") if ent != null else null
	var ent_mi: int = _count_static_mi(ent_vis) if ent_vis != null else 99
	var ent_sh: Dictionary = {"omni_sh": 0, "spot_sh": 0}
	if ent_vis != null:
		_count_shadows(ent_vis, ent_sh)
	_check(ent_mi <= 16 and int(ent_sh["omni_sh"]) == 0 and int(ent_sh["spot_sh"]) == 0, "UNIT-00 <= 16 MIs & 0 shadow lights (mi=%d)" % ent_mi)

	# NavMesh Shift 01 check
	var map1: RID = root.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map1)
	NavigationServer3D.map_force_update(map1)
	var p1: PackedVector3Array = NavigationServer3D.map_get_path(map1, Vector3(4.0, 0.2, 4.0), Vector3(40.0, 0.2, 12.0), true)
	_check(p1.size() >= 2, "Shift 01 NavMesh path valid with new SECURITY POST/Packing details (pts=%d)" % p1.size())

	root.remove_child(game)
	game.queue_free()
	await _wait_frames(3)

	# Shift 10 NavMesh check
	gm.set("shift_level", 10)
	var game10: Node = game_scene.instantiate()
	root.add_child(game10)
	await _wait_frames(4)
	var map10: RID = root.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map10)
	NavigationServer3D.map_force_update(map10)
	var p10: PackedVector3Array = NavigationServer3D.map_get_path(map10, Vector3(4.0, 0.2, 4.0), Vector3(32.0, 0.2, 42.0), true)
	_check(p10.size() >= 2, "Shift 10 NavMesh path valid (pts=%d)" % p10.size())
	root.remove_child(game10)
	game10.queue_free()
	await _wait_frames(2)

	gm.call("set_mobile_preview_mode", false)

	# 5. RU/EN parity & 8-page manual
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "RU/EN 100%% parity (missing=%s)" % str(missing))
	var mb_script: Script = load("res://scripts/lore/manual_book_data.gd") as Script
	if mb_script != null:
		var pages: Array = mb_script.call("get_pages") as Array
		_check(pages.size() == 8, "Manual Book has 8 pages (got %d)" % pages.size())

	print("=== VERIFY_V4_9_MOBILE60_VO %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
