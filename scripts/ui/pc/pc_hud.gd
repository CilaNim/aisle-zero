class_name PCHUD
extends Control

var fps_label: Label
var _clipboard_panel: PanelContainer
var _clipboard_title: Label
var _task_vbox: VBoxContainer
var _airlock_banner: Label
var _prompt_lbl: Label
var _hold_bar: ProgressBar
var _carry_hint: Label
var _noise_lbl: Label
var _sensor_lbl: Label
var _bat_lbl: Label
var _flash_mode_lbl: Label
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
var _squad_panel: PanelContainer
var _squad_vbox: VBoxContainer
var _briefing_panel: PanelContainer
var _briefing_lbl: Label

var _clipboard_expanded: bool = true
var _alert_timer: float = 0.0
var _dispatch_timer: float = 0.0
var _clamp_warn: bool = false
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
var _last_uv: int = -1
var _last_cd: int = -1


func _ready() -> void:
	add_to_group("hud_ui")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	TaskManager.task_updated.connect(_on_task_updated)
	TaskManager.all_tasks_completed.connect(_refresh_clipboard)
	if TaskManager.has_signal("tasks_reconfigured"):
		TaskManager.connect("tasks_reconfigured", _refresh_clipboard)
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
		if TaskManager.all_tasks_completed.is_connected(_refresh_clipboard):
			TaskManager.all_tasks_completed.disconnect(_refresh_clipboard)
		if TaskManager.has_signal("tasks_reconfigured") and TaskManager.is_connected("tasks_reconfigured", _refresh_clipboard):
			TaskManager.disconnect("tasks_reconfigured", _refresh_clipboard)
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
	_refresh_clipboard()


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
	s.set_corner_radius_all(2)
	s.set_content_margin_all(10)
	return s


func _build_ui() -> void:
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)

	var overlay: Control = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(overlay)

	# Top-left clipboard ([TAB] toggle)
	_clipboard_panel = PanelContainer.new()
	_clipboard_panel.custom_minimum_size = Vector2(320.0, 0.0)
	_clipboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clipboard_panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.052, 0.072, 0.84), Color("#3c434d"), 3))
	overlay.add_child(_clipboard_panel)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_theme_constant_override("separation", 4)
	_clipboard_panel.add_child(cv)
	_clipboard_title = Label.new()
	_clipboard_title.add_theme_font_size_override("font_size", 15)
	_clipboard_title.modulate = Color("#f5c256")
	cv.add_child(_clipboard_title)
	_task_vbox = VBoxContainer.new()
	_task_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(_task_vbox)
	_airlock_banner = Label.new()
	_airlock_banner.visible = false
	_airlock_banner.add_theme_font_size_override("font_size", 14)
	_airlock_banner.modulate = Color("#5fd987")
	cv.add_child(_airlock_banner)

	# Top-right FPS & Squad
	var tr: VBoxContainer = VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -260.0
	tr.offset_right = 0.0
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(tr)
	fps_label = Label.new()
	fps_label.name = "FpsLabel"
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.add_theme_font_size_override("font_size", 14)
	fps_label.modulate = Color("#5fd987")
	tr.add_child(fps_label)
	_squad_panel = PanelContainer.new()
	_squad_panel.visible = false
	_squad_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.78), Color("#24b8d6"), 2))
	tr.add_child(_squad_panel)
	_squad_vbox = VBoxContainer.new()
	_squad_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_panel.add_child(_squad_vbox)

	# Top-center countdown / alert / hint
	var tc: VBoxContainer = VBoxContainer.new()
	tc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc.offset_left = -280.0
	tc.offset_right = 280.0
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
	_alert_panel.add_child(_alert_lbl)
	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.86), Color("#d99b26"), 3))
	tc.add_child(_hint_panel)
	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_panel.add_child(_hint_lbl)

	# Bottom-left telemetry
	var tel: PanelContainer = PanelContainer.new()
	tel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tel.offset_top = -220.0
	tel.offset_bottom = 0.0
	tel.offset_right = 310.0
	tel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.052, 0.072, 0.82), Color("#3c434d"), 3))
	overlay.add_child(tel)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 3)
	tel.add_child(tv)
	_noise_lbl = Label.new()
	tv.add_child(_noise_lbl)
	_sensor_lbl = Label.new()
	tv.add_child(_sensor_lbl)
	_bat_lbl = Label.new()
	tv.add_child(_bat_lbl)
	_flash_mode_lbl = Label.new()
	_flash_mode_lbl.add_theme_font_size_override("font_size", 13)
	tv.add_child(_flash_mode_lbl)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(240.0, 10.0)
	_stamina_bar.show_percentage = false
	tv.add_child(_stamina_bar)
	_stealth_lbl = Label.new()
	_stealth_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(_stealth_lbl)
	_temp_lbl = Label.new()
	_temp_lbl.add_theme_font_size_override("font_size", 14)
	tv.add_child(_temp_lbl)
	_keycard_lbl = Label.new()
	_keycard_lbl.visible = false
	_keycard_lbl.modulate = Color("#4ae8ff")
	tv.add_child(_keycard_lbl)

	# Center prompt & hold bar + crosshair
	var ch: ColorRect = ColorRect.new()
	ch.color = Color(1.0, 1.0, 1.0, 0.65)
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.offset_left = -2.0
	ch.offset_right = 2.0
	ch.offset_top = -2.0
	ch.offset_bottom = 2.0
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(ch)

	var cs: VBoxContainer = VBoxContainer.new()
	cs.set_anchors_preset(Control.PRESET_CENTER)
	cs.offset_left = -260.0
	cs.offset_right = 260.0
	cs.offset_top = 34.0
	cs.offset_bottom = 110.0
	cs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(cs)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 18)
	_prompt_lbl.modulate = Color("#f5d27a")
	cs.add_child(_prompt_lbl)
	_hold_bar = ProgressBar.new()
	_hold_bar.visible = false
	_hold_bar.custom_minimum_size = Vector2(220.0, 10.0)
	_hold_bar.show_percentage = false
	cs.add_child(_hold_bar)

	_carry_hint = Label.new()
	_carry_hint.visible = false
	_carry_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_carry_hint.offset_left = -260.0
	_carry_hint.offset_right = 260.0
	_carry_hint.offset_top = -42.0
	_carry_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_carry_hint.modulate = Color("#cfd8e3")
	overlay.add_child(_carry_hint)

	_breath_panel = PanelContainer.new()
	_breath_panel.visible = false
	_breath_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_breath_panel.offset_left = -160.0
	_breath_panel.offset_right = 160.0
	_breath_panel.offset_top = -120.0
	_breath_panel.offset_bottom = -80.0
	_breath_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_breath_panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.08, 0.14, 0.85), Color("#5fbbe8"), 2))
	overlay.add_child(_breath_panel)
	_breath_bar = ProgressBar.new()
	_breath_bar.custom_minimum_size = Vector2(280.0, 14.0)
	_breath_bar.show_percentage = false
	_breath_panel.add_child(_breath_bar)

	_dispatch_panel = PanelContainer.new()
	_dispatch_panel.name = "DispatchSubtitlePanel"
	_dispatch_panel.visible = false
	_dispatch_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dispatch_panel.offset_left = 360.0
	_dispatch_panel.offset_right = -360.0
	_dispatch_panel.offset_top = -100.0
	_dispatch_panel.offset_bottom = -20.0
	_dispatch_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.90), Color("#d99b26"), 3))
	overlay.add_child(_dispatch_panel)
	_dispatch_lbl = Label.new()
	_dispatch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_panel.add_child(_dispatch_lbl)

	_briefing_panel = PanelContainer.new()
	_briefing_panel.visible = false
	_briefing_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_briefing_panel.offset_left = -300.0
	_briefing_panel.offset_right = 300.0
	_briefing_panel.offset_top = 110.0
	_briefing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_briefing_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.045, 0.068, 0.88), Color("#d99b26"), 3))
	overlay.add_child(_briefing_panel)
	_briefing_lbl = Label.new()
	_briefing_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_briefing_panel.add_child(_briefing_lbl)


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING and event.is_action_pressed("toggle_clipboard") and not event.is_echo():
		toggle_clipboard()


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
			var txt: String = "FPS: %d | %.1f ms" % [avg_fps, avg_ms]
			if txt != _last_fps_str:
				_last_fps_str = txt
				fps_label.text = txt
				fps_label.modulate = Color("#5fd987") if avg_fps >= 55 else (Color("#f5c256") if avg_fps >= 40 else Color("#ff5252"))


func toggle_clipboard() -> void:
	_clipboard_expanded = not _clipboard_expanded
	_task_vbox.visible = _clipboard_expanded
	_airlock_banner.visible = _clipboard_expanded and TaskManager.are_all_tasks_done()


func _refresh_clipboard() -> void:
	if _clipboard_title == null or _task_vbox == null:
		return
	var done: int = TaskManager.get_completed_count()
	var total: int = TaskManager.get_total_count()
	_clipboard_title.text = LocalizationManager.t("hud_clipboard_title", [GameManager.shift_level, GameManager.get_difficulty_name(), done, total])
	for ch: Node in _task_vbox.get_children():
		ch.queue_free()
	for tid_v: Variant in TaskManager.tasks.keys():
		var tid: String = str(tid_v)
		var entry: Dictionary = TaskManager.tasks[tid] as Dictionary
		var ok: bool = bool(entry.get("completed", false))
		var l: Label = Label.new()
		l.add_theme_font_size_override("font_size", 14)
		l.text = "%s %s" % ["[✓]" if ok else "[ ]", str(entry.get("label", tid))]
		l.modulate = Color("#5fd987") if ok else Color("#d2d6dc")
		_task_vbox.add_child(l)
	_airlock_banner.text = LocalizationManager.t("hud_airlock_banner")
	_airlock_banner.visible = _clipboard_expanded and TaskManager.are_all_tasks_done()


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
		l.text = "[%s] %s — %s" % [str(e.get("platform", "PC")), str(e.get("name", "P")), "OK" if bool(e.get("alive", true)) else "CCTV"]
		_squad_vbox.add_child(l)


func refresh_texts() -> void:
	if _carry_hint != null:
		_carry_hint.text = LocalizationManager.t("hud_carry_hint")
	_refresh_clipboard()
	_refresh_squad()


func refresh_fps_visibility() -> void:
	if fps_label != null:
		fps_label.visible = bool(GameManager.settings.get("show_fps", true))


func set_prompt(text: String) -> void:
	if _prompt_lbl != null:
		_prompt_lbl.text = text


func set_hold_progress(progress: float) -> void:
	if _hold_bar == null:
		return
	_hold_bar.visible = progress >= 0.0 and progress <= 1.0
	if _hold_bar.visible:
		_hold_bar.value = progress * 100.0


func update_player_stats(stamina: float, battery: float, carrying: bool) -> void:
	var bp: int = int(round(battery))
	if bp != _last_bat:
		_last_bat = bp
		_bat_lbl.text = LocalizationManager.t("hud_battery", [bp])
		_bat_lbl.modulate = Color("#ff473d") if bp < 15 else Color("#d99b26")
	var sp: int = int(round(stamina))
	if sp != _last_sta:
		_last_sta = sp
		_stamina_bar.value = float(sp)
	if _carry_hint != null:
		_carry_hint.visible = carrying


func update_tactical_hud(is_uv: bool, flash_cd: float, breath_air: float, inspecting: bool, _holding_breath: bool) -> void:
	var uvi: int = 1 if is_uv else 0
	var cdi: int = 0 if flash_cd <= 0.05 else int(ceil(flash_cd))
	if uvi != _last_uv or cdi != _last_cd:
		_last_uv = uvi
		_last_cd = cdi
		var mtxt: String = LocalizationManager.t("hud_flash_uv" if is_uv else "hud_flash_white")
		var cdtxt: String = LocalizationManager.t("hud_flash_ready") if cdi == 0 else LocalizationManager.t("hud_flash_cd", [cdi])
		_flash_mode_lbl.text = LocalizationManager.t("hud_flash_mode_line", [mtxt, cdtxt])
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
	_hint_lbl.text = text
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
	_alert_lbl.text = text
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
	if _dispatch_panel != null and _dispatch_lbl != null:
		_dispatch_lbl.text = LocalizationManager.t(sub_key)
		_dispatch_panel.visible = true
		_dispatch_timer = maxf(0.8, duration_sec)


func hide_dispatch_subtitle() -> void:
	_dispatch_timer = 0.0
	if _dispatch_panel != null:
		_dispatch_panel.visible = false


func show_shift_briefing() -> void:
	if _briefing_panel != null and _briefing_lbl != null:
		var b: Dictionary = LoreDatabase.get_shift_briefing(GameManager.shift_level)
		_briefing_lbl.text = "%s // %s\n%s" % [str(b["code"]), str(b["headline"]), str(b["text"])]
		_briefing_panel.visible = true


func hide_shift_briefing() -> void:
	if _briefing_panel != null:
		_briefing_panel.visible = false
