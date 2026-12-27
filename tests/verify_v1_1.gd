extends SceneTree

var _failures: int = 0
var _frames: int = 0
var _main_menu: Node = null
var _game: Node = null

const REQUIRED_AUTOLOADS: Array[String] = [
	"NoiseBus",
	"AudioManager",
	"TaskManager",
	"GameManager",
]

const REQUIRED_SOUNDS: Array[String] = [
	"ambient_hum",
	"footstep_1",
	"footstep_2",
	"footstep_3",
	"flashlight_click",
	"crank_charge",
	"scanner_beep",
	"fuse_spark",
	"breaker_switch",
	"vent_hiss",
	"crate_drop",
	"locker_door",
	"entity_step",
	"entity_sonar",
	"entity_alert",
	"jumpscare",
	"heartbeat",
	"airlock_unlock",
]

const REQUIRED_TASKS: Array[String] = [
	"box_a14",
	"box_b07",
	"fuse_1",
	"fuse_2",
	"vent_1",
	"vent_2",
]

const REQUIRED_ACTIONS: Array[String] = [
	"move_forward",
	"move_backward",
	"move_left",
	"move_right",
	"sprint",
	"crouch_hold",
	"crouch_toggle",
	"interact",
	"flashlight_toggle",
	"flashlight_crank",
	"drop_gentle",
	"throw_item",
	"scan_action",
	"toggle_clipboard",
	"pause_game",
]


func _check(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		print("[FAIL] ", label)


func _has_global_class(node: Node, expected_class: String) -> bool:
	if node == null:
		return false
	var scr: Script = node.get_script() as Script
	if scr == null:
		return false
	return String(scr.get_global_name()) == expected_class


func _physics_process(_delta: float) -> bool:
	_frames += 1

	if _frames == 1:
		_run_branding_and_mvp_checks()
		var mm_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
		_check(mm_scene != null, "Load res://scenes/main_menu.tscn")
		if mm_scene != null:
			_main_menu = mm_scene.instantiate()
			_check(_main_menu != null, "Instantiate main_menu.tscn")
			if _main_menu != null:
				root.add_child(_main_menu)
		return false

	if _frames == 3:
		if _main_menu != null:
			var logo: TextureRect = _main_menu.get_node_or_null("UI/MainPanel/Margin/VBox/LogoRect") as TextureRect
			_check(logo != null and logo.texture != null, "MainMenu LogoRect texture loaded")
			_main_menu.queue_free()
			_main_menu = null
		var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
		_check(game_scene != null, "Load res://scenes/game.tscn")
		if game_scene != null:
			_game = game_scene.instantiate()
			_check(_game != null, "Instantiate game.tscn")
			if _game != null:
				root.add_child(_game)
		return false

	if _frames == 7:
		_run_v1_1_game_checks()
		if _game != null:
			_game.queue_free()
			_game = null
		print("========================================")
		print("VERIFY_V1_1 RESULT: ", "PASS" if _failures == 0 else "FAIL", " (failures=", _failures, ")")
		print("========================================")
		quit(0 if _failures == 0 else 1)
		return true

	return false


func _run_branding_and_mvp_checks() -> void:
	# 1. Branding files
	for info: Dictionary in [
		{"path": "res://assets/branding/aisle_zero_icon.png", "min_bytes": 1000},
		{"path": "res://assets/branding/aisle_zero.ico", "min_bytes": 5120},
		{"path": "res://assets/branding/aisle_zero_logo.png", "min_bytes": 1000},
	]:
		var rp: String = str(info["path"])
		var abs_p: String = ProjectSettings.globalize_path(rp)
		var exists: bool = FileAccess.file_exists(abs_p)
		var sz: int = 0
		if exists:
			var f: FileAccess = FileAccess.open(abs_p, FileAccess.READ)
			if f != null:
				sz = int(f.get_length())
				f.close()
		_check(exists and sz >= int(info["min_bytes"]), "Branding asset %s (%d bytes)" % [rp, sz])

	var lnk_abs: String = ProjectSettings.globalize_path("res://AISLE ZERO.lnk")
	_check(FileAccess.file_exists(lnk_abs), "Windows shortcut AISLE ZERO.lnk exists")

	_check(str(ProjectSettings.get_setting("application/config/icon", "")) == "res://assets/branding/aisle_zero_icon.png", "project.godot config/icon matches")
	_check(str(ProjectSettings.get_setting("application/config/windows_native_icon", "")) == "res://assets/branding/aisle_zero.ico", "project.godot config/windows_native_icon matches")

	# 2. MVP Autoloads, InputMap, Audio, Tasks
	for nm: String in REQUIRED_AUTOLOADS:
		_check(root.get_node_or_null(nm) != null, "Autoload exists: " + nm)
	for act: String in REQUIRED_ACTIONS:
		_check(InputMap.has_action(act), "InputMap action exists: " + act)

	var am: Node = root.get_node_or_null("AudioManager")
	if am != null:
		var loaded_cnt: int = int(am.call("get_loaded_count"))
		_check(loaded_cnt == REQUIRED_SOUNDS.size(), "AudioManager loaded %d/%d WAVs" % [loaded_cnt, REQUIRED_SOUNDS.size()])

	var tm: Node = root.get_node_or_null("TaskManager")
	if tm != null:
		_check(int(tm.call("get_total_count")) == 6, "TaskManager has 6 tasks")
		var tdict: Dictionary = tm.get("tasks") as Dictionary
		for tid: String in REQUIRED_TASKS:
			_check(tdict.has(tid), "Task ID registered: " + tid)


func _run_v1_1_game_checks() -> void:
	if _game == null:
		_check(false, "Game scene available")
		return

	# WorldEnvironment ACES tonemap
	var we: WorldEnvironment = _game.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_check(we != null and we.environment != null, "WorldEnvironment present")
	if we != null and we.environment != null:
		_check(we.environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "WorldEnvironment tonemap is ACES")
		_check(we.environment.volumetric_fog_enabled, "WorldEnvironment volumetric_fog_enabled")
		_check(we.environment.ssao_enabled, "WorldEnvironment ssao_enabled")

	# LightingController
	var lc: Node = _game.get_node_or_null("LightingController")
	_check(_has_global_class(lc, "LightingController"), "LightingController present")

	# Warehouse + NavMesh + 8 detailed objects & pivots
	var wb: Node = _game.get_node_or_null("WarehouseBuilder")
	_check(_has_global_class(wb, "WarehouseBuilder"), "WarehouseBuilder present")
	if wb != null:
		var nav: NavigationRegion3D = wb.get("nav_region") as NavigationRegion3D
		var polys: int = nav.navigation_mesh.get_polygon_count() if (nav != null and nav.navigation_mesh != null) else 0
		_check(polys > 0, "NavigationMesh baked non-empty (polys=%d)" % polys)
		_check(wb.get_node_or_null("Rack_A_0_Visual") != null, "Detailed IndustrialRack present")
		_check(_has_global_class(wb.get_node_or_null("Crate_A14"), "CargoCrate"), "Detailed CargoCrate [A-14] present")
		_check(_has_global_class(wb.get_node_or_null("Crate_B07"), "CargoCrate"), "Detailed CargoCrate [B-07] present")
		_check(_has_global_class(wb.get_node_or_null("ScanningDesk"), "ScanningDesk"), "Detailed ScanningDesk present")
		_check(_has_global_class(wb.get_node_or_null("FuseBox_1"), "FuseBox"), "Detailed FuseBox #1 present")
		_check(_has_global_class(wb.get_node_or_null("FuseBox_2"), "FuseBox"), "Detailed FuseBox #2 present")
		var v1: Node = wb.get_node_or_null("CoolingValve_1")
		var v2: Node = wb.get_node_or_null("CoolingValve_2")
		_check(_has_global_class(v1, "CoolingValve") and v1.find_child("WheelPivot", true, false) != null, "CoolingValve #1 + WheelPivot valid")
		_check(_has_global_class(v2, "CoolingValve") and v2.find_child("WheelPivot", true, false) != null, "CoolingValve #2 + WheelPivot valid")
		_check(_has_global_class(wb.get_node_or_null("Locker_1"), "HidingLocker"), "Detailed HidingLocker present")
		_check(_has_global_class(wb.get_node_or_null("ChargingDock"), "ChargingDock"), "Detailed ChargingDock present")
		_check(_has_global_class(wb.get_node_or_null("ExitAirlock"), "ExitAirlock"), "ExitAirlock present")

	# Entity UNIT-00 pivots
	var entity: Node = _game.get_node_or_null("Entity")
	_check(_has_global_class(entity, "EntityAI"), "EntityAI instantiated")
	var visuals: Node = entity.get_node_or_null("Visuals") if entity != null else null
	for pv: String in ["BodyPivot", "HeadPivot", "LeftArmPivot", "RightArmPivot", "LeftLegPivot", "RightLegPivot", "EyeMesh", "EyeLight"]:
		_check(visuals != null and visuals.find_child(pv, true, false) != null, "UNIT-00 rig pivot: " + pv)

	# Player dual-layer flashlight + DustParticles
	var player: Node = _game.get_node_or_null("Player")
	_check(_has_global_class(player, "PlayerController"), "PlayerController instantiated")
	if player != null:
		var spot: SpotLight3D = player.get_node_or_null("FlashlightPivot/SpotLight3D") as SpotLight3D
		var spill: SpotLight3D = player.get_node_or_null("FlashlightPivot/SpillLight3D") as SpotLight3D
		var dust: Node = player.get_node_or_null("DustParticles")
		_check(spot != null and spill != null, "Player dual-layer flashlight (Spot + Spill) present")
		_check(spot != null and is_equal_approx(spot.shadow_bias, 0.035), "Flashlight shadow_bias == 0.035")
		_check(dust != null, "Player local DustParticles present")

	# GuidanceSystem & shift-level assist rules
	var gs: Node = _game.get_node_or_null("GuidanceSystem")
	_check(_has_global_class(gs, "GuidanceSystem"), "GuidanceSystem present")
	var gm: Node = root.get_node_or_null("GameManager")
	if gm != null and gs != null and wb != null:
		var orig_level: int = int(gm.get("shift_level"))
		var orig_settings: Dictionary = (gm.get("settings") as Dictionary).duplicate()
		var orig_done: bool = bool(gm.get("first_shift_completed"))

		gm.set("shift_level", 1)
		var sd: Dictionary = gm.get("settings") as Dictionary
		sd["assist_enabled"] = false
		_check(bool(gm.call("is_assist_active")) == true, "Shift 1: is_assist_active() == true even when assist_enabled == false")

		gm.set("shift_level", 2)
		_check(bool(gm.call("is_assist_active")) == false, "Shift 2: is_assist_active() == false by default")
		gm.call("set_assist_enabled", true)
		_check(bool(gm.call("is_assist_active")) == true, "Shift 2: is_assist_active() == true after set_assist_enabled(true)")

		# Restore
		gm.set("shift_level", orig_level)
		gm.set("settings", orig_settings)
		gm.set("first_shift_completed", orig_done)
		gm.call("save_settings")

		var crate_a14: Node3D = wb.get_node_or_null("Crate_A14") as Node3D
		if crate_a14 != null:
			var path: PackedVector3Array = gs.call("compute_path_to", crate_a14.global_position) as PackedVector3Array
			_check(path.size() >= 2, "GuidanceSystem NavServer path to box_a14 non-empty (pts=%d)" % path.size())

	# HUD & signal wiring
	var hud: Node = _game.get_node_or_null("UILayer/HUD")
	_check(hud != null and hud.get_node_or_null("HintPanel/Margin/HintLabel") != null, "HUD HintPanel present")
	if gs != null and hud != null:
		_check(gs.is_connected("hint_updated", Callable(hud, "set_guidance_hint")), "Signal: hint_updated -> HUD")
		_check(gs.is_connected("assist_visibility_changed", Callable(hud, "set_assist_visible")), "Signal: assist_visibility_changed -> HUD")
