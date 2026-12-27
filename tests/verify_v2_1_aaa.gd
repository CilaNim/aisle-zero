extends SceneTree

var _frames: int = 0
var _stage: int = 0
var _fail: int = 0
var _menu: Node = null
var _game: Node = null
var _orig_settings: Dictionary = {}
var _orig_lore: Array = []
var _orig_locale: String = "ru"


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		printerr("FAIL: %s" % msg)
		_fail += 1


func _has_global_class(node: Node, expected: String) -> bool:
	if node == null:
		return false
	var scr: Script = node.get_script() as Script
	if scr == null:
		return false
	return str(scr.get_global_name()) == expected


func _count_scene(n: Node, out: Dictionary) -> void:
	if n is MeshInstance3D:
		out["mi"] = int(out["mi"]) + 1
	if n is MultiMeshInstance3D:
		out["mmi"] = int(out["mmi"]) + 1
	if n is OccluderInstance3D:
		out["occ"] = int(out["occ"]) + 1
	if n is OmniLight3D:
		out["omni"] = int(out["omni"]) + 1
		if (n as OmniLight3D).shadow_enabled:
			out["omni_sh"] = int(out["omni_sh"]) + 1
	if n is SpotLight3D:
		out["spot"] = int(out["spot"]) + 1
		if (n as SpotLight3D).shadow_enabled:
			out["spot_sh"] = int(out["spot_sh"]) + 1
	if n is GPUParticles3D:
		var gp: GPUParticles3D = n as GPUParticles3D
		out["part_nodes"] = int(out["part_nodes"]) + 1
		out["part_amt"] = int(out["part_amt"]) + gp.amount
		_assert(gp.amount <= 36, "GPUParticles3D %s amount <= 36 (got %d)" % [gp.name, gp.amount])
		var qm: QuadMesh = gp.draw_pass_1 as QuadMesh
		var sm: StandardMaterial3D = qm.material as StandardMaterial3D if qm != null else null
		_assert(sm != null and sm.albedo_texture != null, "GPUParticles3D %s albedo_texture" % gp.name)
		_assert(sm != null and sm.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA, "GPUParticles3D %s distance_fade" % gp.name)
	for c: Node in n.get_children():
		_count_scene(c, out)


func _has_shader_path(n: Node, suffix: String) -> bool:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm: ShaderMaterial = mi.material_override as ShaderMaterial
			if sm.shader != null and sm.shader.resource_path.ends_with(suffix):
				return true
		if mi.mesh is ArrayMesh:
			var am: ArrayMesh = mi.mesh as ArrayMesh
			for s: int in range(am.get_surface_count()):
				var mat: Material = am.surface_get_material(s)
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (mat as ShaderMaterial).shader.resource_path.ends_with(suffix):
					return true
	for c: Node in n.get_children():
		if _has_shader_path(c, suffix):
			return true
	return false


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false

	if _stage == 0:
		_check_engine_project_and_shaders()
		_check_localization_parity()
		var ms: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
		_assert(ms != null, "load main_menu.tscn")
		if ms != null:
			_menu = ms.instantiate()
			root.add_child(_menu)
		_stage = 1
		return false

	if _stage == 1:
		_check_main_menu_runtime()
		if _menu != null:
			_menu.queue_free()
			_menu = null
		var gs: PackedScene = load("res://scenes/game.tscn") as PackedScene
		_assert(gs != null, "load game.tscn")
		if gs != null:
			_game = gs.instantiate()
			root.add_child(_game)
		_stage = 2
		return false

	if _stage < 10:
		_stage += 1
		return false

	_check_game_runtime()
	_restore_defaults()

	if _game != null:
		_game.queue_free()
		_game = null

	if _fail == 0:
		print("VERIFY_V2_1_AAA PASS (failures=0)")
		quit(0)
	else:
		printerr("VERIFY_V2_1_AAA FAIL (failures=%d)" % _fail)
		quit(1)
	return true


func _check_engine_project_and_shaders() -> void:
	var vi: Dictionary = Engine.get_version_info()
	print("ENGINE=", vi["string"])
	_assert(int(vi["major"]) == 4 and int(vi["minor"]) >= 8, "Godot 4.8+ required")

	var feats: PackedStringArray = ProjectSettings.get_setting("application/config/features") as PackedStringArray
	_assert("4.8" in feats and "Mobile" in feats, "features has 4.8 & Mobile")
	_assert(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "mobile", "rendering_method==mobile")
	_assert(bool(ProjectSettings.get_setting("rendering/rendering_device/pipeline_cache/enable")), "pipeline_cache enabled")
	_assert(int(ProjectSettings.get_setting("rendering/rendering_device/vsync/swapchain_image_count")) == 2, "swapchain_image_count==2")
	_assert(bool(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling")), "occlusion_culling enabled")
	_assert(bool(ProjectSettings.get_setting("physics/common/physics_interpolation")), "physics_interpolation enabled")
	_assert(str(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics", "physics_engine==Jolt Physics")
	_assert(not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/multi_bounce_occlusion/enabled")), "multi_bounce_occlusion disabled")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1920, "viewport_width==1920")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 1080, "viewport_height==1080")
	_assert(int(ProjectSettings.get_setting("display/window/size/mode")) == 3, "window/size/mode==3 (Fullscreen)")

	# All 5 shaders exist & load cleanly
	for sp: String in [
		"res://shaders/world_wear_pbr.gdshader",
		"res://shaders/biomech_monster.gdshader",
		"res://shaders/soft_light_shaft.gdshader",
		"res://shaders/aisle_zero_crt.gdshader",
		"res://shaders/guide_line.gdshader",
	]:
		var sh: Shader = load(sp) as Shader
		_assert(sh != null, "shader load %s" % sp)
	var guide_txt: String = FileAccess.get_file_as_string("res://shaders/guide_line.gdshader")
	_assert(not guide_txt.contains("blend_add"), "guide_line.gdshader no blend_add")

	for an: String in ["LocalizationManager", "NoiseBus", "AudioManager", "TaskManager", "GameManager"]:
		_assert(root.get_node_or_null(an) != null, "Autoload %s present" % an)

	var am: Node = root.get_node_or_null("AudioManager")
	_assert(am != null and int(am.call("get_loaded_count")) >= 22, "AudioManager loaded >= 22 wavs")

	var gm: Node = root.get_node("GameManager")
	_orig_settings = (gm.get("settings") as Dictionary).duplicate()
	_orig_lore = (gm.get("lore_collected_ids") as Array).duplicate()
	var res_list: Array = gm.get("RESOLUTIONS") as Array
	_assert(res_list.size() == 18 and "auto" in res_list, "17 laptop resolutions + auto (got %d)" % res_list.size())

	# ProceduralMaterials 128x128 cache & high_detail toggle
	var pm: Script = load("res://scripts/world/procedural_materials.gd") as Script
	var n1: Texture2D = pm.call("get_shared_detail_noise") as Texture2D
	var n2: Texture2D = pm.call("get_shared_normal_tex") as Texture2D
	_assert(n1 != null and n1.get_width() == 128 and n1.get_height() == 128, "shared detail_noise 128x128")
	_assert(n2 != null and n2.get_width() == 128 and n2.get_height() == 128, "shared normal_tex 128x128")


func _check_localization_parity() -> void:
	var lm: Node = root.get_node("LocalizationManager")
	_orig_locale = str(lm.get("current_locale"))
	var missing: Array = lm.call("get_missing_keys")
	var td: Script = load("res://scripts/localization/translations_data.gd") as Script
	var ru_cnt: int = (td.get_script_constant_map()["RU"] as Dictionary).size()
	var en_cnt: int = (td.get_script_constant_map()["EN"] as Dictionary).size()
	print("LOCALIZATION_KEYS RU=%d EN=%d missing=%d" % [ru_cnt, en_cnt, missing.size()])
	_assert(missing.is_empty(), "RU/EN 100%% key parity (missing=%s)" % str(missing))

	var ld: Script = load("res://scripts/lore/lore_database.gd") as Script
	var tm: Node = root.get_node("TaskManager")
	lm.call("set_language", "ru")
	var t_ru: String = str((tm.get("tasks") as Dictionary)["box_a14"]["label"])
	var l_ru: String = str((ld.call("get_entry", "log_01") as Dictionary)["title"])
	lm.call("set_language", "en")
	var t_en: String = str((tm.get("tasks") as Dictionary)["box_a14"]["label"])
	var l_en: String = str((ld.call("get_entry", "log_01") as Dictionary)["title"])
	_assert(t_ru != t_en and not t_en.is_empty(), "TaskManager live RU/EN switch")
	_assert(l_ru != l_en and not l_en.is_empty(), "LoreDatabase live RU/EN switch")
	for sl: int in [1, 2, 3]:
		var b: Dictionary = ld.call("get_shift_briefing", sl)
		_assert(not str(b["text"]).is_empty(), "EN shift briefing %d" % sl)
	for v: bool in [false, true]:
		for sl: int in [1, 2, 3]:
			var rep: Dictionary = ld.call("get_ending_report", v, sl, 3)
			_assert(not str(rep["title"]).is_empty(), "EN ending report v=%s s=%d" % [str(v), sl])
	var cfg: ConfigFile = ConfigFile.new()
	_assert(cfg.load("user://settings.cfg") == OK and str(cfg.get_value("settings", "language", "")) == "en", "language persisted to user://settings.cfg")
	lm.call("set_language", "ru")


func _check_main_menu_runtime() -> void:
	if _menu == null:
		return
	var lm: Node = root.get_node("LocalizationManager")
	var gm: Node = root.get_node("GameManager")
	var we: WorldEnvironment = _menu.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_assert(we != null and we.environment != null and we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "MainMenu AgX tonemapping")
	var mm_sh: int = 0
	for n: Node in _menu.find_children("*", "Light3D", true, false):
		if (n as Light3D).shadow_enabled:
			mm_sh += 1
	_assert(mm_sh == 0, "MainMenu 0 shadow lights")
	var start_btn: Button = _menu.get_node_or_null("UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/VBox/StartButton") as Button
	_assert(start_btn != null, "MainMenu StartButton")
	lm.call("set_language", "ru")
	var txt_ru: String = start_btn.text if start_btn != null else ""
	lm.call("set_language", "en")
	var txt_en: String = start_btn.text if start_btn != null else ""
	_assert(txt_ru != txt_en and txt_en == "START SHIFT", "MainMenu live RU->EN (%s -> %s)" % [txt_ru, txt_en])
	for q: int in [0, 1, 2]:
		gm.call("set_graphics_quality", q, true)
		gm.call("apply_graphics_settings", we, null, (_menu.get_node("CrtLayer/CrtRect") as ColorRect).material)
	lm.call("set_language", "ru")


func _check_game_runtime() -> void:
	if _game == null:
		return
	var gm: Node = root.get_node("GameManager")
	var tm: Node = root.get_node("TaskManager")
	var lm: Node = root.get_node("LocalizationManager")
	var wb: Node = _game.get_node_or_null("WarehouseBuilder")
	var we: WorldEnvironment = _game.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var lc: Node = _game.get_node_or_null("LightingController")
	var crt_mat: ShaderMaterial = (_game.get_node("CrtLayer/CrtRect") as ColorRect).material as ShaderMaterial
	var player: Node = _game.get_node_or_null("Player")
	var ent: Node = _game.get_node_or_null("Entity")
	var intro: Node = _game.get_node_or_null("IntroScareController")
	var pw: Node = _game.get_node_or_null("ShaderPrewarmer")

	_assert(we != null and we.environment != null and we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "Game AgX tonemapping")

	# Switch LOW -> HIGH -> MEDIUM cleanly
	var pm: Script = load("res://scripts/world/procedural_materials.gd") as Script
	var cf: ShaderMaterial = pm.call("get_material", "concrete_floor") as ShaderMaterial
	gm.call("set_graphics_quality", 0, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)
	_assert(not bool(cf.get_shader_parameter("high_detail")), "LOW disables world_wear_pbr high_detail")
	_assert(not we.environment.glow_enabled, "LOW disables glow")
	gm.call("set_graphics_quality", 2, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)
	_assert(bool(cf.get_shader_parameter("high_detail")), "HIGH enables high_detail")
	gm.call("set_graphics_quality", 1, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)
	_assert(bool(cf.get_shader_parameter("high_detail")), "MEDIUM enables high_detail")
	_assert(we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "MEDIUM preserves AgX")

	var tot: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni": 0, "omni_sh": 0, "spot": 0, "spot_sh": 0, "part_nodes": 0, "part_amt": 0}
	_count_scene(_game, tot)
	var wbo: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni": 0, "omni_sh": 0, "spot": 0, "spot_sh": 0, "part_nodes": 0, "part_amt": 0}
	_count_scene(wb, wbo)
	print("GAME_V21_TOTAL=", tot)
	print("WAREHOUSE_V21=", wbo)

	_assert(int(tot["omni_sh"]) == 0, "0 shadow OmniLight3D")
	_assert(int(tot["spot_sh"]) <= 1, "<= 1 shadow SpotLight3D on stock MEDIUM")
	_assert(int(wbo["mi"]) < 130, "WarehouseBuilder MI < 130 (got %d)" % int(wbo["mi"]))
	_assert(int(wbo["mmi"]) >= 6, "MultiMeshInstance3D >= 6 (got %d)" % int(wbo["mmi"]))
	_assert(int(wbo["occ"]) >= 10, "OccluderInstance3D >= 10 (got %d)" % int(wbo["occ"]))
	_assert(wb.get_node("FloorTiles").get_child_count() == 16, "16 floor tiles")
	_assert(wb.get_node("CeilingTiles").get_child_count() == 16, "16 ceiling tiles")
	_assert(pw != null and _has_global_class(pw, "ShaderPrewarmer"), "ShaderPrewarmer present")
	_assert(pw != null and pw.find_child("PrewarmRig", true, false) == null, "PrewarmRig cleaned up")
	_assert(intro != null and _has_global_class(intro, "IntroScareController"), "IntroScareController present")

	# LightProjectors & Flashlight AAA bounce
	var lp: Script = load("res://scripts/world/light_projectors.gd") as Script
	_assert((lp.call("get_flashlight_gobo") as Texture2D).get_width() == 256, "flashlight gobo 256x256")
	_assert((lp.call("get_fluorescent_tube_gobo") as Texture2D).get_width() == 256, "fluorescent gobo 256x256")
	_assert((lp.call("get_industrial_cage_gobo") as Texture2D).get_width() == 256, "cage gobo 256x256")
	var fl: SpotLight3D = player.get_node("FlashlightPivot/SpotLight3D") as SpotLight3D
	var fb: OmniLight3D = player.get_node_or_null("FloorBounceLight") as OmniLight3D
	_assert(fl.light_projector != null, "MainBeam has light_projector")
	_assert(fb != null and not fb.shadow_enabled, "FloorBounceLight shadow_enabled == false")
	_assert(not fl.shadow_contact_shadows_allow, "contact shadows OFF on MEDIUM")

	# NavMesh path from Security Post through SecurityShutter doorway to box_a14
	var nav: NavigationRegion3D = wb.find_child("NavigationRegion3D", true, false) as NavigationRegion3D
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav.get_navigation_map(), Vector3(4.0, 0.0, 4.0), Vector3(18.0, 0.0, 6.9), true)
	_assert(path.size() >= 2, "NavMesh path valid (size=%d)" % path.size())

	# Detailed UNIT-00 verification (9 pivots with non-empty ArrayMesh, biomech shader, 0 shadows, anims)
	var ent_sh: int = 0
	for n: Node in ent.find_children("*", "Light3D", true, false):
		if (n as Light3D).shadow_enabled:
			ent_sh += 1
	_assert(ent_sh == 0, "UNIT-00 0 shadow lights")
	var vis: Node = ent.get_node("Visuals")
	_assert(_has_shader_path(vis, "biomech_monster.gdshader"), "UNIT-00 uses biomech_monster.gdshader")
	for pn: String in ["TorsoPivot", "HeadPivot", "JawPivot", "LeftArmPivot", "RightArmPivot", "LeftForearmPivot", "RightForearmPivot", "LeftLegPivot", "RightLegPivot"]:
		var pv: Node = vis.find_child(pn, true, false)
		_assert(pv != null, "UNIT-00 pivot %s" % pn)
		var has_am: bool = false
		if pv != null:
			for ch: Node in pv.get_children():
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is ArrayMesh and ((ch as MeshInstance3D).mesh as ArrayMesh).get_surface_count() > 0:
					has_am = true
					break
		_assert(has_am, "UNIT-00 pivot %s has non-empty ArrayMesh" % pn)
	for st_name: String in ["INTRO_SCARE", "PATROL", "STALK", "INVESTIGATE", "CHECK_LOCKER", "ALERT", "SEARCH", "CHASE"]:
		vis.call("update_animation_state", 0.03, 3.0, st_name, 0.1)
	vis.call("trigger_eye_contact_react", Vector3(4.0, 1.6, 4.0))
	vis.call("play_capture_animation", 1)
	vis.call("play_capture_animation", 2)
	vis.call("play_capture_animation", 0)
	vis.call("play_scare_pose", false)

	# Jolt colliders & Entity AI
	var crate: RigidBody3D = wb.find_child("Crate_A14", true, false) as RigidBody3D
	_assert(crate != null and crate.continuous_cd and crate.contact_monitor, "CargoCrate Jolt flags")
	var nav_agent: NavigationAgent3D = ent.get_node("NavigationAgent3D") as NavigationAgent3D
	_assert(not nav_agent.debug_enabled, "EntityAI nav_agent.debug_enabled == false")
	var st_map: Dictionary = (ent.get_script() as Script).get_script_constant_map().get("State", {}) as Dictionary
	_assert(st_map.size() == 8, "EntityAI 8 states")

	var mem: Object = ent.get("memory") as Object
	mem.call("reset")
	mem.call("add_heat_at_pos", Vector3(20.0, 0.0, 10.0), 30.0)
	mem.call("decay", 2.0)
	_assert(float(mem.call("get_zone_heat", "sector_a")) < 30.0, "EntityMemory heat decays")
	var r1: Dictionary = mem.call("register_crate_throw", 1.0)
	var r2: Dictionary = mem.call("register_crate_throw", 5.0)
	var r3: Dictionary = mem.call("register_crate_throw", 9.0)
	_assert(float(r1["inspect_duration"]) == 4.0 and float(r2["inspect_duration"]) == 2.0 and float(r3["inspect_duration"]) == 1.0 and bool(r3["flank"]), "EntityMemory 3-throw anti-abuse")

	# Complete all 6 tasks -> ExitAirlock unlocks
	tm.call("reset_tasks")
	for tid: String in ["box_a14", "box_b07", "fuse_1", "fuse_2", "vent_1", "vent_2"]:
		tm.call("complete_task", tid)
	var airlock: Node = wb.find_child("ExitAirlock", true, false)
	_assert(bool(airlock.call("can_interact", player)), "ExitAirlock unlocked after 6/6 tasks")
	tm.call("reset_tasks")

	# Collect all 6 lore terminals
	(gm.get("lore_collected_ids") as Array).clear()
	var terms: Array[Node] = get_nodes_in_group("lore_terminal")
	_assert(terms.size() == 6, "6 LoreTerminals present")
	for lid: String in ["log_01", "log_02", "log_03", "log_04", "log_05", "log_06"]:
		_assert(bool(gm.call("collect_lore", lid)), "collect %s" % lid)
	_assert(int(gm.call("get_collected_lore_count")) == 6, "all 6 logs collected")

	# Difficulty presets x shift 1 & 3
	for pid: int in range(4):
		gm.set("current_difficulty", pid)
		gm.set("shift_level", 1)
		var m1: Dictionary = gm.call("get_effective_modifiers")
		gm.set("shift_level", 3)
		var m3: Dictionary = gm.call("get_effective_modifiers")
		_assert(float(m3["chase_speed"]) >= float(m1["chase_speed"]) and float(m3["chase_speed"]) <= 6.701, "preset %d chase clamp" % pid)

	# Assist rule
	(gm.get("settings") as Dictionary)["assist_enabled"] = false
	gm.set("shift_level", 1)
	_assert(bool(gm.call("is_assist_active")), "assist ON shift 1")
	gm.set("shift_level", 2)
	_assert(not bool(gm.call("is_assist_active")), "assist toggleable shift 2")


func _restore_defaults() -> void:
	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	if gm != null:
		gm.set("settings", _orig_settings)
		(gm.get("settings") as Dictionary)["graphics_quality"] = 1
		(gm.get("settings") as Dictionary)["fps_limit"] = 60
		gm.set("lore_collected_ids", _orig_lore)
		gm.set("current_difficulty", 1)
		gm.set("shift_level", 1)
		gm.call("save_settings")
		gm.call("set_state", 0)
	if lm != null:
		lm.call("set_language", _orig_locale)
