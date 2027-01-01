class_name PCPauseMenu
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
var _custom_gfx: CustomGraphicsPanel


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
	s.set_corner_radius_all(2)
	s.set_content_margin_all(16)
	return s


func _btn(txt: String, accent: bool = false, h: float = 48.0) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0.0, h)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", _sb(Color(0.20, 0.14, 0.04, 0.96) if accent else Color(0.06, 0.08, 0.11, 0.94), Color("#d99b26") if accent else Color("#3f5569"), 3 if accent else 1))
	return b


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.025, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(460.0, 0.0)
	_main_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.96), Color("#d99b26"), 3))
	center.add_child(_main_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_main_panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 26)
	_title_lbl.modulate = Color("#f5c256")
	vb.add_child(_title_lbl)

	_resume_btn = _btn("", true, 50.0)
	_resume_btn.pressed.connect(_on_resume_pressed)
	vb.add_child(_resume_btn)
	_settings_btn = _btn("", false, 48.0)
	_settings_btn.pressed.connect(func() -> void:
		_main_panel.visible = false
		_settings_panel.visible = true
	)
	vb.add_child(_settings_btn)
	_restart_btn = _btn("", false, 48.0)
	_restart_btn.pressed.connect(func() -> void:
		visible = false
		GameManager.start_new_shift(false)
	)
	vb.add_child(_restart_btn)
	_menu_btn = _btn("", false, 48.0)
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

	# PC Settings panel (all 14 CustomGraphicsPanel settings, Display, Audio, Keyboard/Mouse)
	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.custom_minimum_size = Vector2(780.0, 560.0)
	_settings_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.055, 0.96), Color("#4ae8ff"), 3))
	center.add_child(_settings_panel)

	var svb: VBoxContainer = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(svb)

	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svb.add_child(tabs)

	var d_sc: ScrollContainer = ScrollContainer.new()
	d_sc.name = "DisplayTab"
	tabs.add_child(d_sc)
	var dv: VBoxContainer = VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 8)
	d_sc.add_child(dv)

	_custom_gfx = CustomGraphicsPanel.new()
	_custom_gfx.settings_changed.connect(func() -> void:
		GameManager.apply_custom_graphics()
		graphics_setting_changed.emit()
	)
	dv.add_child(_custom_gfx)

	var fps_cb: CheckButton = CheckButton.new()
	fps_cb.text = LocalizationManager.t("set_show_fps")
	fps_cb.button_pressed = bool(GameManager.settings.get("show_fps", true))
	fps_cb.toggled.connect(func(on: bool) -> void: GameManager.set_show_fps(on))
	dv.add_child(fps_cb)

	var a_sc: ScrollContainer = ScrollContainer.new()
	a_sc.name = "GameAudioTab"
	tabs.add_child(a_sc)
	var av: VBoxContainer = VBoxContainer.new()
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av.add_theme_constant_override("separation", 8)
	a_sc.add_child(av)

	var vl: Label = Label.new()
	vl.text = LocalizationManager.t("set_volume")
	av.add_child(vl)
	var vol_sl: HSlider = HSlider.new()
	vol_sl.min_value = 0.0
	vol_sl.max_value = 1.0
	vol_sl.step = 0.05
	vol_sl.value = float(GameManager.settings.get("volume", 0.85))
	vol_sl.value_changed.connect(func(v: float) -> void:
		GameManager.settings["volume"] = v
		AudioManager.set_master_volume(v)
		GameManager.request_save_settings()
	)
	av.add_child(vol_sl)

	var sl: Label = Label.new()
	sl.text = LocalizationManager.t("set_sensitivity")
	av.add_child(sl)
	var sens_sl: HSlider = HSlider.new()
	sens_sl.min_value = 0.8
	sens_sl.max_value = 6.0
	sens_sl.step = 0.1
	sens_sl.value = float(GameManager.settings.get("sensitivity", 0.0022)) * 1000.0
	sens_sl.value_changed.connect(func(v: float) -> void:
		GameManager.settings["sensitivity"] = v / 1000.0
		GameManager.request_save_settings()
	)
	av.add_child(sens_sl)

	var crt_cb: CheckButton = CheckButton.new()
	crt_cb.text = LocalizationManager.t("set_crt")
	crt_cb.button_pressed = bool(GameManager.settings.get("crt_enabled", true))
	crt_cb.toggled.connect(func(on: bool) -> void:
		GameManager.settings["crt_enabled"] = on
		GameManager.save_settings()
		crt_setting_changed.emit(on)
	)
	av.add_child(crt_cb)

	var lang_opt: OptionButton = OptionButton.new()
	lang_opt.add_item("Русский (RU)", 0)
	lang_opt.add_item("English (EN)", 1)
	lang_opt.select(0 if LocalizationManager.current_locale == "ru" else 1)
	lang_opt.item_selected.connect(func(idx: int) -> void: LocalizationManager.set_language("ru" if idx == 0 else "en"))
	av.add_child(lang_opt)

	tabs.set_tab_title(0, LocalizationManager.t("tab_display"))
	tabs.set_tab_title(1, LocalizationManager.t("tab_game_audio"))

	_back_btn = _btn(LocalizationManager.t("btn_back"), false, 44.0)
	_back_btn.pressed.connect(func() -> void:
		_settings_panel.visible = false
		_main_panel.visible = true
	)
	svb.add_child(_back_btn)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause_game") or event.is_echo():
		return
	for mb: Node in get_tree().get_nodes_in_group("manual_book_ui"):
		if mb is CanvasItem and (mb as CanvasItem).visible:
			return
	if GameManager.current_state == GameManager.GameState.PLAYING:
		get_viewport().set_input_as_handled()
		open_from_os_pause()
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		get_viewport().set_input_as_handled()
		_on_resume_pressed()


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
	if _title_lbl != null: _title_lbl.text = LocalizationManager.t("pause_title")
	if _resume_btn != null: _resume_btn.text = LocalizationManager.t("btn_resume")
	if _settings_btn != null: _settings_btn.text = LocalizationManager.t("menu_settings")
	if _restart_btn != null: _restart_btn.text = LocalizationManager.t("btn_restart")
	if _menu_btn != null: _menu_btn.text = LocalizationManager.t("btn_main_menu")
	if _back_btn != null: _back_btn.text = LocalizationManager.t("btn_back")
