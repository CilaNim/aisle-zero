class_name MobileEndScreen
extends Control

signal gear_requested()

var _title_lbl: Label
var _sub_lbl: Label
var _stats_lbl: Label
var _primary_btn: Button
var _gear_btn: Button
var _menu_btn: Button
var _dispatch_lbl: Label
var _dispatch_panel: PanelContainer
var _dispatch_timer: float = 0.0
var _last_victory: bool = false
var _last_stats: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	GameManager.shift_ended.connect(_on_shift_ended)
	LocalizationManager.language_changed.connect(_on_language_changed)
	refresh_texts()


func _exit_tree() -> void:
	if GameManager != null and GameManager.shift_ended.is_connected(_on_shift_ended):
		GameManager.shift_ended.disconnect(_on_shift_ended)
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)


func _on_shift_ended(victory: bool, stats: Dictionary) -> void:
	_last_victory = victory
	_last_stats = stats.duplicate()
	visible = true
	refresh_texts()


func _on_language_changed(_l: String) -> void:
	refresh_texts()


func _process(delta: float) -> void:
	if _dispatch_timer > 0.0:
		_dispatch_timer -= delta
		if _dispatch_timer <= 0.0:
			hide_dispatch_subtitle()


func _sb(bg: Color, br: Color, lw: int = 3) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(6)
	s.set_content_margin_all(16)
	return s


func _btn(txt: String, accent: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, 82.0)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _sb(Color(0.22, 0.14, 0.04, 0.96) if accent else Color(0.06, 0.08, 0.11, 0.94), Color("#d99b26") if accent else Color("#3f5569"), 4 if accent else 2))
	return b


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.025, 0.80)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var safe: SafeAreaMargin = SafeAreaMargin.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	var center: CenterContainer = CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720.0, 0.0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.96), Color("#d99b26"), 4))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 32)
	vb.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 20)
	vb.add_child(_sub_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 18)
	vb.add_child(_stats_lbl)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	_primary_btn = _btn("", true)
	_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary_btn.pressed.connect(func() -> void:
		visible = false
		if NetworkManager.is_online():
			if NetworkManager.is_authority():
				NetworkManager.start_coop_shift(GameManager.shift_level + (1 if _last_victory else 0), int(GameManager.current_difficulty))
			return
		GameManager.start_new_shift(_last_victory)
	)
	row.add_child(_primary_btn)

	_gear_btn = _btn(LocalizationManager.t("end_gear_btn"), false)
	_gear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_btn.pressed.connect(func() -> void: gear_requested.emit())
	row.add_child(_gear_btn)

	_menu_btn = _btn(LocalizationManager.t("btn_main_menu"), false)
	_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_btn.pressed.connect(func() -> void:
		visible = false
		if AudioManager != null and AudioManager.has_method("stop_all_managed_sfx"):
			AudioManager.call("stop_all_managed_sfx")
		if get_tree() != null:
			get_tree().call_group("game_controller", "close_all_modals_and_stop_audio")
			get_tree().paused = false
		NetworkManager.disconnect_session()
		GameManager.set_state(GameManager.GameState.MENU)
		SceneTransitionManager.transition_to("main_menu")
	)
	row.add_child(_menu_btn)

	_dispatch_panel = PanelContainer.new()
	_dispatch_panel.name = "DispatchSubtitlePanel"
	_dispatch_panel.visible = false
	_dispatch_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.90), Color("#d99b26"), 3))
	vb.add_child(_dispatch_panel)
	_dispatch_lbl = Label.new()
	_dispatch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dispatch_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_lbl.add_theme_font_size_override("font_size", 16)
	_dispatch_panel.add_child(_dispatch_lbl)


func refresh_texts() -> void:
	if _gear_btn != null:
		_gear_btn.text = LocalizationManager.t("end_gear_btn")
	if _menu_btn != null:
		_menu_btn.text = LocalizationManager.t("btn_main_menu")
	if _last_stats.is_empty():
		return
	var lvl: int = int(_last_stats.get("shift_level", GameManager.shift_level))
	var rep: Dictionary = LoreDatabase.get_ending_report(_last_victory, lvl, GameManager.get_collected_lore_count(), str(_last_stats.get("game_over_reason", "captured")))
	_title_lbl.text = str(rep["title"])
	_title_lbl.modulate = Color("#5fd987") if _last_victory else Color("#ff594d")
	_sub_lbl.text = PlatformRouter.sanitize_mobile_text(str(rep["subtitle"]))
	var el: float = float(_last_stats.get("elapsed_time", 0.0))
	_stats_lbl.text = PlatformRouter.sanitize_mobile_text(LocalizationManager.t("end_stats", [
		lvl, GameManager.get_difficulty_name(), GameManager.best_shift_completed,
		GameManager.get_collected_lore_count(), int(el) / 60, int(el) % 60,
		int(_last_stats.get("noise_alerts", 0)), int(_last_stats.get("detections", 0)),
	]))
	if NetworkManager.is_online() and not NetworkManager.is_authority():
		_primary_btn.disabled = true
		_primary_btn.text = LocalizationManager.t("end_wait_host")
	else:
		_primary_btn.disabled = false
		_primary_btn.text = LocalizationManager.t("end_next_shift", [lvl + 1]) if _last_victory else LocalizationManager.t("end_retry")


func show_dispatch_subtitle(sub_key: String, duration_sec: float) -> void:
	if _dispatch_panel != null and _dispatch_lbl != null:
		_dispatch_lbl.text = PlatformRouter.sanitize_mobile_text(LocalizationManager.t(sub_key))
		_dispatch_panel.visible = true
		_dispatch_timer = maxf(0.8, duration_sec)


func hide_dispatch_subtitle() -> void:
	_dispatch_timer = 0.0
	if _dispatch_panel != null:
		_dispatch_panel.visible = false
