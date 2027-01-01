class_name PCMainMenu
extends Control

var _right_host: Control
var _settings_panel: PanelContainer
var _brief_panel: PanelContainer
var _dossier_panel: PanelContainer
var _coop_lobby: Control
var _mutators_panel: Control
var _achievements_ui: Control
var _custom_gfx: CustomGraphicsPanel

var _shift_lbl: Label
var _shift_mod_lbl: Label
var _diff_btns: Array[Button] = []
var _start_btn: Button
var _coop_btn: Button
var _settings_btn: Button
var _brief_btn: Button
var _dossier_btn: Button
var _mutators_btn: Button
var _ach_btn: Button
var _intro_btn: Button
var _quit_btn: Button
var _dossier_list: VBoxContainer
var _dossier_detail: Label
var _selected_shift: int = 1
var _pulse_rect: ColorRect
var _t: float = 0.0


func _ready() -> void:
	_selected_shift = clampi(GameManager.max_unlocked_shift, 1, 11 if GameManager.campaign_completed else 10)
	GameManager.set_state(GameManager.GameState.MENU)
	GameManager.set_cursor_captured_safe(false)
	AudioManager.start_ambient()
	_build_ui()
	LocalizationManager.language_changed.connect(_on_language_changed)
	GameManager.mutators_changed.connect(refresh_texts)
	refresh_texts()


func _exit_tree() -> void:
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)
	if GameManager != null and GameManager.mutators_changed.is_connected(refresh_texts):
		GameManager.mutators_changed.disconnect(refresh_texts)


func _on_language_changed(_l: String) -> void:
	refresh_texts()


func _process(delta: float) -> void:
	_t += delta
	if _pulse_rect != null:
		_pulse_rect.color.a = 0.035 + 0.025 * sin(_t * 1.1)


func _sb(bg: Color, br: Color, lw: int = 2, pad: int = 10) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(2)
	s.set_content_margin_all(pad)
	return s


func _btn(txt: String, accent: bool = false, h: float = 48.0) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0.0, h)
	b.add_theme_font_size_override("font_size", 17)
	var bg: Color = Color(0.20, 0.14, 0.04, 0.94) if accent else Color(0.055, 0.072, 0.10, 0.92)
	var br: Color = Color("#d99b26") if accent else Color("#3c4b5f")
	b.add_theme_stylebox_override("normal", _sb(bg, br, 3 if accent else 1, 10))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.08), Color("#f5c256"), 3, 10))
	b.add_theme_color_override("font_color", Color("#f5d27a") if accent else Color("#e2e8f0"))
	b.pressed.connect(func() -> void: AudioManager.play_sfx_2d("ui_click", -8.0))
	return b


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.015, 0.021, 0.032, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_pulse_rect = ColorRect.new()
	_pulse_rect.color = Color(0.55, 0.08, 0.06, 0.04)
	_pulse_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pulse_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pulse_rect)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 28)
	margin.add_child(split)

	# Left sidebar (desktop clean)
	var left: PanelContainer = PanelContainer.new()
	left.custom_minimum_size = Vector2(440.0, 0.0)
	left.add_theme_stylebox_override("panel", _sb(Color(0.024, 0.033, 0.048, 0.94), Color("#9e1717"), 4, 20))
	split.add_child(left)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)

	var hdr: HBoxContainer = HBoxContainer.new()
	lv.add_child(hdr)
	var t_box: VBoxContainer = VBoxContainer.new()
	t_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t_box)
	var tl: Label = Label.new()
	tl.text = "AISLE ZERO"
	tl.add_theme_font_size_override("font_size", 42)
	t_box.add_child(tl)
	var sl: Label = Label.new()
	sl.text = "VECTRA LOGISTICS // SUB-LEVEL 09"
	sl.add_theme_font_size_override("font_size", 13)
	sl.modulate = Color("#d99b26")
	t_box.add_child(sl)

	var ru_b: Button = _btn("RU", false, 38.0)
	ru_b.custom_minimum_size = Vector2(54.0, 38.0)
	ru_b.pressed.connect(func() -> void: LocalizationManager.set_language("ru"))
	hdr.add_child(ru_b)
	var en_b: Button = _btn("EN", false, 38.0)
	en_b.custom_minimum_size = Vector2(54.0, 38.0)
	en_b.pressed.connect(func() -> void: LocalizationManager.set_language("en"))
	hdr.add_child(en_b)

	var s_row: HBoxContainer = HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 6)
	lv.add_child(s_row)
	var ps: Button = _btn("<", false, 40.0)
	ps.custom_minimum_size = Vector2(46.0, 40.0)
	ps.pressed.connect(func() -> void: _step_shift(-1))
	s_row.add_child(ps)
	_shift_lbl = Label.new()
	_shift_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shift_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shift_lbl.modulate = Color("#f5c256")
	s_row.add_child(_shift_lbl)
	var ns: Button = _btn(">", false, 40.0)
	ns.custom_minimum_size = Vector2(46.0, 40.0)
	ns.pressed.connect(func() -> void: _step_shift(1))
	s_row.add_child(ns)

	_shift_mod_lbl = Label.new()
	_shift_mod_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shift_mod_lbl.add_theme_font_size_override("font_size", 13)
	_shift_mod_lbl.modulate = Color("#9fb3c8")
	lv.add_child(_shift_mod_lbl)

	var d_row: HBoxContainer = HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 6)
	lv.add_child(d_row)
	for di: int in range(4):
		var db: Button = _btn("", false, 38.0)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.add_theme_font_size_override("font_size", 13)
		var pr: int = di
		db.pressed.connect(func() -> void:
			GameManager.set_difficulty(pr as GameManager.DifficultyPreset)
			_sync_diff()
		)
		d_row.add_child(db)
		_diff_btns.append(db)

	_start_btn = _btn("", true, 54.0)
	_start_btn.pressed.connect(func() -> void: GameManager.start_shift(_selected_shift))
	lv.add_child(_start_btn)
	_coop_btn = _btn("", false, 46.0)
	_coop_btn.pressed.connect(func() -> void: _show_panel(_coop_lobby))
	lv.add_child(_coop_btn)
	_settings_btn = _btn("", false, 46.0)
	_settings_btn.pressed.connect(func() -> void: _show_panel(_settings_panel))
	lv.add_child(_settings_btn)
	_brief_btn = _btn("", false, 42.0)
	_brief_btn.pressed.connect(func() -> void: _show_panel(_brief_panel))
	lv.add_child(_brief_btn)
	_dossier_btn = _btn("", false, 42.0)
	_dossier_btn.pressed.connect(func() -> void:
		_populate_dossier()
		_show_panel(_dossier_panel)
	)
	lv.add_child(_dossier_btn)
	_mutators_btn = _btn("", false, 42.0)
	_mutators_btn.pressed.connect(func() -> void: _show_panel(_mutators_panel))
	lv.add_child(_mutators_btn)
	_ach_btn = _btn("", false, 42.0)
	_ach_btn.pressed.connect(func() -> void: _show_panel(_achievements_ui))
	lv.add_child(_ach_btn)
	_intro_btn = _btn("", false, 40.0)
	_intro_btn.pressed.connect(func() -> void: GameManager.replay_launch_cutscene())
	lv.add_child(_intro_btn)
	_quit_btn = _btn("", false, 42.0)
	_quit_btn.pressed.connect(func() -> void: get_tree().quit())
	lv.add_child(_quit_btn)

	# Version footer
	var ver: Label = Label.new()
	ver.text = "PC EDITION // v%s" % GameManager.APP_VERSION
	ver.add_theme_font_size_override("font_size", 12)
	ver.modulate = Color("#6f8298")
	lv.add_child(ver)

	# Right panel area
	_right_host = Control.new()
	_right_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_child(_right_host)

	_build_settings_panel()
	_build_briefing_panel()
	_build_dossier_panel()

	_coop_lobby = PlatformRouter.instantiate_ui("coop_lobby", _right_host, "PCCoopLobby", 0) as Control
	if _coop_lobby != null:
		_coop_lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
		_coop_lobby.visible = false
		if _coop_lobby.has_signal("closed"):
			_coop_lobby.connect("closed", func() -> void: _coop_lobby.visible = false)

	var mp_ps: PackedScene = load("res://scenes/ui/mutators_panel.tscn") as PackedScene
	if mp_ps != null:
		_mutators_panel = mp_ps.instantiate() as Control
		_mutators_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		_mutators_panel.visible = false
		_right_host.add_child(_mutators_panel)

	var ach_ps: PackedScene = load("res://scenes/ui/achievements_ui.tscn") as PackedScene
	if ach_ps != null:
		_achievements_ui = ach_ps.instantiate() as Control
		_achievements_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		_achievements_ui.visible = false
		_right_host.add_child(_achievements_ui)


func _build_settings_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_panel.visible = false
	_settings_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.054, 0.96), Color("#d99b26"), 3, 18))
	_right_host.add_child(_settings_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	vb.add_child(top)
	var hdr: Label = Label.new()
	hdr.text = LocalizationManager.t("menu_settings")
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.modulate = Color("#f5c256")
	top.add_child(hdr)
	var close_b: Button = _btn(LocalizationManager.t("btn_close"), false, 38.0)
	close_b.custom_minimum_size = Vector2(100.0, 38.0)
	close_b.pressed.connect(func() -> void: _settings_panel.visible = false)
	top.add_child(close_b)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 8)
	sc.add_child(sv)

	var wm_row: HBoxContainer = HBoxContainer.new()
	sv.add_child(wm_row)
	var wl: Label = Label.new()
	wl.text = LocalizationManager.t("set_window_mode")
	wl.custom_minimum_size = Vector2(220.0, 0.0)
	wm_row.add_child(wl)
	var wm_opt: OptionButton = OptionButton.new()
	wm_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wm_opt.add_item(LocalizationManager.t("win_mode_fullscreen"), 0)
	wm_opt.add_item(LocalizationManager.t("win_mode_exclusive"), 1)
	wm_opt.add_item(LocalizationManager.t("win_mode_windowed"), 2)
	wm_opt.select(clampi(int(GameManager.settings.get("window_mode", 0)), 0, 2))
	wm_opt.item_selected.connect(func(idx: int) -> void:
		GameManager.settings["window_mode"] = idx
		GameManager.save_settings()
		GameManager.apply_display_settings()
	)
	wm_row.add_child(wm_opt)

	var res_row: HBoxContainer = HBoxContainer.new()
	sv.add_child(res_row)
	var rl: Label = Label.new()
	rl.text = LocalizationManager.t("set_resolution")
	rl.custom_minimum_size = Vector2(220.0, 0.0)
	res_row.add_child(rl)
	var res_opt: OptionButton = OptionButton.new()
	res_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in range(GameManager.RESOLUTIONS.size()):
		res_opt.add_item(GameManager.RESOLUTIONS[i], i)
	res_opt.select(maxi(0, GameManager.RESOLUTIONS.find(str(GameManager.settings.get("resolution", "1920x1080")))))
	res_opt.item_selected.connect(func(idx: int) -> void:
		GameManager.settings["resolution"] = GameManager.RESOLUTIONS[idx]
		GameManager.save_settings()
		GameManager.apply_display_settings()
	)
	res_row.add_child(res_opt)

	_custom_gfx = CustomGraphicsPanel.new()
	_custom_gfx.settings_changed.connect(func() -> void: GameManager.apply_custom_graphics())
	sv.add_child(_custom_gfx)

	var vol_row: HBoxContainer = HBoxContainer.new()
	sv.add_child(vol_row)
	var vl: Label = Label.new()
	vl.text = LocalizationManager.t("set_volume")
	vl.custom_minimum_size = Vector2(220.0, 0.0)
	vol_row.add_child(vl)
	var vol_sl: HSlider = HSlider.new()
	vol_sl.min_value = 0.0
	vol_sl.max_value = 1.0
	vol_sl.step = 0.05
	vol_sl.value = float(GameManager.settings.get("volume", 0.85))
	vol_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_sl.value_changed.connect(func(v: float) -> void:
		GameManager.settings["volume"] = v
		AudioManager.set_master_volume(v)
		GameManager.request_save_settings()
	)
	vol_row.add_child(vol_sl)

	var sens_row: HBoxContainer = HBoxContainer.new()
	sv.add_child(sens_row)
	var snl: Label = Label.new()
	snl.text = LocalizationManager.t("set_sensitivity")
	snl.custom_minimum_size = Vector2(220.0, 0.0)
	sens_row.add_child(snl)
	var sens_sl: HSlider = HSlider.new()
	sens_sl.min_value = 0.8
	sens_sl.max_value = 6.0
	sens_sl.step = 0.1
	sens_sl.value = float(GameManager.settings.get("sensitivity", 0.0022)) * 1000.0
	sens_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_sl.value_changed.connect(func(v: float) -> void:
		GameManager.settings["sensitivity"] = v / 1000.0
		GameManager.request_save_settings()
	)
	sens_row.add_child(sens_sl)

	var fps_cb: CheckButton = CheckButton.new()
	fps_cb.text = LocalizationManager.t("set_show_fps")
	fps_cb.button_pressed = bool(GameManager.settings.get("show_fps", true))
	fps_cb.toggled.connect(func(on: bool) -> void: GameManager.set_show_fps(on))
	sv.add_child(fps_cb)

	var skip_cb: CheckButton = CheckButton.new()
	skip_cb.text = LocalizationManager.t("set_skip_intro")
	skip_cb.button_pressed = GameManager.skip_launch_cutscene
	skip_cb.toggled.connect(func(on: bool) -> void: GameManager.set_skip_launch_cutscene(on))
	sv.add_child(skip_cb)


func _build_briefing_panel() -> void:
	_brief_panel = PanelContainer.new()
	_brief_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_brief_panel.visible = false
	_brief_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.054, 0.96), Color("#4ae8ff"), 3, 20))
	_right_host.add_child(_brief_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_brief_panel.add_child(vb)
	var lbl: Label = Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.text = LocalizationManager.t("brief_controls_text") + "\n\n" + LocalizationManager.t("brief_noise_text") + "\n\n" + LocalizationManager.t("brief_sensor_text")
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(lbl)
	var cb: Button = _btn(LocalizationManager.t("btn_close"), false, 42.0)
	cb.pressed.connect(func() -> void: _brief_panel.visible = false)
	vb.add_child(cb)


func _build_dossier_panel() -> void:
	_dossier_panel = PanelContainer.new()
	_dossier_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dossier_panel.visible = false
	_dossier_panel.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.036, 0.054, 0.96), Color("#5fd987"), 3, 18))
	_right_host.add_child(_dossier_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_dossier_panel.add_child(vb)
	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	vb.add_child(split)
	var lsc: ScrollContainer = ScrollContainer.new()
	lsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lsc.size_flags_stretch_ratio = 0.38
	split.add_child(lsc)
	_dossier_list = VBoxContainer.new()
	_dossier_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lsc.add_child(_dossier_list)
	var dsc: ScrollContainer = ScrollContainer.new()
	dsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dsc.size_flags_stretch_ratio = 0.62
	split.add_child(dsc)
	_dossier_detail = Label.new()
	_dossier_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dossier_detail.add_theme_font_size_override("font_size", 16)
	dsc.add_child(_dossier_detail)
	var cb: Button = _btn(LocalizationManager.t("btn_close"), false, 42.0)
	cb.pressed.connect(func() -> void: _dossier_panel.visible = false)
	vb.add_child(cb)


func _populate_dossier() -> void:
	if _dossier_list == null:
		return
	for ch: Node in _dossier_list.get_children():
		ch.queue_free()
	for e: Dictionary in LoreDatabase.get_all_entries():
		var lid: String = str(e["id"])
		var found: bool = GameManager.is_lore_collected(lid)
		var b: Button = _btn(str(e.get("title", lid)) if found else "[LOCKED] " + lid.to_upper(), false, 40.0)
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func() -> void:
			_dossier_detail.text = str(e.get("text", "")) if found else LocalizationManager.t("dossier_locked")
		)
		_dossier_list.add_child(b)


func _show_panel(target: Control) -> void:
	for p: Control in [_settings_panel, _brief_panel, _dossier_panel, _coop_lobby, _mutators_panel, _achievements_ui]:
		if p != null:
			p.visible = (p == target)


func _step_shift(d: int) -> void:
	var max_s: int = clampi(GameManager.max_unlocked_shift, 1, 11 if GameManager.campaign_completed else 10)
	_selected_shift = clampi(_selected_shift + d, 1, max_s)
	_refresh_shift()


func _refresh_shift() -> void:
	var cfg: Dictionary = ShiftCampaignData.get_shift_config(_selected_shift)
	if _shift_lbl != null:
		_shift_lbl.text = "%02d — %s" % [_selected_shift, str(cfg.get("name", "SHIFT"))]
	if _shift_mod_lbl != null:
		_shift_mod_lbl.text = str(cfg.get("modifier_text", ""))


func _sync_diff() -> void:
	var keys: Array[String] = ["diff_easy", "diff_standard", "diff_hard", "diff_nightmare"]
	for i: int in range(_diff_btns.size()):
		var active: bool = (i == int(GameManager.current_difficulty))
		_diff_btns[i].text = LocalizationManager.t(keys[i])
		_diff_btns[i].add_theme_stylebox_override("normal", _sb(Color(0.22, 0.16, 0.05, 0.96) if active else Color(0.055, 0.072, 0.10, 0.90), Color("#d99b26") if active else Color("#3c4b5f"), 2 if active else 1, 4))


func refresh_texts() -> void:
	_refresh_shift()
	_sync_diff()
	if _start_btn != null: _start_btn.text = LocalizationManager.t("menu_start")
	if _coop_btn != null: _coop_btn.text = LocalizationManager.t("menu_coop")
	if _settings_btn != null: _settings_btn.text = LocalizationManager.t("menu_settings")
	if _brief_btn != null: _brief_btn.text = LocalizationManager.t("menu_briefing")
	if _dossier_btn != null: _dossier_btn.text = LocalizationManager.t("menu_dossier", [GameManager.get_collected_lore_count()])
	if _mutators_btn != null: _mutators_btn.text = "%s (%d)" % [LocalizationManager.t("menu_mutators"), GameManager.active_mutators.size()]
	if _ach_btn != null: _ach_btn.text = LocalizationManager.t("menu_achievements")
	if _intro_btn != null: _intro_btn.text = LocalizationManager.t("menu_intro")
	if _quit_btn != null: _quit_btn.text = LocalizationManager.t("menu_quit")
