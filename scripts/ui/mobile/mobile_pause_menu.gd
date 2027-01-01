class_name MobilePauseMenu
extends Control

signal crt_setting_changed(enabled: bool)
signal graphics_setting_changed()

var _main_panel: PanelContainer
var _settings_panel: PanelContainer
var _title_lbl: Label
var _resume_btn: Button
var _settings_btn: Button
var _restart_btn: Button
var _menu_btn: Button
var _back_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu_ui")
	visible = false
	_build_ui()
	LocalizationManager.language_changed.connect(_on_language_changed)
	refresh_texts()


func _exit_tree() -> void:
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_l: String) -> void:
	refresh_texts()


func _sb(bg: Color, br: Color, lw: int = 3) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(6)
	s.set_content_margin_all(14)
	return s


func _btn(txt: String, accent: bool = false, h: float = 80.0) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, h)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _sb(Color(0.22, 0.14, 0.04, 0.96) if accent else Color(0.06, 0.08, 0.11, 0.94), Color("#d99b26") if accent else Color("#3f5569"), 4 if accent else 2))
	return b


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.025, 0.72)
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

	# Main pause panel
	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(540.0, 0.0)
	_main_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.96), Color("#d99b26"), 4))
	center.add_child(_main_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_main_panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 30)
	_title_lbl.modulate = Color("#f5c256")
	vb.add_child(_title_lbl)

	_resume_btn = _btn("", true, 84.0)
	_resume_btn.pressed.connect(_on_resume_pressed)
	vb.add_child(_resume_btn)
	_settings_btn = _btn("", false, 80.0)
	_settings_btn.name = "SettingsButton"
	_settings_btn.pressed.connect(func() -> void:
		_main_panel.visible = false
		_settings_panel.visible = true
	)
	vb.add_child(_settings_btn)
	_restart_btn = _btn("", false, 80.0)
	_restart_btn.pressed.connect(func() -> void:
		visible = false
		GameManager.start_new_shift(false)
	)
	vb.add_child(_restart_btn)
	_menu_btn = _btn("", false, 80.0)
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
	vb.add_child(_menu_btn)

	# Mobile-only Settings panel (no PC Resolution/Window Mode/VSync!)
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.visible = false
	_settings_panel.custom_minimum_size = Vector2(720.0, 520.0)
	_settings_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.96), Color("#4ae8ff"), 4))
	center.add_child(_settings_panel)

	var svb: VBoxContainer = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(svb)

	var tabs: TabContainer = TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svb.add_child(tabs)

	# Tab 0: Graphics
	var g_sc: ScrollContainer = ScrollContainer.new()
	g_sc.name = "GraphicsTab"
	tabs.add_child(g_sc)
	var gv: VBoxContainer = VBoxContainer.new()
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.add_theme_constant_override("separation", 10)
	g_sc.add_child(gv)

	var prof_row: HBoxContainer = HBoxContainer.new()
	prof_row.add_theme_constant_override("separation", 8)
	gv.add_child(prof_row)
	var pkeys: Array[String] = ["mob_prof_ultra", "mob_prof_balance", "mob_prof_high"]
	for pi: int in range(3):
		var pb: Button = _btn(LocalizationManager.t(pkeys[pi]), pi == int(GameManager.settings.get("graphics_quality", 1)), 68.0)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var q: int = pi
		pb.pressed.connect(func() -> void:
			GameManager.set_mobile_render_profile(q)
			graphics_setting_changed.emit()
		)
		prof_row.add_child(pb)

	var dyn_cb: CheckButton = CheckButton.new()
	dyn_cb.text = LocalizationManager.t("mob_dynamic_res")
	dyn_cb.button_pressed = GameManager.dynamic_res_enabled
	dyn_cb.custom_minimum_size.y = 58.0
	dyn_cb.toggled.connect(func(on: bool) -> void:
		GameManager.dynamic_res_enabled = on
		GameManager.save_settings()
		graphics_setting_changed.emit()
	)
	gv.add_child(dyn_cb)

	var fl_cb: CheckButton = CheckButton.new()
	fl_cb.text = LocalizationManager.t("mob_fl_shadows")
	fl_cb.button_pressed = GameManager.mobile_flashlight_shadows
	fl_cb.custom_minimum_size.y = 58.0
	fl_cb.toggled.connect(func(on: bool) -> void:
		GameManager.set_mobile_flashlight_shadows(on)
		graphics_setting_changed.emit()
	)
	gv.add_child(fl_cb)

	var fps_cb: CheckButton = CheckButton.new()
	fps_cb.text = LocalizationManager.t("set_show_fps")
	fps_cb.button_pressed = bool(GameManager.settings.get("show_fps", true))
	fps_cb.custom_minimum_size.y = 58.0
	fps_cb.toggled.connect(func(on: bool) -> void: GameManager.set_show_fps(on))
	gv.add_child(fps_cb)

	var crt_cb: CheckButton = CheckButton.new()
	crt_cb.text = LocalizationManager.t("set_crt")
	crt_cb.button_pressed = bool(GameManager.settings.get("crt_enabled", true))
	crt_cb.custom_minimum_size.y = 58.0
	crt_cb.toggled.connect(func(on: bool) -> void:
		GameManager.settings["crt_enabled"] = on
		GameManager.settings["gfx_crt_mode"] = 1 if on else 0
		GameManager.save_settings()
		crt_setting_changed.emit(on)
	)
	gv.add_child(crt_cb)

	# Tab 1: Controls + Audio & Language (2 ScrollContainer tabs total)
	var c_sc: ScrollContainer = ScrollContainer.new()
	c_sc.name = "ControlsAudioTab"
	tabs.add_child(c_sc)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 10)
	c_sc.add_child(cv)

	var tsens_lbl: Label = Label.new()
	tsens_lbl.text = LocalizationManager.t("mob_touch_sens")
	cv.add_child(tsens_lbl)
	var ts_sl: HSlider = HSlider.new()
	ts_sl.min_value = 0.15
	ts_sl.max_value = 1.40
	ts_sl.step = 0.05
	ts_sl.value = GameManager.touch_sensitivity
	ts_sl.custom_minimum_size.y = 54.0
	ts_sl.value_changed.connect(func(v: float) -> void:
		GameManager.touch_sensitivity = v
		GameManager.request_save_settings()
	)
	cv.add_child(ts_sl)

	var vib_cb: CheckButton = CheckButton.new()
	vib_cb.text = LocalizationManager.t("mob_vibration")
	vib_cb.button_pressed = GameManager.mobile_vibration_enabled
	vib_cb.custom_minimum_size.y = 58.0
	vib_cb.toggled.connect(func(on: bool) -> void: GameManager.set_mobile_vibration_enabled(on))
	cv.add_child(vib_cb)

	var vol_lbl: Label = Label.new()
	vol_lbl.text = LocalizationManager.t("set_volume")
	cv.add_child(vol_lbl)
	var vol_sl: HSlider = HSlider.new()
	vol_sl.min_value = 0.0
	vol_sl.max_value = 1.0
	vol_sl.step = 0.05
	vol_sl.value = float(GameManager.settings.get("volume", 0.85))
	vol_sl.custom_minimum_size.y = 54.0
	vol_sl.value_changed.connect(func(v: float) -> void:
		GameManager.settings["volume"] = v
		AudioManager.set_master_volume(v)
		GameManager.request_save_settings()
	)
	cv.add_child(vol_sl)

	var lang_opt: OptionButton = OptionButton.new()
	lang_opt.custom_minimum_size.y = 64.0
	lang_opt.add_item("Русский (RU)", 0)
	lang_opt.add_item("English (EN)", 1)
	lang_opt.select(0 if LocalizationManager.current_locale == "ru" else 1)
	lang_opt.item_selected.connect(func(idx: int) -> void: LocalizationManager.set_language("ru" if idx == 0 else "en"))
	cv.add_child(lang_opt)

	tabs.set_tab_title(0, LocalizationManager.t("mob_tab_gfx"))
	tabs.set_tab_title(1, LocalizationManager.t("mob_tab_ctrl") + " / " + LocalizationManager.t("mob_tab_audio"))

	var tcust_btn: Button = _btn(LocalizationManager.t("set_touch_customizer_btn"), true, 68.0)
	tcust_btn.name = "TouchCustomizerBtn"
	tcust_btn.pressed.connect(func() -> void:
		var tcu: Node = get_tree().get_first_node_in_group("touch_size_customizer_ui")
		if tcu != null and tcu.has_method("open_customizer"):
			if tcu.has_signal("closed") and not tcu.is_connected("closed", _on_customizer_closed):
				tcu.connect("closed", _on_customizer_closed)
			visible = false
			tcu.call("open_customizer")
	)
	svb.add_child(tcust_btn)

	_back_btn = _btn(LocalizationManager.t("btn_back"), false, 68.0)
	_back_btn.pressed.connect(func() -> void:
		_settings_panel.visible = false
		_main_panel.visible = true
	)
	svb.add_child(_back_btn)


func _on_customizer_closed() -> void:
	visible = true
	_main_panel.visible = false
	_settings_panel.visible = true


func open_from_os_pause() -> void:
	if visible:
		return
	_restart_btn.visible = (not NetworkManager.is_online()) or NetworkManager.is_authority()
	visible = true
	_main_panel.visible = true
	_settings_panel.visible = false
	GameManager.set_state(GameManager.GameState.PAUSED)


func _on_resume_pressed() -> void:
	visible = false
	_settings_panel.visible = false
	GameManager.set_state(GameManager.GameState.PLAYING)


func refresh_texts() -> void:
	if _title_lbl != null:
		_title_lbl.text = LocalizationManager.t("pause_title")
	if _resume_btn != null:
		_resume_btn.text = LocalizationManager.t("btn_resume")
	if _settings_btn != null:
		_settings_btn.text = LocalizationManager.t("menu_settings")
	if _restart_btn != null:
		_restart_btn.text = LocalizationManager.t("btn_restart")
	if _menu_btn != null:
		_menu_btn.text = LocalizationManager.t("btn_main_menu")
	if _back_btn != null:
		_back_btn.text = LocalizationManager.t("btn_back")
