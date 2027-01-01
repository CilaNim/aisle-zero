class_name MobileHUD
extends Control

var _safe: SafeAreaMargin
var fps_label: Label
var _goal_pill_lbl: Label
var _task_drawer: PanelContainer
var _task_vbox: VBoxContainer
var _book_btn: Button
var _pause_btn: Button
var _prompt_lbl: Label
var _hold_bar: ProgressBar
var _noise_lbl: Label
var _sensor_lbl: Label
var _bat_lbl: Label
var _stamina_bar: ProgressBar
var _stealth_lbl: Label
var _temp_lbl: Label
var _keycard_lbl: Label
var _countdown_lbl: Label
var _alert_panel: PanelContainer
var _alert_lbl: Label
var _hint_panel: PanelContainer
var _hint_lbl: Label
var _breath_panel: PanelContainer
var _breath_bar: ProgressBar
var _dispatch_panel: PanelContainer
var _dispatch_lbl: Label
var _squad_vbox: VBoxContainer
var _squad_panel: PanelContainer
var _briefing_panel: PanelContainer
var _briefing_lbl: Label

var _drawer_open: bool = false
var _alert_timer: float = 0.0
var _dispatch_timer: float = 0.0
var _fps_accum_f: int = 0
var _fps_accum_s: float = 0.0
var _fps_timer: float = 0.0
var _last_fps_str: String = ""
var _last_bat: int = -1
var _last_sta: int = -1
var _last_db: int = -999
var _last_status: String = ""
var _last_stealth: int = -1
var _last_temp: int = -999
var _last_kc: int = -1
var _last_sec: int = -1
var _clamp_warn: bool = false


func _ready() -> void:
	add_to_group("hud_ui")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	TaskManager.task_updated.connect(_on_task_updated)
	TaskManager.all_tasks_completed.connect(_refresh_tasks)
	if TaskManager.has_signal("tasks_reconfigured"):
		TaskManager.connect("tasks_reconfigured", _refresh_tasks)
	GameManager.state_changed.connect(_on_game_state_changed)
	LocalizationManager.language_changed.connect(_on_language_changed)
	NetworkManager.lobby_updated.connect(_on_lobby_updated)
	NetworkManager.player_status_changed.connect(_on_player_status_changed)
	refresh_texts()
	refresh_fps_visibility()


func _exit_tree() -> void:
	if TaskManager != null:
		if TaskManager.task_updated.is_connected(_on_task_updated):
			TaskManager.task_updated.disconnect(_on_task_updated)
		if TaskManager.all_tasks_completed.is_connected(_refresh_tasks):
			TaskManager.all_tasks_completed.disconnect(_refresh_tasks)
		if TaskManager.has_signal("tasks_reconfigured") and TaskManager.is_connected("tasks_reconfigured", _refresh_tasks):
			TaskManager.disconnect("tasks_reconfigured", _refresh_tasks)
	if GameManager != null and GameManager.state_changed.is_connected(_on_game_state_changed):
		GameManager.state_changed.disconnect(_on_game_state_changed)
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)
	if NetworkManager != null:
		if NetworkManager.lobby_updated.is_connected(_on_lobby_updated):
			NetworkManager.lobby_updated.disconnect(_on_lobby_updated)
		if NetworkManager.player_status_changed.is_connected(_on_player_status_changed):
			NetworkManager.player_status_changed.disconnect(_on_player_status_changed)


func _on_task_updated(_id: String, _ok: bool) -> void:
	_refresh_tasks()


func _on_game_state_changed(st: GameManager.GameState) -> void:
	visible = (st != GameManager.GameState.JUMPSCARE)


func _on_language_changed(_l: String) -> void:
	refresh_texts()


func _on_lobby_updated(_p: Dictionary) -> void:
	_refresh_squad()


func _on_player_status_changed(_id: int, _al: bool) -> void:
	_refresh_squad()


func _sb(bg: Color, br: Color, lw: int = 1) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	return s


func _build_ui() -> void:
	_safe = SafeAreaMargin.new()
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe)

	var overlay: Control = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe.add_child(overlay)

	# Top-left: compact FPS + single-line goal pill
	var tl: VBoxContainer = VBoxContainer.new()
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.position = Vector2(8.0, 6.0)
	tl.add_theme_constant_override("separation", 6)
	overlay.add_child(tl)

	fps_label = Label.new()
	fps_label.name = "FpsLabel"
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label.add_theme_font_size_override("font_size", 16)
	fps_label.modulate = Color("#5fd987")
	tl.add_child(fps_label)

	var goal_panel: PanelContainer = PanelContainer.new()
	goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.78), Color("#d99b26"), 3))
	tl.add_child(goal_panel)
	_goal_pill_lbl = Label.new()
	_goal_pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_pill_lbl.add_theme_font_size_override("font_size", 16)
	_goal_pill_lbl.modulate = Color("#eceef2")
	goal_panel.add_child(_goal_pill_lbl)

	_task_drawer = PanelContainer.new()
	_task_drawer.visible = false
	_task_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_task_drawer.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.90), Color("#3c434d"), 2))
	tl.add_child(_task_drawer)
	_task_vbox = VBoxContainer.new()
	_task_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_task_drawer.add_child(_task_vbox)

	# Top-right: BOOK + PAUSE (78x78 touch-friendly, zero overlap with MobileControls!)
	var tr: HBoxContainer = HBoxContainer.new()
	tr.name = "TopRightHudBtns"
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -176.0
	tr.offset_right = -8.0
	tr.offset_top = 6.0
	tr.offset_bottom = 84.0
	tr.add_theme_constant_override("separation", 10)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(tr)

	_book_btn = Button.new()
	_book_btn.name = "MobileBookBtn"
	_book_btn.text = "BOOK"
	_book_btn.focus_mode = Control.FOCUS_NONE
	_book_btn.custom_minimum_size = Vector2(78.0, 78.0)
	_book_btn.add_theme_font_size_override("font_size", 16)
	_book_btn.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.09, 0.13, 0.80), Color("#4ae8ff"), 2))
	_book_btn.pressed.connect(func() -> void:
		for n: Node in get_tree().get_nodes_in_group("manual_book_ui"):
			if n.has_method("open_manual"):
				n.call("open_manual", 0)
	)
	tr.add_child(_book_btn)

	_pause_btn = Button.new()
	_pause_btn.name = "MobilePauseBtn"
	_pause_btn.text = "II"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.custom_minimum_size = Vector2(78.0, 78.0)
	_pause_btn.add_theme_font_size_override("font_size", 26)
	_pause_btn.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.09, 0.12, 0.80), Color("#d99b26"), 2))
	_pause_btn.pressed.connect(func() -> void:
		for n: Node in get_tree().get_nodes_in_group("pause_menu_ui"):
			if n.has_method("open_from_os_pause"):
				n.call("open_from_os_pause")
	)
	tr.add_child(_pause_btn)

	# Top-center: Countdown & Alerts
	var tc: VBoxContainer = VBoxContainer.new()
	tc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tc.offset_left = 360.0
	tc.offset_right = -210.0
	tc.offset_top = 8.0
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_theme_constant_override("separation", 6)
	overlay.add_child(tc)

	_countdown_lbl = Label.new()
	_countdown_lbl.visible = false
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 22)
	_countdown_lbl.modulate = Color("#f6c756")
	tc.add_child(_countdown_lbl)

	_alert_panel = PanelContainer.new()
	_alert_panel.visible = false
	_alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_panel.add_theme_stylebox_override("panel", _sb(Color(0.14, 0.03, 0.03, 0.88), Color("#ff473d"), 3))
	tc.add_child(_alert_panel)
	_alert_lbl = Label.new()
	_alert_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert_lbl.add_theme_font_size_override("font_size", 18)
	_alert_panel.add_child(_alert_lbl)

	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.84), Color("#d99b26"), 3))
	tc.add_child(_hint_panel)
	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.add_theme_font_size_override("font_size", 16)
	_hint_panel.add_child(_hint_lbl)

	# Bottom-left telemetry pill above joystick zone
	var tel: PanelContainer = PanelContainer.new()
	tel.name = "MobileTelemetry"
	tel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tel.offset_left = 8.0
	tel.offset_top = 110.0
	tel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.70), Color("#3c4b5f"), 2))
	overlay.add_child(tel)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 3)
	tel.add_child(tv)

	_bat_lbl = Label.new()
	_bat_lbl.add_theme_font_size_override("font_size", 15)
	tv.add_child(_bat_lbl)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(180.0, 10.0)
	_stamina_bar.show_percentage = false
	tv.add_child(_stamina_bar)
	_noise_lbl = Label.new()
	_noise_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(_noise_lbl)
	_sensor_lbl = Label.new()
	_sensor_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(_sensor_lbl)
	_stealth_lbl = Label.new()
	_stealth_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(_stealth_lbl)
	_temp_lbl = Label.new()
	_temp_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(_temp_lbl)
	_keycard_lbl = Label.new()
	_keycard_lbl.visible = false
	_keycard_lbl.add_theme_font_size_override("font_size", 14)
	_keycard_lbl.modulate = Color("#4ae8ff")
	tv.add_child(_keycard_lbl)

	# Squad panel (online only)
	_squad_panel = PanelContainer.new()
	_squad_panel.visible = false
	_squad_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_squad_panel.offset_left = -220.0
	_squad_panel.offset_top = 92.0
	_squad_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.72), Color("#24b8d6"), 2))
	overlay.add_child(_squad_panel)
	_squad_vbox = VBoxContainer.new()
	_squad_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_panel.add_child(_squad_vbox)

	# Center prompt & hold bar
	var cs: VBoxContainer = VBoxContainer.new()
	cs.set_anchors_preset(Control.PRESET_CENTER)
	cs.offset_left = -240.0
	cs.offset_right = 240.0
	cs.offset_top = 34.0
	cs.offset_bottom = 110.0
	cs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(cs)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 20)
	_prompt_lbl.modulate = Color("#f5d27a")
	cs.add_child(_prompt_lbl)
	_hold_bar = ProgressBar.new()
	_hold_bar.visible = false
	_hold_bar.custom_minimum_size = Vector2(240.0, 12.0)
	_hold_bar.show_percentage = false
	cs.add_child(_hold_bar)

	# Breath bar (inside locker)
	_breath_panel = PanelContainer.new()
	_breath_panel.visible = false
	_breath_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_breath_panel.offset_left = -160.0
	_breath_panel.offset_right = 160.0
	_breath_panel.offset_top = 94.0
	_breath_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_breath_panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.08, 0.14, 0.85), Color("#5fbbe8"), 2))
	overlay.add_child(_breath_panel)
	_breath_bar = ProgressBar.new()
	_breath_bar.custom_minimum_size = Vector2(280.0, 18.0)
	_breath_bar.show_percentage = false
	_breath_panel.add_child(_breath_bar)

	# Dispatch subtitle banner
	_dispatch_panel = PanelContainer.new()
	_dispatch_panel.name = "DispatchSubtitlePanel"
	_dispatch_panel.visible = false
	_dispatch_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dispatch_panel.offset_left = 300.0
	_dispatch_panel.offset_right = -360.0
	_dispatch_panel.offset_top = -98.0
	_dispatch_panel.offset_bottom = -12.0
	_dispatch_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.88), Color("#d99b26"), 3))
	overlay.add_child(_dispatch_panel)
	_dispatch_lbl = Label.new()
	_dispatch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_lbl.add_theme_font_size_override("font_size", 16)
	_dispatch_panel.add_child(_dispatch_lbl)

	# Briefing banner
	_briefing_panel = PanelContainer.new()
	_briefing_panel.visible = false
	_briefing_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_briefing_panel.offset_left = -280.0
	_briefing_panel.offset_right = 280.0
	_briefing_panel.offset_top = 128.0
	_briefing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_briefing_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.88), Color("#d99b26"), 3))
	overlay.add_child(_briefing_panel)
	_briefing_lbl = Label.new()
	_briefing_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_briefing_lbl.add_theme_font_size_override("font_size", 16)
	_briefing_panel.add_child(_briefing_lbl)


func get_top_right_button_rects() -> Dictionary:
	var out: Dictionary = {}
	if _book_btn != null and _book_btn.is_visible_in_tree():
		out["book"] = _book_btn.get_global_rect()
	if _pause_btn != null and _pause_btn.is_visible_in_tree():
		out["pause"] = _pause_btn.get_global_rect()
	return out


func _process(delta: float) -> void:
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0 and not _clamp_warn and _alert_panel != null:
			_alert_panel.visible = false
	if _dispatch_timer > 0.0:
		_dispatch_timer -= delta
		if _dispatch_timer <= 0.0:
			hide_dispatch_subtitle()
	if fps_label != null and fps_label.visible:
		_fps_accum_f += 1
		_fps_accum_s += delta
		_fps_timer -= delta
		if _fps_timer <= 0.0:
			_fps_timer = 0.25
			var avg_fps: int = int(round(float(_fps_accum_f) / maxf(0.001, _fps_accum_s)))
			var avg_ms: float = (_fps_accum_s * 1000.0) / maxf(1.0, float(_fps_accum_f))
			_fps_accum_f = 0
			_fps_accum_s = 0.0
			var sc: float = get_viewport().scaling_3d_scale if get_viewport() != null else 1.0
			var txt: String = "%d FPS | %.1f ms | %d%%" % [avg_fps, avg_ms, int(round(sc * 100.0))]
			if txt != _last_fps_str:
				_last_fps_str = txt
				fps_label.text = txt
				fps_label.modulate = Color("#5fd987") if avg_fps >= 55 else (Color("#f5c256") if avg_fps >= 40 else Color("#ff5252"))


func _refresh_tasks() -> void:
	if _goal_pill_lbl == null or _task_vbox == null:
		return
	var done: int = TaskManager.get_completed_count()
	var total: int = TaskManager.get_total_count()
	var next_goal: String = ""
	for ch: Node in _task_vbox.get_children():
		ch.queue_free()
	for tid_v: Variant in TaskManager.tasks.keys():
		var tid: String = str(tid_v)
		var entry: Dictionary = TaskManager.tasks[tid] as Dictionary
		var ok: bool = bool(entry.get("completed", false))
		var label_t: String = PlatformRouter.sanitize_mobile_text(str(entry.get("label", tid)))
		if not ok and next_goal == "":
			next_goal = label_t
		var l: Label = Label.new()
		l.add_theme_font_size_override("font_size", 15)
		l.text = "%s %s" % ["[✓]" if ok else "[ ]", label_t]
		l.modulate = Color("#5fd987") if ok else Color("#dce2e8")
		_task_vbox.add_child(l)
	if next_goal == "":
		next_goal = LocalizationManager.t("hud_airlock_banner")
	_goal_pill_lbl.text = "S%02d [%d/%d] %s" % [GameManager.shift_level, done, total, next_goal]


func _refresh_squad() -> void:
	if _squad_panel == null or _squad_vbox == null:
		return
	var online: bool = NetworkManager.is_online()
	_squad_panel.visible = online
	if not online:
		return
	for ch: Node in _squad_vbox.get_children():
		ch.queue_free()
	for pid_v: Variant in NetworkManager.players.keys():
		var e: Dictionary = NetworkManager.players[pid_v] as Dictionary
		var l: Label = Label.new()
		l.add_theme_font_size_override("font_size", 14)
		l.text = "%s %s" % [str(e.get("name", "P")), "OK" if bool(e.get("alive", true)) else "CCTV"]
		_squad_vbox.add_child(l)


func toggle_clipboard() -> void:
	_drawer_open = not _drawer_open
	if _task_drawer != null:
		_task_drawer.visible = _drawer_open


func refresh_texts() -> void:
	if _book_btn != null:
		_book_btn.text = LocalizationManager.t("mob_book")
	_refresh_tasks()
	_refresh_squad()


func refresh_fps_visibility() -> void:
	if fps_label != null:
		fps_label.visible = bool(GameManager.settings.get("show_fps", true))


func set_prompt(text: String) -> void:
	if _prompt_lbl != null:
		_prompt_lbl.text = PlatformRouter.sanitize_mobile_text(text)


func set_hold_progress(progress: float) -> void:
	if _hold_bar == null:
		return
	_hold_bar.visible = progress >= 0.0 and progress <= 1.0
	if _hold_bar.visible:
		_hold_bar.value = progress * 100.0


func update_player_stats(stamina: float, battery: float, _carrying: bool) -> void:
	var bp: int = int(round(battery))
	if bp != _last_bat:
		_last_bat = bp
		_bat_lbl.text = LocalizationManager.t("hud_battery", [bp])
		_bat_lbl.modulate = Color("#ff473d") if bp < 15 else Color("#d99b26")
	var sp: int = int(round(stamina))
	if sp != _last_sta:
		_last_sta = sp
		_stamina_bar.value = float(sp)


func update_tactical_hud(_is_uv: bool, _flash_cd: float, breath_air: float, inspecting: bool, _holding_breath: bool) -> void:
	if _breath_panel != null:
		_breath_panel.visible = inspecting
		if inspecting and _breath_bar != null:
			_breath_bar.value = clampf(breath_air, 0.0, 100.0)


func update_stealth_hud(state_id: int, _exposure: float, _floor_surface: String) -> void:
	if _stealth_lbl == null or state_id == _last_stealth:
		return
	_last_stealth = state_id
	_stealth_lbl.text = LocalizationManager.t("hud_stealth_hidden" if state_id == 0 else ("hud_stealth_dim" if state_id == 1 else "hud_stealth_exposed"))
	_stealth_lbl.modulate = Color("#4ce08a") if state_id == 0 else (Color("#e0b84c") if state_id == 1 else Color("#ff594d"))


func update_keycard_hud(count: int) -> void:
	if _keycard_lbl == null or count == _last_kc:
		return
	_last_kc = count
	_keycard_lbl.visible = count > 0
	if count > 0:
		_keycard_lbl.text = LocalizationManager.t("hud_keycard_badge", [count])


func update_temperature_hud(temp_c: float, warn_lvl: float) -> void:
	var ti: int = int(round(temp_c * 10.0))
	if _temp_lbl == null or ti == _last_temp:
		return
	_last_temp = ti
	_temp_lbl.text = LocalizationManager.t("hud_temp_c", [temp_c])
	_temp_lbl.modulate = Color("#ff473d") if warn_lvl >= 0.7 else (Color("#f5a623") if warn_lvl >= 0.35 else Color("#7fd6ff"))


func update_acoustic_sensor(current_db: float, status_text: String, _pulse: float) -> void:
	var db_i: int = int(round(current_db))
	if db_i != _last_db:
		_last_db = db_i
		_noise_lbl.text = LocalizationManager.t("hud_noise", [db_i])
	if status_text != _last_status:
		_last_status = status_text
		_sensor_lbl.text = LocalizationManager.t("hud_sensor", [LocalizationManager.t("sensor_" + status_text.to_lower())])


func update_countdown(remaining: float, active: bool) -> void:
	if _countdown_lbl == null:
		return
	_countdown_lbl.visible = active
	if active:
		var s: int = int(ceil(maxf(0.0, remaining)))
		if s != _last_sec:
			_last_sec = s
			_countdown_lbl.text = LocalizationManager.t("hud_countdown", [s / 60, s % 60])


func set_pelengator_targets(_p: Node3D, _e: Node3D) -> void:
	pass


func set_guidance_hint(text: String, is_warning: bool) -> void:
	if _hint_panel == null or _hint_lbl == null:
		return
	if not GameManager.is_assist_active() or text == "":
		_hint_panel.visible = false
		return
	_hint_lbl.text = PlatformRouter.sanitize_mobile_text(text)
	_hint_lbl.modulate = Color("#ff8a80") if is_warning else Color("#ece8de")
	_hint_panel.visible = true


func set_assist_visible(active: bool) -> void:
	if not active and _hint_panel != null:
		_hint_panel.visible = false


func show_intro_alert(text: String, duration: float = 3.5) -> void:
	show_mechanic_alert(text, true, duration)


func show_shift_event_banner(text_key: String, urgent: bool = true) -> void:
	show_mechanic_alert(LocalizationManager.t(text_key), urgent, 3.8)


func show_mechanic_alert(text: String, urgent: bool = false, duration: float = 3.2) -> void:
	if text == "" or _alert_panel == null or _alert_lbl == null:
		return
	_alert_lbl.text = PlatformRouter.sanitize_mobile_text(text)
	_alert_lbl.modulate = Color("#ff6e66") if urgent else Color("#f5c256")
	_alert_panel.visible = true
	_alert_timer = duration


func show_cheat_alert() -> void:
	show_mechanic_alert(LocalizationManager.t("math_cheat_banner"), true, 4.5)


func set_clamp_warning(active: bool) -> void:
	_clamp_warn = active
	if active:
		show_mechanic_alert(LocalizationManager.t("hud_clamp_warning"), true, 1.0)
	elif _alert_timer <= 0.0 and _alert_panel != null:
		_alert_panel.visible = false


func set_signal_spike_warning(active: bool) -> void:
	if active:
		show_mechanic_alert(LocalizationManager.t("hud_signal_spike_warn"), true, 2.0)


func show_dispatch_subtitle(sub_key: String, duration_sec: float) -> void:
	if _dispatch_panel == null or _dispatch_lbl == null:
		return
	_dispatch_lbl.text = PlatformRouter.sanitize_mobile_text(LocalizationManager.t(sub_key))
	_dispatch_panel.visible = true
	_dispatch_timer = maxf(0.8, duration_sec)


func hide_dispatch_subtitle() -> void:
	_dispatch_timer = 0.0
	if _dispatch_panel != null:
		_dispatch_panel.visible = false


func show_shift_briefing() -> void:
	if _briefing_panel == null or _briefing_lbl == null:
		return
	var b: Dictionary = LoreDatabase.get_shift_briefing(GameManager.shift_level)
	_briefing_lbl.text = PlatformRouter.sanitize_mobile_text("%s // %s\n%s" % [str(b["code"]), str(b["headline"]), str(b["text"])])
	_briefing_panel.visible = true


func hide_shift_briefing() -> void:
	if _briefing_panel != null:
		_briefing_panel.visible = false
