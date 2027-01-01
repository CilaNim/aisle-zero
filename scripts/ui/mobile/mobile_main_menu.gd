class_name MobileMainMenu
extends Control

var _safe: SafeAreaMargin
var _scroll: ScrollContainer
var _right_panel_host: Control
var _settings_panel: PanelContainer
var _brief_panel: PanelContainer
var _dossier_panel: PanelContainer
var _coop_lobby: Control
var _mutators_panel: Control
var _achievements_ui: Control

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
var _selected_shift: int = 1
var _pulse_rect: ColorRect
var _pulse_t: float = 0.0
var _dossier_list: VBoxContainer
var _dossier_detail: Label
var _touch_customizer_ui: Control = null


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
	_pulse_t += delta
	if _pulse_rect != null:
		_pulse_rect.color.a = 0.04 + 0.03 * sin(_pulse_t * 1.4)


func _style_box(bg: Color, border: Color, left_w: int = 2, pad: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_left = left_w
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(pad)
	return sb


func _make_btn(text_val: String, accent: bool = false, min_h: float = 82.0) -> Button:
	var b: Button = Button.new()
	b.text = text_val
	b.custom_minimum_size = Vector2(0.0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", 22)
	var bg: Color = Color(0.22, 0.14, 0.04, 0.94) if accent else Color(0.06, 0.08, 0.11, 0.92)
	var br: Color = Color("#d99b26") if accent else Color("#3c4b5f")
	b.add_theme_stylebox_override("normal", _style_box(bg, br, 4 if accent else 2, 12))
	b.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.08), Color("#f5c256"), 4, 12))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.28, 0.18, 0.05, 0.98), Color("#ffd270"), 4, 12))
	b.add_theme_color_override("font_color", Color("#f5d27a") if accent else Color("#e6ecf2"))
	b.pressed.connect(func() -> void: AudioManager.play_sfx_2d("ui_click", -8.0))
	return b


func _build_ui() -> void:
	# Atmospheric dark corridor gradient backdrop (fast 0-3D-cost for mobile menu)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.018, 0.024, 0.036, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_pulse_rect = ColorRect.new()
	_pulse_rect.color = Color(0.55, 0.08, 0.06, 0.05)
	_pulse_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pulse_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pulse_rect)

	var stripe_top: ColorRect = ColorRect.new()
	stripe_top.color = Color("#9e1717")
	stripe_top.anchor_right = 1.0
	stripe_top.offset_bottom = 4.0
	stripe_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stripe_top)

	_safe = SafeAreaMargin.new()
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_safe)

	var root_split: HBoxContainer = HBoxContainer.new()
	root_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_split.add_theme_constant_override("separation", 18)
	_safe.add_child(root_split)

	# Left column (landscape mobile menu)
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.46
	left_panel.add_theme_stylebox_override("panel", _style_box(Color(0.024, 0.033, 0.048, 0.92), Color("#9e1717"), 4, 14))
	root_split.add_child(left_panel)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left_panel.add_child(lv)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	lv.add_child(hdr)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_box)

	var t_lbl: Label = Label.new()
	t_lbl.text = "AISLE ZERO"
	t_lbl.add_theme_font_size_override("font_size", 36)
	t_lbl.add_theme_color_override("font_color", Color("#f2f4f7"))
	title_box.add_child(t_lbl)

	var s_lbl: Label = Label.new()
	s_lbl.text = "VECTRA LOGISTICS // SUB-LEVEL 09"
	s_lbl.add_theme_font_size_override("font_size", 14)
	s_lbl.add_theme_color_override("font_color", Color("#d99b26"))
	title_box.add_child(s_lbl)

	var ru_btn: Button = _make_btn("RU", false, 64.0)
	ru_btn.custom_minimum_size = Vector2(78.0, 64.0)
	ru_btn.pressed.connect(func() -> void: LocalizationManager.set_language("ru"))
	hdr.add_child(ru_btn)

	var en_btn: Button = _make_btn("EN", false, 64.0)
	en_btn.custom_minimum_size = Vector2(78.0, 64.0)
	en_btn.pressed.connect(func() -> void: LocalizationManager.set_language("en"))
	hdr.add_child(en_btn)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.scroll_deadzone = 12
	lv.add_child(_scroll)

	var mlist: VBoxContainer = VBoxContainer.new()
	mlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mlist.add_theme_constant_override("separation", 10)
	_scroll.add_child(mlist)

	# Shift selector
	var shift_row: HBoxContainer = HBoxContainer.new()
	shift_row.add_theme_constant_override("separation", 8)
	mlist.add_child(shift_row)
	var prev_s: Button = _make_btn("<", false, 68.0)
	prev_s.custom_minimum_size = Vector2(78.0, 68.0)
	prev_s.pressed.connect(func() -> void: _step_shift(-1))
	shift_row.add_child(prev_s)
	_shift_lbl = Label.new()
	_shift_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shift_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shift_lbl.add_theme_font_size_override("font_size", 20)
	_shift_lbl.modulate = Color("#f5c256")
	shift_row.add_child(_shift_lbl)
	var next_s: Button = _make_btn(">", false, 68.0)
	next_s.custom_minimum_size = Vector2(78.0, 68.0)
	next_s.pressed.connect(func() -> void: _step_shift(1))
	shift_row.add_child(next_s)

	_shift_mod_lbl = Label.new()
	_shift_mod_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shift_mod_lbl.add_theme_font_size_override("font_size", 15)
	_shift_mod_lbl.modulate = Color("#9fb3c8")
	mlist.add_child(_shift_mod_lbl)

	# Difficulty chips
	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	mlist.add_child(diff_row)
	_diff_btns.clear()
	for di: int in range(4):
		var db: Button = _make_btn("", false, 58.0)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.add_theme_font_size_override("font_size", 15)
		var preset: int = di
		db.pressed.connect(func() -> void:
			GameManager.set_difficulty(preset as GameManager.DifficultyPreset)
			_sync_diff_buttons()
		)
		diff_row.add_child(db)
		_diff_btns.append(db)

	_start_btn = _make_btn("", true, 88.0)
	_start_btn.pressed.connect(_on_start_pressed)
	mlist.add_child(_start_btn)

	_coop_btn = _make_btn("", false, 80.0)
	_coop_btn.pressed.connect(func() -> void: _show_panel(_coop_lobby))
	mlist.add_child(_coop_btn)

	_settings_btn = _make_btn("", false, 80.0)
	_settings_btn.pressed.connect(func() -> void: _show_panel(_settings_panel))
	mlist.add_child(_settings_btn)

	_brief_btn = _make_btn("", false, 74.0)
	_brief_btn.pressed.connect(func() -> void: _show_panel(_brief_panel))
	mlist.add_child(_brief_btn)

	_dossier_btn = _make_btn("", false, 74.0)
	_dossier_btn.pressed.connect(func() -> void:
		_populate_dossier()
		_show_panel(_dossier_panel)
	)
	mlist.add_child(_dossier_btn)

	_mutators_btn = _make_btn("", false, 74.0)
	_mutators_btn.pressed.connect(func() -> void: _show_panel(_mutators_panel))
	mlist.add_child(_mutators_btn)

	_ach_btn = _make_btn("", false, 74.0)
	_ach_btn.pressed.connect(func() -> void: _show_panel(_achievements_ui))
	mlist.add_child(_ach_btn)

	_intro_btn = _make_btn("", false, 70.0)
	_intro_btn.pressed.connect(func() -> void: GameManager.replay_launch_cutscene())
	mlist.add_child(_intro_btn)

	_quit_btn = _make_btn("", false, 70.0)
	_quit_btn.visible = OS.get_name() != "iOS"
	_quit_btn.pressed.connect(func() -> void: get_tree().quit())
	mlist.add_child(_quit_btn)

	# Right panel host (switches between Co-op, Settings, Briefing, Archive, Mutators, Achievements)
	_right_panel_host = Control.new()
	_right_panel_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_panel_host.size_flags_stretch_ratio = 0.54
	_right_panel_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_split.add_child(_right_panel_host)

	_build_settings_panel()
	_build_briefing_panel()
	_build_dossier_panel()

	_coop_lobby = PlatformRouter.instantiate_ui("coop_lobby", _right_panel_host, "MobileCoopLobby", 1) as Control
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
		_right_panel_host.add_child(_mutators_panel)

	var ach_ps: PackedScene = load("res://scenes/ui/achievements_ui.tscn") as PackedScene
	if ach_ps != null:
		_achievements_ui = ach_ps.instantiate() as Control
		_achievements_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		_achievements_ui.visible = false
		_right_panel_host.add_child(_achievements_ui)


func _build_settings_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_panel.visible = false
	_settings_panel.add_theme_stylebox_override("panel", _style_box(Color(0.025, 0.036, 0.054, 0.96), Color("#d99b26"), 3, 14))
	_right_panel_host.add_child(_settings_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	vb.add_child(top)
	var hdr: Label = Label.new()
	hdr.text = LocalizationManager.t("menu_settings")
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.modulate = Color("#f5c256")
	top.add_child(hdr)
	var close_b: Button = _make_btn("X", false, 60.0)
	close_b.custom_minimum_size = Vector2(72.0, 60.0)
	close_b.pressed.connect(func() -> void: _settings_panel.visible = false)
	top.add_child(close_b)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 10)
	sc.add_child(sv)

	var prof_lbl: Label = Label.new()
	prof_lbl.text = LocalizationManager.t("mob_render_profile")
	prof_lbl.add_theme_font_size_override("font_size", 18)
	sv.add_child(prof_lbl)
	var prof_row: HBoxContainer = HBoxContainer.new()
	prof_row.add_theme_constant_override("separation", 8)
	sv.add_child(prof_row)
	var prof_keys: Array[String] = ["mob_prof_ultra", "mob_prof_balance", "mob_prof_high"]
	for pi: int in range(3):
		var pb: Button = _make_btn(LocalizationManager.t(prof_keys[pi]), pi == int(GameManager.settings.get("graphics_quality", 1)), 64.0)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var q_idx: int = pi
		pb.pressed.connect(func() -> void:
			GameManager.set_mobile_render_profile(q_idx)
		)
		prof_row.add_child(pb)

	var dyn_cb: CheckButton = CheckButton.new()
	dyn_cb.text = LocalizationManager.t("mob_dynamic_res")
	dyn_cb.button_pressed = GameManager.dynamic_res_enabled
	dyn_cb.custom_minimum_size.y = 58.0
	dyn_cb.toggled.connect(func(on: bool) -> void:
		GameManager.dynamic_res_enabled = on
		GameManager.save_settings()
	)
	sv.add_child(dyn_cb)

	var sh_cb: CheckButton = CheckButton.new()
	sh_cb.text = LocalizationManager.t("mob_fl_shadows")
	sh_cb.button_pressed = GameManager.mobile_flashlight_shadows
	sh_cb.custom_minimum_size.y = 58.0
	sh_cb.toggled.connect(func(on: bool) -> void: GameManager.set_mobile_flashlight_shadows(on))
	sv.add_child(sh_cb)

	var fps_cb: CheckButton = CheckButton.new()
	fps_cb.text = LocalizationManager.t("set_show_fps")
	fps_cb.button_pressed = bool(GameManager.settings.get("show_fps", true))
	fps_cb.custom_minimum_size.y = 58.0
	fps_cb.toggled.connect(func(on: bool) -> void: GameManager.set_show_fps(on))
	sv.add_child(fps_cb)

	var vib_cb: CheckButton = CheckButton.new()
	vib_cb.text = LocalizationManager.t("mob_vibration")
	vib_cb.button_pressed = GameManager.mobile_vibration_enabled
	vib_cb.custom_minimum_size.y = 58.0
	vib_cb.toggled.connect(func(on: bool) -> void: GameManager.set_mobile_vibration_enabled(on))
	sv.add_child(vib_cb)

	var vol_lbl: Label = Label.new()
	vol_lbl.text = LocalizationManager.t("set_volume")
	sv.add_child(vol_lbl)
	var vol_sl: HSlider = HSlider.new()
	vol_sl.min_value = 0.0
	vol_sl.max_value = 1.0
	vol_sl.step = 0.05
	vol_sl.value = float(GameManager.settings.get("volume", 0.85))
	vol_sl.custom_minimum_size.y = 52.0
	vol_sl.value_changed.connect(func(v: float) -> void:
		GameManager.settings["volume"] = v
		AudioManager.set_master_volume(v)
		GameManager.request_save_settings()
	)
	sv.add_child(vol_sl)

	var ts_lbl: Label = Label.new()
	ts_lbl.text = LocalizationManager.t("mob_touch_sens")
	sv.add_child(ts_lbl)
	var ts_sl: HSlider = HSlider.new()
	ts_sl.min_value = 0.15
	ts_sl.max_value = 1.40
	ts_sl.step = 0.05
	ts_sl.value = GameManager.touch_sensitivity
	ts_sl.custom_minimum_size.y = 52.0
	ts_sl.value_changed.connect(func(v: float) -> void:
		GameManager.touch_sensitivity = v
		GameManager.request_save_settings()
	)
	sv.add_child(ts_sl)

	var zone_row: HBoxContainer = HBoxContainer.new()
	sv.add_child(zone_row)
	var zl: Label = Label.new()
	zl.text = LocalizationManager.t("set_cam_block_zone")
	zl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone_row.add_child(zl)
	var zopt: OptionButton = OptionButton.new()
	zopt.custom_minimum_size = Vector2(220.0, 60.0)
	zopt.add_item(LocalizationManager.t("cam_zone_left_half"), 0)
	zopt.add_item(LocalizationManager.t("cam_zone_left_wide"), 1)
	zopt.add_item(LocalizationManager.t("cam_zone_right_half"), 2)
	zopt.add_item(LocalizationManager.t("cam_zone_controls_only"), 3)
	zopt.select(clampi(GameManager.touch_camera_block_zone, 0, 3))
	zopt.item_selected.connect(func(idx: int) -> void: GameManager.set_touch_camera_block_zone(idx))
	zone_row.add_child(zopt)

	var tcust_btn: Button = _make_btn(LocalizationManager.t("set_touch_customizer_btn"), true, 74.0)
	tcust_btn.name = "TouchCustomizerBtn"
	tcust_btn.pressed.connect(func() -> void:
		if _touch_customizer_ui == null:
			_touch_customizer_ui = PlatformRouter.instantiate_ui("touch_size_customizer", self, "TouchSizeCustomizerUI", 1) as Control
		if _touch_customizer_ui != null and _touch_customizer_ui.has_method("open_customizer"):
			_touch_customizer_ui.call("open_customizer")
	)
	sv.add_child(tcust_btn)


func _build_briefing_panel() -> void:
	_brief_panel = PanelContainer.new()
	_brief_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_brief_panel.visible = false
	_brief_panel.add_theme_stylebox_override("panel", _style_box(Color(0.025, 0.036, 0.054, 0.96), Color("#4ae8ff"), 3, 14))
	_right_panel_host.add_child(_brief_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_brief_panel.add_child(vb)
	var lbl: Label = Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.text = PlatformRouter.sanitize_mobile_text(LocalizationManager.t("mob_brief_body"))
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(lbl)
	var cb: Button = _make_btn(LocalizationManager.t("btn_close"), false, 70.0)
	cb.pressed.connect(func() -> void: _brief_panel.visible = false)
	vb.add_child(cb)


func _build_dossier_panel() -> void:
	_dossier_panel = PanelContainer.new()
	_dossier_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dossier_panel.visible = false
	_dossier_panel.add_theme_stylebox_override("panel", _style_box(Color(0.025, 0.036, 0.054, 0.96), Color("#5fd987"), 3, 14))
	_right_panel_host.add_child(_dossier_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_dossier_panel.add_child(vb)
	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	vb.add_child(split)
	var lsc: ScrollContainer = ScrollContainer.new()
	lsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lsc.size_flags_stretch_ratio = 0.40
	split.add_child(lsc)
	_dossier_list = VBoxContainer.new()
	_dossier_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lsc.add_child(_dossier_list)
	var dsc: ScrollContainer = ScrollContainer.new()
	dsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dsc.size_flags_stretch_ratio = 0.60
	split.add_child(dsc)
	_dossier_detail = Label.new()
	_dossier_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dossier_detail.add_theme_font_size_override("font_size", 18)
	dsc.add_child(_dossier_detail)
	var cb: Button = _make_btn(LocalizationManager.t("btn_close"), false, 70.0)
	cb.pressed.connect(func() -> void: _dossier_panel.visible = false)
	vb.add_child(cb)


func _populate_dossier() -> void:
	if _dossier_list == null:
		return
	for ch: Node in _dossier_list.get_children():
		ch.queue_free()
	var entries: Array[Dictionary] = LoreDatabase.get_all_entries()
	for e: Dictionary in entries:
		var lid: String = str(e["id"])
		var found: bool = GameManager.is_lore_collected(lid)
		var b: Button = _make_btn(str(e.get("title", lid)) if found else "[LOCKED] " + lid.to_upper(), false, 64.0)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func() -> void:
			_dossier_detail.text = str(e.get("text", "")) if found else LocalizationManager.t("dossier_locked")
		)
		_dossier_list.add_child(b)


func _show_panel(target: Control) -> void:
	for p: Control in [_settings_panel, _brief_panel, _dossier_panel, _coop_lobby, _mutators_panel, _achievements_ui]:
		if p != null:
			p.visible = (p == target)


func _step_shift(delta_s: int) -> void:
	var max_s: int = clampi(GameManager.max_unlocked_shift, 1, 11 if GameManager.campaign_completed else 10)
	_selected_shift = clampi(_selected_shift + delta_s, 1, max_s)
	_refresh_shift_text()


func _refresh_shift_text() -> void:
	var cfg: Dictionary = ShiftCampaignData.get_shift_config(_selected_shift)
	if _shift_lbl != null:
		_shift_lbl.text = "%02d — %s" % [_selected_shift, str(cfg.get("name", "SHIFT"))]
	if _shift_mod_lbl != null:
		_shift_mod_lbl.text = PlatformRouter.sanitize_mobile_text(str(cfg.get("modifier_text", "")))


func _sync_diff_buttons() -> void:
	var keys: Array[String] = ["diff_easy", "diff_standard", "diff_hard", "diff_nightmare"]
	for i: int in range(_diff_btns.size()):
		var b: Button = _diff_btns[i]
		b.text = LocalizationManager.t(keys[i])
		var active: bool = (i == int(GameManager.current_difficulty))
		b.add_theme_stylebox_override("normal", _style_box(Color(0.24, 0.16, 0.05, 0.96) if active else Color(0.06, 0.08, 0.11, 0.90), Color("#d99b26") if active else Color("#3c4b5f"), 3 if active else 1, 6))


func refresh_texts() -> void:
	_refresh_shift_text()
	_sync_diff_buttons()
	if _start_btn != null:
		_start_btn.text = LocalizationManager.t("menu_start")
	if _coop_btn != null:
		_coop_btn.text = LocalizationManager.t("menu_coop")
	if _settings_btn != null:
		_settings_btn.text = LocalizationManager.t("menu_settings")
	if _brief_btn != null:
		_brief_btn.text = LocalizationManager.t("menu_briefing")
	if _dossier_btn != null:
		_dossier_btn.text = LocalizationManager.t("menu_dossier", [GameManager.get_collected_lore_count()])
	if _mutators_btn != null:
		_mutators_btn.text = "%s (%d)" % [LocalizationManager.t("menu_mutators"), GameManager.active_mutators.size()]
	if _ach_btn != null:
		_ach_btn.text = LocalizationManager.t("menu_achievements")
	if _intro_btn != null:
		_intro_btn.text = LocalizationManager.t("menu_intro")
	if _quit_btn != null:
		_quit_btn.text = LocalizationManager.t("menu_quit")


func _on_start_pressed() -> void:
	GameManager.start_shift(_selected_shift)
