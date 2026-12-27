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


func _process(_delta: float) -> bool:
	_frames += 1

	if _frames == 1:
		_run_static_checks()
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

	if _frames == 6:
		_run_game_checks()
		if _game != null:
			_game.queue_free()
			_game = null
		print("========================================")
		print("VERIFY_MVP RESULT: ", "PASS" if _failures == 0 else "FAIL", " (failures=", _failures, ")")
		print("========================================")
		quit(0 if _failures == 0 else 1)
		return true

	return false


func _run_static_checks() -> void:
	# 1. Autoloads
	for nm: String in REQUIRED_AUTOLOADS:
		_check(root.get_node_or_null(nm) != null, "Autoload exists: " + nm)

	# 2. InputMap actions
	for act: String in REQUIRED_ACTIONS:
		_check(InputMap.has_action(act), "InputMap action exists: " + act)

	# 3. AudioManager WAV loading
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null:
		var loaded_cnt: int = int(am.call("get_loaded_count"))
		_check(loaded_cnt == REQUIRED_SOUNDS.size(), "AudioManager loaded all %d WAVs (got %d)" % [REQUIRED_SOUNDS.size(), loaded_cnt])
		for sn: String in REQUIRED_SOUNDS:
			_check(bool(am.call("has_sound", sn)), "Audio stream loaded: " + sn)

	# 4. TaskManager 6 tasks
	var tm: Node = root.get_node_or_null("TaskManager")
	if tm != null:
		_check(int(tm.call("get_total_count")) == 6, "TaskManager has 6 tasks")
		var tasks_dict: Dictionary = tm.get("tasks") as Dictionary
		for tid: String in REQUIRED_TASKS:
			_check(tasks_dict.has(tid), "Task ID registered: " + tid)


func _run_game_checks() -> void:
	if _game == null:
		_check(false, "Game scene available for checks")
		return

	var wb: Node = _game.get_node_or_null("WarehouseBuilder")
	_check(wb != null, "WarehouseBuilder node present")
	if wb != null:
		var nav: NavigationRegion3D = wb.get("nav_region") as NavigationRegion3D
		_check(nav != null and nav.navigation_mesh != null, "NavigationRegion3D and NavigationMesh present")
		if nav != null and nav.navigation_mesh != null:
			var polys: int = nav.navigation_mesh.get_polygon_count()
			var verts: int = nav.navigation_mesh.get_vertices().size()
			_check(polys > 0 and verts > 0, "NavMesh baked non-empty (polys=%d, verts=%d)" % [polys, verts])

		# All 7 interactable types instantiated in scene (checked dynamically to avoid pre-autoload compile order)
		_check(_has_global_class(wb.get_node_or_null("Crate_A14"), "CargoCrate"), "Interactable CargoCrate [A-14] present")
		_check(_has_global_class(wb.get_node_or_null("Crate_B07"), "CargoCrate"), "Interactable CargoCrate [B-07] present")
		_check(_has_global_class(wb.get_node_or_null("ScanningDesk"), "ScanningDesk"), "Interactable ScanningDesk present")
		_check(_has_global_class(wb.get_node_or_null("FuseBox_1"), "FuseBox"), "Interactable FuseBox #1 present")
		_check(_has_global_class(wb.get_node_or_null("FuseBox_2"), "FuseBox"), "Interactable FuseBox #2 present")
		_check(_has_global_class(wb.get_node_or_null("CoolingValve_1"), "CoolingValve"), "Interactable CoolingValve #1 present")
		_check(_has_global_class(wb.get_node_or_null("CoolingValve_2"), "CoolingValve"), "Interactable CoolingValve #2 present")
		_check(_has_global_class(wb.get_node_or_null("Locker_1"), "HidingLocker"), "Interactable HidingLocker present")
		_check(_has_global_class(wb.get_node_or_null("ChargingDock"), "ChargingDock"), "Interactable ChargingDock present")
		_check(_has_global_class(wb.get_node_or_null("ExitAirlock"), "ExitAirlock"), "Interactable ExitAirlock present")

	var player: Node = _game.get_node_or_null("Player")
	var entity: Node = _game.get_node_or_null("Entity")
	var hud: Node = _game.get_node_or_null("UILayer/HUD")
	var fuse_ui: Node = _game.get_node_or_null("UILayer/FuseMinigameUI")
	var pause_menu: Node = _game.get_node_or_null("UILayer/PauseMenu")
	var end_screen: Node = _game.get_node_or_null("UILayer/EndScreen")

	_check(_has_global_class(player, "PlayerController"), "PlayerController instantiated")
	_check(_has_global_class(entity, "EntityAI"), "EntityAI instantiated")
	_check(_has_global_class(hud, "HUDController"), "HUDController instantiated")
	_check(_has_global_class(fuse_ui, "FuseMinigameUI"), "FuseMinigameUI instantiated")
	_check(_has_global_class(pause_menu, "PauseMenu"), "PauseMenu instantiated")
	_check(_has_global_class(end_screen, "EndScreen"), "EndScreen instantiated")

	if player != null and hud != null:
		_check(player.is_connected("prompt_updated", Callable(hud, "set_prompt")), "Signal: prompt_updated -> HUD")
		_check(player.is_connected("hold_progress_updated", Callable(hud, "set_hold_progress")), "Signal: hold_progress_updated -> HUD")
		_check(player.is_connected("hud_stats_updated", Callable(hud, "update_player_stats")), "Signal: hud_stats_updated -> HUD")

	if wb != null and fuse_ui != null:
		_check(wb.is_connected("fuse_box_requested", Callable(fuse_ui, "open_for_fuse_box")), "Signal: fuse_box_requested -> FuseMinigameUI")

	if player != null:
		var sensor: Node = player.get_node_or_null("AcousticSensor")
		_check(sensor != null and sensor.is_connected("sensor_updated", Callable(_game, "_on_sensor_updated")), "Signal: sensor_updated -> Game")

	if pause_menu != null:
		_check(pause_menu.is_connected("crt_setting_changed", Callable(_game, "_on_crt_setting_changed")), "Signal: crt_setting_changed -> Game")

	# Direct smoke test of TaskManager completion logic without crashing
	var tm: Node = root.get_node_or_null("TaskManager")
	if tm != null:
		tm.call("reset_tasks")
		_check(int(tm.call("get_completed_count")) == 0, "TaskManager reset works (0/6)")


func _has_global_class(node: Node, expected_class: String) -> bool:
	if node == null:
		return false
	var scr: Script = node.get_script() as Script
	if scr == null:
		return false
	return String(scr.get_global_name()) == expected_class
