extends SceneTree

var _frames: int = 0
var _stage: int = 0
var _fail: int = 0
var _game: Node = null
var _orig_settings: Dictionary = {}
var _orig_lore: Array = []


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
		_assert(sm != null and sm.albedo_texture != null, "GPUParticles3D %s has albedo_texture" % gp.name)
		_assert(sm != null and sm.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA, "GPUParticles3D %s has distance_fade" % gp.name)
	for c: Node in n.get_children():
		_count_scene(c, out)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false

	if _stage == 0:
		_check_project_and_autoloads()
		_check_lore_database()
		var gs: PackedScene = load("res://scenes/game.tscn") as PackedScene
		_assert(gs != null, "load res://scenes/game.tscn")
		if gs != null:
			_game = gs.instantiate()
			root.add_child(_game)
		_stage = 1
		return false

	if _stage < 4:
		_stage += 1
		return false

	_check_game_perf_and_lore()
	_restore_defaults()

	if _game != null:
		_game.queue_free()
		_game = null

	if _fail == 0:
		print("VERIFY_V1_4 PASS (failures=0)")
		quit(0)
	else:
		printerr("VERIFY_V1_4 FAIL (failures=%d)" % _fail)
		quit(1)
	return true


func _check_project_and_autoloads() -> void:
	var occ_on: bool = bool(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling", false))
	var atlas: int = int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size", 0))
	var msaa: int = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1))
	_assert(occ_on, "project.godot use_occlusion_culling == true")
	_assert(atlas > 0 and atlas <= 2048, "project.godot atlas_size <= 2048 (got %d)" % atlas)
	_assert(msaa == 0, "project.godot msaa_3d == 0 (got %d)" % msaa)

	var vw: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	_assert(vw == 1920 and vh == 1080, "viewport 1920x1080")

	var crt_txt: String = FileAccess.get_file_as_string("res://shaders/aisle_zero_crt.gdshader")
	_assert(crt_txt.contains("dread_aberration < 0.01 && signal_lost_amount < 0.01"), "CRT shader 1-tap calm path")
	_assert(crt_txt.contains("fast_mode"), "CRT shader fast_mode uniform")

	var am: Node = root.get_node_or_null("AudioManager")
	_assert(am != null and int(am.call("get_loaded_count")) >= 22, "AudioManager loaded >= 22 wavs")

	var tm: Node = root.get_node_or_null("TaskManager")
	_assert(tm != null and int(tm.call("get_total_count")) == 6, "TaskManager 6 tasks")

	var gm: Node = root.get_node_or_null("GameManager")
	_assert(gm != null, "GameManager autoload")
	if gm != null:
		_orig_settings = (gm.get("settings") as Dictionary).duplicate()
		_orig_lore = (gm.get("lore_collected_ids") as Array).duplicate()
		# Assist rule check
		(gm.get("settings") as Dictionary)["assist_enabled"] = false
		gm.set("shift_level", 1)
		_assert(bool(gm.call("is_assist_active")), "assist locked ON on shift 1")
		gm.set("shift_level", 2)
		_assert(not bool(gm.call("is_assist_active")), "assist toggleable on shift 2")
		gm.set("shift_level", 1)


func _check_lore_database() -> void:
	var lore_scr: Script = load("res://scripts/lore/lore_database.gd") as Script
	_assert(lore_scr != null, "load lore_database.gd")
	if lore_scr == null:
		return
	var entries: Array = lore_scr.call("get_all_entries")
	_assert(entries.size() == 6, "LoreDatabase has 6 entries (got %d)" % entries.size())
	var seen: Dictionary = {}
	for e: Dictionary in entries:
		var lid: String = str(e["id"])
		_assert(not seen.has(lid) and not str(e["body"]).is_empty(), "unique non-empty lore %s" % lid)
		seen[lid] = true
	for sl: int in [1, 2, 3]:
		var br: Dictionary = lore_scr.call("get_shift_briefing", sl)
		_assert(not str(br.get("code", "")).is_empty() and not str(br.get("text", "")).is_empty(), "shift briefing %d" % sl)
	var def_rep: Dictionary = lore_scr.call("get_ending_report", false, 1, 2)
	var v1: Dictionary = lore_scr.call("get_ending_report", true, 1, 2)
	var v2: Dictionary = lore_scr.call("get_ending_report", true, 2, 4)
	var v3: Dictionary = lore_scr.call("get_ending_report", true, 3, 6)
	_assert(str(def_rep["title"]).contains("DEADSTOCK"), "defeat report DEADSTOCK")
	_assert(str(v1["title"]).contains("01"), "victory shift 1 report")
	_assert(str(v2["title"]).contains("02"), "victory shift 2 report")
	_assert(bool(v3["is_true_ending"]), "victory shift 3+ is_true_ending")


func _check_game_perf_and_lore() -> void:
	if _game == null:
		return
	var gm: Node = root.get_node("GameManager")
	var wb: Node = _game.get_node_or_null("WarehouseBuilder")
	var we: WorldEnvironment = _game.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var lc: Node = _game.get_node_or_null("LightingController")
	var crt: ColorRect = _game.get_node_or_null("CrtLayer/CrtRect") as ColorRect
	var crt_mat: ShaderMaterial = crt.material as ShaderMaterial if crt != null else null
	var ent: Node = _game.get_node_or_null("Entity")
	var intro: Node = _game.get_node_or_null("IntroScareController")
	var lore_ui: Control = _game.get_node_or_null("UILayer/LoreReaderUI") as Control

	_assert(wb != null and we != null and lc != null and crt_mat != null, "core game nodes exist")
	_assert(_has_global_class(intro, "IntroScareController"), "IntroScareController present")
	_assert(lore_ui != null, "LoreReaderUI present")

	# Stock MEDIUM preset check
	gm.call("set_graphics_quality", 1, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)
	var total: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni": 0, "omni_sh": 0, "spot": 0, "spot_sh": 0, "part_nodes": 0, "part_amt": 0}
	_count_scene(_game, total)
	var wbo: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni": 0, "omni_sh": 0, "spot": 0, "spot_sh": 0, "part_nodes": 0, "part_amt": 0}
	_count_scene(wb, wbo)
	print("GAME_TOTAL_AFTER=", total)
	print("WAREHOUSE_AFTER=", wbo)

	_assert(int(total["omni_sh"]) == 0, "0 shadow OmniLight3D (got %d)" % int(total["omni_sh"]))
	_assert(int(total["spot_sh"]) <= 1, "<=1 shadow SpotLight3D on MEDIUM (got %d)" % int(total["spot_sh"]))
	_assert(int(wbo["mi"]) < 120, "WarehouseBuilder MI < 120 (got %d)" % int(wbo["mi"]))
	_assert(int(wbo["mmi"]) >= 2, "MultiMeshInstance3D >= 2 (got %d)" % int(wbo["mmi"]))
	_assert(int(wbo["occ"]) >= 8, "OccluderInstance3D >= 8 (got %d)" % int(wbo["occ"]))
	_assert(not we.environment.volumetric_fog_enabled, "MEDIUM volumetric_fog_enabled == false")
	_assert(not we.environment.ssao_enabled, "MEDIUM ssao_enabled == false")
	_assert(we.environment.fog_enabled, "MEDIUM fog_enabled == true")

	# Runtime switching LOW -> HIGH -> MEDIUM
	gm.call("set_graphics_quality", 0, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)
	_assert(bool(crt_mat.get_shader_parameter("fast_mode")), "LOW enables CRT fast_mode")
	gm.call("set_graphics_quality", 2, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)
	_assert(we.environment.volumetric_fog_enabled and we.environment.ssao_enabled, "HIGH enables vol fog & SSAO")
	gm.call("set_graphics_quality", 1, true)
	gm.call("apply_graphics_settings", we, lc, crt_mat)

	# NavMesh path valid
	var nav_reg: NavigationRegion3D = wb.find_child("NavigationRegion3D", true, false) as NavigationRegion3D
	_assert(nav_reg != null, "NavigationRegion3D exists")
	if nav_reg != null:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_reg.get_navigation_map(), Vector3(4.0, 0.0, 4.0), Vector3(42.0, 0.0, 42.0), true)
		_assert(path.size() >= 2, "NavMesh path valid (size=%d)" % path.size())

	# 6 LoreTerminals on Layer 4 + dedup collect_lore
	var terms: Array[Node] = get_nodes_in_group("lore_terminal")
	_assert(terms.size() == 6, "6 LoreTerminals in scene (got %d)" % terms.size())
	for t: Node in terms:
		var a: Area3D = t.get_node_or_null("InteractArea") as Area3D
		_assert(a != null and a.collision_layer == 8, "%s InteractArea layer == 8" % t.name)

	(gm.get("lore_collected_ids") as Array).clear()
	_assert(bool(gm.call("collect_lore", "log_01")), "collect_lore new log_01")
	_assert(not bool(gm.call("collect_lore", "log_01")), "collect_lore rejects duplicate log_01")
	_assert(int(gm.call("get_collected_lore_count")) == 1, "lore count == 1")

	# v1.3 EntityAI & UNIT-00 pivots regression check
	_assert(_has_global_class(ent, "EntityAI"), "EntityAI script")
	if ent != null:
		var es: Script = ent.get_script() as Script
		var st_map: Dictionary = es.get_script_constant_map().get("State", {}) as Dictionary
		_assert(st_map.size() == 8, "EntityAI 8 FSM states")
		var vis: Node = ent.get_node_or_null("Visuals")
		for pn: String in ["TorsoPivot", "HeadPivot", "JawPivot", "LeftArmPivot", "RightArmPivot", "LeftForearmPivot", "RightForearmPivot", "LeftLegPivot", "RightLegPivot"]:
			_assert(vis != null and vis.find_child(pn, true, false) != null, "UNIT-00 pivot %s" % pn)


func _restore_defaults() -> void:
	var gm: Node = root.get_node_or_null("GameManager")
	if gm == null:
		return
	gm.set("settings", _orig_settings)
	(gm.get("settings") as Dictionary)["graphics_quality"] = 1
	(gm.get("settings") as Dictionary)["fps_limit"] = 60
	gm.set("lore_collected_ids", _orig_lore)
	gm.set("current_difficulty", 1)
	gm.set("shift_level", 1)
	gm.call("save_settings")
	gm.call("set_state", 0)
