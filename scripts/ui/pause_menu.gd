class_name PauseMenu
extends Control

signal crt_setting_changed(enabled: bool)
signal graphics_setting_changed()

@onready var main_panel: PanelContainer = $Center/PausePanel
@onready var pause_title: Label = $Center/PausePanel/Margin/VBox/Title
@onready var shift_info_label: Label = $Center/PausePanel/Margin/VBox/ShiftInfoLabel
@onready var settings_panel: PanelContainer = $Center/SettingsPanel
@onready var settings_title: Label = $Center/SettingsPanel/Margin/VBox/Title
@onready var tabs: TabContainer = $Center/SettingsPanel/Margin/VBox/Tabs
@onready var resume_btn: Button = $Center/PausePanel/Margin/VBox/ResumeButton
@onready var settings_btn: Button = $Center/PausePanel/Margin/VBox/SettingsButton
@onready var restart_btn: Button = $Center/PausePanel/Margin/VBox/RestartButton
@onready var menu_btn: Button = $Center/PausePanel/Margin/VBox/MenuButton
@onready var back_btn: Button = $Center/SettingsPanel/Margin/VBox/BackButton

@onready var win_mode_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/WinModeRow/Label"
@onready var win_mode_opt: OptionButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/WinModeRow/WinModeOpt"
@onready var res_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/ResRow/Label"
@onready var res_opt: OptionButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/ResRow/ResOpt"
@onready var gfx_quality_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/QualityRow/Label"
@onready var gfx_quality_opt: OptionButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/QualityRow/GraphicsQualityOpt"
@onready var fps_limit_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/FpsRow/Label"
@onready var fps_limit_opt: OptionButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/FpsRow/FpsLimitOpt"
@onready var render_scale_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/RenderScaleRow/Label"
@onready var render_scale_opt: OptionButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/RenderScaleRow/RenderScaleOpt"
@onready var ui_scale_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/UiScaleRow/Label"
@onready var ui_scale_slider: HSlider = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/UiScaleRow/UiScaleSlider"
@onready var ui_scale_value: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/UiScaleRow/UiScaleValue"
@onready var vsync_check: CheckButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VsyncCheck"
@onready var show_fps_check: CheckButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/ShowFpsCheck"
@onready var apply_display_btn: Button = $"Center/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/ApplyDisplayBtn"

@onready var vol_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VolRow/VolLabel"
@onready var vol_slider: HSlider = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VolRow/VolSlider"
@onready var vol_value: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VolRow/VolValue"
@onready var sens_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/SensRow/SensLabel"
@onready var sens_slider: HSlider = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/SensRow/SensSlider"
@onready var sens_value: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/SensRow/SensValue"
@onready var fov_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/FovRow/FovLabel"
@onready var fov_slider: HSlider = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/FovRow/FovSlider"
@onready var fov_value: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/FovRow/FovValue"
@onready var crt_check: CheckButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/CrtCheck"
@onready var lang_label: Label = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/LangRow/LangLabel"
@onready var lang_opt: OptionButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/LangRow/LanguageOpt"
@onready var assist_check: CheckButton = $"Center/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/AssistCheck"

var _mic_mode_lbl: Label = null
var _mic_mode_opt: OptionButton = null
var _mic_thr_lbl: Label = null
var _mic_thr_slider: HSlider = null
var _mic_status_lbl: Label = null
var _mic_lvl_bar: ProgressBar = null
var _touch_customizer_btn: Button = null
var _custom_gfx_panel: CustomGraphicsPanel = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_populate_display_options()
	_apply_styles()
	_build_mic_controls()
	_build_mobile_controls()
	_setup_settings_panel_mobile_scroll()
	GameManager.apply_mobile_touch_sizing(self)
	if back_btn != null:
		back_btn.set_meta("keep_compact_height", true)
		back_btn.custom_minimum_size.y = 56.0 if GameManager.is_mobile_ui() else 48.0
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	refresh_texts()

	resume_btn.pressed.connect(_on_resume_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	restart_btn.pressed.connect(_on_restart_pressed)
	menu_btn.pressed.connect(_on_menu_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	apply_display_btn.pressed.connect(_on_apply_display_pressed)
	gfx_quality_opt.item_selected.connect(func(idx: int) -> void: render_scale_opt.select(clampi(idx, 0, 2)))
	lang_opt.item_selected.connect(func(idx: int) -> void: LocalizationManager.set_language("ru" if idx == 0 else "en"))
	ui_scale_slider.value_changed.connect(_on_ui_scale_changed)
	vol_slider.value_changed.connect(_on_vol_changed)
	sens_slider.value_changed.connect(_on_sens_changed)
	fov_slider.value_changed.connect(_on_fov_changed)
	crt_check.toggled.connect(_on_crt_toggled)
	assist_check.toggled.connect(_on_assist_toggled)


func _populate_display_options() -> void:
	win_mode_opt.clear()
	win_mode_opt.add_item(LocalizationManager.t("win_mode_fullscreen"), 0)
	win_mode_opt.add_item(LocalizationManager.t("win_mode_exclusive"), 1)
	win_mode_opt.add_item(LocalizationManager.t("win_mode_windowed"), 2)

	res_opt.clear()
	for i: int in range(GameManager.RESOLUTIONS.size()):
		var r: String = GameManager.RESOLUTIONS[i]
		res_opt.add_item(LocalizationManager.t("res_auto") if r == "auto" else r, i)

	render_scale_opt.clear()
	render_scale_opt.add_item("75%", 0)
	render_scale_opt.add_item("85%", 1)
	render_scale_opt.add_item("100%", 2)

	gfx_quality_opt.clear()
	gfx_quality_opt.add_item(LocalizationManager.t("gfx_low"), 0)
	gfx_quality_opt.add_item(LocalizationManager.t("gfx_medium"), 1)
	gfx_quality_opt.add_item(LocalizationManager.t("gfx_high"), 2)

	fps_limit_opt.clear()
	fps_limit_opt.add_item("60 FPS", 0)
	fps_limit_opt.add_item("120 FPS", 1)
	fps_limit_opt.add_item(LocalizationManager.t("fps_unlimited"), 2)

	lang_opt.clear()
	lang_opt.add_item("Русский (RU)", 0)
	lang_opt.add_item("English (EN)", 1)


func refresh_texts() -> void:
	pause_title.text = LocalizationManager.t("pause_title")
	settings_title.text = LocalizationManager.t("menu_settings")
	tabs.set_tab_title(0, LocalizationManager.t("tab_display"))
	tabs.set_tab_title(1, LocalizationManager.t("tab_game_audio"))
	resume_btn.text = LocalizationManager.t("btn_resume")
	settings_btn.text = LocalizationManager.t("menu_settings")
	restart_btn.text = LocalizationManager.t("btn_restart")
	menu_btn.text = LocalizationManager.t("btn_main_menu")
	if resume_btn is HorrorMenuButton:
		(resume_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("btn_resume"), "ESC")
	if settings_btn is HorrorMenuButton:
		(settings_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("menu_settings"), "")
	if restart_btn is HorrorMenuButton:
		(restart_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("btn_restart"), "")
	if menu_btn is HorrorMenuButton:
		(menu_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("btn_main_menu"), "")
	if _touch_customizer_btn != null:
		_touch_customizer_btn.text = LocalizationManager.t("set_touch_customizer_btn")
		_touch_customizer_btn.visible = GameManager.is_mobile_ui()
	back_btn.text = LocalizationManager.t("btn_back")
	win_mode_label.text = LocalizationManager.t("set_window_mode")
	res_label.text = LocalizationManager.t("set_resolution")
	gfx_quality_label.text = LocalizationManager.t("set_gfx_quality")
	fps_limit_label.text = LocalizationManager.t("set_fps_limit")
	render_scale_label.text = LocalizationManager.t("set_render_scale")
	ui_scale_label.text = LocalizationManager.t("set_ui_scale")
	vsync_check.text = LocalizationManager.t("set_vsync")
	show_fps_check.text = LocalizationManager.t("set_show_fps")
	apply_display_btn.text = LocalizationManager.t("btn_apply")
	vol_label.text = LocalizationManager.t("set_volume")
	sens_label.text = LocalizationManager.t("set_sensitivity")
	fov_label.text = LocalizationManager.t("set_fov")
	crt_check.text = LocalizationManager.t("set_crt")
	lang_label.text = LocalizationManager.t("set_language")
	_populate_display_options()
	_refresh_mic_texts()
	_sync_settings()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause_game") or event.is_echo():
		return
	for mb: Node in get_tree().get_nodes_in_group("manual_book_ui"):
		if mb is CanvasItem and (mb as CanvasItem).visible:
			return
	if GameManager.current_state == GameManager.GameState.PLAYING:
		get_viewport().set_input_as_handled()
		_open_pause()
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		get_viewport().set_input_as_handled()
		_on_resume_pressed()


func _make_panel_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.027, 0.039, 0.059, 0.92)
	sb.border_color = Color("#242d3a")
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	main_panel.add_theme_stylebox_override("panel", _make_panel_style())
	settings_panel.add_theme_stylebox_override("panel", _make_panel_style())
	if resume_btn is HorrorMenuButton:
		(resume_btn as HorrorMenuButton).configure_horror("01", LocalizationManager.t("btn_resume"), "ESC", true, false, 1.1)
	if settings_btn is HorrorMenuButton:
		(settings_btn as HorrorMenuButton).configure_horror("02", LocalizationManager.t("menu_settings"), "", false, false, 2.2)
	if restart_btn is HorrorMenuButton:
		(restart_btn as HorrorMenuButton).configure_horror("03", LocalizationManager.t("btn_restart"), "", false, false, 3.3)
	if menu_btn is HorrorMenuButton:
		(menu_btn as HorrorMenuButton).configure_horror("04", LocalizationManager.t("btn_main_menu"), "", false, true, 4.4)
	for b: Button in [back_btn, apply_display_btn]:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 58.0 if GameManager.is_mobile_ui() else 48.0)
		var n: StyleBoxFlat = StyleBoxFlat.new()
		n.bg_color = Color(0.08, 0.10, 0.13, 0.95)
		n.border_color = Color("#4a525e")
		n.set_border_width_all(1)
		n.set_content_margin_all(10)
		b.add_theme_stylebox_override("normal", n)
		var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
		h.border_color = Color("#d99b26")
		b.add_theme_stylebox_override("hover", h)


func _sync_settings() -> void:
	if shift_info_label != null:
		shift_info_label.text = LocalizationManager.t("pause_shift_info", [GameManager.shift_level, GameManager.get_difficulty_name()])
	lang_opt.select(0 if LocalizationManager.current_locale == "ru" else 1)
	win_mode_opt.select(clampi(int(GameManager.settings.get("window_mode", 0)), 0, 2))
	var res_str: String = str(GameManager.settings.get("resolution", "1920x1080"))
	var res_idx: int = GameManager.RESOLUTIONS.find(res_str)
	res_opt.select(res_idx if res_idx >= 0 else 6)
	gfx_quality_opt.select(clampi(int(GameManager.settings.get("graphics_quality", 1)), 0, 2))
	var fps_cap: int = int(GameManager.settings.get("fps_limit", 60))
	fps_limit_opt.select(0 if fps_cap == 60 else (1 if fps_cap == 120 else 2))
	show_fps_check.button_pressed = bool(GameManager.settings.get("show_fps", true))
	var rs: float = float(GameManager.settings.get("render_scale", 0.85))
	render_scale_opt.select(0 if rs <= 0.78 else (1 if rs <= 0.90 else 2))
	ui_scale_slider.value = float(GameManager.settings.get("ui_scale", 1.0))
	ui_scale_value.text = "%d%%" % int(round(ui_scale_slider.value * 100.0))
	vsync_check.button_pressed = bool(GameManager.settings.get("vsync", true))

	vol_slider.value = float(GameManager.settings.get("volume", 0.85))
	sens_slider.value = float(GameManager.settings.get("sensitivity", 0.0022)) * 1000.0
	fov_slider.value = float(GameManager.settings.get("fov", 78.0))
	crt_check.button_pressed = bool(GameManager.settings.get("crt_enabled", true))
	var locked_on: bool = GameManager.shift_level <= 1 and not GameManager.first_shift_completed
	if locked_on:
		assist_check.button_pressed = true
		assist_check.disabled = true
		assist_check.text = LocalizationManager.t("set_assist_locked")
	else:
		assist_check.disabled = false
		assist_check.button_pressed = bool(GameManager.settings.get("assist_enabled", false))
		assist_check.text = LocalizationManager.t("set_assist")
	vol_value.text = "%d%%" % int(round(vol_slider.value * 100.0))
	sens_value.text = "%.1f" % sens_slider.value
	fov_value.text = "%d°" % int(round(fov_slider.value))


func _build_mic_controls() -> void:
	var host: VBoxContainer = tabs.get_tab_control(1) as VBoxContainer if tabs != null and tabs.get_tab_count() > 1 else null
	if host == null:
		return
	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	_mic_mode_lbl = Label.new()
	_mic_mode_lbl.custom_minimum_size = Vector2(210, 0)
	_mic_mode_lbl.add_theme_font_size_override("font_size", 16)
	mode_row.add_child(_mic_mode_lbl)
	_mic_mode_opt = OptionButton.new()
	_mic_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_mode_opt.item_selected.connect(func(idx: int) -> void:
		GameManager.set_mic_settings(idx, GameManager.mic_threshold)
	)
	mode_row.add_child(_mic_mode_opt)
	host.add_child(mode_row)

	var thr_row: HBoxContainer = HBoxContainer.new()
	thr_row.add_theme_constant_override("separation", 12)
	_mic_thr_lbl = Label.new()
	_mic_thr_lbl.custom_minimum_size = Vector2(210, 0)
	_mic_thr_lbl.add_theme_font_size_override("font_size", 16)
	thr_row.add_child(_mic_thr_lbl)
	_mic_thr_slider = HSlider.new()
	_mic_thr_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_thr_slider.min_value = 0.02
	_mic_thr_slider.max_value = 0.50
	_mic_thr_slider.step = 0.01
	_mic_thr_slider.value = GameManager.mic_threshold
	_mic_thr_slider.value_changed.connect(func(v: float) -> void:
		GameManager.set_mic_settings(GameManager.mic_mode, v)
	)
	thr_row.add_child(_mic_thr_slider)
	_mic_status_lbl = Label.new()
	_mic_status_lbl.custom_minimum_size = Vector2(88, 0)
	_mic_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mic_status_lbl.add_theme_font_size_override("font_size", 13)
	thr_row.add_child(_mic_status_lbl)
	host.add_child(thr_row)

	_mic_lvl_bar = ProgressBar.new()
	_mic_lvl_bar.custom_minimum_size = Vector2(0, 10)
	_mic_lvl_bar.max_value = 1.0
	_mic_lvl_bar.show_percentage = false
	host.add_child(_mic_lvl_bar)

	if VoiceManager != null:
		VoiceManager.mic_level_updated.connect(func(lvl: float, _tx: bool) -> void:
			if _mic_lvl_bar != null:
				_mic_lvl_bar.value = lvl
		)
	_refresh_mic_texts()


func _refresh_mic_texts() -> void:
	if _mic_mode_lbl != null:
		_mic_mode_lbl.text = LocalizationManager.t("set_mic_mode")
	if _mic_mode_opt != null:
		_mic_mode_opt.clear()
		_mic_mode_opt.add_item(LocalizationManager.t("mic_mode_off"), 0)
		_mic_mode_opt.add_item(LocalizationManager.t("mic_mode_ptt"), 1)
		_mic_mode_opt.add_item(LocalizationManager.t("mic_mode_always"), 2)
		_mic_mode_opt.select(clampi(GameManager.mic_mode, 0, 2))
	if _mic_thr_lbl != null:
		_mic_thr_lbl.text = LocalizationManager.t("set_mic_threshold")
	if _mic_status_lbl != null:
		var has_mic: bool = VoiceManager != null and VoiceManager.mic_available
		_mic_status_lbl.text = LocalizationManager.t("mic_ready" if has_mic else "mic_missing")
		_mic_status_lbl.modulate = Color("#5fd987") if has_mic else Color("#e06c60")


func _build_mobile_controls() -> void:
	var disp_tab: VBoxContainer = tabs.get_tab_control(0) as VBoxContainer if tabs != null and tabs.get_tab_count() > 0 else null
	if disp_tab != null and GameManager.is_mobile_platform():
		for hide_n: String in ["WinModeRow", "ResRow", "VsyncCheck"]:
			var node: CanvasItem = disp_tab.get_node_or_null(hide_n) as CanvasItem
			if node != null:
				node.visible = false
		fps_limit_opt.clear()
		fps_limit_opt.add_item("30 FPS", 0)
		fps_limit_opt.add_item("60 FPS", 1)
		fps_limit_opt.add_item("120 FPS", 2)
		fps_limit_opt.select(0 if GameManager.mobile_fps_limit <= 30 else (2 if GameManager.mobile_fps_limit >= 120 else 1))
	if disp_tab != null:
		for legacy_n: String in ["QualityRow", "FpsRow", "RenderScaleRow", "VsyncCheck"]:
			var ln: CanvasItem = disp_tab.get_node_or_null(legacy_n) as CanvasItem
			if ln != null:
				ln.visible = false
		_custom_gfx_panel = CustomGraphicsPanel.new()
		_custom_gfx_panel.name = "CustomGraphicsPanel"
		_custom_gfx_panel.settings_changed.connect(func() -> void:
			GameManager.apply_custom_graphics()
			graphics_setting_changed.emit()
		)
		disp_tab.add_child(_custom_gfx_panel)
		if apply_display_btn != null and apply_display_btn.get_parent() == disp_tab:
			disp_tab.move_child(_custom_gfx_panel, apply_display_btn.get_index())

		var dp_cb: CheckButton = CheckButton.new()
		dp_cb.name = "DetailedPerfCheck"
		dp_cb.text = LocalizationManager.t("set_detailed_perf")
		dp_cb.button_pressed = GameManager.detailed_perf_overlay
		dp_cb.toggled.connect(func(on: bool) -> void: GameManager.set_detailed_perf_overlay(on))
		disp_tab.add_child(dp_cb)
	var game_tab: VBoxContainer = tabs.get_tab_control(1) as VBoxContainer if tabs != null and tabs.get_tab_count() > 1 else null
	if game_tab == null:
		return
	if not GameManager.is_mobile_platform():
		var prev_cb: CheckButton = CheckButton.new()
		prev_cb.name = "MobilePreviewCheck"
		prev_cb.text = LocalizationManager.t("set_mobile_preview")
		prev_cb.button_pressed = GameManager.mobile_preview_mode
		prev_cb.toggled.connect(func(on: bool) -> void:
			GameManager.set_mobile_preview_mode(on)
			if _touch_customizer_btn != null:
				_touch_customizer_btn.visible = GameManager.is_mobile_ui()
		)
		game_tab.add_child(prev_cb)
	else:
		var gyro_cb: CheckButton = CheckButton.new()
		gyro_cb.text = LocalizationManager.t("set_gyro_aim")
		gyro_cb.button_pressed = GameManager.gyro_aim
		gyro_cb.toggled.connect(func(on: bool) -> void:
			GameManager.set_mobile_settings(GameManager.touch_sensitivity, GameManager.touch_controls_scale, on, GameManager.mobile_fps_limit)
		)
		game_tab.add_child(gyro_cb)

	var z_row: HBoxContainer = HBoxContainer.new()
	z_row.name = "CamBlockZoneRow"
	z_row.add_theme_constant_override("separation", 12)
	var z_lbl: Label = Label.new()
	z_lbl.custom_minimum_size = Vector2(210, 0)
	z_lbl.text = LocalizationManager.t("set_cam_block_zone")
	z_row.add_child(z_lbl)
	var z_opt: OptionButton = OptionButton.new()
	z_opt.name = "CamBlockZoneOpt"
	z_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_opt.add_item(LocalizationManager.t("cam_zone_left_half"), 0)
	z_opt.add_item(LocalizationManager.t("cam_zone_left_wide"), 1)
	z_opt.add_item(LocalizationManager.t("cam_zone_right_half"), 2)
	z_opt.add_item(LocalizationManager.t("cam_zone_controls_only"), 3)
	z_opt.select(clampi(GameManager.touch_camera_block_zone, 0, 3))
	z_opt.item_selected.connect(func(idx: int) -> void: GameManager.set_touch_camera_block_zone(idx))
	z_row.add_child(z_opt)
	game_tab.add_child(z_row)

	_touch_customizer_btn = Button.new()
	_touch_customizer_btn.name = "TouchCustomizerBtn"
	_touch_customizer_btn.custom_minimum_size = Vector2(0, 54)
	_touch_customizer_btn.set_meta("keep_compact_height", true)
	_touch_customizer_btn.text = LocalizationManager.t("set_touch_customizer_btn")
	_touch_customizer_btn.visible = GameManager.is_mobile_ui()
	_touch_customizer_btn.add_theme_font_size_override("font_size", 16)
	var tsb: StyleBoxFlat = StyleBoxFlat.new()
	tsb.bg_color = Color(0.18, 0.12, 0.04, 0.96)
	tsb.border_color = Color("#d99b26")
	tsb.set_border_width_all(1)
	tsb.border_width_left = 3
	tsb.set_content_margin_all(8)
	_touch_customizer_btn.add_theme_stylebox_override("normal", tsb)
	var tsb_h: StyleBoxFlat = tsb.duplicate() as StyleBoxFlat
	tsb_h.bg_color = Color(0.28, 0.18, 0.06, 1.0)
	tsb_h.border_color = Color("#f5c256")
	_touch_customizer_btn.add_theme_stylebox_override("hover", tsb_h)
	_touch_customizer_btn.add_theme_color_override("font_color", Color("#f5d27a"))
	_touch_customizer_btn.pressed.connect(_on_touch_customizer_pressed)
	var outer_vbox: VBoxContainer = settings_panel.get_node_or_null("Margin/VBox") as VBoxContainer
	if outer_vbox != null and back_btn != null:
		outer_vbox.add_child(_touch_customizer_btn)
		outer_vbox.move_child(_touch_customizer_btn, back_btn.get_index())
	else:
		game_tab.add_child(_touch_customizer_btn)


func _on_touch_customizer_pressed() -> void:
	var tcu: Node = get_tree().get_first_node_in_group("touch_size_customizer_ui")
	if tcu != null and tcu.has_method("open_customizer"):
		if tcu.has_signal("closed") and not tcu.is_connected("closed", _on_touch_customizer_closed):
			tcu.connect("closed", _on_touch_customizer_closed)
		visible = false
		tcu.call("open_customizer")


func _on_touch_customizer_closed() -> void:
	visible = true
	main_panel.visible = false
	settings_panel.visible = true
	_fit_settings_panel_height()


func _setup_settings_panel_mobile_scroll() -> void:
	if tabs == null or settings_panel == null:
		return
	for i: int in range(tabs.get_tab_count()):
		var tab_ctrl: Control = tabs.get_tab_control(i)
		if tab_ctrl == null or tab_ctrl is ScrollContainer:
			continue
		var tab_name: String = tab_ctrl.name
		var tab_title: String = tabs.get_tab_title(i)
		var sc: ScrollContainer = ScrollContainer.new()
		sc.name = tab_name
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		sc.clip_contents = true
		sc.follow_focus = true
		sc.scroll_deadzone = 14
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb_s: VScrollBar = sc.get_v_scroll_bar()
		if vb_s != null:
			vb_s.custom_minimum_size.x = 14.0 if GameManager.is_mobile_ui() else 10.0
			vb_s.mouse_filter = Control.MOUSE_FILTER_STOP
		tabs.remove_child(tab_ctrl)
		tab_ctrl.name = "TabContent"
		tab_ctrl.visible = true
		tab_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_ctrl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		sc.add_child(tab_ctrl)
		tabs.add_child(sc)
		tabs.move_child(sc, i)
		tabs.set_tab_title(i, tab_title)
		_set_scroll_children_pass(tab_ctrl)
	tabs.current_tab = 0
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_fit_settings_panel_height):
		vp.size_changed.connect(_fit_settings_panel_height)
	_fit_settings_panel_height()


func _set_scroll_children_pass(node: Node) -> void:
	if node is Button or node is BaseButton or node is HSlider:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for ch: Node in node.get_children():
		_set_scroll_children_pass(ch)


func _fit_settings_panel_height() -> void:
	if tabs == null or settings_panel == null:
		return
	var vp: Viewport = get_viewport()
	var vp_h: float = vp.get_visible_rect().size.y if vp != null else 1080.0
	var target_h: float = clampf(vp_h - 330.0, 260.0, 500.0)
	tabs.custom_minimum_size = Vector2(0.0, target_h)


func open_from_os_pause() -> void:
	if visible:
		return
	_open_pause()


func _open_pause() -> void:
	_sync_settings()
	if restart_btn != null:
		restart_btn.visible = (not NetworkManager.is_online()) or NetworkManager.is_authority()
	visible = true
	main_panel.visible = true
	settings_panel.visible = false
	GameManager.set_state(GameManager.GameState.PAUSED)


func _on_resume_pressed() -> void:
	visible = false
	settings_panel.visible = false
	GameManager.set_state(GameManager.GameState.PLAYING)


func _on_settings_pressed() -> void:
	main_panel.visible = false
	settings_panel.visible = true


func _on_back_pressed() -> void:
	settings_panel.visible = false
	main_panel.visible = true


func _on_apply_display_pressed() -> void:
	GameManager.settings["window_mode"] = win_mode_opt.selected
	var ri: int = clampi(res_opt.selected, 0, GameManager.RESOLUTIONS.size() - 1)
	GameManager.settings["resolution"] = GameManager.RESOLUTIONS[ri]
	GameManager.set_show_fps(show_fps_check.button_pressed)
	GameManager.settings["ui_scale"] = ui_scale_slider.value
	GameManager.save_settings()
	if _custom_gfx_panel != null:
		_custom_gfx_panel.sync_from_game_manager()
	GameManager.apply_display_settings()
	GameManager.apply_custom_graphics()
	graphics_setting_changed.emit()


func _on_ui_scale_changed(val: float) -> void:
	ui_scale_value.text = "%d%%" % int(round(val * 100.0))


func _on_restart_pressed() -> void:
	visible = false
	GameManager.start_new_shift(false)


func _on_menu_pressed() -> void:
	visible = false
	get_tree().paused = false
	NetworkManager.disconnect_session()
	GameManager.set_state(GameManager.GameState.MENU)
	SceneTransitionManager.transition_to("main_menu")


func _on_vol_changed(val: float) -> void:
	GameManager.settings["volume"] = val
	AudioManager.set_master_volume(val)
	GameManager.request_save_settings()
	vol_value.text = "%d%%" % int(round(val * 100.0))


func _on_sens_changed(val: float) -> void:
	GameManager.settings["sensitivity"] = val / 1000.0
	GameManager.request_save_settings()
	sens_value.text = "%.1f" % val


func _on_fov_changed(val: float) -> void:
	GameManager.settings["fov"] = val
	GameManager.request_save_settings()
	fov_value.text = "%d°" % int(round(val))


func _on_crt_toggled(enabled: bool) -> void:
	GameManager.settings["crt_enabled"] = enabled
	GameManager.save_settings()
	crt_setting_changed.emit(enabled)


func _on_assist_toggled(enabled: bool) -> void:
	if GameManager.shift_level <= 1 and not GameManager.first_shift_completed:
		return
	GameManager.set_assist_enabled(enabled)
