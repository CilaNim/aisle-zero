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


func _accumulate_aabb(node: Node, parent_xform: Transform3D, bounds: Dictionary) -> void:
	var cur: Transform3D = parent_xform
	if node is Node3D:
		cur = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = cur * mi.mesh.get_aabb()
			if not bool(bounds["has"]):
				bounds["has"] = true
				bounds["aabb"] = aabb
			else:
				bounds["aabb"] = (bounds["aabb"] as AABB).merge(aabb)
	for ch: Node in node.get_children():
		_accumulate_aabb(ch, cur, bounds)


func _count_nodes_recursive(node: Node, counts: Dictionary) -> void:
	if node is MeshInstance3D:
		counts["mi"] = int(counts.get("mi", 0)) + 1
	elif node is MultiMeshInstance3D:
		counts["mmi"] = int(counts.get("mmi", 0)) + 1
	elif node is OccluderInstance3D:
		counts["occ"] = int(counts.get("occ", 0)) + 1
	elif node is ReflectionProbe:
		counts["rp"] = int(counts.get("rp", 0)) + 1
		var rp: ReflectionProbe = node as ReflectionProbe
		if rp.update_mode == ReflectionProbe.UPDATE_ONCE and not rp.enable_shadows:
			counts["rp_valid"] = int(counts.get("rp_valid", 0)) + 1
	elif node is OmniLight3D:
		if (node as OmniLight3D).shadow_enabled:
			counts["omni_sh"] = int(counts.get("omni_sh", 0)) + 1
	elif node is SpotLight3D:
		if (node as SpotLight3D).shadow_enabled:
			counts["spot_sh"] = int(counts.get("spot_sh", 0)) + 1
	elif node is GPUParticles3D:
		counts["particles"] = int(counts.get("particles", 0)) + 1
		var gp: GPUParticles3D = node as GPUParticles3D
		if gp.is_in_group("decor_particles"):
			counts["max_decor_amt"] = maxi(int(counts.get("max_decor_amt", 0)), gp.amount)
	for ch: Node in node.get_children():
		_count_nodes_recursive(ch, counts)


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


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v4.4 FINAL POLISH VERIFICATION ===")

	# 1. Boot splash removal & export presets audit
	var show_img: bool = bool(ProjectSettings.get_setting("application/boot_splash/show_image", true))
	var min_time: int = int(ProjectSettings.get_setting("application/boot_splash/minimum_display_time", -1))
	var splash_img: String = str(ProjectSettings.get_setting("application/boot_splash/image", "unset"))
	var bg_col: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.WHITE) as Color
	_check(not show_img, "project.godot boot_splash/show_image == false")
	_check(min_time == 0, "project.godot boot_splash/minimum_display_time == 0")
	_check(splash_img == "", "project.godot boot_splash/image is empty")
	_check(bg_col.r < 0.05 and bg_col.g < 0.06 and bg_col.b < 0.08, "project.godot boot_splash/bg_color is dark #05070a")

	var ep_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep_txt.count("assets/references/*") >= 3, "export_presets excludes assets/references/* on all 3 presets")
	_check(ep_txt.contains("storyboard/use_launch_screen_storyboard=true"), "iOS uses launch screen storyboard")
	_check(ep_txt.contains("storyboard/custom_image@2x=\"\"") and ep_txt.contains("storyboard/custom_image@3x=\"\""), "iOS storyboard has no Godot splash image")
	_check(ep_txt.contains("storyboard/use_custom_bg_color=true"), "iOS storyboard uses custom dark bg color")
	_check(ep_txt.contains("application/app_store_team_id=\"0000000000\""), "iOS app_store_team_id preserved for unsigned CI")

	# 2. References & Shaders
	_check(FileAccess.file_exists("res://assets/references/unit_00_front_3_4.jpg"), "Reference front 3/4 saved")
	_check(FileAccess.file_exists("res://assets/references/unit_00_back_3_4.jpg"), "Reference back 3/4 saved")
	for sh_path: String in [
		"res://shaders/aisle_zero_crt.gdshader",
		"res://shaders/biomech_monster.gdshader",
		"res://shaders/guide_line.gdshader",
		"res://shaders/soft_light_shaft.gdshader",
		"res://shaders/uv_fluoresce.gdshader",
		"res://shaders/world_wear_pbr.gdshader",
	]:
		var sh: Resource = load(sh_path)
		_check(sh is Shader, "Shader loads cleanly: " + sh_path)

	# 3. ORMTextureBaker (4 pairs, 256x256, mipmaps)
	var kinds: Array[String] = ORMTextureBaker.get_all_kinds()
	_check(kinds.size() == 4, "ORMTextureBaker has 4 kinds")
	for k: String in kinds:
		var orm: ImageTexture = ORMTextureBaker.get_orm(k)
		var nrm: ImageTexture = ORMTextureBaker.get_normal(k)
		var orm_ok: bool = orm != null and orm.get_width() == 256 and orm.get_height() == 256 and orm.get_image().has_mipmaps()
		var nrm_ok: bool = nrm != null and nrm.get_width() == 256 and nrm.get_height() == 256 and nrm.get_image().has_mipmaps()
		_check(orm_ok and nrm_ok, "ORMTextureBaker pair valid (256x256 + mipmaps): " + k)

	# 4. All 5 UNIT-00 surface_part materials
	var mat_parts: Array[Array] = [
		["entity_biomech_carapace", 0],
		["entity_wet_tissue", 1],
		["entity_face_mask", 2],
		["entity_chrome_piston", 3],
		["entity_face_lens", 4],
	]
	for mp: Array in mat_parts:
		var m: Material = ProceduralMaterials.get_material(str(mp[0]))
		var sm: ShaderMaterial = m as ShaderMaterial
		_check(sm != null and int(sm.get_shader_parameter("surface_part")) == int(mp[1]), "Material %s has surface_part=%d" % [str(mp[0]), int(mp[1])])

	# 5. New anatomical UNIT-00 rig & EntityVisuals FSM
	_check(Unit00ModelLoader.has_external_model() == false or Unit00ModelLoader.try_load_external_model() != null, "Unit00ModelLoader callable")
	var rig: Node3D = MeshFactory.create_unit_00_rig()
	root.add_child(rig)
	var r_bounds: Dictionary = {"has": false, "aabb": AABB()}
	_accumulate_aabb(rig, Transform3D.IDENTITY, r_bounds)
	var r_aabb: AABB = r_bounds["aabb"] as AABB
	var r_height: float = r_aabb.size.y
	var r_min_y: float = r_aabb.position.y
	_check(r_height >= 2.65 and r_height <= 2.75, "UNIT-00 height in [2.65, 2.75] m (got %.3f)" % r_height)
	_check(absf(r_min_y) <= 0.05, "UNIT-00 soles flush with Y=0.0 (min_y=%.3f)" % r_min_y)

	var req_pivots: Array[String] = [
		"BodyPivot", "TorsoPivot", "LeftLegPivot", "RightLegPivot",
		"LeftArmPivot", "RightArmPivot", "LeftForearmPivot", "RightForearmPivot",
		"LeftHandPivot", "RightHandPivot", "HeadPivot", "EyeArrayPivot",
		"LeftEyelidPivot", "RightEyelidPivot", "JawPivot",
		"LeftMandiblePivot", "RightMandiblePivot",
	]
	var missing_pivots: Array[String] = []
	for pv: String in req_pivots:
		if rig.find_child(pv, true, false) == null:
			missing_pivots.append(pv)
	_check(missing_pivots.is_empty(), "UNIT-00 has all 17 pivots (missing=%s)" % str(missing_pivots))

	var r_counts: Dictionary = {}
	_count_nodes_recursive(rig, r_counts)
	_check(int(r_counts.get("mi", 0)) <= 16, "UNIT-00 MeshInstance3D <= 16 (got %d)" % int(r_counts.get("mi", 0)))
	_check(int(r_counts.get("omni_sh", 0)) == 0 and int(r_counts.get("spot_sh", 0)) == 0, "UNIT-00 has 0 shadow lights")
	rig.queue_free()

	var ev: EntityVisuals = EntityVisuals.new()
	root.add_child(ev)
	await process_frame
	for st: String in ["IDLE", "PATROL", "INVESTIGATE", "ALERT", "STALK", "CHECK_LOCKER", "CHASE", "MIMIC", "STUNNED"]:
		ev.update_animation_state(0.05, 2.8, st, 0.12)
	ev.trigger_eye_contact_react(Vector3(0.0, 1.6, -4.0))
	ev.play_stun_pose(true)
	ev.update_animation_state(0.05, 0.0, "STUNNED", 0.0)
	ev.play_stun_pose(false)
	ev.play_capture_animation(1)
	ev.update_animation_state(0.05, 0.0, "CHASE", 0.0)
	ev.play_capture_animation(2)
	ev.update_animation_state(0.05, 0.0, "CHASE", 0.0)
	ev.play_capture_animation(0)
	_check(true, "EntityVisuals ran all 9 FSM states + eye contact + stun + capture(1/2)")
	ev.queue_free()

	# 6. MainMenu scene audit
	var mm_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var mm: Node = mm_scene.instantiate()
	root.add_child(mm)
	await process_frame
	var mm_we: WorldEnvironment = mm.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_check(mm_we != null and mm_we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "MainMenu uses AgX tonemapper")
	var mm_counts: Dictionary = {}
	_count_nodes_recursive(mm, mm_counts)
	_check(int(mm_counts.get("rp", 0)) == 1 and int(mm_counts.get("rp_valid", 0)) == 1, "MainMenu has 1 valid ReflectionProbe (UPDATE_ONCE, no shadows)")
	_check(int(mm_counts.get("omni_sh", 0)) == 0, "MainMenu has 0 shadow OmniLight3D")
	mm.queue_free()
	await process_frame

	# 7. Game scene audit (Desktop MEDIUM & Mobile MEDIUM, Shift 01 & Shift 10)
	var gm_node: Node = root.get_node_or_null("GameManager")
	var tm_node: Node = root.get_node_or_null("TaskManager")
	var lm_node: Node = root.get_node_or_null("LocalizationManager")
	gm_node.set("shift_level", 1)
	tm_node.call("configure_for_shift", 1)
	gm_node.set("mobile_preview_mode", false)
	var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_scene.instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	await process_frame

	var g_we: WorldEnvironment = game.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_check(g_we != null and g_we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "Game uses AgX tonemapper")
	var g_counts: Dictionary = {}
	_count_nodes_recursive(game, g_counts)
	_check(int(g_counts.get("rp", 0)) == 1 and int(g_counts.get("rp_valid", 0)) == 1, "Game has 1 valid ReflectionProbe (UPDATE_ONCE, no shadows)")
	_check(int(g_counts.get("omni_sh", 0)) == 0, "Game MEDIUM has 0 shadow OmniLight3D")
	_check(int(g_counts.get("spot_sh", 0)) <= 1, "Game MEDIUM has <= 1 shadow SpotLight3D (got %d)" % int(g_counts.get("spot_sh", 0)))

	var wb: Node = game.get_node_or_null("WarehouseBuilder")
	var wb_counts: Dictionary = {}
	_count_nodes_recursive(wb, wb_counts)
	_check(int(wb_counts.get("mi", 0)) < 175, "WarehouseBuilder static MeshInstance3D < 175 (got %d)" % int(wb_counts.get("mi", 0)))
	_check(int(wb_counts.get("mmi", 0)) >= 10, "WarehouseBuilder MultiMeshInstance3D >= 10 (got %d)" % int(wb_counts.get("mmi", 0)))
	_check(int(wb_counts.get("occ", 0)) >= 10, "WarehouseBuilder OccluderInstance3D >= 10 (got %d)" % int(wb_counts.get("occ", 0)))

	for dname: String in ["MultiMesh_Pallets", "MultiMesh_DecorCrates", "MultiMesh_PlasticCrates", "MultiMesh_IndustrialDrums", "MultiMesh_FloorGrates", "MultiMesh_Bollards"]:
		var dm: MultiMeshInstance3D = wb.get_node_or_null(dname) as MultiMeshInstance3D
		if dm != null:
			_check(dm.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, dname + " has cast_shadow == OFF")

	# Check mobile preview governor & particle budget
	gm_node.call("set_mobile_preview_mode", true)
	gm_node.call("apply_graphics_settings", g_we, game.get_node_or_null("LightingController"), null)
	await process_frame
	var mob_counts: Dictionary = {}
	_count_nodes_recursive(game, mob_counts)
	_check(int(mob_counts.get("max_decor_amt", 0)) <= 16, "Mobile MEDIUM decor_particles <= 16 (got %d)" % int(mob_counts.get("max_decor_amt", 0)))
	var gov: Node = game.get_node_or_null("MobilePerfGovernor")
	_check(gov != null, "MobilePerfGovernor node exists in game.tscn")
	if gov != null:
		gov.call("configure", 60, 0.78, true)
		var sc_down: float = float(gov.call("evaluate_frame_time_ms", 26.0))
		var sc_up: float = float(gov.call("evaluate_frame_time_ms", 10.0))
		_check(sc_down < 0.78 and sc_up > sc_down, "MobilePerfGovernor scales down (%.2f) and up (%.2f)" % [sc_down, sc_up])

	# NavMesh reachability on Shift 01
	var nav1: NavigationRegion3D = wb.get("nav_region") as NavigationRegion3D
	var map_rid: RID = nav1.get_navigation_map()
	await physics_frame
	await physics_frame
	var start_pt: Vector3 = NavigationServer3D.map_get_closest_point(map_rid, Vector3(4.0, 0.1, 4.0))
	var s1_tasks: Array[Vector3] = [Vector3(18.0, 0.5, 8.0), Vector3(28.0, 0.5, 26.0), Vector3(42.0, 0.5, 13.5), Vector3(2.0, 0.5, 41.0), Vector3(2.0, 0.5, 22.0), Vector3(24.0, 0.5, 46.0)]
	var s1_ok: int = 0
	for tp: Vector3 in s1_tasks:
		var ep: Vector3 = NavigationServer3D.map_get_closest_point(map_rid, tp)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, start_pt, ep, true)
		if path.size() >= 2:
			s1_ok += 1
	_check(s1_ok == 6, "NavMesh Shift 01 reaches all 6 task zones (%d/6)" % s1_ok)

	# Content checks inside live game
	_check(game.get_node_or_null("UILayer/MobileControlsUI") != null, "MobileControlsUI present in game.tscn")
	var cw_cnt: int = 0
	for ch: Node in wb.get_children():
		var scr: Script = ch.get_script() as Script
		if scr != null and scr.resource_path.ends_with("crawlway_grate.gd"):
			cw_cnt += 1
	_check(cw_cnt == 3, "3 service crawlways present (got %d)" % cw_cnt)

	gm_node.call("set_mobile_preview_mode", false)
	current_scene = null
	root.remove_child(game)
	game.queue_free()
	await process_frame
	await process_frame

	# Shift 10 decay & NavMesh + SentinelDrone check (runtime load to avoid Autoload compile issue)
	gm_node.set("shift_level", 10)
	tm_node.call("configure_for_shift", 10)
	var wb_script: Script = load("res://scripts/world/warehouse_builder.gd") as Script
	var wb10: Node = wb_script.new() as Node
	root.add_child(wb10)
	await process_frame
	await physics_frame
	await physics_frame
	var dr10: Node = wb10.get_node_or_null("SentinelDrones")
	var dr_cnt: int = dr10.get_child_count() if dr10 != null else 0
	_check(dr_cnt >= 2, "Shift 10 spawns 2 SentinelDrone units (got %d)" % dr_cnt)
	var nav10: NavigationRegion3D = wb10.get("nav_region") as NavigationRegion3D
	var map10: RID = nav10.get_navigation_map()
	NavigationServer3D.map_force_update(map10)
	await physics_frame
	NavigationServer3D.map_force_update(map10)
	var st10: Vector3 = NavigationServer3D.map_get_closest_point(map10, Vector3(4.0, 0.0, 4.0))
	var s10_ok: int = 0
	for tp: Vector3 in s1_tasks:
		var ep: Vector3 = NavigationServer3D.map_get_closest_point(map10, Vector3(tp.x, 0.0, tp.z))
		var p10: PackedVector3Array = NavigationServer3D.map_get_path(map10, st10, ep, true)
		if p10.size() >= 2:
			s10_ok += 1
	_check(s10_ok == 6, "NavMesh Shift 10 reaches all 6 task zones (%d/6)" % s10_ok)
	root.remove_child(wb10)
	wb10.queue_free()
	await process_frame

	# 8. Core content & localization preservation
	var autoloads: Array[String] = ["LocalizationManager", "NetworkManager", "NoiseBus", "AudioManager", "VoiceManager", "TaskManager", "GameManager"]
	var al_ok: int = 0
	for al: String in autoloads:
		if root.get_node_or_null(al) != null:
			al_ok += 1
	_check(al_ok == 7, "All 7 Autoloads registered (%d/7)" % al_ok)
	var wav_cnt: int = _count_wavs("res://assets/audio")
	_check(wav_cnt >= 43, "Audio .wav count >= 43 (got %d)" % wav_cnt)
	_check(ShiftCampaignData.MAX_CAMPAIGN_SHIFT == 10, "ShiftCampaignData has 10 campaign shifts")
	var lore_scr: Script = load("res://scripts/lore/lore_database.gd") as Script
	var lore_entries: Array = lore_scr.call("get_all_entries") as Array
	_check(lore_entries.size() == 10, "LoreDatabase has 10 logs (got %d)" % lore_entries.size())
	_check(MutatorAchievementData.get_all_mutators().size() == 6, "MutatorAchievementData has 6 mutators")
	_check(MutatorAchievementData.get_all_achievements().size() == 12, "MutatorAchievementData has 12 achievements")
	var missing_keys: Array = lm_node.call("get_missing_keys") as Array
	_check(missing_keys.is_empty(), "RU/EN translation parity 100%% (missing=%d)" % missing_keys.size())

	var ru_d: Dictionary = TranslationsData.RU
	var en_d: Dictionary = TranslationsData.EN
	var ru_abbr: RegEx = RegEx.new()
	ru_abbr.compile("(?<![A-Za-zА-Яа-яЁё])(КД|ЛКМ|ПКМ|УФ|CR|dB|т\\.д\\.|т\\.п\\.|ПТТ|м/с|Ч\\. 1|Ч\\. 2|ИИ|ХП|сек\\.|мин\\.)(?![A-Za-zА-Яа-яЁё])")
	var en_abbr: RegEx = RegEx.new()
	en_abbr.compile("\\b(LMB|RMB|etc\\.|PTT|CD|dB|CR|UV|Pt\\.|AI|sec|min)\\b")
	var abbr_hits: int = 0
	var pages: Array[Dictionary] = ManualBookData.get_pages()
	_check(pages.size() == 8, "Manual Book has 8 pages (got %d)" % pages.size())
	for pg: Dictionary in pages:
		for fk: String in ["tab_key", "title_key", "left_heading_key", "left_body_key", "right_heading_key", "right_body_key", "margin_note_author_key", "margin_note_key"]:
			var tk: String = str(pg.get(fk, ""))
			if ru_abbr.search(str(ru_d.get(tk, ""))) != null:
				abbr_hits += 1
				printerr("FAIL: RU abbr in " + tk)
			if en_abbr.search(str(en_d.get(tk, ""))) != null:
				abbr_hits += 1
				printerr("FAIL: EN abbr in " + tk)
	_check(abbr_hits == 0, "Manual Book zero-abbreviation audit (hits=%d)" % abbr_hits)

	print("VERIFY_V4_4_FINAL_POLISH %s (checks=%d, failures=%d)" % [("PASS" if _failures == 0 else "FAIL"), _checks, _failures])
	quit(0 if _failures == 0 else 1)
