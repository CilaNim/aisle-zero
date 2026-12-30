class_name HUDController
extends Control

@onready var clipboard_panel: PanelContainer = $SafeMargin/TopLeftAnchor/ClipboardPanel
@onready var clipboard_title: Label = $SafeMargin/TopLeftAnchor/ClipboardPanel/Margin/VBox/TitleLabel
@onready var assist_badge: Label = $SafeMargin/TopLeftAnchor/ClipboardPanel/Margin/VBox/AssistBadgeLabel
@onready var task_list_vbox: VBoxContainer = $SafeMargin/TopLeftAnchor/ClipboardPanel/Margin/VBox/TaskList
@onready var protocol_label: Label = $SafeMargin/TopLeftAnchor/ClipboardPanel/Margin/VBox/ProtocolLabel
@onready var airlock_banner: Label = $SafeMargin/TopLeftAnchor/ClipboardPanel/Margin/VBox/AirlockBanner
@onready var countdown_panel: PanelContainer = $SafeMargin/TopCenterVBox/CountdownPanel
@onready var countdown_label: Label = $SafeMargin/TopCenterVBox/CountdownPanel/Margin/CountdownLabel
@onready var hint_panel: PanelContainer = $SafeMargin/TopCenterVBox/HintPanel
@onready var hint_label: Label = $SafeMargin/TopCenterVBox/HintPanel/Margin/HintLabel
@onready var intro_alert_panel: PanelContainer = $SafeMargin/TopCenterVBox/IntroAlertPanel
@onready var intro_alert_label: Label = $SafeMargin/TopCenterVBox/IntroAlertPanel/Margin/IntroAlertLabel

@onready var prompt_label: Label = $CenterStack/PromptLabel
@onready var hold_bar: ProgressBar = $CenterStack/HoldProgressBar
@onready var carry_hint: Label = $SafeMargin/CarryHintLabel

@onready var telemetry_panel: PanelContainer = $SafeMargin/BottomLeftAnchor/TelemetryPanel
@onready var noise_label: Label = $SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox/NoiseLabel
@onready var sensor_label: Label = $SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox/SensorLabel
@onready var battery_label: Label = $SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox/BatteryLabel
@onready var flash_mode_label: Label = $SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox/FlashModeLabel
@onready var stamina_title: Label = $SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox/StaminaTitle
@onready var stamina_bar: ProgressBar = $SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox/StaminaBar
@onready var breath_panel: PanelContainer = $BreathPanel
@onready var breath_label: Label = $BreathPanel/Margin/VBox/BreathLabel
@onready var breath_bar: ProgressBar = $BreathPanel/Margin/VBox/BreathBar
@onready var pelengator_arc: Control = $PelengatorArc
@onready var fps_label: Label = $SafeMargin/FpsLabel
@onready var squad_panel: PanelContainer = $SafeMargin/SquadPanel
@onready var squad_vbox: VBoxContainer = $SafeMargin/SquadPanel/Margin/SquadVBox
@onready var briefing_panel: PanelContainer = $SafeMargin/BriefingPanel
@onready var briefing_code_label: Label = $SafeMargin/BriefingPanel/Margin/VBox/CodeLabel
@onready var briefing_text_label: Label = $SafeMargin/BriefingPanel/Margin/VBox/TextLabel
@onready var lore_toast_panel: PanelContainer = $SafeMargin/LoreToastPanel
@onready var lore_toast_label: Label = $SafeMargin/LoreToastPanel/Margin/ToastLabel

var _clipboard_expanded: bool = true
var _task_labels: Dictionary = {}
var _intro_alert_timer: float = 0.0
var _lore_toast_timer: float = 0.0
var _fps_timer: float = 0.0
var _fps_accum_frames: int = 0
var _fps_accum_sec: float = 0.0
var _smooth_ms: float = 16.7
var _max_ms_window: float = 16.7
var _max_ms_display: float = 16.7
var _last_db: float = 0.0
var _last_status: String = "CLEAR"
var _last_battery: float = 100.0
var _countdown_remaining: float = 0.0
var _countdown_active: bool = false
var _clamp_warning_active: bool = false
var _alert_time_accum: float = 0.0
var _tactical_is_uv: bool = false
var _tactical_flash_cd: float = 0.0
var _tactical_breath_air: float = 1.0
var _tactical_inspecting: bool = false
var _tactical_holding_breath: bool = false
var _breath_fill_style: StyleBoxFlat = null
var _pelengator_player: Node3D = null
var _pelengator_entity: Node3D = null
var _pelengator_angle: float = 0.0
var _pelengator_alpha: float = 0.0
var _proto_timer: float = 0.0
var _last_proto_str: String = ""
var _last_fps_str: String = ""
var _last_battery_pct: int = -1
var _last_stamina_pct: int = -1
var _last_noise_db: int = -999
var _last_sensor_key: String = ""
var _last_timer_sec: int = -1
var _last_overload_sec: int = -1
var _last_uv_state: int = -1
var _last_carrying: int = -1
var _mic_label: Label = null
var _stealth_label: Label = null
var _keycard_label: Label = null
var _last_stealth_state: int = -1
var _last_keycard_count: int = -1
var _temp_label: Label = null
var _last_temp_int: int = -999
var _signal_spike_active: bool = false
var _pelengator_retry_timer: float = 0.0
var _dispatch_panel: PanelContainer = null
var _dispatch_header_label: Label = null
var _dispatch_body_label: Label = null
var _dispatch_sub_key: String = ""
var _dispatch_sub_timer: float = 0.0


func _ready() -> void:
	add_to_group("hud_ui")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fps_label != null:
		fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_styles()
	_rebuild_tasks()
	TaskManager.task_updated.connect(_on_task_updated)
	TaskManager.all_tasks_completed.connect(_on_all_tasks_completed)
	if TaskManager.has_signal("tasks_reconfigured"):
		TaskManager.connect("tasks_reconfigured", func() -> void:
			_rebuild_tasks()
			_refresh_clipboard()
		)
	GameManager.difficulty_changed.connect(_on_difficulty_changed)
	GameManager.state_changed.connect(_on_game_state_changed)
	GameManager.lore_collected.connect(_on_lore_collected)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	NetworkManager.lobby_updated.connect(func(_p: Dictionary) -> void: _refresh_squad_panel())
	NetworkManager.player_status_changed.connect(_on_net_player_status_changed)
	NetworkManager.team_cctv_ping.connect(_on_team_cctv_ping)
	visible = GameManager.current_state != GameManager.GameState.JUMPSCARE
	prompt_label.text = ""
	hold_bar.visible = false
	carry_hint.visible = false
	hint_panel.visible = false
	intro_alert_panel.visible = false
	lore_toast_panel.visible = false
	if breath_panel != null:
		breath_panel.visible = false
	if pelengator_arc != null:
		pelengator_arc.draw.connect(_on_pelengator_draw)
	_build_mic_indicator()
	_build_stealth_indicators()
	_build_dispatch_subtitle_panel()
	refresh_texts()
	show_shift_briefing()
	refresh_fps_visibility()


func refresh_texts() -> void:
	_last_fps_str = ""
	_last_battery_pct = -1
	_last_stamina_pct = -1
	_last_noise_db = -999
	_last_sensor_key = ""
	_last_timer_sec = -1
	_last_overload_sec = -1
	_last_uv_state = -1
	_last_proto_str = ""
	_last_carrying = -1
	_last_stealth_state = -1
	_last_keycard_count = -1
	assist_badge.text = LocalizationManager.t("hud_assist_badge")
	assist_badge.visible = GameManager.shift_level <= 1
	carry_hint.text = LocalizationManager.t("hud_carry_hint")
	stamina_title.text = LocalizationManager.t("hud_stamina")
	_refresh_clipboard()
	update_acoustic_sensor(_last_db, _last_status, 0.0)
	battery_label.text = LocalizationManager.t("hud_battery", [int(round(_last_battery))])
	_refresh_flash_mode_label()
	_refresh_protocol_label()
	_refresh_squad_panel()
	if briefing_panel != null and briefing_panel.visible:
		show_shift_briefing()
	if _mic_label != null and VoiceManager != null:
		_update_mic_indicator(VoiceManager.current_mic_level, VoiceManager.is_transmitting)
	if _dispatch_panel != null and _dispatch_panel.visible and _dispatch_sub_key != "":
		_dispatch_header_label.text = LocalizationManager.t("dispatch_pa_header")
		_dispatch_body_label.text = LocalizationManager.t(_dispatch_sub_key)


func _build_dispatch_subtitle_panel() -> void:
	var safe_margin: Control = get_node_or_null("SafeMargin") as Control
	if safe_margin == null:
		return
	_dispatch_panel = PanelContainer.new()
	_dispatch_panel.name = "DispatchSubtitlePanel"
	_dispatch_panel.visible = false
	_dispatch_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_panel.custom_minimum_size = Vector2(760, 0)
	_dispatch_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dispatch_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var sb: StyleBoxFlat = _make_hint_style(false)
	sb.bg_color = Color(0.025, 0.036, 0.055, 0.90)
	_dispatch_panel.add_theme_stylebox_override("panel", sb)

	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_bottom", 10)
	_dispatch_panel.add_child(m)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	m.add_child(vb)

	_dispatch_header_label = Label.new()
	_dispatch_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_header_label.add_theme_font_size_override("font_size", 14)
	_dispatch_header_label.modulate = Color("#f5c256")
	vb.add_child(_dispatch_header_label)

	_dispatch_body_label = Label.new()
	_dispatch_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dispatch_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_body_label.add_theme_font_size_override("font_size", 17)
	_dispatch_body_label.modulate = Color("#eceef2")
	vb.add_child(_dispatch_body_label)

	safe_margin.add_child(_dispatch_panel)


func show_dispatch_subtitle(sub_key: String, duration_sec: float) -> void:
	if _dispatch_panel == null or _dispatch_header_label == null or _dispatch_body_label == null:
		return
	_dispatch_sub_key = sub_key
	_dispatch_sub_timer = maxf(0.8, duration_sec)
	_dispatch_header_label.text = LocalizationManager.t("dispatch_pa_header")
	_dispatch_body_label.text = LocalizationManager.t(sub_key)
	_dispatch_panel.visible = true


func hide_dispatch_subtitle() -> void:
	_dispatch_sub_key = ""
	_dispatch_sub_timer = 0.0
	if _dispatch_panel != null:
		_dispatch_panel.visible = false


func _build_stealth_indicators() -> void:
	var tel_vbox: VBoxContainer = get_node_or_null("SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox") as VBoxContainer
	if tel_vbox == null:
		return
	_stealth_label = Label.new()
	_stealth_label.name = "StealthLabel"
	_stealth_label.add_theme_font_size_override("font_size", 14)
	_stealth_label.modulate = Color("#e0b84c")
	tel_vbox.add_child(_stealth_label)

	_keycard_label = Label.new()
	_keycard_label.name = "KeycardLabel"
	_keycard_label.add_theme_font_size_override("font_size", 14)
	_keycard_label.modulate = Color("#4ae8ff")
	_keycard_label.visible = false
	tel_vbox.add_child(_keycard_label)

	_temp_label = Label.new()
	_temp_label.name = "TemperatureLabel"
	_temp_label.add_theme_font_size_override("font_size", 14)
	_temp_label.modulate = Color("#7fd6ff")
	tel_vbox.add_child(_temp_label)
	update_stealth_hud(1, 0.45, "concrete")
	update_keycard_hud(0)
	update_temperature_hud(36.6, 0.0)


func update_temperature_hud(temp_c: float, warn_lvl: float) -> void:
	if _temp_label == null:
		return
	var ti: int = int(round(temp_c * 10.0))
	if ti == _last_temp_int:
		return
	_last_temp_int = ti
	_temp_label.text = LocalizationManager.t("hud_temp_c", [temp_c])
	if warn_lvl >= 0.7:
		_temp_label.modulate = Color("#ff473d")
	elif warn_lvl >= 0.35:
		_temp_label.modulate = Color("#f5a623")
	else:
		_temp_label.modulate = Color("#7fd6ff")


func show_cheat_alert() -> void:
	if intro_alert_panel == null or intro_alert_label == null:
		return
	intro_alert_label.text = LocalizationManager.t("math_cheat_banner")
	intro_alert_panel.add_theme_stylebox_override("panel", _make_hint_style(true))
	intro_alert_label.modulate = Color("#ff3b2f")
	intro_alert_panel.visible = true
	_intro_alert_timer = 4.5


func update_stealth_hud(state_id: int, _exposure: float, _floor_surface: String) -> void:
	if _stealth_label == null or state_id == _last_stealth_state:
		return
	_last_stealth_state = state_id
	if state_id == 0:
		_stealth_label.text = LocalizationManager.t("hud_stealth_hidden")
		_stealth_label.modulate = Color("#4ce08a")
	elif state_id == 1:
		_stealth_label.text = LocalizationManager.t("hud_stealth_dim")
		_stealth_label.modulate = Color("#e0b84c")
	else:
		_stealth_label.text = LocalizationManager.t("hud_stealth_exposed")
		_stealth_label.modulate = Color("#ff594d")


func update_keycard_hud(count: int) -> void:
	if _keycard_label == null or count == _last_keycard_count:
		return
	_last_keycard_count = count
	_keycard_label.visible = count > 0
	if count > 0:
		_keycard_label.text = LocalizationManager.t("hud_keycard_badge", [count])


func set_signal_spike_warning(active: bool) -> void:
	_signal_spike_active = active
	if active:
		intro_alert_label.text = LocalizationManager.t("hud_signal_spike_warn")
		intro_alert_panel.add_theme_stylebox_override("panel", _make_hint_style(true))
		intro_alert_label.modulate = Color("#ff5a4f")
		intro_alert_panel.visible = true
	elif not _clamp_warning_active and _intro_alert_timer <= 0.0:
		intro_alert_panel.visible = false


func _build_mic_indicator() -> void:
	var tel_vbox: VBoxContainer = get_node_or_null("SafeMargin/BottomLeftAnchor/TelemetryPanel/Margin/VBox") as VBoxContainer
	if tel_vbox == null:
		return
	_mic_label = Label.new()
	_mic_label.name = "MicLabel"
	_mic_label.add_theme_font_size_override("font_size", 13)
	_mic_label.modulate = Color("#8fa3bc")
	tel_vbox.add_child(_mic_label)
	if VoiceManager != null:
		VoiceManager.mic_level_updated.connect(_update_mic_indicator)
		_update_mic_indicator(VoiceManager.current_mic_level, VoiceManager.is_transmitting)


func _update_mic_indicator(_lvl: float, tx: bool) -> void:
	if _mic_label == null:
		return
	if VoiceManager == null or not VoiceManager.mic_available:
		_mic_label.text = LocalizationManager.t("hud_mic_none")
		_mic_label.modulate = Color("#6f7b8a")
	elif tx:
		_mic_label.text = LocalizationManager.t("hud_mic_active")
		_mic_label.modulate = Color("#5fd987")
	else:
		_mic_label.text = LocalizationManager.t("hud_mic_standby")
		_mic_label.modulate = Color("#9fb0c4")


func show_shift_briefing() -> void:
	if briefing_panel == null:
		return
	var b: Dictionary = LoreDatabase.get_shift_briefing(GameManager.shift_level)
	briefing_code_label.text = "%s // %s" % [str(b["code"]), str(b["headline"])]
	briefing_text_label.text = str(b["text"])
	briefing_panel.modulate.a = 1.0
	briefing_panel.visible = true


func hide_shift_briefing() -> void:
	if briefing_panel == null or not briefing_panel.visible:
		return
	var tw: Tween = create_tween()
	tw.tween_property(briefing_panel, "modulate:a", 0.0, 0.7)
	tw.tween_callback(func() -> void: briefing_panel.visible = false)


func _on_lore_collected(_log_id: String, total: int) -> void:
	if lore_toast_panel == null:
		return
	lore_toast_label.text = LocalizationManager.t("lore_toast", [total])
	lore_toast_panel.visible = true
	_lore_toast_timer = 3.0


func refresh_fps_visibility() -> void:
	if fps_label != null:
		fps_label.visible = bool(GameManager.settings.get("show_fps", true))
		fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_alert_time_accum += delta
	if _countdown_active and countdown_panel != null and countdown_panel.visible:
		if _countdown_remaining < 60.0:
			countdown_label.modulate = Color("#ff3b30") if fmod(_alert_time_accum, 0.8) < 0.45 else Color("#ffd2a8")
		else:
			countdown_label.modulate = Color("#f6c756")
	if _intro_alert_timer > 0.0:
		_intro_alert_timer -= delta
		if _intro_alert_timer <= 0.0 and not _clamp_warning_active:
			intro_alert_panel.visible = false
	if _lore_toast_timer > 0.0:
		_lore_toast_timer -= delta
		if _lore_toast_timer <= 0.0 and lore_toast_panel != null:
			lore_toast_panel.visible = false
	if _dispatch_sub_timer > 0.0:
		_dispatch_sub_timer -= delta
		if _dispatch_sub_timer <= 0.0:
			hide_dispatch_subtitle()
	_proto_timer -= delta
	if _proto_timer <= 0.0:
		_proto_timer = 0.35
		_refresh_protocol_label()
	_update_pelengator()
	if fps_label != null and fps_label.visible:
		var cur_ms: float = maxf(0.1, delta * 1000.0)
		_smooth_ms = lerpf(_smooth_ms, cur_ms, 0.12)
		_max_ms_window = maxf(_max_ms_window, cur_ms)
		_fps_accum_frames += 1
		_fps_accum_sec += delta
		_fps_timer -= delta
		if _fps_timer <= 0.0:
			_fps_timer = 0.25  # 4 Hz zero-alloc FPS counter
			_max_ms_display = _max_ms_window
			_max_ms_window = cur_ms
			var avg_fps: float = float(_fps_accum_frames) / maxf(0.001, _fps_accum_sec)
			var fps_int: int = int(round(avg_fps))
			if fps_int <= 0:
				fps_int = Engine.get_frames_per_second()
			var avg_ms: float = (_fps_accum_sec * 1000.0) / maxf(1.0, float(_fps_accum_frames))
			_fps_accum_frames = 0
			_fps_accum_sec = 0.0
			fps_label.modulate = Color("#5fd987") if fps_int >= 55 else (Color("#f5c256") if fps_int >= 40 else Color("#ff5252"))
			var vp_cur: Viewport = get_viewport()
			var sc: float = vp_cur.scaling_3d_scale if vp_cur != null else 1.0
			var next_fps_str: String = "FPS: %d | %.1f ms" % [fps_int, avg_ms]
			if sc < 0.99:
				next_fps_str += " | 3D: %d%%" % int(round(sc * 100.0))
			if GameManager.detailed_perf_overlay or GameManager.is_mobile_ui():
				var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				var tris_k: float = float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000.0
				var crt_tag: String = "MOB" if (GameManager.is_mobile_ui() and int(GameManager.settings.get("graphics_quality", 1)) <= 1) else "FULL"
				next_fps_str += "\n" + LocalizationManager.t("hud_perf_line2", [dc, tris_k, sc, crt_tag])
			if next_fps_str != _last_fps_str:
				_last_fps_str = next_fps_str
				fps_label.text = next_fps_str


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if event.is_action_pressed("toggle_clipboard") and not event.is_echo():
		toggle_clipboard()


func toggle_clipboard() -> void:
	_clipboard_expanded = not _clipboard_expanded
	task_list_vbox.visible = _clipboard_expanded
	if protocol_label != null:
		protocol_label.visible = _clipboard_expanded
	airlock_banner.visible = _clipboard_expanded and TaskManager.are_all_tasks_done()


func _make_panel_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.043, 0.055, 0.075, 0.85)
	sb.border_color = Color("#3c434d")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	clipboard_panel.add_theme_stylebox_override("panel", _make_panel_style())
	telemetry_panel.add_theme_stylebox_override("panel", _make_panel_style())
	if squad_panel != null:
		squad_panel.add_theme_stylebox_override("panel", _make_panel_style())
	countdown_panel.add_theme_stylebox_override("panel", _make_hint_style(true))
	hint_panel.add_theme_stylebox_override("panel", _make_hint_style(false))
	intro_alert_panel.add_theme_stylebox_override("panel", _make_hint_style(true))
	briefing_panel.add_theme_stylebox_override("panel", _make_hint_style(false))
	var toast_sb: StyleBoxFlat = _make_panel_style()
	toast_sb.border_color = Color("#5fd987")
	toast_sb.border_width_left = 3
	lore_toast_panel.add_theme_stylebox_override("panel", toast_sb)

	var bar_bg: StyleBoxFlat = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.10, 0.12, 0.15, 0.9)
	var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
	bar_fill.bg_color = Color("#d99b26")
	stamina_bar.add_theme_stylebox_override("background", bar_bg)
	stamina_bar.add_theme_stylebox_override("fill", bar_fill)

	var hold_fill: StyleBoxFlat = StyleBoxFlat.new()
	hold_fill.bg_color = Color("#d99b26")
	hold_bar.add_theme_stylebox_override("background", bar_bg)
	hold_bar.add_theme_stylebox_override("fill", hold_fill)

	if breath_panel != null:
		breath_panel.add_theme_stylebox_override("panel", _make_hint_style(false))
	if breath_bar != null:
		_breath_fill_style = StyleBoxFlat.new()
		_breath_fill_style.bg_color = Color("#5fbbe8")
		breath_bar.add_theme_stylebox_override("background", bar_bg)
		breath_bar.add_theme_stylebox_override("fill", _breath_fill_style)


func _rebuild_tasks() -> void:
	for c: Node in task_list_vbox.get_children():
		c.queue_free()
	_task_labels.clear()
	for task_id: Variant in TaskManager.tasks.keys():
		var tid: String = str(task_id)
		var lbl: Label = Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 16)
		task_list_vbox.add_child(lbl)
		_task_labels[tid] = lbl


func _refresh_clipboard() -> void:
	var done_cnt: int = TaskManager.get_completed_count()
	var total_cnt: int = TaskManager.get_total_count()
	clipboard_title.text = LocalizationManager.t("hud_clipboard_title", [
		GameManager.shift_level,
		GameManager.get_difficulty_name(),
		done_cnt,
		total_cnt,
	])
	for task_id: Variant in TaskManager.tasks.keys():
		var tid: String = str(task_id)
		var entry: Dictionary = TaskManager.tasks[tid] as Dictionary
		var done: bool = bool(entry.get("completed", false))
		var lbl: Label = _task_labels.get(tid) as Label
		if lbl != null:
			var mark: String = "[✓]" if done else "[ ]"
			lbl.text = "%s %s" % [mark, str(entry.get("label", tid))]
			lbl.modulate = Color("#5fd987") if done else Color("#d2d6dc")

	var all_done: bool = TaskManager.are_all_tasks_done()
	var hold_s: float = float(GameManager.get_effective_modifiers().get("airlock_hold", 0.0))
	airlock_banner.text = LocalizationManager.t("hud_airlock_banner_s10" if hold_s > 0.01 else "hud_airlock_banner")
	airlock_banner.visible = _clipboard_expanded and all_done
	_refresh_protocol_label()


func set_pelengator_targets(player_node: Node3D, entity_node: Node3D) -> void:
	_pelengator_player = player_node
	_pelengator_entity = entity_node


func update_tactical_hud(is_uv: bool, flash_cd: float, breath_air: float, inspecting: bool, holding_breath: bool) -> void:
	_tactical_is_uv = is_uv
	_tactical_flash_cd = flash_cd
	_tactical_breath_air = clampf(breath_air, 0.0, 100.0)
	_tactical_inspecting = inspecting
	_tactical_holding_breath = holding_breath
	_refresh_flash_mode_label()
	if breath_panel != null:
		breath_panel.visible = inspecting
		if inspecting:
			var pct: float = _tactical_breath_air
			breath_bar.value = pct
			var low_air: bool = pct < 25.0
			if _breath_fill_style != null:
				_breath_fill_style.bg_color = Color("#e03830") if low_air else (Color("#5fd987") if holding_breath else Color("#5fbbe8"))
			breath_label.text = LocalizationManager.t("hud_breath_hold" if holding_breath else "hud_breath_prompt")
			breath_label.modulate = Color("#ff6e66") if low_air else Color("#dce8f5")
			breath_panel.add_theme_stylebox_override("panel", _make_hint_style(low_air))


func _refresh_flash_mode_label() -> void:
	if flash_mode_label == null:
		return
	var uv_int: int = 1 if _tactical_is_uv else 0
	var cd_int: int = 0 if _tactical_flash_cd <= 0.05 else int(ceil(_tactical_flash_cd))
	if uv_int == _last_uv_state and cd_int == _last_overload_sec:
		return
	_last_uv_state = uv_int
	_last_overload_sec = cd_int
	var mode_txt: String = LocalizationManager.t("hud_flash_uv" if _tactical_is_uv else "hud_flash_white")
	var over_txt: String = LocalizationManager.t("hud_flash_ready") if cd_int == 0 else LocalizationManager.t("hud_flash_cd", [cd_int])
	flash_mode_label.text = LocalizationManager.t("hud_flash_mode_line", [mode_txt, over_txt])
	flash_mode_label.modulate = Color("#c89bff") if _tactical_is_uv else Color("#c2d1e5")


func _refresh_protocol_label() -> void:
	if protocol_label == null:
		return
	var pid: String = GameManager.active_protocol_id
	var p: Dictionary = UpgradeProtocolData.get_protocol(pid)
	var pname: String = LocalizationManager.t(str(p.get("name_key", "proto_ghost_name")))
	var stats_snap: Dictionary = {
		"detections": int(GameManager.stats.get("detections", 0)),
		"flashlight_on_seconds": GameManager.flashlight_on_seconds,
		"elapsed_time": float(GameManager.stats.get("elapsed_time", 0.0)),
		"noise_alerts": int(GameManager.stats.get("noise_alerts", 0)),
	}
	var active_ok: bool = UpgradeProtocolData.evaluate_protocol(pid, stats_snap)
	var proto_key: String = "%s|%d" % [pid, 1 if active_ok else 0]
	if proto_key == _last_proto_str:
		return
	_last_proto_str = proto_key
	var st_txt: String = LocalizationManager.t("hud_proto_active" if active_ok else "hud_proto_failed")
	protocol_label.text = LocalizationManager.t("hud_proto_line", [pname, st_txt])
	protocol_label.modulate = Color("#6be0ff") if active_ok else Color("#d9655b")


func _update_pelengator() -> void:
	if pelengator_arc == null:
		return
	if not GameManager.has_upgrade("sensor_pelengator") or _last_status == "GLITCH":
		if _pelengator_alpha > 0.0:
			_pelengator_alpha = 0.0
			pelengator_arc.queue_redraw()
		return
	if _pelengator_player == null or not is_instance_valid(_pelengator_player) or _pelengator_entity == null or not is_instance_valid(_pelengator_entity):
		_pelengator_retry_timer -= 0.016
		if _pelengator_retry_timer <= 0.0:
			_pelengator_retry_timer = 1.0
			var pls: Array[Node] = get_tree().get_nodes_in_group("player")
			var ents: Array[Node] = get_tree().get_nodes_in_group("entity")
			if not pls.is_empty() and pls[0] is Node3D:
				_pelengator_player = pls[0] as Node3D
			if not ents.is_empty() and ents[0] is Node3D:
				_pelengator_entity = ents[0] as Node3D
	if _pelengator_player == null or _pelengator_entity == null:
		return
	var diff: Vector3 = _pelengator_entity.global_position - _pelengator_player.global_position
	diff.y = 0.0
	var dist: float = diff.length()
	if dist >= 15.0 or dist < 0.1:
		if _pelengator_alpha > 0.0:
			_pelengator_alpha = 0.0
			pelengator_arc.queue_redraw()
		return
	var fwd: Vector3 = -_pelengator_player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = _pelengator_player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var lf: float = diff.dot(fwd)
	var lr: float = diff.dot(right)
	_pelengator_angle = atan2(-lf, lr)
	_pelengator_alpha = clampf((1.0 - dist / 15.0) * 0.45, 0.08, 0.45)
	pelengator_arc.queue_redraw()


func _on_pelengator_draw() -> void:
	if _pelengator_alpha <= 0.005 or pelengator_arc == null:
		return
	var center: Vector2 = pelengator_arc.size * 0.5
	var col: Color = Color(0.95, 0.18, 0.15, minf(0.45, _pelengator_alpha))
	pelengator_arc.draw_arc(center, 128.0, _pelengator_angle - 0.42, _pelengator_angle + 0.42, 24, col, 6.0, true)


func _refresh_squad_panel() -> void:
	if squad_panel == null or squad_vbox == null:
		return
	var show_sq: bool = NetworkManager.is_online()
	squad_panel.visible = show_sq
	if not show_sq:
		return
	for ch: Node in squad_vbox.get_children():
		ch.queue_free()
	for pid_v: Variant in NetworkManager.players.keys():
		var entry: Dictionary = NetworkManager.players[pid_v] as Dictionary
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		var sw: ColorRect = ColorRect.new()
		sw.custom_minimum_size = Vector2(10, 14)
		sw.color = NetworkManager.get_slot_color(int(entry.get("slot", 0)))
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sw)
		var alive: bool = bool(entry.get("alive", true))
		var lbl: Label = Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 13)
		var st_key: String = "hud_squad_alive" if alive else "hud_squad_cctv"
		lbl.text = "%s — %s" % [str(entry.get("name", "P")), LocalizationManager.t(st_key)]
		lbl.modulate = Color("#d8e3ec") if alive else Color("#e09848")
		row.add_child(lbl)
		squad_vbox.add_child(row)


func _on_net_player_status_changed(peer_id: int, alive: bool) -> void:
	_refresh_squad_panel()
	if not alive:
		show_mechanic_alert(LocalizationManager.t("hud_teammate_captured", [NetworkManager.get_player_name(peer_id)]), true, 4.0)


func _on_team_cctv_ping(cam_name: String, zone_key: String, sender_name: String) -> void:
	AudioManager.play_sfx_2d("cctv_ping", -4.0, 1.0)
	show_mechanic_alert(LocalizationManager.t("hud_cctv_ping_fmt", [cam_name, zone_key, sender_name]), false, 4.2)


func _on_task_updated(_task_id: String, _completed: bool) -> void:
	_refresh_clipboard()


func _on_all_tasks_completed() -> void:
	_refresh_clipboard()


func _on_difficulty_changed(_preset: GameManager.DifficultyPreset) -> void:
	_refresh_clipboard()


func _on_game_state_changed(new_state: GameManager.GameState) -> void:
	visible = new_state != GameManager.GameState.JUMPSCARE


func show_intro_alert(text: String, duration: float = 3.5) -> void:
	if text == "":
		if not _clamp_warning_active:
			intro_alert_panel.visible = false
		_intro_alert_timer = 0.0
		return
	intro_alert_label.text = text
	intro_alert_panel.add_theme_stylebox_override("panel", _make_hint_style(true))
	intro_alert_label.modulate = Color("#ff6e66")
	intro_alert_panel.visible = true
	_intro_alert_timer = duration


func show_shift_event_banner(text_key: String, urgent: bool = true) -> void:
	show_mechanic_alert(LocalizationManager.t(text_key), urgent, 3.8)


func show_mechanic_alert(text: String, urgent: bool = false, duration: float = 3.2) -> void:
	if text == "":
		return
	intro_alert_label.text = text
	intro_alert_panel.add_theme_stylebox_override("panel", _make_hint_style(urgent))
	intro_alert_label.modulate = Color("#ff6e66") if urgent else Color("#f5c256")
	intro_alert_panel.visible = true
	_intro_alert_timer = duration


func set_clamp_warning(active: bool) -> void:
	_clamp_warning_active = active
	if active:
		intro_alert_label.text = LocalizationManager.t("hud_clamp_warning")
		intro_alert_panel.add_theme_stylebox_override("panel", _make_hint_style(true))
		intro_alert_label.modulate = Color("#ff5a4f")
		intro_alert_panel.visible = true
	elif _intro_alert_timer <= 0.0:
		intro_alert_panel.visible = false


func update_countdown(remaining: float, active: bool) -> void:
	_countdown_remaining = maxf(0.0, remaining)
	_countdown_active = active
	if countdown_panel == null:
		return
	countdown_panel.visible = active
	if active:
		var total_s: int = int(ceil(_countdown_remaining))
		if total_s != _last_timer_sec:
			_last_timer_sec = total_s
			var mins: int = total_s / 60
			var secs: int = total_s % 60
			countdown_label.text = LocalizationManager.t("hud_countdown", [mins, secs])


func _make_hint_style(is_warning: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.043, 0.055, 0.075, 0.86)
	sb.border_color = Color("#d92626") if is_warning else Color("#d99b26")
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	return sb


func set_guidance_hint(text: String, is_warning: bool) -> void:
	if not GameManager.is_assist_active() or text == "":
		hint_panel.visible = false
		return
	hint_panel.visible = true
	hint_panel.add_theme_stylebox_override("panel", _make_hint_style(is_warning))
	hint_label.text = text
	hint_label.modulate = Color("#ff8a80") if is_warning else Color("#ece8de")


func set_assist_visible(active: bool) -> void:
	assist_badge.visible = GameManager.shift_level <= 1
	if not active:
		hint_panel.visible = false


func set_prompt(text: String) -> void:
	prompt_label.text = text


func set_hold_progress(progress: float) -> void:
	if progress < 0.0:
		hold_bar.visible = false
	else:
		hold_bar.visible = true
		hold_bar.value = clampf(progress * 100.0, 0.0, 100.0)


func update_player_stats(stamina: float, battery: float, carrying: bool) -> void:
	_last_battery = battery
	var st_pct: int = int(round(clampf(stamina, 0.0, 100.0)))
	if st_pct != _last_stamina_pct:
		_last_stamina_pct = st_pct
		stamina_bar.value = float(st_pct)
	var bat_pct: int = int(round(battery))
	if bat_pct != _last_battery_pct:
		_last_battery_pct = bat_pct
		battery_label.text = LocalizationManager.t("hud_battery", [bat_pct])
		battery_label.modulate = Color("#d92626") if bat_pct < 15 else Color("#d99b26")
	var carry_i: int = 1 if carrying else 0
	if carry_i != _last_carrying:
		_last_carrying = carry_i
		carry_hint.visible = carrying


func update_acoustic_sensor(current_db: float, status_text: String, _danger_pulse: float) -> void:
	_last_db = current_db
	_last_status = status_text
	var db_int: int = int(round(current_db))
	if db_int != _last_noise_db:
		_last_noise_db = db_int
		noise_label.text = LocalizationManager.t("hud_noise", [db_int])
	if status_text != _last_sensor_key:
		_last_sensor_key = status_text
		var loc_status: String = LocalizationManager.t("sensor_" + status_text.to_lower())
		sensor_label.text = LocalizationManager.t("hud_sensor", [loc_status])
		match status_text:
			"CLEAR":
				sensor_label.modulate = Color("#7da188")
			"SIGNAL":
				sensor_label.modulate = Color("#d99b26")
			"NEAR":
				sensor_label.modulate = Color("#e06822")
			"CRITICAL":
				sensor_label.modulate = Color("#d92626")
			"GLITCH":
				sensor_label.modulate = Color("#ff6e40")
			_:
				sensor_label.modulate = Color("#cfd4db")
