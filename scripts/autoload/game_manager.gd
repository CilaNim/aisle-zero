extends Node

enum GameState { MENU, PLAYING, PAUSED, MINIGAME, JUMPSCARE, VICTORY, GAME_OVER }
enum DifficultyPreset { EASY, STANDARD, HARD, NIGHTMARE }
enum GraphicsQuality { LOW, MEDIUM, HIGH }
enum CameraBlockZone { LEFT_HALF = 0, LEFT_WIDE = 1, RIGHT_HALF = 2, CONTROLS_ONLY = 3 }

const SETTINGS_PATH: String = "user://settings.cfg"
const DEFAULT_RELAY_URL: String = "wss://aisle-zero-relay.onrender.com/ws"
const APP_VERSION: String = "5.7.4"
const APP_VERSION_CODE: int = 5740

const RESOLUTIONS: Array[String] = [
	"auto",
	"1280x720",
	"1366x768",
	"1440x900",
	"1600x900",
	"1680x1050",
	"1920x1080",
	"1920x1200",
	"2160x1440",
	"2256x1504",
	"2560x1080",
	"2560x1440",
	"2560x1600",
	"2880x1800",
	"3000x2000",
	"3200x1800",
	"3440x1440",
	"3840x2160",
]

const DIFFICULTY_DATA: Dictionary = {
	DifficultyPreset.EASY: {
		"name": "ЛЁГКИЙ",
		"role": "СТАЖЁР",
		"speed_mult": 0.82,
		"hearing_mult": 0.78,
		"wall_penetration": 0.58,
		"vision_mult": 0.80,
		"flashlight_beam_range": 0.0,
		"alert_delay": 0.65,
		"search_probes": 2,
		"locker_check_chance": 0.15,
		"stalk_chance": 0.0,
		"aggression_gain_mult": 0.75,
		"battery_drain_mult": 0.75,
		"task_time_mult": 0.85,
		"grace_period": 20.0,
		"shift_speed_step": 0.08,
		"shift_battery_penalty": 8.0,
	},
	DifficultyPreset.STANDARD: {
		"name": "СТАНДАРТ",
		"role": "КЛАДОВЩИК",
		"speed_mult": 1.00,
		"hearing_mult": 1.00,
		"wall_penetration": 0.65,
		"vision_mult": 1.00,
		"flashlight_beam_range": 6.5,
		"alert_delay": 0.45,
		"search_probes": 2,
		"locker_check_chance": 0.38,
		"stalk_chance": 0.25,
		"aggression_gain_mult": 1.00,
		"battery_drain_mult": 1.00,
		"task_time_mult": 1.00,
		"grace_period": 15.0,
		"shift_speed_step": 0.12,
		"shift_battery_penalty": 12.0,
	},
	DifficultyPreset.HARD: {
		"name": "ЖЁСТКИЙ",
		"role": "НОЧНАЯ СМЕНА",
		"speed_mult": 1.14,
		"hearing_mult": 1.28,
		"wall_penetration": 0.78,
		"vision_mult": 1.22,
		"flashlight_beam_range": 9.5,
		"alert_delay": 0.26,
		"search_probes": 3,
		"locker_check_chance": 0.68,
		"stalk_chance": 0.52,
		"aggression_gain_mult": 1.35,
		"battery_drain_mult": 1.25,
		"task_time_mult": 1.15,
		"grace_period": 10.0,
		"shift_speed_step": 0.14,
		"shift_battery_penalty": 14.0,
	},
	DifficultyPreset.NIGHTMARE: {
		"name": "КОШМАР",
		"role": "ПРОТОКОЛ 00",
		"speed_mult": 1.24,
		"hearing_mult": 1.50,
		"wall_penetration": 0.90,
		"vision_mult": 1.40,
		"flashlight_beam_range": 13.0,
		"alert_delay": 0.14,
		"search_probes": 4,
		"locker_check_chance": 0.92,
		"stalk_chance": 0.78,
		"aggression_gain_mult": 1.75,
		"battery_drain_mult": 1.45,
		"task_time_mult": 1.25,
		"grace_period": 6.0,
		"shift_speed_step": 0.15,
		"shift_battery_penalty": 15.0,
	},
}

signal state_changed(new_state: GameState)
signal shift_ended(victory: bool, stats: Dictionary)
signal assist_setting_changed(active: bool)
signal difficulty_changed(preset: DifficultyPreset)
signal display_settings_applied()
signal graphics_settings_applied(quality: GraphicsQuality)
signal lore_collected(log_id: String, total_collected: int)
signal credits_changed(new_amount: int)
signal upgrades_changed()
signal mutators_changed()
signal achievement_unlocked(ach_id: String)
signal app_focus_lost()
signal app_focus_regained()
signal mobile_ui_mode_changed(enabled: bool)
signal back_button_pressed()
signal touch_layout_changed()

var last_save_source: String = "none"
var last_upgraded_from_version: String = ""
var _save_extra_fields: Dictionary = {}
var settings_disk_write_count: int = 0
var _save_debounce_timer: float = -1.0
const SAVE_DEBOUNCE_SEC: float = 0.35

var current_state: GameState = GameState.MENU
var skip_launch_cutscene: bool = false
var launch_cutscene_played_this_run: bool = false
var intro_cutscene_replay_mode: bool = false
var mobile_preview_mode: bool = false
var relay_server_url: String = DEFAULT_RELAY_URL
var touch_sensitivity: float = 0.45
var touch_controls_scale: float = 1.10
var touch_joystick_scale: float = 1.15
var touch_action_scale: float = 1.15
var touch_buttons_opacity: float = 0.68
var touch_camera_block_zone: int = 0
var show_fps_counter: bool = true
var gyro_aim: bool = false
var mobile_fps_limit: int = 60
var dynamic_res_enabled: bool = true
var detailed_perf_overlay: bool = false
var first_launch_mobile_init: bool = false
var mobile_vibration_enabled: bool = true
var mobile_flashlight_shadows: bool = true
var tutorial_completed: bool = false
var current_difficulty: DifficultyPreset = DifficultyPreset.STANDARD
var shift_level: int = 1
var current_shift_seed: int = 1
var current_shift_layout: Dictionary = {}
var max_unlocked_shift: int = 1
var first_shift_completed: bool = false
var campaign_completed: bool = false
var true_ending_unlocked: bool = false
var best_shift_completed: int = 0
var lore_collected_ids: Array[String] = []
var credits: int = 0
var purchased_upgrades: Array[String] = []
var active_mutators: Array[String] = []
var unlocked_achievements: Array[String] = []
var mic_mode: int = 1
var mic_threshold: float = 0.09
var _crawlway_uses_this_shift: int = 0
var active_protocol_id: String = "proto_ghost"
var flashlight_on_seconds: float = 0.0
var new_lore_this_shift: int = 0
var last_shift_summary: Dictionary = {}
var player_nickname: String = ""
var settings: Dictionary = {
	"volume": 0.85,
	"sensitivity": 0.0022,
	"fov": 78.0,
	"crt_enabled": true,
	"assist_enabled": false,
	"window_mode": 0,
	"resolution": "1920x1080",
	"vsync": true,
	"render_scale": 0.85,
	"ui_scale": 1.0,
	"graphics_quality": 1,
	"fps_limit": 60,
	"show_fps": true,
	"gfx_lighting_quality": 1,
	"gfx_shadows_mode": 2,
	"gfx_shadow_resolution": 1024,
	"gfx_texture_quality": 1,
	"gfx_normal_wear_detail": true,
	"gfx_reflections_enabled": true,
	"gfx_particles_level": 2,
	"gfx_light_shafts": true,
	"gfx_glow_enabled": true,
	"gfx_crt_mode": 2,
	"gfx_view_distance": 75,
	"gfx_render_scale": 0.90,
	"gfx_fps_limit": 60,
	"gfx_vsync_mode": true,
}
var stats: Dictionary = {
	"elapsed_time": 0.0,
	"noise_alerts": 0,
	"detections": 0,
	"shift_level": 1,
	"difficulty": "СТАНДАРТ",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ("--mobile-preview" in OS.get_cmdline_args()) or ("--mobile-preview" in OS.get_cmdline_user_args()):
		mobile_preview_mode = true
	load_settings()
	AudioManager.set_master_volume(float(settings["volume"]))
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	apply_display_settings()
	_apply_mouse_mode(current_state)
	if not is_mobile_platform() and DisplayServer.get_name() != "headless":
		Input.use_accumulated_input = false


func is_mobile_platform() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func is_mobile_ui() -> bool:
	return is_mobile_platform() or mobile_preview_mode


func set_mobile_preview_mode(enabled: bool) -> void:
	if mobile_preview_mode == enabled:
		return
	mobile_preview_mode = enabled
	set_cursor_captured_safe(current_state == GameState.PLAYING)
	mobile_ui_mode_changed.emit(is_mobile_ui())


func set_cursor_captured_safe(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_mobile_ui():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func set_relay_server_url(url: String) -> void:
	var clean: String = url.strip_edges()
	relay_server_url = clean if clean != "" else DEFAULT_RELAY_URL
	save_settings()


func set_mobile_settings(sens: float, ctrl_scale: float, gyro: bool, fps_cap: int) -> void:
	touch_sensitivity = clampf(sens, 0.15, 1.40)
	touch_controls_scale = clampf(ctrl_scale, 0.85, 1.80)
	gyro_aim = gyro
	mobile_fps_limit = 30 if fps_cap <= 30 else (120 if fps_cap >= 120 else 60)
	if is_mobile_platform():
		settings["fps_limit"] = mobile_fps_limit
		Engine.max_fps = mobile_fps_limit
	save_settings()
	touch_layout_changed.emit()
	mobile_ui_mode_changed.emit(is_mobile_ui())


func set_mobile_render_profile(idx: int) -> void:
	var q: int = clampi(idx, 0, 2)
	set_graphics_quality(q as GraphicsQuality, true)
	apply_custom_graphics()


func set_mobile_vibration_enabled(enabled: bool) -> void:
	mobile_vibration_enabled = enabled
	save_settings()


func set_mobile_flashlight_shadows(enabled: bool) -> void:
	mobile_flashlight_shadows = enabled
	save_settings()
	apply_custom_graphics()


func set_tutorial_completed(done: bool) -> void:
	tutorial_completed = done
	_save_extra_fields["tutorial_completed"] = done
	save_settings()


func set_detailed_perf_overlay(enabled: bool) -> void:
	detailed_perf_overlay = enabled
	save_settings()


func set_show_fps(enabled: bool) -> void:
	show_fps_counter = enabled
	settings["show_fps"] = enabled
	save_settings()
	if get_tree() != null:
		get_tree().call_group("hud_ui", "refresh_fps_visibility")


func set_touch_camera_block_zone(zone: int) -> void:
	touch_camera_block_zone = clampi(zone, 0, 3)
	save_settings()
	touch_layout_changed.emit()


func set_touch_layout(ctrl_scale: float, joy_scale: float, act_scale: float, opacity: float) -> void:
	touch_controls_scale = clampf(ctrl_scale, 0.85, 1.80)
	touch_joystick_scale = clampf(joy_scale, 0.85, 1.80)
	touch_action_scale = clampf(act_scale, 0.85, 1.80)
	touch_buttons_opacity = clampf(opacity, 0.30, 0.95)
	save_settings()
	touch_layout_changed.emit()


func apply_touch_size_preset(preset_id: String) -> void:
	match preset_id:
		"compact":
			set_touch_layout(0.85, 0.85, 0.85, 0.62)
		"large":
			set_touch_layout(1.40, 1.40, 1.45, 0.74)
		"max":
			set_touch_layout(1.80, 1.80, 1.80, 0.82)
		_:
			set_touch_layout(1.10, 1.15, 1.15, 0.68)


func apply_mobile_touch_sizing(root_ctrl: Node) -> void:
	if root_ctrl == null or not is_mobile_ui():
		return
	_apply_touch_sizing_recursive(root_ctrl, false)


func _apply_touch_sizing_recursive(node: Node, inside_scroll: bool) -> void:
	var next_scroll: bool = inside_scroll or (node is ScrollContainer)
	if node is ScrollContainer:
		(node as ScrollContainer).scroll_deadzone = maxi((node as ScrollContainer).scroll_deadzone, 12)
	if node is Button:
		var btn: Button = node as Button
		if not btn.has_meta("keep_compact_height"):
			if btn is CheckButton or btn is OptionButton:
				btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 56.0)
			else:
				btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 72.0)
		if inside_scroll:
			btn.mouse_filter = Control.MOUSE_FILTER_PASS
	elif node is HSlider:
		var sl: HSlider = node as HSlider
		sl.custom_minimum_size.y = maxf(sl.custom_minimum_size.y, 48.0)
	for ch: Node in node.get_children():
		_apply_touch_sizing_recursive(ch, next_scroll)


func reset_touch_layout() -> void:
	apply_touch_size_preset("standard")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_settings_now()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush_settings_now()
		app_focus_lost.emit()
		if current_state == GameState.PLAYING and (NetworkManager == null or not NetworkManager.is_online()):
			set_state(GameState.PAUSED)
			if get_tree() != null:
				get_tree().call_group("pause_menu_ui", "open_from_os_pause")
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if AudioManager != null and AudioManager.has_method("on_app_resumed"):
			AudioManager.call("on_app_resumed")
		app_focus_regained.emit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_button_pressed.emit()
		_handle_android_back()


func _handle_android_back() -> void:
	if get_tree() == null:
		return
	var close_checks: Array[Dictionary] = [
		{"group": "touch_size_customizer_ui", "method": "close_customizer"},
		{"group": "manual_book_ui", "method": "close_manual"},
		{"group": "scan_math_minigame_ui", "method": "close_minigame"},
		{"group": "beacon_wire_cut_ui", "method": "close_minigame"},
		{"group": "fuse_minigame_ui", "method": "close_minigame"},
		{"group": "lore_reader_ui", "method": "close_reader"},
		{"group": "security_console_ui", "method": "close_console"},
		{"group": "vectra_upgrade_ui", "method": "close_terminal"},
		{"group": "coop_lobby_ui", "method": "_on_close_pressed"},
		{"group": "achievements_ui", "method": "close_achievements"},
	]
	for item: Dictionary in close_checks:
		for node: Node in get_tree().get_nodes_in_group(str(item["group"])):
			if node is CanvasItem and (node as CanvasItem).visible:
				if node.has_method(str(item["method"])):
					node.call(str(item["method"]))
					return
	if current_state == GameState.PLAYING:
		set_state(GameState.PAUSED)
		get_tree().call_group("pause_menu_ui", "open_from_os_pause")
	elif current_state == GameState.PAUSED:
		get_tree().call_group("pause_menu_ui", "_on_resume_pressed")


func _on_viewport_size_changed() -> void:
	display_settings_applied.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			var is_f11: bool = ke.keycode == KEY_F11
			var is_alt_enter: bool = ke.alt_pressed and (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER)
			if is_f11 or is_alt_enter:
				var cur_mode: int = int(settings.get("window_mode", 0))
				settings["window_mode"] = 2 if cur_mode != 2 else 0
				save_settings()
				apply_display_settings()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if current_state == GameState.PLAYING or current_state == GameState.MINIGAME:
		stats["elapsed_time"] = float(stats["elapsed_time"]) + dt
	if _save_debounce_timer > 0.0:
		_save_debounce_timer -= dt
		if _save_debounce_timer <= 0.0:
			flush_settings_now()


func request_save_settings() -> void:
	_save_debounce_timer = SAVE_DEBOUNCE_SEC


func flush_settings_now() -> void:
	if _save_debounce_timer >= 0.0:
		_save_debounce_timer = -1.0
		save_settings()


func export_progress_dict() -> Dictionary:
	_save_extra_fields["tutorial_completed"] = tutorial_completed
	return {
		"first_shift_completed": first_shift_completed,
		"best_shift_completed": best_shift_completed,
		"max_unlocked_shift": max_unlocked_shift,
		"campaign_completed": campaign_completed,
		"true_ending_unlocked": true_ending_unlocked,
		"lore_collected_ids": lore_collected_ids.duplicate(),
		"credits": credits,
		"purchased_upgrades": purchased_upgrades.duplicate(),
		"unlocked_achievements": unlocked_achievements.duplicate(),
		"player_nickname": player_nickname,
		"active_protocol_id": active_protocol_id,
		"difficulty_preset": int(current_difficulty),
		"extra": _save_extra_fields.duplicate(true),
	}


func apply_progress_dict(d: Dictionary) -> void:
	var clean: Dictionary = SaveBackupManager.normalize_and_migrate_payload(d, SaveBackupManager.SAVE_SCHEMA_VERSION)
	first_shift_completed = bool(clean["first_shift_completed"])
	best_shift_completed = int(clean["best_shift_completed"])
	max_unlocked_shift = int(clean["max_unlocked_shift"])
	campaign_completed = bool(clean["campaign_completed"])
	true_ending_unlocked = bool(clean["true_ending_unlocked"])
	lore_collected_ids.clear()
	for lid: Variant in clean["lore_collected_ids"]:
		var ls: String = str(lid)
		if ls != "" and not (ls in lore_collected_ids):
			lore_collected_ids.append(ls)
	credits = int(clean["credits"])
	purchased_upgrades.clear()
	for uid: Variant in clean["purchased_upgrades"]:
		var us: String = str(uid)
		if us != "" and not (us in purchased_upgrades):
			purchased_upgrades.append(us)
	unlocked_achievements.clear()
	for aid: Variant in clean["unlocked_achievements"]:
		var a_s: String = str(aid)
		if a_s != "" and not (a_s in unlocked_achievements):
			unlocked_achievements.append(a_s)
	var nick: String = str(clean["player_nickname"]).strip_edges().left(16)
	if nick != "":
		player_nickname = nick
		if NetworkManager != null:
			NetworkManager.local_nickname = player_nickname
	active_protocol_id = str(clean["active_protocol_id"])
	current_difficulty = clampi(int(clean["difficulty_preset"]), int(DifficultyPreset.EASY), int(DifficultyPreset.NIGHTMARE)) as DifficultyPreset
	_save_extra_fields = (clean["extra"] as Dictionary).duplicate(true) if clean["extra"] is Dictionary else {}
	if _save_extra_fields.has("tutorial_completed"):
		tutorial_completed = bool(_save_extra_fields["tutorial_completed"])
	credits_changed.emit(credits)
	upgrades_changed.emit()


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		var mob_init: bool = is_mobile_platform()
		first_launch_mobile_init = mob_init
		var parity_init: Dictionary = DeviceParityManager.get_fair_play_preset(mob_init)
		for pk: Variant in parity_init.keys():
			if str(pk) == "dynamic_res_enabled":
				dynamic_res_enabled = bool(parity_init[pk])
			else:
				settings[str(pk)] = parity_init[pk]
		mobile_fps_limit = int(parity_init.get("gfx_fps_limit", 60))
	else:
		settings["volume"] = clampf(float(cfg.get_value("settings", "volume", 0.85)), 0.0, 1.0)
		settings["sensitivity"] = clampf(float(cfg.get_value("settings", "sensitivity", 0.0022)), 0.0008, 0.006)
		settings["fov"] = clampf(float(cfg.get_value("settings", "fov", 78.0)), 70.0, 95.0)
		settings["crt_enabled"] = bool(cfg.get_value("settings", "crt_enabled", true))
		settings["assist_enabled"] = bool(cfg.get_value("settings", "assist_enabled", false))
		skip_launch_cutscene = bool(cfg.get_value("settings", "skip_launch_cutscene", false))
		settings["window_mode"] = clampi(int(cfg.get_value("display", "window_mode", 0)), 0, 2)
		var saved_res: String = str(cfg.get_value("display", "resolution", "1920x1080"))
		settings["resolution"] = saved_res if (saved_res in RESOLUTIONS) else "1920x1080"
		settings["vsync"] = bool(cfg.get_value("display", "vsync", true))
		settings["render_scale"] = clampf(float(cfg.get_value("display", "render_scale", 0.85)), 0.75, 1.0)
		settings["ui_scale"] = clampf(float(cfg.get_value("display", "ui_scale", 1.0)), 0.85, 1.20)
		settings["graphics_quality"] = clampi(int(cfg.get_value("display", "graphics_quality", 1)), 0, 2)
		var saved_fps: int = int(cfg.get_value("display", "fps_limit", 60))
		settings["fps_limit"] = saved_fps if (saved_fps == 60 or saved_fps == 120 or saved_fps == 0) else 60
		settings["show_fps"] = bool(cfg.get_value("display", "show_fps", true))
		show_fps_counter = bool(settings["show_fps"])
		detailed_perf_overlay = bool(cfg.get_value("display", "detailed_perf_overlay", false))
		var saved_diff: int = int(cfg.get_value("settings", "difficulty_preset", int(DifficultyPreset.STANDARD)))
		current_difficulty = clampi(saved_diff, int(DifficultyPreset.EASY), int(DifficultyPreset.NIGHTMARE)) as DifficultyPreset
		var saved_nick: String = str(cfg.get_value("network", "player_nickname", "")).strip_edges().left(16)
		player_nickname = saved_nick if saved_nick != "" else "CONTRACTOR-%02d" % randi_range(10, 99)
		if NetworkManager != null:
			NetworkManager.local_nickname = player_nickname
		var saved_relay: String = str(cfg.get_value("network", "relay_server_url", DEFAULT_RELAY_URL)).strip_edges()
		relay_server_url = saved_relay if saved_relay != "" else DEFAULT_RELAY_URL
		mic_mode = clampi(int(cfg.get_value("audio", "mic_mode", 1)), 0, 2)
		mic_threshold = clampf(float(cfg.get_value("audio", "mic_threshold", 0.09)), 0.02, 0.60)
		touch_sensitivity = clampf(float(cfg.get_value("mobile", "touch_sensitivity", 0.45)), 0.15, 1.40)
		touch_controls_scale = clampf(float(cfg.get_value("mobile", "touch_controls_scale", 1.10)), 0.85, 1.80)
		touch_joystick_scale = clampf(float(cfg.get_value("mobile", "touch_joystick_scale", 1.15)), 0.85, 1.80)
		touch_action_scale = clampf(float(cfg.get_value("mobile", "touch_action_scale", 1.15)), 0.85, 1.80)
		touch_buttons_opacity = clampf(float(cfg.get_value("mobile", "touch_buttons_opacity", 0.68)), 0.30, 0.95)
		touch_camera_block_zone = clampi(int(cfg.get_value("mobile", "touch_camera_block_zone", 0)), 0, 3)
		gyro_aim = bool(cfg.get_value("mobile", "gyro_aim", false))
		var m_fps: int = int(cfg.get_value("mobile", "mobile_fps_limit", 60))
		mobile_fps_limit = 30 if m_fps <= 30 else (120 if m_fps >= 120 else 60)
		dynamic_res_enabled = bool(cfg.get_value("mobile", "dynamic_res_enabled", true))
		mobile_vibration_enabled = bool(cfg.get_value("mobile", "mobile_vibration_enabled", true))
		mobile_flashlight_shadows = bool(cfg.get_value("mobile", "mobile_flashlight_shadows", true))
		tutorial_completed = bool(cfg.get_value("progress", "tutorial_completed", false))
		for gk: String in [
			"gfx_lighting_quality", "gfx_shadows_mode", "gfx_shadow_resolution",
			"gfx_texture_quality", "gfx_normal_wear_detail", "gfx_reflections_enabled",
			"gfx_particles_level", "gfx_light_shafts", "gfx_glow_enabled",
			"gfx_crt_mode", "gfx_view_distance", "gfx_render_scale",
			"gfx_fps_limit", "gfx_vsync_mode",
		]:
			if cfg.has_section_key("graphics", gk):
				settings[gk] = cfg.get_value("graphics", gk, settings.get(gk))

	# Load progress from resilient versioned save file (primary -> .bak -> legacy settings.cfg)
	var save_res: Dictionary = SaveBackupManager.load_progress(APP_VERSION)
	if bool(save_res.get("found", false)):
		last_save_source = str(save_res.get("source", "primary"))
		last_upgraded_from_version = str(save_res.get("upgraded_from", ""))
		apply_progress_dict(save_res["payload"] as Dictionary)
		if last_save_source != "primary" or bool(save_res.get("migrated", false)) or last_upgraded_from_version != "":
			SaveBackupManager.save_progress(export_progress_dict(), APP_VERSION)
	else:
		last_save_source = "none"
		last_upgraded_from_version = ""
	if player_nickname == "":
		player_nickname = "CONTRACTOR-%02d" % randi_range(10, 99)
		if NetworkManager != null:
			NetworkManager.local_nickname = player_nickname


func save_settings() -> void:
	_save_debounce_timer = -1.0
	settings_disk_write_count += 1
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	if LocalizationManager != null:
		cfg.set_value("settings", "language", LocalizationManager.current_locale)
	cfg.set_value("meta", "app_version", APP_VERSION)
	cfg.set_value("settings", "volume", float(settings.get("volume", 0.85)))
	cfg.set_value("settings", "sensitivity", float(settings.get("sensitivity", 0.0022)))
	cfg.set_value("settings", "fov", float(settings.get("fov", 78.0)))
	cfg.set_value("settings", "crt_enabled", bool(settings.get("crt_enabled", true)))
	cfg.set_value("settings", "assist_enabled", bool(settings.get("assist_enabled", false)))
	cfg.set_value("settings", "skip_launch_cutscene", skip_launch_cutscene)
	cfg.set_value("settings", "difficulty_preset", int(current_difficulty))
	cfg.set_value("display", "window_mode", int(settings.get("window_mode", 0)))
	cfg.set_value("display", "resolution", str(settings.get("resolution", "1920x1080")))
	cfg.set_value("display", "vsync", bool(settings.get("vsync", true)))
	cfg.set_value("display", "render_scale", float(settings.get("render_scale", 0.85)))
	cfg.set_value("display", "ui_scale", float(settings.get("ui_scale", 1.0)))
	cfg.set_value("display", "graphics_quality", int(settings.get("graphics_quality", 1)))
	cfg.set_value("display", "fps_limit", int(settings.get("fps_limit", 60)))
	cfg.set_value("display", "show_fps", bool(settings.get("show_fps", true)))
	cfg.set_value("display", "detailed_perf_overlay", detailed_perf_overlay)
	cfg.set_value("progress", "first_shift_completed", first_shift_completed)
	cfg.set_value("progress", "best_shift_completed", best_shift_completed)
	cfg.set_value("progress", "max_unlocked_shift", max_unlocked_shift)
	cfg.set_value("progress", "campaign_completed", campaign_completed)
	cfg.set_value("progress", "true_ending_unlocked", true_ending_unlocked)
	cfg.set_value("progress", "tutorial_completed", tutorial_completed)
	cfg.set_value("progress", "lore_collected", lore_collected_ids)
	cfg.set_value("progression", "credits", credits)
	cfg.set_value("progression", "purchased_upgrades", purchased_upgrades)
	cfg.set_value("progression", "active_protocol_id", active_protocol_id)
	if player_nickname == "":
		player_nickname = "CONTRACTOR-%02d" % randi_range(10, 99)
	cfg.set_value("network", "player_nickname", player_nickname)
	cfg.set_value("network", "relay_server_url", relay_server_url)
	cfg.set_value("audio", "mic_mode", mic_mode)
	cfg.set_value("audio", "mic_threshold", mic_threshold)
	cfg.set_value("achievements", "unlocked", unlocked_achievements)
	cfg.set_value("mobile", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("mobile", "touch_controls_scale", touch_controls_scale)
	cfg.set_value("mobile", "touch_joystick_scale", touch_joystick_scale)
	cfg.set_value("mobile", "touch_action_scale", touch_action_scale)
	cfg.set_value("mobile", "touch_buttons_opacity", touch_buttons_opacity)
	cfg.set_value("mobile", "touch_camera_block_zone", touch_camera_block_zone)
	cfg.set_value("mobile", "gyro_aim", gyro_aim)
	cfg.set_value("mobile", "mobile_fps_limit", mobile_fps_limit)
	cfg.set_value("mobile", "dynamic_res_enabled", dynamic_res_enabled)
	cfg.set_value("mobile", "mobile_vibration_enabled", mobile_vibration_enabled)
	cfg.set_value("mobile", "mobile_flashlight_shadows", mobile_flashlight_shadows)
	for gk: String in [
		"gfx_lighting_quality", "gfx_shadows_mode", "gfx_shadow_resolution",
		"gfx_texture_quality", "gfx_normal_wear_detail", "gfx_reflections_enabled",
		"gfx_particles_level", "gfx_light_shafts", "gfx_glow_enabled",
		"gfx_crt_mode", "gfx_view_distance", "gfx_render_scale",
		"gfx_fps_limit", "gfx_vsync_mode",
	]:
		cfg.set_value("graphics", gk, settings.get(gk))
	cfg.save(SETTINGS_PATH)
	SaveBackupManager.save_progress(export_progress_dict(), APP_VERSION)
	last_save_source = "primary"


func has_mutator(mut_id: String) -> bool:
	return mut_id in active_mutators


func set_mutator_active(mut_id: String, enabled: bool) -> void:
	if MutatorAchievementData.get_mutator(mut_id).is_empty():
		return
	var changed: bool = false
	if enabled and not (mut_id in active_mutators):
		active_mutators.append(mut_id)
		changed = true
	elif not enabled and (mut_id in active_mutators):
		active_mutators.erase(mut_id)
		changed = true
	if changed:
		mutators_changed.emit()


func toggle_mutator(mut_id: String) -> void:
	set_mutator_active(mut_id, not has_mutator(mut_id))


func set_active_mutators_list(ids: Array) -> void:
	active_mutators.clear()
	for v: Variant in ids:
		var mid: String = str(v)
		if not MutatorAchievementData.get_mutator(mid).is_empty() and not (mid in active_mutators):
			active_mutators.append(mid)
	mutators_changed.emit()


func get_mutator_bonus_pct() -> int:
	return MutatorAchievementData.compute_mutator_bonus_pct(active_mutators)


func get_effective_mic_mode() -> int:
	if has_mutator("mut_live_mic"):
		return 2
	return mic_mode


func set_mic_settings(mode: int, threshold: float) -> void:
	mic_mode = clampi(mode, 0, 2)
	mic_threshold = clampf(threshold, 0.02, 0.60)
	save_settings()


func is_achievement_unlocked(ach_id: String) -> bool:
	return ach_id in unlocked_achievements


func unlock_achievement(ach_id: String) -> bool:
	if MutatorAchievementData.get_achievement(ach_id).is_empty():
		return false
	if ach_id in unlocked_achievements:
		return false
	unlocked_achievements.append(ach_id)
	save_settings()
	achievement_unlocked.emit(ach_id)
	return true


func note_crawlway_used() -> void:
	_crawlway_uses_this_shift += 1
	if _crawlway_uses_this_shift >= 3:
		unlock_achievement("ach_vent_runner")


func note_uv_tracks_seen() -> void:
	unlock_achievement("ach_uv_tracker")


func has_upgrade(upgrade_id: String) -> bool:
	return upgrade_id in purchased_upgrades


func buy_upgrade(upgrade_id: String) -> bool:
	if has_upgrade(upgrade_id):
		return false
	var spec: Dictionary = UpgradeProtocolData.get_upgrade(upgrade_id)
	if spec.is_empty():
		return false
	var cost: int = int(spec["cost"])
	if credits < cost:
		return false
	credits -= cost
	purchased_upgrades.append(upgrade_id)
	save_settings()
	credits_changed.emit(credits)
	upgrades_changed.emit()
	return true


func add_credits(amount: int) -> void:
	credits = maxi(0, credits + amount)
	save_settings()
	credits_changed.emit(credits)


func get_upgrade_modifiers() -> Dictionary:
	return {
		"walk_noise_mult": 0.80 if has_upgrade("soft_insoles") else 1.0,
		"battery_mult": 1.25 if has_upgrade("reinforced_cell") else 1.0,
		"dynamo_noise_radius": 9.0 if has_upgrade("quiet_dynamo") else 14.0,
		"task_time_mult": 0.85 if has_upgrade("task_accelerator") else 1.0,
		"pelengator_enabled": has_upgrade("sensor_pelengator"),
	}


func pick_bonus_protocol(custom_seed: int = 0) -> void:
	var all_p: Array[Dictionary] = UpgradeProtocolData.get_all_protocols()
	if all_p.is_empty():
		active_protocol_id = "proto_ghost"
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if custom_seed != 0:
		rng.seed = custom_seed
	else:
		rng.randomize()
	active_protocol_id = str(all_p[rng.randi_range(0, all_p.size() - 1)]["id"])


func add_flashlight_time(delta: float) -> void:
	flashlight_on_seconds += maxf(0.0, delta)
	stats["flashlight_on_seconds"] = flashlight_on_seconds


func evaluate_shift_result(victory: bool) -> Dictionary:
	stats["flashlight_on_seconds"] = flashlight_on_seconds
	var summary: Dictionary = UpgradeProtocolData.evaluate_shift_result(
		victory,
		shift_level,
		int(current_difficulty),
		stats,
		active_protocol_id,
		TaskManager.get_completed_count(),
		new_lore_this_shift
	)
	var earned: int = int(summary.get("credits_earned", 0))
	var mut_pct: int = get_mutator_bonus_pct()
	if victory and mut_pct > 0 and earned > 0:
		var bonus: int = int(round(float(earned) * float(mut_pct) / 100.0))
		earned += bonus
		summary["mutator_bonus_pct"] = mut_pct
		summary["mutator_bonus_credits"] = bonus
		summary["credits_earned"] = earned
	credits += earned
	summary["credits_total"] = credits
	last_shift_summary = summary.duplicate()
	stats["summary"] = last_shift_summary.duplicate()
	credits_changed.emit(credits)
	return summary


func collect_lore(log_id: String) -> bool:
	if log_id == "" or (log_id in lore_collected_ids):
		return false
	lore_collected_ids.append(log_id)
	new_lore_this_shift += 1
	save_settings()
	lore_collected.emit(log_id, lore_collected_ids.size())
	return true


func is_lore_collected(log_id: String) -> bool:
	return log_id in lore_collected_ids


func get_collected_lore_count() -> int:
	return lore_collected_ids.size()


func parse_resolution(res_str: String) -> Vector2i:
	if res_str == "auto":
		if DisplayServer.get_name() == "headless":
			return Vector2i(1920, 1080)
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		if usable.size.x >= 640 and usable.size.y >= 360:
			return usable.size
		return Vector2i(1920, 1080)
	var parts: PackedStringArray = res_str.split("x")
	if parts.size() == 2:
		var w: int = maxi(640, int(parts[0]))
		var h: int = maxi(360, int(parts[1]))
		return Vector2i(w, h)
	return Vector2i(1920, 1080)


func clamp_window_size_to_usable(requested: Vector2i, usable_size: Vector2i) -> Vector2i:
	var max_w: int = maxi(640, usable_size.x - 40)
	var max_h: int = maxi(360, usable_size.y - 60)
	if requested.x <= max_w and requested.y <= max_h:
		return requested
	var sx: float = float(max_w) / float(maxi(1, requested.x))
	var sy: float = float(max_h) / float(maxi(1, requested.y))
	var s: float = minf(sx, sy)
	return Vector2i(maxi(640, int(floor(float(requested.x) * s))), maxi(360, int(floor(float(requested.y) * s))))


func get_display_status_text() -> String:
	var mode: int = int(settings.get("window_mode", 0))
	var mode_key: String = "mode_tag_full" if mode == 0 else ("mode_tag_excl" if mode == 1 else "mode_tag_win")
	var res_raw: String = str(settings.get("resolution", "1920x1080"))
	var res_txt: String = LocalizationManager.t("res_auto") if res_raw == "auto" else res_raw
	return "%s (%s)" % [res_txt, LocalizationManager.t(mode_key)]


func set_graphics_quality(quality: GraphicsQuality, override_render_scale: bool = true) -> void:
	var q: int = clampi(int(quality), 0, 2)
	settings["graphics_quality"] = q
	settings["gfx_crt_user_override"] = false
	var mob: bool = is_mobile_ui()
	if q == 0:
		settings["gfx_lighting_quality"] = 0
		settings["gfx_shadows_mode"] = 0
		settings["gfx_shadow_resolution"] = 512
		settings["gfx_texture_quality"] = 0
		settings["gfx_normal_wear_detail"] = false
		settings["gfx_reflections_enabled"] = false
		settings["gfx_particles_level"] = 0
		settings["gfx_light_shafts"] = false
		settings["gfx_glow_enabled"] = false
		settings["gfx_crt_mode"] = 0 if mob else 1
		settings["gfx_view_distance"] = 36
		if mob:
			settings["gfx_fps_limit"] = 60
			settings["fps_limit"] = 60
			mobile_fps_limit = 60
			settings["gfx_vsync_mode"] = false
			settings["vsync"] = false
			dynamic_res_enabled = true
		if override_render_scale:
			settings["render_scale"] = 0.52 if mob else 0.75
			settings["gfx_render_scale"] = 0.52 if mob else 0.75
	elif q == 1:
		settings["gfx_lighting_quality"] = 1
		settings["gfx_shadows_mode"] = (1 if mobile_flashlight_shadows else 0) if mob else 2
		settings["gfx_shadow_resolution"] = 512 if mob else 1024
		settings["gfx_texture_quality"] = 1
		settings["gfx_normal_wear_detail"] = not mob
		settings["gfx_reflections_enabled"] = not mob
		settings["gfx_particles_level"] = 0 if mob else 2
		settings["gfx_light_shafts"] = not mob
		settings["gfx_glow_enabled"] = not mob
		settings["gfx_crt_mode"] = 1 if mob else 2
		settings["gfx_view_distance"] = 36 if mob else 55
		if mob:
			settings["gfx_fps_limit"] = 60
			settings["fps_limit"] = 60
			mobile_fps_limit = 60
			settings["gfx_vsync_mode"] = false
			settings["vsync"] = false
			dynamic_res_enabled = true
		if override_render_scale:
			settings["render_scale"] = 0.60 if mob else 0.85
			settings["gfx_render_scale"] = 0.60 if mob else 0.85
	else:
		# MOBILE_HIGH_60: crisp textures, normal maps & flashlight shadows with TBDR 60 FPS budget
		settings["gfx_lighting_quality"] = 2
		settings["gfx_shadows_mode"] = (1 if mobile_flashlight_shadows else 0) if mob else 3
		settings["gfx_shadow_resolution"] = 512 if mob else 2048
		settings["gfx_texture_quality"] = 2
		settings["gfx_normal_wear_detail"] = true
		settings["gfx_reflections_enabled"] = not mob
		settings["gfx_particles_level"] = 0 if mob else 3
		settings["gfx_light_shafts"] = not mob
		settings["gfx_glow_enabled"] = not mob
		settings["gfx_crt_mode"] = 1 if mob else 2
		settings["gfx_view_distance"] = 36 if mob else 75
		if mob:
			settings["gfx_fps_limit"] = 60
			settings["fps_limit"] = 60
			mobile_fps_limit = 60
			settings["gfx_vsync_mode"] = false
			settings["vsync"] = false
			dynamic_res_enabled = true
		if override_render_scale:
			settings["render_scale"] = 0.72 if mob else 1.0
			settings["gfx_render_scale"] = 0.72 if mob else 1.0
	save_settings()


func apply_fair_play_preset() -> void:
	var preset: Dictionary = DeviceParityManager.get_fair_play_preset(is_mobile_ui())
	for pk: Variant in preset.keys():
		var k: String = str(pk)
		if k == "dynamic_res_enabled":
			dynamic_res_enabled = bool(preset[pk])
		else:
			settings[k] = preset[pk]
	mobile_fps_limit = int(preset.get("gfx_fps_limit", 60))
	save_settings()
	apply_custom_graphics()


func auto_configure_graphics_for_device() -> void:
	apply_fair_play_preset()


func apply_max_fps_turbo_preset() -> void:
	var mob: bool = is_mobile_ui()
	settings["graphics_quality"] = 0
	settings["gfx_lighting_quality"] = 0
	settings["gfx_shadows_mode"] = 0
	settings["gfx_shadow_resolution"] = 512
	settings["gfx_texture_quality"] = 0
	settings["gfx_normal_wear_detail"] = false
	settings["gfx_reflections_enabled"] = false
	settings["gfx_particles_level"] = 0
	settings["gfx_light_shafts"] = false
	settings["gfx_glow_enabled"] = false
	settings["gfx_crt_mode"] = 0
	settings["gfx_crt_user_override"] = true
	settings["gfx_view_distance"] = 36
	settings["gfx_render_scale"] = 0.65
	settings["render_scale"] = 0.65
	settings["gfx_vsync_mode"] = false
	settings["vsync"] = false
	settings["gfx_fps_limit"] = 90 if mob else 120
	settings["fps_limit"] = 90 if mob else 120
	mobile_fps_limit = 90 if mob else 120
	dynamic_res_enabled = true
	save_settings()
	apply_custom_graphics()


func apply_custom_graphics(world_env: WorldEnvironment = null, lighting_ctrl: Node = null, crt_mat: ShaderMaterial = null) -> void:
	var mobile_profile: bool = is_mobile_ui()
	var l_qual: int = clampi(int(settings.get("gfx_lighting_quality", 1)), 0, 2)
	var sh_mode: int = clampi(int(settings.get("gfx_shadows_mode", 1 if mobile_profile else 2)), 0, 3)
	var sh_res: int = int(settings.get("gfx_shadow_resolution", 1024))
	if sh_res != 512 and sh_res != 2048:
		sh_res = 1024
	if mobile_profile:
		sh_res = 512
		sh_mode = mini(sh_mode, 1 if mobile_flashlight_shadows else 0)
	var tex_q: int = clampi(int(settings.get("gfx_texture_quality", 1)), 0, 2)
	var normal_detail: bool = bool(settings.get("gfx_normal_wear_detail", true))
	var refl_on: bool = false if mobile_profile else bool(settings.get("gfx_reflections_enabled", true))
	var part_lvl: int = 0 if mobile_profile else clampi(int(settings.get("gfx_particles_level", 2)), 0, 3)
	var shafts_on: bool = false if mobile_profile else bool(settings.get("gfx_light_shafts", true))
	var glow_on: bool = false if mobile_profile else bool(settings.get("gfx_glow_enabled", true))
	var crt_mode: int = clampi(int(settings.get("gfx_crt_mode", 1 if mobile_profile else 2)), 0, 2)
	if mobile_profile:
		crt_mode = mini(crt_mode, 1)
	var view_d: float = clampf(float(settings.get("gfx_view_distance", 36 if mobile_profile else 75)), float(DeviceParityManager.FAIR_PLAY_LOCKS["camera_far_min"]), 90.0)
	var r_scale: float = clampf(float(settings.get("gfx_render_scale", 0.60 if mobile_profile else 0.90)), 0.42 if mobile_profile else 0.55, 1.00)
	var fps_cap: int = int(settings.get("gfx_fps_limit", 60))
	if mobile_profile and fps_cap > 0 and fps_cap < 60:
		fps_cap = 60
	var vsync_on: bool = false if mobile_profile else bool(settings.get("gfx_vsync_mode", true))
	Engine.max_fps = fps_cap
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED)

	var renderer: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile"))
	var is_forward_plus: bool = (renderer == "forward_plus")
	var vp: Viewport = get_viewport()
	if vp != null:
		if mobile_profile:
			var q_preset: int = clampi(int(settings.get("graphics_quality", 1)), 0, 2)
			var mob_target: float = DeviceParityManager.get_mobile_target_3d_scale(q_preset, vp.get_visible_rect().size, 1.0)
			r_scale = minf(mob_target, DeviceParityManager.get_capped_3d_scale(r_scale, vp.get_visible_rect().size, true))
		else:
			r_scale = DeviceParityManager.get_capped_3d_scale(r_scale, vp.get_visible_rect().size, false)
		vp.scaling_3d_scale = r_scale
		if is_forward_plus and r_scale < 0.99 and not mobile_profile:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.positional_shadow_atlas_size = sh_res
		if mobile_profile:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.use_taa = false
			vp.use_debanding = false
			vp.use_hdr_2d = false

	if mobile_profile or sh_mode <= 1:
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	elif sh_mode == 2:
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	else:
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)

	ORMTextureBaker.set_texture_quality(tex_q)
	ProceduralMaterials.set_mobile_mode(mobile_profile)
	ProceduralMaterials.set_mobile_fast_1sampler(mobile_profile and clampi(int(settings.get("graphics_quality", 1)), 0, 2) <= 1)
	ProceduralMaterials.set_normal_maps_enabled(normal_detail)
	ProceduralMaterials.set_high_detail(normal_detail)
	AudioManager.set_mobile_reverb_enabled(not (mobile_profile and l_qual == 0))

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.fog_enabled = true
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		env.glow_enabled = glow_on
		if glow_on:
			env.glow_intensity = 0.35
			env.glow_bloom = 0.10
			env.set_glow_level(0, 1.0)
			env.set_glow_level(1, 0.65)
			for gl_i: int in range(2, 7):
				env.set_glow_level(gl_i, 0.0)

	if lighting_ctrl != null and lighting_ctrl.has_method("apply_graphics_quality"):
		lighting_ctrl.call("apply_graphics_quality", l_qual)

	if crt_mat != null:
		crt_mat.shader = SharedVisualProfile.get_crt_shader(mobile_profile, 2 if crt_mode >= 2 else 1)
		crt_mat.set_shader_parameter("fast_mode", crt_mode <= 1)
		crt_mat.set_shader_parameter("crt_enabled", crt_mode > 0)

	if get_tree() != null:
		var probe_root: Node = get_tree().current_scene
		if probe_root == null and world_env != null:
			probe_root = world_env.get_parent()
		if probe_root != null:
			_set_reflection_probes_visible(probe_root, refl_on)
			_apply_crt_mode(probe_root, crt_mode)
			var wb_lod: Node = probe_root.get_node_or_null("WarehouseBuilder")
			if wb_lod != null and wb_lod.has_method("apply_lod_distances"):
				wb_lod.call("apply_lod_distances", l_qual == 0)
			if not shafts_on:
				for sn: Node in probe_root.find_children("*LightCone*", "GeometryInstance3D", true, false):
					(sn as GeometryInstance3D).visible = false
		var caps: Array[int] = [0, 8, 16, 28]
		if mobile_profile:
			caps[3] = 24
		var max_particles: int = caps[part_lvl]
		for n: Node in get_tree().get_nodes_in_group("decor_particles"):
			if n is GPUParticles3D:
				var gp: GPUParticles3D = n as GPUParticles3D
				gp.emitting = max_particles > 0
				if max_particles > 0:
					gp.amount = max_particles
		for pn: Node in get_tree().get_nodes_in_group("player"):
			var cam: Camera3D = pn.find_child("Camera3D", true, false) as Camera3D
			if cam != null:
				cam.far = maxf(view_d, float(DeviceParityManager.FAIR_PLAY_LOCKS["camera_far_min"]))
			var fl: SpotLight3D = pn.find_child("SpotLight3D", true, false) as SpotLight3D
			if fl != null:
				fl.shadow_enabled = sh_mode >= 1
		DeviceParityManager.apply_fair_parity_locks(probe_root, world_env)
		var gov_target: int = fps_cap if fps_cap > 0 else 60
		get_tree().call_group("mobile_perf_governor", "configure", gov_target, r_scale, dynamic_res_enabled)
	graphics_settings_applied.emit(clampi(l_qual, 0, 2) as GraphicsQuality)


func _apply_crt_mode(scene_root: Node, crt_mode: int) -> void:
	var crt_node: ColorRect = scene_root.get_node_or_null("CrtLayer/CrtRect") as ColorRect
	if crt_node == null:
		crt_node = scene_root.get_node_or_null("CutsceneCanvas/CRTOverlay") as ColorRect
	if crt_node == null:
		return
	var host: Node = crt_node.get_parent()
	if host == null:
		return
	var mob_tr: TextureRect = host.get_node_or_null("MobileCrtTextureRect") as TextureRect
	if crt_mode == 0:
		crt_node.visible = false
		if mob_tr != null:
			mob_tr.visible = false
	elif crt_mode == 1:
		if mob_tr == null:
			mob_tr = TextureRect.new()
			mob_tr.name = "MobileCrtTextureRect"
			mob_tr.texture = SharedVisualProfile.get_mobile_crt_texture()
			mob_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mob_tr.stretch_mode = TextureRect.STRETCH_SCALE
			mob_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			mob_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			host.add_child(mob_tr)
		mob_tr.visible = true
		crt_node.visible = false
	else:
		if mob_tr != null:
			mob_tr.visible = false
		crt_node.visible = true


func _set_reflection_probes_visible(node: Node, enabled: bool) -> void:
	if node is ReflectionProbe:
		(node as ReflectionProbe).visible = enabled
	for ch: Node in node.get_children():
		_set_reflection_probes_visible(ch, enabled)


func _apply_zero_alu_mobile_crt(scene_root: Node, use_zero_alu: bool) -> void:
	var crt_node: ColorRect = scene_root.get_node_or_null("CrtLayer/CrtRect") as ColorRect
	if crt_node == null:
		crt_node = scene_root.get_node_or_null("CutsceneCanvas/CRTOverlay") as ColorRect
	if crt_node == null:
		return
	var host: Node = crt_node.get_parent()
	if host == null:
		return
	var mob_tr: TextureRect = host.get_node_or_null("MobileCrtTextureRect") as TextureRect
	if use_zero_alu:
		if mob_tr == null:
			mob_tr = TextureRect.new()
			mob_tr.name = "MobileCrtTextureRect"
			mob_tr.texture = SharedVisualProfile.get_mobile_crt_texture()
			mob_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mob_tr.stretch_mode = TextureRect.STRETCH_SCALE
			mob_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			mob_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			host.add_child(mob_tr)
		mob_tr.visible = true
		crt_node.visible = false
	else:
		if mob_tr != null:
			mob_tr.visible = false
		crt_node.visible = true


func apply_graphics_settings(world_env: WorldEnvironment = null, lighting_ctrl: Node = null, crt_mat: ShaderMaterial = null) -> void:
	apply_custom_graphics(world_env, lighting_ctrl, crt_mat)


func apply_display_settings() -> void:
	var mobile_profile: bool = is_mobile_ui()
	var r_scale: float = clampf(float(settings.get("gfx_render_scale", settings.get("render_scale", 0.60 if mobile_profile else 0.90))), 0.42 if mobile_profile else 0.55, 1.0)
	var u_scale: float = clampf(float(settings.get("ui_scale", 1.0)), 0.85, 1.20)
	if get_viewport() != null:
		r_scale = DeviceParityManager.get_capped_3d_scale(r_scale, get_viewport().get_visible_rect().size, mobile_profile)
		get_viewport().scaling_3d_scale = r_scale
	if get_tree() != null and get_tree().root != null:
		get_tree().root.content_scale_factor = u_scale
	Engine.max_fps = int(settings.get("fps_limit", 60))

	if DisplayServer.get_name() == "headless":
		display_settings_applied.emit()
		return

	if is_mobile_platform():
		# Disable Vulkan FIFO VSync on 120 Hz mobile displays to prevent 120/3 = 40 FPS lock; pace via Engine.max_fps
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = mobile_fps_limit
		display_settings_applied.emit()
		return

	var vsync_on: bool = bool(settings.get("vsync", true))
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED
	)

	var win_mode: int = clampi(int(settings.get("window_mode", 0)), 0, 2)
	var screen_idx: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)

	if win_mode == 0:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif win_mode == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var req: Vector2i = parse_resolution(str(settings.get("resolution", "1920x1080")))
		var fitted: Vector2i = clamp_window_size_to_usable(req, usable.size)
		DisplayServer.window_set_size(fitted)
		var pos: Vector2i = usable.position + (usable.size - fitted) / 2
		DisplayServer.window_set_position(pos)

	display_settings_applied.emit()


func set_difficulty(preset: DifficultyPreset) -> void:
	current_difficulty = clampi(int(preset), int(DifficultyPreset.EASY), int(DifficultyPreset.NIGHTMARE)) as DifficultyPreset
	stats["difficulty"] = get_difficulty_name(current_difficulty)
	save_settings()
	difficulty_changed.emit(current_difficulty)


func get_difficulty_name(preset: DifficultyPreset = current_difficulty) -> String:
	match preset:
		DifficultyPreset.EASY: return LocalizationManager.t("diff_easy")
		DifficultyPreset.STANDARD: return LocalizationManager.t("diff_standard")
		DifficultyPreset.HARD: return LocalizationManager.t("diff_hard")
		DifficultyPreset.NIGHTMARE: return LocalizationManager.t("diff_nightmare")
	return LocalizationManager.t("diff_standard")


func _get_difficulty_role(preset: DifficultyPreset) -> String:
	match preset:
		DifficultyPreset.EASY: return LocalizationManager.t("role_easy")
		DifficultyPreset.STANDARD: return LocalizationManager.t("role_standard")
		DifficultyPreset.HARD: return LocalizationManager.t("role_hard")
		DifficultyPreset.NIGHTMARE: return LocalizationManager.t("role_nightmare")
	return LocalizationManager.t("role_standard")


func get_difficulty_description(preset: DifficultyPreset = current_difficulty) -> String:
	var p: Dictionary = DIFFICULTY_DATA.get(preset, DIFFICULTY_DATA[DifficultyPreset.STANDARD]) as Dictionary
	var task_pct: int = int(round((float(p["task_time_mult"]) - 1.0) * 100.0))
	var task_str: String = ("+%d%%" % task_pct) if task_pct >= 0 else ("%d%%" % task_pct)
	return LocalizationManager.t("diff_desc", [
		float(p["speed_mult"]),
		float(p["hearing_mult"]),
		float(p["battery_drain_mult"]),
		task_str,
	])


func get_difficulty_card_text(preset: DifficultyPreset = current_difficulty) -> String:
	var p: Dictionary = DIFFICULTY_DATA.get(preset, DIFFICULTY_DATA[DifficultyPreset.STANDARD]) as Dictionary
	var beam_str: String = LocalizationManager.t("diff_off") if float(p["flashlight_beam_range"]) <= 0.01 else ("%.1f m" % float(p["flashlight_beam_range"]))
	return LocalizationManager.t("diff_card", [
		_get_difficulty_role(preset),
		float(p["alert_delay"]),
		float(p["hearing_mult"]),
		int(round(float(p["wall_penetration"]) * 100.0)),
		float(p["aggression_gain_mult"]),
		int(round(float(p["locker_check_chance"]) * 100.0)),
		int(round(float(p["stalk_chance"]) * 100.0)),
		beam_str,
	])


func get_effective_modifiers() -> Dictionary:
	var p: Dictionary = DIFFICULTY_DATA.get(current_difficulty, DIFFICULTY_DATA[DifficultyPreset.STANDARD]) as Dictionary
	var shift_cfg: Dictionary = ShiftCampaignData.get_shift_config(shift_level)
	var prog: float = clampf(float(shift_level - 1) / 9.0, 0.0, 1.35)
	var speed_mult: float = float(p["speed_mult"])
	var h_mult: float = float(p["hearing_mult"])
	var v_mult: float = float(p["vision_mult"])
	var b_drain_mult: float = float(p["battery_drain_mult"])
	var t_mult: float = float(p["task_time_mult"])
	var grace: float = float(p["grace_period"])
	var base_tl: float = float(shift_cfg["time_limit"])
	var time_limit: float = 0.0
	if base_tl > 0.0:
		if current_difficulty == DifficultyPreset.EASY:
			time_limit = 510.0
		elif current_difficulty == DifficultyPreset.NIGHTMARE:
			time_limit = 405.0
		else:
			time_limit = base_tl

	var relentless: bool = has_mutator("mut_relentless")
	var rel_speed: float = 1.15 if relentless else 1.0
	var rel_aggr: float = 55.0 if relentless else 0.0

	return {
		"patrol_speed": clampf(2.4 * speed_mult * (1.0 + 0.28 * prog) * rel_speed, 1.8, 4.30),
		"investigate_speed": clampf(3.8 * speed_mult * (1.0 + 0.26 * prog) * rel_speed, 2.8, 5.80),
		"chase_speed": clampf(5.15 * speed_mult * (1.0 + 0.14 * prog) * rel_speed, 4.1, 6.75),
		"hearing_mult": h_mult * (1.0 + 0.30 * prog),
		"wall_penetration": float(p["wall_penetration"]),
		"vision_mult": v_mult * (1.0 + 0.25 * prog),
		"flashlight_beam_range": float(p["flashlight_beam_range"]),
		"alert_delay": float(p["alert_delay"]),
		"search_probes": int(p["search_probes"]),
		"locker_check_chance": clampf(float(p["locker_check_chance"]) + 0.18 * prog + float(shift_cfg["locker_bonus"]), 0.0, 0.95),
		"stalk_chance": clampf(float(p["stalk_chance"]) + 0.18 * prog + float(shift_cfg["stalk_bonus"]), 0.0, 0.95),
		"aggression_gain_mult": float(p["aggression_gain_mult"]) * (1.0 + 0.10 * prog),
		"max_battery": clampf(100.0 - prog * 35.0 * b_drain_mult, 50.0, 100.0) * (1.25 if has_upgrade("reinforced_cell") else 1.0),
		"battery_drain": 0.75 * b_drain_mult * float(shift_cfg["battery_drain_bonus"]),
		"task_time_mult": t_mult * (0.85 if has_upgrade("task_accelerator") else 1.0),
		"grace_period": maxf(4.0, grace * float(shift_cfg["grace_mult"])),
		"start_aggression": maxf(float(shift_cfg["start_aggression"]), rel_aggr),
		"task_noise_mult": float(shift_cfg["task_noise_mult"]),
		"flicker_intensity": float(shift_cfg["flicker_intensity"]),
		"valve_time_mult": float(shift_cfg["valve_time_mult"]),
		"valve_noise_bonus": float(shift_cfg["valve_noise_bonus"]),
		"zone_heat_mult": float(shift_cfg["zone_heat_mult"]),
		"cold_storage_bias": float(shift_cfg["cold_storage_bias"]),
		"time_limit": time_limit,
		"airlock_hold": float(shift_cfg["airlock_hold"]),
		"brownout": bool(shift_cfg["brownout"]),
		"brownout_min": float(shift_cfg["brownout_min"]),
		"brownout_max": float(shift_cfg["brownout_max"]),
		"brownout_dur": float(shift_cfg["brownout_dur"]),
		"sensor_glitch": bool(shift_cfg["sensor_glitch"]),
		"glitch_min": float(shift_cfg["glitch_min"]),
		"glitch_max": float(shift_cfg["glitch_max"]),
		"glitch_dur": float(shift_cfg["glitch_dur"]),
		"emergency_red": bool(shift_cfg["emergency_red"]),
		"cold_fog_boost": float(shift_cfg["cold_fog_boost"]),
	}


func is_assist_active() -> bool:
	if shift_level <= 1:
		return true
	return bool(settings.get("assist_enabled", false))


func set_assist_enabled(enabled: bool) -> void:
	settings["assist_enabled"] = enabled
	save_settings()
	assist_setting_changed.emit(is_assist_active())


func has_cli_skip_intro() -> bool:
	return ("--skip-intro" in OS.get_cmdline_args()) or ("--skip-intro" in OS.get_cmdline_user_args())


func should_auto_play_launch_cutscene() -> bool:
	return intro_cutscene_replay_mode or (not launch_cutscene_played_this_run and not skip_launch_cutscene and not has_cli_skip_intro())


func set_skip_launch_cutscene(enabled: bool) -> void:
	skip_launch_cutscene = enabled
	save_settings()


func replay_launch_cutscene() -> void:
	intro_cutscene_replay_mode = true
	set_cursor_captured_safe(false)
	var stm: Node = get_node_or_null("/root/SceneTransitionManager")
	if stm != null and stm.has_method("transition_to"):
		stm.call("transition_to", "intro_cutscene")
	else:
		get_tree().change_scene_to_file("res://scenes/cutscene/engine_intro_cutscene.tscn")


func start_shift(target_shift: int) -> void:
	shift_level = maxi(1, target_shift)
	start_new_shift(false)


func start_new_shift(increment_difficulty: bool = false) -> void:
	if increment_difficulty:
		shift_level += 1
	var fresh_seed: int = int(abs(Time.get_ticks_usec() ^ randi())) % 2000000000
	if fresh_seed == 0 or fresh_seed == current_shift_seed:
		fresh_seed = (current_shift_seed + 7919) % 2000000000 + 1
	current_shift_seed = fresh_seed
	flashlight_on_seconds = 0.0
	new_lore_this_shift = 0
	_crawlway_uses_this_shift = 0
	last_shift_summary.clear()
	pick_bonus_protocol()
	stats = {
		"elapsed_time": 0.0,
		"noise_alerts": 0,
		"detections": 0,
		"flashlight_on_seconds": 0.0,
		"shift_level": shift_level,
		"difficulty": get_difficulty_name(current_difficulty),
		"game_over_reason": "captured",
	}
	get_tree().paused = false
	current_shift_layout = ShiftRandomizer.generate_shift_layout(shift_level, current_shift_seed, active_mutators)
	TaskManager.configure_from_layout(current_shift_layout)
	var cur: Node = get_tree().current_scene
	if cur != null and cur.has_method("reset_shift_in_place"):
		cur.call("reset_shift_in_place", shift_level, current_shift_seed)
		set_state(GameState.PLAYING)
		return
	var stm: Node = get_node_or_null("/root/SceneTransitionManager")
	if stm != null and stm.has_method("transition_to"):
		stm.call("transition_to", "game")
	else:
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	set_state(GameState.PLAYING)


func start_coop_shift_local(target_shift: int, diff_preset: int, rng_seed: int, mutators: Array = []) -> void:
	shift_level = maxi(1, target_shift)
	current_difficulty = clampi(diff_preset, int(DifficultyPreset.EASY), int(DifficultyPreset.NIGHTMARE)) as DifficultyPreset
	set_active_mutators_list(mutators)
	current_shift_seed = rng_seed if rng_seed != 0 else 1
	flashlight_on_seconds = 0.0
	new_lore_this_shift = 0
	_crawlway_uses_this_shift = 0
	last_shift_summary.clear()
	pick_bonus_protocol(current_shift_seed)
	stats = {
		"elapsed_time": 0.0,
		"noise_alerts": 0,
		"detections": 0,
		"flashlight_on_seconds": 0.0,
		"shift_level": shift_level,
		"difficulty": get_difficulty_name(current_difficulty),
		"game_over_reason": "captured",
	}
	get_tree().paused = false
	current_shift_layout = ShiftRandomizer.generate_shift_layout(shift_level, current_shift_seed, active_mutators)
	TaskManager.configure_from_layout(current_shift_layout)
	var cur: Node = get_tree().current_scene
	if cur != null and cur.has_method("reset_shift_in_place"):
		cur.call("reset_shift_in_place", shift_level, current_shift_seed)
		set_state(GameState.PLAYING)
		return
	var stm: Node = get_node_or_null("/root/SceneTransitionManager")
	if stm != null and stm.has_method("transition_to"):
		stm.call("transition_to", "game")
	else:
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	set_state(GameState.PLAYING)


func set_player_nickname(nick: String) -> void:
	var clean: String = nick.strip_edges().left(16)
	if clean == "":
		return
	player_nickname = clean
	if NetworkManager != null:
		NetworkManager.local_nickname = clean
	save_settings()


func trigger_victory() -> void:
	if current_state == GameState.VICTORY or current_state == GameState.GAME_OVER:
		return
	if NetworkManager.is_online():
		if not NetworkManager.is_authority():
			return
		var alive_cnt: int = NetworkManager.get_alive_peer_ids().size()
		var total_cnt: int = maxi(1, NetworkManager.players.size())
		stats["survived_count"] = alive_cnt
		stats["total_players"] = total_cnt
		_apply_shift_end_local(true, "victory", stats, {})
		_rpc_sync_shift_end.rpc(true, "victory", stats.duplicate(), last_shift_summary.duplicate())
		return
	_apply_shift_end_local(true, "victory", stats, {})


func trigger_game_over(reason: String = "captured") -> void:
	if current_state == GameState.VICTORY or current_state == GameState.GAME_OVER:
		return
	stats["game_over_reason"] = reason
	if NetworkManager.is_online():
		if not NetworkManager.is_authority():
			return
		var alive_cnt: int = NetworkManager.get_alive_peer_ids().size()
		var total_cnt: int = maxi(1, NetworkManager.players.size())
		stats["survived_count"] = alive_cnt
		stats["total_players"] = total_cnt
		_apply_shift_end_local(false, reason, stats, {})
		_rpc_sync_shift_end.rpc(false, reason, stats.duplicate(), last_shift_summary.duplicate())
		return
	_apply_shift_end_local(false, reason, stats, {})


func _apply_shift_end_local(victory: bool, reason: String, synced_stats: Dictionary, synced_summary: Dictionary) -> void:
	if current_state == GameState.VICTORY or current_state == GameState.GAME_OVER:
		return
	stats = synced_stats.duplicate()
	stats["game_over_reason"] = reason
	if victory:
		if shift_level <= 1:
			first_shift_completed = true
		if shift_level > best_shift_completed:
			best_shift_completed = shift_level
		max_unlocked_shift = maxi(max_unlocked_shift, mini(shift_level + 1, 11))
		if shift_level >= ShiftCampaignData.MAX_CAMPAIGN_SHIFT:
			campaign_completed = true
			if get_collected_lore_count() >= 8:
				true_ending_unlocked = true
	if synced_summary.is_empty():
		evaluate_shift_result(victory)
	else:
		last_shift_summary = synced_summary.duplicate()
		var earned: int = int(last_shift_summary.get("credits_earned", 0))
		if earned > 0 and not NetworkManager.is_authority():
			credits += earned
			last_shift_summary["credits_total"] = credits
			credits_changed.emit(credits)
	if victory:
		unlock_achievement("ach_first_shift")
		if shift_level >= ShiftCampaignData.MAX_CAMPAIGN_SHIFT:
			unlock_achievement("ach_campaign_end")
			if true_ending_unlocked:
				unlock_achievement("ach_true_ending")
		if str(last_shift_summary.get("rank", "")) == "S":
			unlock_achievement("ach_rank_s")
		if int(stats.get("detections", 0)) == 0:
			unlock_achievement("ach_ghost")
		if not active_mutators.is_empty():
			unlock_achievement("ach_mutator_win")
	save_settings()
	set_state(GameState.VICTORY if victory else GameState.GAME_OVER)
	shift_ended.emit(victory, stats.duplicate())


@rpc("authority", "call_local", "reliable")
func _rpc_sync_shift_end(victory: bool, reason: String, synced_stats: Dictionary, synced_summary: Dictionary) -> void:
	if multiplayer.is_server():
		return
	_apply_shift_end_local(victory, reason, synced_stats, synced_summary)


func register_noise_alert() -> void:
	stats["noise_alerts"] = int(stats["noise_alerts"]) + 1


func register_detection() -> void:
	stats["detections"] = int(stats["detections"]) + 1


func set_state(new_state: GameState) -> void:
	if current_state == new_state:
		_apply_mouse_mode(new_state)
		return
	current_state = new_state
	get_tree().paused = (new_state == GameState.PAUSED and not NetworkManager.is_online())
	_apply_mouse_mode(new_state)
	state_changed.emit(new_state)


func _apply_mouse_mode(state: GameState) -> void:
	set_cursor_captured_safe(state == GameState.PLAYING)
