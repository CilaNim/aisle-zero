class_name CustomGraphicsPanel
extends VBoxContainer

signal settings_changed()

var _controls: Dictionary = {}
var _syncing: bool = false


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	sync_from_game_manager()
	LocalizationManager.language_changed.connect(func(_loc: String) -> void:
		for ch: Node in get_children():
			ch.queue_free()
		_controls.clear()
		_build_ui()
		sync_from_game_manager()
	)


func _row_height() -> float:
	return 72.0 if GameManager.is_mobile_ui() else 42.0


func _add_section(key: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = LocalizationManager.t(key)
	lbl.add_theme_color_override("font_color", Color("#f5c256"))
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)


func _add_opt_row(setting_key: String, label_key: String, items: Array[String], values: Array) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = _row_height()
	var lbl: Label = Label.new()
	lbl.text = LocalizationManager.t(label_key)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var opt: OptionButton = OptionButton.new()
	opt.custom_minimum_size = Vector2(210.0, _row_height())
	opt.mouse_filter = Control.MOUSE_FILTER_PASS
	for i: int in range(items.size()):
		opt.add_item(items[i], i)
	opt.item_selected.connect(func(idx: int) -> void:
		if _syncing:
			return
		GameManager.settings[setting_key] = values[clampi(idx, 0, values.size() - 1)]
		if setting_key == "gfx_crt_mode":
			GameManager.settings["gfx_crt_user_override"] = true
		GameManager.request_save_settings()
		settings_changed.emit()
	)
	row.add_child(opt)
	add_child(row)
	_controls[setting_key] = {"type": "opt", "node": opt, "values": values}


func _add_check_row(setting_key: String, label_key: String) -> void:
	var chk: CheckButton = CheckButton.new()
	chk.text = LocalizationManager.t(label_key)
	chk.custom_minimum_size.y = _row_height()
	chk.mouse_filter = Control.MOUSE_FILTER_PASS
	chk.toggled.connect(func(val: bool) -> void:
		if _syncing:
			return
		if setting_key == "dynamic_res_enabled":
			GameManager.dynamic_res_enabled = val
		else:
			GameManager.settings[setting_key] = val
		GameManager.request_save_settings()
		settings_changed.emit()
	)
	add_child(chk)
	_controls[setting_key] = {"type": "check", "node": chk}


func _add_scale_slider() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = _row_height()
	var lbl: Label = Label.new()
	lbl.text = LocalizationManager.t("gfx_render_scale_lbl")
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var sl: HSlider = HSlider.new()
	sl.min_value = 50.0
	sl.max_value = 100.0
	sl.step = 5.0
	sl.custom_minimum_size = Vector2(160.0, _row_height())
	sl.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(sl)

	var val_lbl: Label = Label.new()
	val_lbl.custom_minimum_size.x = 58.0
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(val_lbl)

	sl.value_changed.connect(func(v: float) -> void:
		val_lbl.text = "%d%%" % int(round(v))
		if _syncing:
			return
		GameManager.settings["gfx_render_scale"] = v / 100.0
		GameManager.settings["render_scale"] = v / 100.0
		GameManager.request_save_settings()
		settings_changed.emit()
	)
	add_child(row)
	_controls["gfx_render_scale"] = {"type": "slider", "node": sl, "val_lbl": val_lbl}


func _build_ui() -> void:
	var top_btns: HBoxContainer = HBoxContainer.new()
	top_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_btns.add_theme_constant_override("separation", 10)
	add_child(top_btns)

	var auto_btn: Button = Button.new()
	auto_btn.name = "AutoDetectGraphicsBtn"
	auto_btn.text = LocalizationManager.t("gfx_auto_detect")
	auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_btn.custom_minimum_size.y = _row_height()
	auto_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	auto_btn.pressed.connect(func() -> void:
		GameManager.auto_configure_graphics_for_device()
		sync_from_game_manager()
		settings_changed.emit()
	)
	top_btns.add_child(auto_btn)

	var fair_btn: Button = Button.new()
	fair_btn.name = "FairPlayStandardBtn"
	fair_btn.text = LocalizationManager.t("gfx_fair_play_btn")
	fair_btn.tooltip_text = LocalizationManager.t("gfx_fair_play_desc")
	fair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fair_btn.custom_minimum_size.y = _row_height()
	fair_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	fair_btn.add_theme_color_override("font_color", Color("#6be0ff"))
	fair_btn.pressed.connect(func() -> void:
		GameManager.apply_fair_play_preset()
		sync_from_game_manager()
		settings_changed.emit()
	)
	top_btns.add_child(fair_btn)

	var turbo_btn: Button = Button.new()
	turbo_btn.name = "MaxFpsTurboBtn"
	turbo_btn.text = LocalizationManager.t("gfx_max_fps_turbo")
	turbo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turbo_btn.custom_minimum_size.y = _row_height()
	turbo_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	turbo_btn.add_theme_color_override("font_color", Color("#70f09c"))
	turbo_btn.pressed.connect(func() -> void:
		GameManager.apply_max_fps_turbo_preset()
		sync_from_game_manager()
		settings_changed.emit()
	)
	top_btns.add_child(turbo_btn)

	_add_section("gfx_sec_lighting")
	_add_opt_row("gfx_lighting_quality", "gfx_opt_lighting", [LocalizationManager.t("gfx_l_min"), LocalizationManager.t("gfx_l_opt"), LocalizationManager.t("gfx_l_full")], [0, 1, 2])
	_add_opt_row("gfx_shadows_mode", "gfx_opt_shadows", [LocalizationManager.t("gfx_off"), LocalizationManager.t("gfx_sh_hard"), LocalizationManager.t("gfx_sh_pcf5"), LocalizationManager.t("gfx_sh_high")], [0, 1, 2, 3])
	_add_opt_row("gfx_shadow_resolution", "gfx_opt_shadow_res", ["512", "1024", "2048"], [512, 1024, 2048])

	_add_section("gfx_sec_textures")
	_add_opt_row("gfx_texture_quality", "gfx_opt_textures", ["128 px", "256 px", "512 px"], [0, 1, 2])
	_add_check_row("gfx_normal_wear_detail", "gfx_opt_normals")
	_add_check_row("gfx_reflections_enabled", "gfx_opt_reflections")

	_add_section("gfx_sec_effects")
	_add_opt_row("gfx_particles_level", "gfx_opt_particles", [LocalizationManager.t("gfx_off"), "<= 8", "<= 16", "<= 28"], [0, 1, 2, 3])
	_add_check_row("gfx_light_shafts", "gfx_opt_shafts")
	_add_check_row("gfx_glow_enabled", "gfx_opt_glow")
	_add_opt_row("gfx_crt_mode", "gfx_opt_crt", [LocalizationManager.t("gfx_off"), LocalizationManager.t("gfx_crt_lite"), LocalizationManager.t("gfx_crt_full")], [0, 1, 2])

	_add_section("gfx_sec_screen")
	_add_opt_row("gfx_view_distance", "gfx_opt_view_dist", ["36 m", "45 m", "55 m", "75 m"], [36, 45, 55, 75])
	_add_scale_slider()
	_add_check_row("dynamic_res_enabled", "gfx_opt_dynres")
	_add_opt_row("gfx_fps_limit", "gfx_opt_fps", ["30 FPS", "60 FPS", "90 FPS", "120 FPS", LocalizationManager.t("fps_unlimited")], [30, 60, 90, 120, 0])
	_add_check_row("gfx_vsync_mode", "gfx_opt_vsync")


func sync_from_game_manager() -> void:
	_syncing = true
	for k: String in _controls.keys():
		var info: Dictionary = _controls[k] as Dictionary
		var t: String = str(info["type"])
		if t == "opt":
			var opt: OptionButton = info["node"] as OptionButton
			var vals: Array = info["values"] as Array
			var cur: Variant = GameManager.settings.get(k, vals[0])
			var idx: int = vals.find(cur)
			opt.select(idx if idx >= 0 else 0)
		elif t == "check":
			var chk: CheckButton = info["node"] as CheckButton
			chk.button_pressed = GameManager.dynamic_res_enabled if k == "dynamic_res_enabled" else bool(GameManager.settings.get(k, false))
		elif t == "slider":
			var sl: HSlider = info["node"] as HSlider
			var vl: Label = info["val_lbl"] as Label
			var pct: float = clampf(float(GameManager.settings.get(k, 0.85)) * 100.0, 50.0, 100.0)
			sl.value = pct
			vl.text = "%d%%" % int(round(pct))
	_syncing = false
