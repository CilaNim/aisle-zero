extends SceneTree

var _frames: int = 0
var _stage: int = 0
var _fail: int = 0
var _menu: Node = null
var _game: Node = null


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


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false

	if _stage == 0:
		_check_config_and_assets()
		_check_shaders()
		var ms: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
		_assert(ms != null, "load res://scenes/main_menu.tscn")
		if ms != null:
			_menu = ms.instantiate()
			root.add_child(_menu)
		_stage = 1
		return false

	if _stage == 1:
		_check_main_menu()
		if _menu != null:
			_menu.queue_free()
			_menu = null
		var gs: PackedScene = load("res://scenes/game.tscn") as PackedScene
		_assert(gs != null, "load res://scenes/game.tscn")
		if gs != null:
			_game = gs.instantiate()
			root.add_child(_game)
		_stage = 2
		return false

	if _stage == 2:
		# Wait 3 physics frames for NavigationServer3D map sync
		_stage = 3
		return false

	if _stage == 3:
		_stage = 4
		return false

	if _stage == 4:
		_check_game_scene()
		_check_presets_and_assist()
		var gm: Node = root.get_node_or_null("GameManager")
		if gm != null:
			gm.set("current_difficulty", 1)
			gm.set("shift_level", 1)
			gm.call("set_state", 0)
		if _game != null:
			_game.queue_free()
			_game = null
		if _fail == 0:
			print("VERIFY_V1_3 PASS (failures=0)")
			quit(0)
		else:
			printerr("VERIFY_V1_3 FAIL (failures=%d)" % _fail)
			quit(1)
		return true

	return true


func _check_config_and_assets() -> void:
	var vw: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	var sm: String = str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	var sa: String = str(ProjectSettings.get_setting("display/window/stretch/aspect", ""))
	var hidpi: bool = bool(ProjectSettings.get_setting("display/window/dpi/allow_hidpi", false))
	_assert(vw == 1920 and vh == 1080, "viewport 1920x1080 (got %dx%d)" % [vw, vh])
	_assert(sm == "canvas_items" and sa == "expand" and hidpi, "stretch/hidpi config")

	var gm: Node = root.get_node_or_null("GameManager")
	_assert(gm != null, "GameManager autoload present")
	if gm != null:
		var clamped: Vector2i = gm.call("clamp_window_size_to_usable", Vector2i(1920, 1080), Vector2i(1366, 768))
		_assert(clamped.x <= 1326 and clamped.y <= 708, "window clamp into 1366x768 (got %s)" % str(clamped))

	var am: Node = root.get_node_or_null("AudioManager")
	_assert(am != null, "AudioManager autoload present")
	if am != null:
		var loaded: int = int(am.call("get_loaded_count"))
		_assert(loaded == 24, "AudioManager loaded 24 wavs (got %d)" % loaded)

	var tm: Node = root.get_node_or_null("TaskManager")
	_assert(tm != null and int(tm.call("get_total_count")) == 6, "TaskManager 6 tasks")

	for rel: String in [
		"res://assets/branding/aisle_zero_icon.png",
		"res://assets/branding/aisle_zero.ico",
		"res://assets/branding/aisle_zero_logo.png",
	]:
		_assert(FileAccess.file_exists(ProjectSettings.globalize_path(rel)), "branding exists: %s" % rel)


func _check_shaders() -> void:
	var guide_txt: String = FileAccess.get_file_as_string("res://shaders/guide_line.gdshader")
	_assert(not guide_txt.is_empty(), "guide_line.gdshader readable")
	_assert(not guide_txt.contains("blend_add"), "guide_line.gdshader has no blend_add")
	_assert(guide_txt.contains("blend_mix"), "guide_line.gdshader uses blend_mix")

	var crt_txt: String = FileAccess.get_file_as_string("res://shaders/aisle_zero_crt.gdshader")
	_assert(crt_txt.contains("dread_aberration"), "CRT shader has dread_aberration")
	_assert(crt_txt.contains("signal_lost_amount"), "CRT shader has signal_lost_amount")


func _check_main_menu() -> void:
	if _menu == null:
		return
	_assert(_menu.get_node_or_null("CctvOverlay/OverlayRoot/CctvTopRight/RecRow/RecLabel") != null, "CCTV RecLabel")
	_assert(_menu.get_node_or_null("CctvOverlay/OverlayRoot/CctvTopRight/ClockLabel") != null, "CCTV ClockLabel")
	_assert(_menu.get_node_or_null("CctvOverlay/OverlayRoot/CctvTopRight/SignalLabel") != null, "CCTV SignalLabel")
	_assert(_menu.get_node_or_null("CctvOverlay/OverlayRoot/StatusBottomRight") != null, "CCTV StatusBottomRight")
	_assert(_menu.get_node_or_null("BgWorld/ApparitionUnit00") != null, "ApparitionUnit00")

	var card: Label = _menu.get_node_or_null("UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/VBox/DiffCard/CardMargin/DiffCardLabel") as Label
	_assert(card != null and not card.text.is_empty(), "MainMenu DiffCardLabel populated")

	var tabs: TabContainer = _menu.get_node_or_null("UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs") as TabContainer
	_assert(tabs != null and tabs.get_tab_count() == 2, "MainMenu settings 2 tabs")
	if tabs != null and tabs.get_tab_count() == 2:
		_assert(tabs.get_tab_title(0) == "ЭКРАН" and tabs.get_tab_title(1) == "ИГРА И ЗВУК", "MainMenu tab titles")

	_assert(_menu.get_node_or_null("UI/Root/SafeMargin/Layout/RightArea/BriefingPanel") != null, "MainMenu BriefingPanel")


func _check_game_scene() -> void:
	if _game == null:
		return
	var player: Node = _game.get_node_or_null("Player")
	var ent: Node = _game.get_node_or_null("Entity")
	var intro: Node = _game.get_node_or_null("IntroScareController")
	var wb: Node = _game.get_node_or_null("WarehouseBuilder")
	_assert(_has_global_class(player, "PlayerController"), "PlayerController script")
	_assert(_has_global_class(ent, "EntityAI"), "EntityAI script")
	_assert(_has_global_class(intro, "IntroScareController"), "IntroScareController script")

	# SecurityShutter must NOT be inside NavigationRegion3D
	var nav_reg: Node = wb.find_child("NavigationRegion3D", true, false) if wb != null else null
	var shutter: Node = wb.find_child("SecurityShutter", true, false) if wb != null else null
	_assert(shutter != null, "SecurityShutter exists")
	_assert(nav_reg != null and shutter != null and not nav_reg.is_ancestor_of(shutter), "SecurityShutter outside NavigationRegion3D")

	# NavMesh path check across warehouse
	if nav_reg != null and nav_reg is NavigationRegion3D:
		var map_rid: RID = (nav_reg as NavigationRegion3D).get_navigation_map()
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, Vector3(4.0, 0.0, 4.0), Vector3(42.0, 0.0, 42.0), true)
		_assert(path.size() >= 2, "NavMesh path non-empty (size=%d)" % path.size())

	# UNIT-00 rig pivots + EyeSpotLight + Aura
	var vis: Node = ent.get_node_or_null("Visuals") if ent != null else null
	for pname: String in [
		"TorsoPivot", "HeadPivot", "JawPivot",
		"LeftArmPivot", "RightArmPivot",
		"LeftForearmPivot", "RightForearmPivot",
		"LeftLegPivot", "RightLegPivot",
		"LeftHandPivot", "RightHandPivot",
		"EyeSpotLight", "EntityAuraParticles",
	]:
		_assert(vis != null and vis.find_child(pname, true, false) != null, "UNIT-00 has %s" % pname)

	# All GPUParticles3D must have albedo_texture + distance_fade
	var p_count: int = _audit_particles(_game)
	_assert(p_count >= 2, "found %d GPUParticles3D" % p_count)

	# EntityAI 8 states & debug_enabled == false
	if ent != null:
		var nav_agent: NavigationAgent3D = ent.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
		_assert(nav_agent != null and not nav_agent.debug_enabled, "EntityAI nav_agent.debug_enabled == false")
		var ent_scr: Script = ent.get_script() as Script
		var st_map: Dictionary = ent_scr.get_script_constant_map().get("State", {}) as Dictionary
		_assert(st_map.size() == 8, "EntityAI has 8 states (got %d)" % st_map.size())

		var mem: Object = ent.get("memory") as Object
		_assert(mem != null, "EntityAI.memory exists")
		if mem != null:
			mem.call("reset")
			mem.call("add_heat_at_pos", Vector3(20.0, 0.0, 10.0), 30.0)
			mem.call("decay", 2.0)
			var heat: float = float(mem.call("get_zone_heat", "sector_a"))
			_assert(heat > 20.0 and heat < 30.0, "EntityMemory heat decay works (%.2f)" % heat)
			var r1: Dictionary = mem.call("register_crate_throw", 1.0)
			var r2: Dictionary = mem.call("register_crate_throw", 5.0)
			var r3: Dictionary = mem.call("register_crate_throw", 9.0)
			_assert(float(r1["inspect_duration"]) == 4.0 and float(r2["inspect_duration"]) == 2.0 and float(r3["inspect_duration"]) == 1.0 and bool(r3["flank"]), "EntityMemory 3-throw anti-abuse")

	# Fair HidingLocker check
	var lockers: Array[Node] = get_nodes_in_group("locker")
	_assert(lockers.size() >= 1, "at least 1 HidingLocker in group")
	if not lockers.is_empty() and player != null:
		var lk: Node = lockers[0]
		lk.call("interact", player)
		player.set("flashlight_on", false)
		_assert(not bool(lk.call("is_player_compromised")), "locker safe when unseen + light off")
		player.set("flashlight_on", true)
		_assert(bool(lk.call("is_player_compromised")), "locker compromised when flashlight on")
		player.set("flashlight_on", false)
		lk.call("force_open_by_entity")
		_assert(not bool(lk.get("is_occupied")), "force_open_by_entity clears occupied")

	# CRT shader uniforms exist on game material
	var crt: ColorRect = _game.get_node_or_null("CrtLayer/CrtRect") as ColorRect
	var sm: ShaderMaterial = crt.material as ShaderMaterial if crt != null else null
	_assert(sm != null, "game CRT ShaderMaterial exists")
	if sm != null:
		_assert(sm.get_shader_parameter("dread_aberration") != null, "game CRT dread_aberration bound")
		_assert(sm.get_shader_parameter("signal_lost_amount") != null, "game CRT signal_lost_amount bound")


func _audit_particles(node: Node) -> int:
	var count: int = 0
	if node is GPUParticles3D:
		count += 1
		var gp: GPUParticles3D = node as GPUParticles3D
		var qm: QuadMesh = gp.draw_pass_1 as QuadMesh
		var sm: StandardMaterial3D = qm.material as StandardMaterial3D if qm != null else null
		_assert(sm != null and sm.albedo_texture != null, "GPUParticles3D %s has albedo_texture" % gp.name)
		_assert(sm != null and sm.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA, "GPUParticles3D %s has distance_fade" % gp.name)
	for child: Node in node.get_children():
		count += _audit_particles(child)
	return count


func _check_presets_and_assist() -> void:
	var gm: Node = root.get_node_or_null("GameManager")
	if gm == null:
		return
	var prev_chase: float = 0.0
	for pid: int in range(4):
		gm.set("current_difficulty", pid)
		gm.set("shift_level", 1)
		var m1: Dictionary = gm.call("get_effective_modifiers")
		gm.set("shift_level", 3)
		var m3: Dictionary = gm.call("get_effective_modifiers")
		var c1: float = float(m1["chase_speed"])
		var c3: float = float(m3["chase_speed"])
		_assert(c1 >= prev_chase and c1 <= 6.701, "preset %d S1 chase=%.2f" % [pid, c1])
		_assert(c3 >= c1 and c3 <= 6.701, "preset %d S3 chase=%.2f >= S1=%.2f" % [pid, c3, c1])
		_assert(float(m3["patrol_speed"]) > float(m1["patrol_speed"]), "preset %d patrol grows S1->S3" % pid)
		_assert(float(m3["max_battery"]) < float(m1["max_battery"]), "preset %d max_battery drops S1->S3" % pid)
		prev_chase = c1

	# Shift 1/2 assist rule
	var orig_assist: bool = bool((gm.get("settings") as Dictionary).get("assist_enabled", false))
	(gm.get("settings") as Dictionary)["assist_enabled"] = false
	gm.set("shift_level", 1)
	_assert(bool(gm.call("is_assist_active")), "assist locked ON for shift 1")
	gm.set("shift_level", 2)
	_assert(not bool(gm.call("is_assist_active")), "assist respects setting for shift 2")
	(gm.get("settings") as Dictionary)["assist_enabled"] = orig_assist
