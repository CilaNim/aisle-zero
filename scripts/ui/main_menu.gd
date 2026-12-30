extends Node3D

@onready var camera: Camera3D = $BgCamera
@onready var bg_world: Node3D = $BgWorld
@onready var lamp_pivot: Node3D = $BgWorld/LampPivot
@onready var flicker_light: SpotLight3D = $BgWorld/LampPivot/FlickerLight
@onready var fill_light: OmniLight3D = $BgWorld/LampPivot/FillLight
@onready var crt_rect: ColorRect = $CrtLayer/CrtRect

@onready var rec_label: Label = $CctvOverlay/OverlayRoot/CctvTopRight/RecRow/RecLabel
@onready var clock_label: Label = $CctvOverlay/OverlayRoot/CctvTopRight/ClockLabel
@onready var signal_label: Label = $CctvOverlay/OverlayRoot/CctvTopRight/SignalLabel
@onready var status_label: Label = $CctvOverlay/OverlayRoot/StatusBottomRight

@onready var main_panel: PanelContainer = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel
@onready var header_box: VBoxContainer = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/HeaderBox
@onready var logo_rect: TextureRect = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/HeaderBox/LogoRect
@onready var subtitle_label: Label = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/HeaderBox/SubTitle
@onready var ru_lang_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/HeaderBox/LangSwitchRow/RuLangBtn
@onready var en_lang_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/HeaderBox/LangSwitchRow/EnLangBtn
@onready var menu_scroll: ScrollContainer = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer
@onready var menu_buttons_list: VBoxContainer = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList
@onready var scroll_down_hint_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/ScrollDownHintButton
@onready var diff_title_label: Label = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffTitle
@onready var diff_easy_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffRow/EasyBtn
@onready var diff_std_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffRow/StdBtn
@onready var diff_hard_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffRow/HardBtn
@onready var diff_night_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffRow/NightBtn
@onready var diff_card: PanelContainer = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffCard
@onready var diff_card_label: Label = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DiffCard/CardMargin/DiffCardLabel
@onready var shift_title_label: Label = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/ShiftTitle
@onready var prev_shift_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/ShiftRow/PrevShiftBtn
@onready var shift_name_label: Label = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/ShiftRow/ShiftNameLabel
@onready var next_shift_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/ShiftRow/NextShiftBtn
@onready var shift_mod_label: Label = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/ShiftModLabel
@onready var start_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/StartButton
@onready var coop_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/CoopButton
@onready var settings_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/SettingsButton
@onready var coop_lobby_ui: CoopLobbyUI = $UI/Root/SafeMargin/Layout/RightArea/CoopLobbyUI
@onready var briefing_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/BriefingButton
@onready var dossier_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/DossierButton
@onready var mutators_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/MutatorsButton
@onready var achievements_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/AchievementsButton
@onready var intro_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/IntroButton
@onready var achievements_ui: AchievementsUI = $UI/Root/SafeMargin/Layout/RightArea/AchievementsUI
@onready var mutators_panel: MutatorsPanel = $UI/Root/SafeMargin/Layout/RightArea/MutatorsPanel
@onready var quit_btn: Button = $UI/Root/SafeMargin/Layout/LeftAnchor/MainPanel/Margin/LeftPanelVBox/MenuScrollContainer/MenuButtonsList/QuitButton

@onready var settings_panel: PanelContainer = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel
@onready var settings_title: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Title
@onready var tabs: TabContainer = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs
@onready var win_mode_label: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ModeRow/Label
@onready var win_mode_opt: OptionButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ModeRow/WindowModeOption
@onready var res_label: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ResRow/Label
@onready var res_opt: OptionButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ResRow/ResolutionOption
@onready var gfx_quality_label: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/QualityRow/Label
@onready var gfx_quality_opt: OptionButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/QualityRow/GraphicsQualityOption
@onready var fps_limit_label: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/FpsRow/Label
@onready var fps_limit_opt: OptionButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/FpsRow/FpsLimitOption
@onready var render_scale_label: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ScaleRow/Label
@onready var render_scale_opt: OptionButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ScaleRow/RenderScaleOption
@onready var vsync_check: CheckButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/VsyncCheck
@onready var show_fps_check: CheckButton = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ShowFpsCheck
@onready var ui_scale_label: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/UiScaleRow/Label
@onready var ui_scale_slider: HSlider = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/UiScaleRow/UiScaleSlider
@onready var ui_scale_value: Label = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/UiScaleRow/UiScaleValue
@onready var apply_display_btn: Button = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox/ApplyDisplayBtn

@onready var vol_label: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/VolRow/VolLabel"
@onready var vol_slider: HSlider = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/VolRow/VolSlider"
@onready var vol_value: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/VolRow/VolValue"
@onready var sens_label: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/SensRow/SensLabel"
@onready var sens_slider: HSlider = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/SensRow/SensSlider"
@onready var sens_value: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/SensRow/SensValue"
@onready var fov_label: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/FovRow/FovLabel"
@onready var fov_slider: HSlider = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/FovRow/FovSlider"
@onready var fov_value: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/FovRow/FovValue"
@onready var crt_check: CheckButton = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/CrtCheck"
@onready var lang_label: Label = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/LangRow/LangLabel"
@onready var lang_opt: OptionButton = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/LangRow/LanguageOption"
@onready var assist_check: CheckButton = $"UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox/AssistCheck"
@onready var close_settings_btn: Button = $UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/CloseSettingsBtn

@onready var briefing_panel: PanelContainer = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel
@onready var brief_title_lbl: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/Title
@onready var brief_ctrl_hdr: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/ControlsHeader
@onready var brief_ctrl_txt: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/ControlsText
@onready var brief_noise_hdr: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/NoiseHeader
@onready var brief_noise_txt: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/NoiseText
@onready var brief_sensor_hdr: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/SensorHeader
@onready var brief_sensor_txt: Label = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/SensorText
@onready var close_briefing_btn: Button = $UI/Root/SafeMargin/Layout/RightArea/BriefingPanel/Margin/VBox/CloseBriefingBtn
@onready var dossier_panel: PanelContainer = $UI/Root/SafeMargin/Layout/RightArea/DossierPanel
@onready var dossier_title: Label = $UI/Root/SafeMargin/Layout/RightArea/DossierPanel/Margin/VBox/Title
@onready var dossier_overview: Label = $UI/Root/SafeMargin/Layout/RightArea/DossierPanel/Margin/VBox/OverviewLabel
@onready var dossier_list: VBoxContainer = $UI/Root/SafeMargin/Layout/RightArea/DossierPanel/Margin/VBox/Split/LogListScroll/LogList
@onready var dossier_detail: Label = $UI/Root/SafeMargin/Layout/RightArea/DossierPanel/Margin/VBox/Split/LogDetailScroll/LogDetailLabel
@onready var close_dossier_btn: Button = $UI/Root/SafeMargin/Layout/RightArea/DossierPanel/Margin/VBox/CloseDossierBtn

var _sway_time: float = 0.0
var _flicker_timer: float = 0.0
var _menu_flicker_mult: float = 0.0
var _rec_timer: float = 0.0
var _clock_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _parallax_target: Vector2 = Vector2.ZERO
var _parallax_cur: Vector2 = Vector2.ZERO

@onready var touch_customizer_ui: TouchSizeCustomizerUI = $TouchCustomizerLayer/TouchSizeCustomizerUI
var _sway_cables: Array[Node3D] = []
var _apparition_rig: Node3D = null
var _apparition_jaw: Node3D = null
var _apparition_head: Node3D = null
var _unit_head_base_yaw: float = 0.0
var _apparition_state: int = 0  # 0=walk_in, 1=search_look, 2=retreat
var _apparition_timer: float = 0.0
var _menu_patrol_phase_t: float = 0.0
var _apparition_fault_light: OmniLight3D = null
var _subtitle_glitch_timer: float = 9.0
var _subtitle_glitch_active: float = 0.0
var _subtitle_base_pos: Vector2 = Vector2.ZERO
var _term_header_lbl: Label = null
var _term_status_lbl: Label = null
var _build_tag_lbl: Label = null
var _oscilloscope: MenuOscilloscope = null
var _touch_customizer_btn: Button = null
var _skip_intro_check: CheckButton = null
var _menu_scroll: ScrollContainer = null
var _scroll_touch_idx: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_last_y: float = 0.0
var _touch_start_scroll: float = 0.0
var _is_touch_scrolling: bool = false
var _scroll_velocity: float = 0.0
var _scroll_float: float = 0.0
var _suppress_click_until_msec: int = 0
var _scroll_tween: Tween = null
var _selected_shift: int = 1
var _mic_mode_opt: OptionButton = null
var _mic_mode_lbl: Label = null
var _mic_thr_lbl: Label = null
var _mic_thr_slider: HSlider = null
var _mic_lvl_bar: ProgressBar = null
var _mic_status_lbl: Label = null
var _custom_gfx_panel: CustomGraphicsPanel = null


func _ready() -> void:
	_rng.randomize()
	_apparition_timer = _rng.randf_range(10.0, 17.0)
	_subtitle_glitch_timer = _rng.randf_range(7.0, 12.0)
	_selected_shift = clampi(GameManager.max_unlocked_shift, 1, 11 if GameManager.campaign_completed else 10)
	GameManager.set_state(GameManager.GameState.MENU)
	AudioManager.start_ambient()
	if camera != null:
		camera.far = 36.0 if GameManager.is_mobile_ui() else 75.0
	if quit_btn != null:
		quit_btn.visible = OS.get_name() != "iOS"

	_build_background_corridor()
	_build_apparition_rig()
	_build_screen_atmosphere()
	_setup_menu_scroll()
	_enforce_overlay_mouse_filters()
	_configure_horror_buttons()
	_load_logo()
	_populate_display_options()
	_apply_styles()
	GameManager.apply_mobile_touch_sizing(self)
	_apply_header_and_hint_compact_sizes()
	_enforce_overlay_mouse_filters()
	_sync_settings_ui()
	_sync_difficulty_ui()
	_update_status_line()
	_update_clock()

	_connect_button_sfx(ru_lang_btn)
	_connect_button_sfx(en_lang_btn)
	ru_lang_btn.pressed.connect(func() -> void: LocalizationManager.set_language("ru"))
	en_lang_btn.pressed.connect(func() -> void: LocalizationManager.set_language("en"))
	lang_opt.item_selected.connect(func(idx: int) -> void: LocalizationManager.set_language("ru" if idx == 0 else "en"))
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	refresh_texts()

	_connect_button_sfx(diff_easy_btn)
	_connect_button_sfx(diff_std_btn)
	_connect_button_sfx(diff_hard_btn)
	_connect_button_sfx(diff_night_btn)
	_connect_button_sfx(prev_shift_btn)
	_connect_button_sfx(next_shift_btn)
	_connect_button_sfx(apply_display_btn)
	_connect_button_sfx(close_settings_btn)
	_connect_button_sfx(close_briefing_btn)
	_connect_button_sfx(close_dossier_btn)

	diff_easy_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.EASY))
	diff_std_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.STANDARD))
	diff_hard_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.HARD))
	diff_night_btn.pressed.connect(_on_diff_selected.bind(GameManager.DifficultyPreset.NIGHTMARE))
	prev_shift_btn.pressed.connect(_on_shift_step.bind(-1))
	next_shift_btn.pressed.connect(_on_shift_step.bind(1))
	start_btn.pressed.connect(_on_start_pressed)
	coop_btn.pressed.connect(_on_coop_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	briefing_btn.pressed.connect(_on_briefing_pressed)
	dossier_btn.pressed.connect(_on_dossier_pressed)
	mutators_btn.pressed.connect(_on_mutators_pressed)
	achievements_btn.pressed.connect(_on_achievements_pressed)
	if intro_btn != null:
		intro_btn.pressed.connect(func() -> void: GameManager.replay_launch_cutscene())
	quit_btn.pressed.connect(_on_quit_pressed)
	_build_mic_controls()
	_build_mobile_controls()
	_setup_settings_panel_mobile_scroll()
	GameManager.apply_mobile_touch_sizing(self)
	_apply_header_and_hint_compact_sizes()
	if touch_customizer_ui != null and not touch_customizer_ui.closed.is_connected(_on_touch_customizer_closed):
		touch_customizer_ui.closed.connect(_on_touch_customizer_closed)
	GameManager.mutators_changed.connect(_refresh_mutator_ach_buttons)
	GameManager.achievement_unlocked.connect(func(_id: String) -> void: _refresh_mutator_ach_buttons())
	apply_display_btn.pressed.connect(_on_apply_display_pressed)
	gfx_quality_opt.item_selected.connect(_on_gfx_quality_preview_changed)
	close_settings_btn.pressed.connect(_on_close_modals)
	close_briefing_btn.pressed.connect(_on_close_modals)
	close_dossier_btn.pressed.connect(_on_close_modals)

	vol_slider.value_changed.connect(_on_vol_changed)
	sens_slider.value_changed.connect(_on_sens_changed)
	fov_slider.value_changed.connect(_on_fov_changed)
	ui_scale_slider.value_changed.connect(_on_ui_scale_changed)
	crt_check.toggled.connect(_on_crt_toggled)
	assist_check.toggled.connect(_on_assist_toggled)

	GameManager.display_settings_applied.connect(_update_status_line)

	settings_panel.visible = false
	briefing_panel.visible = false
	dossier_panel.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	_rebuild_dossier()
	_refresh_mutator_ach_buttons()
	_update_crt_param()
	GameManager.apply_graphics_settings($WorldEnvironment, null, crt_rect.material as ShaderMaterial)
	_play_seamless_fade_in()


func _play_seamless_fade_in() -> void:
	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.name = "BootFadeLayer"
	fade_layer.layer = 20
	var rect: ColorRect = ColorRect.new()
	rect.name = "BootFadeRect"
	rect.color = Color(0.02, 0.027, 0.039, 1.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(rect)
	add_child(fade_layer)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(rect, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(fade_layer):
			fade_layer.queue_free()
	)


func _has_open_modal() -> bool:
	if settings_panel != null and settings_panel.visible:
		return true
	if briefing_panel != null and briefing_panel.visible:
		return true
	if dossier_panel != null and dossier_panel.visible:
		return true
	if coop_lobby_ui != null and coop_lobby_ui.visible:
		return true
	if achievements_ui != null and achievements_ui.visible:
		return true
	if mutators_panel != null and mutators_panel.visible:
		return true
	if touch_customizer_ui != null and touch_customizer_ui.visible:
		return true
	return false


func _get_max_scroll() -> int:
	if _menu_scroll == null:
		return 0
	var vb: VScrollBar = _menu_scroll.get_v_scroll_bar()
	var max_s: int = 0
	if vb != null:
		max_s = maxi(0, int(ceil(vb.max_value - vb.page)))
	if max_s <= 0 and menu_buttons_list != null:
		max_s = maxi(0, int(ceil(menu_buttons_list.size.y - _menu_scroll.size.y)))
	return max_s


func _is_point_in_scroll_area(screen_pos: Vector2, exclude_scrollbar: bool = false) -> bool:
	if _menu_scroll == null or not _menu_scroll.is_visible_in_tree():
		return false
	var local_pt: Vector2 = _menu_scroll.get_global_transform_with_canvas().affine_inverse() * screen_pos
	if not Rect2(Vector2.ZERO, _menu_scroll.size).has_point(local_pt):
		return false
	if exclude_scrollbar:
		var vb: VScrollBar = _menu_scroll.get_v_scroll_bar()
		if vb != null and vb.visible and vb.size.x > 0.0:
			var vb_local: Vector2 = vb.get_global_transform_with_canvas().affine_inverse() * screen_pos
			if Rect2(Vector2.ZERO, vb.size).has_point(vb_local):
				return false
	return true


func _cancel_menu_button_presses() -> void:
	if menu_buttons_list == null:
		return
	for ch: Node in menu_buttons_list.find_children("*", "Button", true, false):
		if ch is HorrorMenuButton:
			(ch as HorrorMenuButton).cancel_press_visual()
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() != null:
		var fo: Control = vp.gui_get_focus_owner()
		if menu_buttons_list.is_ancestor_of(fo):
			fo.release_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if vp_size.x > 1.0 and vp_size.y > 1.0:
			var nx: float = clampf(((event as InputEventMouseMotion).position.x / vp_size.x) * 2.0 - 1.0, -1.0, 1.0)
			var ny: float = clampf(((event as InputEventMouseMotion).position.y / vp_size.y) * 2.0 - 1.0, -1.0, 1.0)
			# +/- 2.2 deg yaw, +/- 1.2 deg pitch
			_parallax_target = Vector2(-ny * deg_to_rad(1.2), -nx * deg_to_rad(2.2))

	if _has_open_modal() or _menu_scroll == null or not _menu_scroll.is_visible_in_tree():
		return

	var now_msec: int = Time.get_ticks_msec()
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and now_msec < _suppress_click_until_msec:
			get_viewport().set_input_as_handled()
			return
		if mb.pressed and _is_point_in_scroll_area(mb.position, false):
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if _scroll_tween != null and _scroll_tween.is_valid():
					_scroll_tween.kill()
				_scroll_velocity = 0.0
				var target_d: int = clampi(_menu_scroll.scroll_vertical + 78, 0, _get_max_scroll())
				_menu_scroll.scroll_vertical = target_d
				_scroll_float = float(target_d)
				_update_scroll_hint()
				get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if _scroll_tween != null and _scroll_tween.is_valid():
					_scroll_tween.kill()
				_scroll_velocity = 0.0
				var target_u: int = clampi(_menu_scroll.scroll_vertical - 78, 0, _get_max_scroll())
				_menu_scroll.scroll_vertical = target_u
				_scroll_float = float(target_u)
				_update_scroll_hint()
				get_viewport().set_input_as_handled()
				return

	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if _scroll_touch_idx == -1 and _is_point_in_scroll_area(st.position, true):
				if _scroll_tween != null and _scroll_tween.is_valid():
					_scroll_tween.kill()
				_scroll_touch_idx = st.index
				_touch_start_pos = st.position
				_touch_last_y = st.position.y
				_touch_start_scroll = float(_menu_scroll.scroll_vertical)
				_scroll_float = _touch_start_scroll
				_is_touch_scrolling = false
				_scroll_velocity = 0.0
		elif st.index == _scroll_touch_idx:
			_scroll_touch_idx = -1
			if _is_touch_scrolling:
				_is_touch_scrolling = false
				HorrorMenuButton.suppress_press_until_msec = now_msec + 350
				_suppress_click_until_msec = now_msec + 350
				get_viewport().set_input_as_handled()
				return

	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _scroll_touch_idx:
			if not _is_touch_scrolling and absf(sd.position.y - _touch_start_pos.y) > 14.0:
				_is_touch_scrolling = true
				HorrorMenuButton.suppress_press_until_msec = now_msec + 400
				_suppress_click_until_msec = now_msec + 400
				_cancel_menu_button_presses()
			if _is_touch_scrolling:
				var max_s: float = float(_get_max_scroll())
				var target_s: float = clampf(_touch_start_scroll - (sd.position.y - _touch_start_pos.y), 0.0, max_s)
				_scroll_velocity = -(sd.position.y - _touch_last_y) * 28.0
				_touch_last_y = sd.position.y
				_scroll_float = target_s
				_menu_scroll.scroll_vertical = int(round(target_s))
				_update_scroll_hint()
				get_viewport().set_input_as_handled()
				return

	if (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")) and get_viewport().gui_get_focus_owner() == null:
		if start_btn != null and start_btn.is_visible_in_tree():
			start_btn.grab_focus()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_sway_time += delta

	# Camera breathing + mouse parallax lerp
	_parallax_cur = _parallax_cur.lerp(_parallax_target, minf(delta * 4.0, 1.0))
	if camera != null:
		camera.position.x = sin(_sway_time * 0.28) * 0.16
		camera.position.y = 2.05 + sin(_sway_time * 0.55) * 0.045
		camera.rotation.x = _parallax_cur.x + sin(_sway_time * 0.41) * 0.004
		camera.rotation.y = _parallax_cur.y + sin(_sway_time * 0.22) * 0.012

	# Swaying hanging lamp & foreground cables
	if lamp_pivot != null:
		lamp_pivot.rotation.z = sin(_sway_time * 0.72) * 0.045
		lamp_pivot.rotation.x = cos(_sway_time * 0.51) * 0.02
	for i: int in range(_sway_cables.size()):
		var cb: Node3D = _sway_cables[i]
		if cb != null:
			cb.rotation.z = sin(_sway_time * (0.62 + float(i) * 0.14) + float(i) * 1.7) * 0.055
			cb.rotation.x = cos(_sway_time * (0.48 + float(i) * 0.11) + float(i) * 0.9) * 0.025

	_update_subtitle_glitch(delta)
	if not _is_touch_scrolling and absf(_scroll_velocity) > 8.0 and not _has_open_modal() and _menu_scroll != null:
		var max_sc: float = float(_get_max_scroll())
		_scroll_float = clampf(_scroll_float + _scroll_velocity * delta, 0.0, max_sc)
		_menu_scroll.scroll_vertical = int(round(_scroll_float))
		_scroll_velocity = lerpf(_scroll_velocity, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_update_scroll_hint()

	# Faulty ballast flicker (0.0 on Shift 01 = steady clean corridor!)
	if _menu_flicker_mult <= 0.01 and _apparition_state != 1:
		flicker_light.light_energy = 5.4
		fill_light.light_energy = 1.12
	else:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			if _apparition_state == 1:
				flicker_light.light_energy = _rng.randf_range(0.55, 2.2)
				fill_light.light_energy = _rng.randf_range(0.18, 0.55)
				_flicker_timer = _rng.randf_range(0.05, 0.12)
			elif _rng.randf() < clampf(0.16 * _menu_flicker_mult, 0.06, 0.42):
				flicker_light.light_energy = _rng.randf_range(0.25, 1.15)
				fill_light.light_energy = _rng.randf_range(0.12, 0.35)
				_flicker_timer = _rng.randf_range(0.04, 0.13)
			else:
				flicker_light.light_energy = _rng.randf_range(4.4, 5.6)
				fill_light.light_energy = _rng.randf_range(0.85, 1.18)
				_flicker_timer = _rng.randf_range(0.22, 0.85) / maxf(0.4, _menu_flicker_mult)

	# CCTV REC blink & clock
	_rec_timer += delta
	if rec_label != null:
		var rec_on: bool = fmod(_rec_timer, 1.2) < 0.75
		rec_label.modulate.a = 1.0 if rec_on else 0.22

	_clock_timer -= delta
	if _clock_timer <= 0.0:
		_clock_timer = 0.5
		_update_clock()

	_update_apparition(delta)


func get_menu_monster_debug_state() -> Dictionary:
	return {
		"phase": _apparition_state,
		"pos": _apparition_rig.position if _apparition_rig != null else Vector3.ZERO,
		"yaw": _apparition_rig.rotation.y if _apparition_rig != null else 0.0,
		"head_yaw": _apparition_head.rotation.y if _apparition_head != null else 0.0,
	}


func _update_apparition(delta: float) -> void:
	if _apparition_rig == null:
		return
	_menu_patrol_phase_t += delta
	if _apparition_state == 0:
		# Phase 0: slow looming patrol forward Z=-16.0 -> -5.2 facing +Z camera with heavy stride bob
		var p: float = clampf(_menu_patrol_phase_t / 6.0, 0.0, 1.0)
		var pz: float = lerpf(-16.0, -5.2, p)
		var stride: float = sin(_menu_patrol_phase_t * 3.8)
		_apparition_rig.position = Vector3(-0.35 + sin(_menu_patrol_phase_t * 1.1) * 0.12, absf(stride) * 0.05, pz)
		_apparition_rig.rotation = Vector3(-0.03, PI + sin(_menu_patrol_phase_t * 1.9) * 0.05, stride * 0.025)
		if _apparition_head != null:
			_apparition_head.rotation = Vector3(-0.04, _unit_head_base_yaw + sin(_menu_patrol_phase_t * 1.2) * deg_to_rad(8.0), stride * 0.03)
		if _apparition_jaw != null:
			_apparition_jaw.rotation.x = 0.08 + absf(sin(_menu_patrol_phase_t * 1.6)) * 0.08
		if _apparition_fault_light != null:
			_apparition_fault_light.light_energy = 0.0
		if p >= 1.0:
			_apparition_state = 1
			_menu_patrol_phase_t = 0.0
	elif _apparition_state == 1:
		# Phase 1: close inspection at Z=-4.6 facing +Z camera — head sweep left (-52 deg) -> right (+52 deg) -> camera lock (0 deg)
		var sp: float = clampf(_menu_patrol_phase_t / 5.0, 0.0, 1.0)
		var pz: float = lerpf(-5.2, -4.6, minf(sp * 3.0, 1.0))
		_apparition_rig.position = Vector3(-0.28, sin(_menu_patrol_phase_t * 2.2) * 0.02, pz)
		_apparition_rig.rotation = Vector3(-0.04, PI, sin(_menu_patrol_phase_t * 4.5) * 0.015)
		if _apparition_head != null:
			var hy: float = 0.0
			if sp < 0.30:
				hy = -deg_to_rad(52.0) * sin((sp / 0.30) * PI * 0.5)
			elif sp < 0.62:
				hy = lerpf(-deg_to_rad(52.0), deg_to_rad(52.0), smoothstep(0.30, 0.62, sp))
			elif sp < 0.88:
				hy = lerpf(deg_to_rad(52.0), 0.0, minf((sp - 0.62) / 0.06, 1.0))
			else:
				hy = 0.0
			_apparition_head.rotation = Vector3(-0.05 if sp < 0.62 else 0.02, _unit_head_base_yaw + hy, sin(_menu_patrol_phase_t * 7.0) * 0.04)
		if _apparition_jaw != null:
			_apparition_jaw.rotation.x = deg_to_rad(28.0 if sp > 0.62 and sp < 0.86 else 14.0)
		if _apparition_fault_light != null:
			_apparition_fault_light.position = Vector3(-0.28, 2.25, pz + 0.7)
			_apparition_fault_light.light_energy = 2.6 if sp > 0.62 and sp < 0.86 else 0.7
		if signal_label != null:
			signal_label.text = "SIGNAL: 43%" if sp > 0.62 and sp < 0.86 else "SIGNAL: 78%"
			signal_label.add_theme_color_override("font_color", Color(0.95, 0.20, 0.16, 0.96) if sp > 0.62 and sp < 0.86 else Color(0.85, 0.65, 0.25, 0.90))
		if _oscilloscope != null and sp > 0.62 and sp < 0.86:
			_oscilloscope.set_fault_spike(0.85)
		if sp >= 1.0:
			_apparition_state = 2
			_menu_patrol_phase_t = 0.0
	else:
		# Phase 2: turn away (PI -> 0.0) and retreat back into AISLE 00 darkness (-Z)
		var rp: float = clampf(_menu_patrol_phase_t / 6.0, 0.0, 1.0)
		var pz: float = lerpf(-4.6, -16.0, rp)
		var stride: float = sin(_menu_patrol_phase_t * 3.8)
		_apparition_rig.position = Vector3(-0.35, absf(stride) * 0.045, pz)
		_apparition_rig.rotation = Vector3(-0.02, lerpf(PI, 0.0, minf(rp * 4.0, 1.0)), stride * 0.02)
		if _apparition_head != null:
			_apparition_head.rotation = Vector3(-0.02, _unit_head_base_yaw, 0.0)
		if _apparition_jaw != null:
			_apparition_jaw.rotation.x = 0.06
		if _apparition_fault_light != null:
			_apparition_fault_light.light_energy = 0.0
		if signal_label != null:
			signal_label.text = "SIGNAL: 94%"
			signal_label.add_theme_color_override("font_color", Color(0.45, 0.82, 0.56, 0.82))
		if rp >= 1.0:
			_apparition_state = 0
			_menu_patrol_phase_t = 0.0


func _update_subtitle_glitch(delta: float) -> void:
	if subtitle_label == null:
		return
	if _subtitle_glitch_active > 0.0:
		_subtitle_glitch_active -= delta
		subtitle_label.position.x = _subtitle_base_pos.x + _rng.randf_range(-4.0, 4.0)
		subtitle_label.modulate = Color(1.0, 0.30, 0.25, 0.95)
		if _subtitle_glitch_active <= 0.0:
			subtitle_label.position.x = _subtitle_base_pos.x
			subtitle_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		_subtitle_glitch_timer -= delta
		if _subtitle_glitch_timer <= 0.0:
			_subtitle_base_pos = subtitle_label.position
			_subtitle_glitch_active = 0.09
			_subtitle_glitch_timer = _rng.randf_range(7.0, 12.0)


func _update_clock() -> void:
	if clock_label != null:
		clock_label.text = Time.get_time_string_from_system()


func _update_status_line() -> void:
	if status_label != null:
		status_label.text = LocalizationManager.t("cctv_status", [
			GameManager.best_shift_completed,
			GameManager.credits,
			GameManager.get_display_status_text(),
		])


func _connect_button_sfx(btn: Button) -> void:
	if btn == null:
		return
	btn.mouse_entered.connect(func() -> void: AudioManager.play_sfx_2d("ui_hover", -6.0))
	btn.pressed.connect(func() -> void: AudioManager.play_sfx_2d("ui_click", -3.0))


func _load_logo() -> void:
	if logo_rect == null:
		return
	var logo_path: String = "res://assets/branding/aisle_zero_logo.png"
	if ResourceLoader.exists(logo_path):
		var tex: Resource = load(logo_path)
		if tex is Texture2D:
			logo_rect.texture = tex as Texture2D
			return
	var abs_path: String = ProjectSettings.globalize_path(logo_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			logo_rect.texture = ImageTexture.create_from_image(img)


func _build_background_corridor() -> void:
	# Wet dark concrete floor powered by world_wear_pbr shader
	var floor_mat: Material = ProceduralMaterials.get_material("concrete_floor")
	var floor_m: MeshInstance3D = MeshInstance3D.new()
	var fbox: BoxMesh = BoxMesh.new()
	fbox.size = Vector3(16.0, 0.3, 36.0)
	floor_m.mesh = fbox
	floor_m.position = Vector3(0.0, -0.15, -14.0)
	floor_m.material_override = floor_mat
	bg_world.add_child(floor_m)

	# Dark ceiling & structural beams
	var ceil_m: MeshInstance3D = MeshInstance3D.new()
	var cbox: BoxMesh = BoxMesh.new()
	cbox.size = Vector3(16.0, 0.3, 36.0)
	ceil_m.mesh = cbox
	ceil_m.position = Vector3(0.0, 6.2, -14.0)
	ceil_m.material_override = ProceduralMaterials.get_material("ceiling_dark")
	bg_world.add_child(ceil_m)

	for bz: float in [-4.5, -10.5, -16.5, -22.5]:
		var beam: MeshInstance3D = MeshInstance3D.new()
		var bbox: BoxMesh = BoxMesh.new()
		bbox.size = Vector3(15.6, 0.42, 0.36)
		beam.mesh = bbox
		beam.position = Vector3(0.0, 5.85, bz)
		beam.material_override = ProceduralMaterials.get_material("dark_steel_trim")
		bg_world.add_child(beam)

	# 2 pairs of detailed industrial racks from MeshFactory
	for z_pos: float in [-7.5, -15.5]:
		for side: float in [-1.0, 1.0]:
			var rack: Node3D = MeshFactory.create_industrial_rack(6.5)
			rack.position = Vector3(side * 3.15, 0.0, z_pos)
			rack.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			bg_world.add_child(rack)

	# Side corridor walls & flanged industrial cooling pipes to enclose shadows
	var pipe_mesh: ArrayMesh = MeshFactory.get_flanged_pipe_mesh(30.0)
	for side: float in [-1.0, 1.0]:
		var wall: MeshInstance3D = MeshInstance3D.new()
		var wbox: BoxMesh = BoxMesh.new()
		wbox.size = Vector3(0.4, 6.4, 36.0)
		wall.mesh = wbox
		wall.position = Vector3(side * 5.6, 3.0, -14.0)
		wall.material_override = ProceduralMaterials.get_material("concrete_wall")
		bg_world.add_child(wall)

		var pipe: MeshInstance3D = MeshInstance3D.new()
		pipe.mesh = pipe_mesh
		pipe.position = Vector3(side * 5.15, 4.45, -14.0)
		pipe.rotation = Vector3(0.0, PI * 0.5, 0.0)
		pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bg_world.add_child(pipe)

	# Hanging industrial lamp fixture inside LampPivot + fluorescent gobo
	var hood: MeshInstance3D = MeshInstance3D.new()
	hood.mesh = MeshFactory.get_lamp_fixture_mesh()
	hood.position = Vector3(0.0, -0.92, 0.0)
	hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp_pivot.add_child(hood)

	var tube: MeshInstance3D = MeshInstance3D.new()
	var tbox: BoxMesh = BoxMesh.new()
	tbox.size = Vector3(1.74, 0.048, 0.14)
	tube.mesh = tbox
	tube.position = Vector3(0.0, -0.98, 0.0)
	tube.material_override = ProceduralMaterials.get_material("emissive_fluorescent")
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp_pivot.add_child(tube)

	if flicker_light != null:
		flicker_light.light_projector = LightProjectors.get_fluorescent_tube_gobo()
		flicker_light.shadow_enabled = false

	# Soft volumetric shaft beneath lamp (soft_light_shaft.gdshader)
	var cone: MeshInstance3D = MeshInstance3D.new()
	var cmesh: CylinderMesh = CylinderMesh.new()
	cmesh.top_radius = 0.42
	cmesh.bottom_radius = 3.1
	cmesh.height = 4.6
	cmesh.radial_segments = 16
	cmesh.cap_top = false
	cmesh.cap_bottom = false
	cone.mesh = cmesh
	cone.position = Vector3(0.0, -3.3, 0.0)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.material_override = ProceduralMaterials.make_light_shaft_material(Color(0.72, 0.85, 0.81, 0.036))
	lamp_pivot.add_child(cone)

	# AISLE 00 overhead sign
	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "AISLE 00"
	sign_lbl.font_size = 96
	sign_lbl.pixel_size = 0.011
	sign_lbl.position = Vector3(0.0, 4.55, -11.5)
	sign_lbl.modulate = Color("#d99b26")
	sign_lbl.outline_modulate = Color(0.04, 0.05, 0.07)
	sign_lbl.outline_size = 12
	bg_world.add_child(sign_lbl)

	# Soft ambient dust with distance_fade from VFXFactory (capped at 12 mobile / 16 desktop)
	var dust: GPUParticles3D = VFXFactory.create_ambient_dust_particles()
	dust.amount = 12 if GameManager.is_mobile_ui() else 16
	dust.position = Vector3(0.0, 1.9, -4.5)
	bg_world.add_child(dust)

	# Foreground rusted security grate & 3 swaying overhead cables (MenuSwayCables)
	var grate_mat: Material = ProceduralMaterials.get_material("dark_steel_trim")
	var grate_root: Node3D = Node3D.new()
	grate_root.name = "ForegroundSecurityGrate"
	grate_root.position = Vector3(0.0, 0.0, -2.8)
	var st_grate: SurfaceTool = SurfaceTool.new()
	st_grate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gx: float in [-4.0, -3.4, -2.8, 2.8, 3.4, 4.0]:
		var bxf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(gx, 2.8, 0.0))
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.06, 5.8, 0.06)
		st_grate.append_from(bm, 0, bxf)
	for gy: float in [1.1, 2.5, 3.9, 5.1]:
		var bm_l: BoxMesh = BoxMesh.new()
		bm_l.size = Vector3(2.0, 0.05, 0.05)
		st_grate.append_from(bm_l, 0, Transform3D(Basis.IDENTITY, Vector3(-3.4, gy, 0.0)))
		st_grate.append_from(bm_l, 0, Transform3D(Basis.IDENTITY, Vector3(3.4, gy, 0.0)))
	var grate_mi: MeshInstance3D = MeshInstance3D.new()
	grate_mi.mesh = st_grate.commit()
	grate_mi.material_override = grate_mat
	grate_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grate_root.add_child(grate_mi)
	bg_world.add_child(grate_root)

	var cables_root: Node3D = Node3D.new()
	cables_root.name = "MenuSwayCables"
	bg_world.add_child(cables_root)
	_sway_cables.clear()
	var cable_defs: Array[Dictionary] = [
		{"pos": Vector3(-1.8, 5.75, -3.8), "len": 2.35},
		{"pos": Vector3(0.95, 5.75, -4.9), "len": 1.95},
		{"pos": Vector3(2.15, 5.75, -3.4), "len": 2.65},
	]
	for idx: int in range(cable_defs.size()):
		var cd: Dictionary = cable_defs[idx]
		var pivot: Node3D = Node3D.new()
		pivot.name = "CablePivot_%d" % idx
		pivot.position = cd["pos"] as Vector3
		var c_len: float = float(cd["len"])
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.022
		cm.bottom_radius = 0.018
		cm.height = c_len
		cm.radial_segments = 6
		var cmi: MeshInstance3D = MeshInstance3D.new()
		cmi.mesh = cm
		cmi.position = Vector3(0.0, -c_len * 0.5, 0.0)
		cmi.material_override = grate_mat
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cmi)
		cables_root.add_child(pivot)
		_sway_cables.append(pivot)


func _build_apparition_rig() -> void:
	_apparition_rig = MeshFactory.create_unit_00_rig()
	_apparition_rig.name = "ApparitionUnit00"
	var lod2_mm: MeshInstance3D = _apparition_rig.find_child("Unit00Lod2Silhouette", true, false) as MeshInstance3D
	if lod2_mm != null:
		lod2_mm.visible = false
	for mi_v: Node in _apparition_rig.find_children("*", "MeshInstance3D", true, false):
		if mi_v.name != "Unit00Lod2Silhouette":
			(mi_v as MeshInstance3D).visibility_range_end = 0.0
	_apparition_rig.position = Vector3(-0.35, 0.0, -11.0)
	_apparition_rig.rotation = Vector3(0.0, PI, 0.0)
	_apparition_rig.visible = true
	_apparition_head = _apparition_rig.find_child("HeadPivot", true, false) as Node3D
	_unit_head_base_yaw = _apparition_head.rotation.y if _apparition_head != null else 0.0
	_apparition_jaw = _apparition_rig.find_child("JawPivot", true, false) as Node3D
	bg_world.add_child(_apparition_rig)
	_apparition_fault_light = OmniLight3D.new()
	_apparition_fault_light.name = "Unit00FaultSpark"
	_apparition_fault_light.light_color = Color(0.95, 0.14, 0.10)
	_apparition_fault_light.light_energy = 0.0
	_apparition_fault_light.omni_range = 8.5
	_apparition_fault_light.shadow_enabled = false
	bg_world.add_child(_apparition_fault_light)


func _setup_menu_scroll() -> void:
	var left_anchor: Control = get_node_or_null("UI/Root/SafeMargin/Layout/LeftAnchor") as Control
	if left_anchor != null:
		left_anchor.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		left_anchor.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if main_panel != null:
		main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		main_panel.clip_contents = true
		main_panel.custom_minimum_size.x = 540.0 if GameManager.is_mobile_ui() else 520.0
	if header_box != null:
		header_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_menu_scroll = menu_scroll
	if _menu_scroll == null or menu_buttons_list == null:
		return

	_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_menu_scroll.follow_focus = true
	_menu_scroll.clip_contents = true
	_menu_scroll.scroll_deadzone = 14
	_menu_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	menu_buttons_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_buttons_list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	menu_buttons_list.add_theme_constant_override("separation", 10)

	# Industrial styled vertical scrollbar (always visible when content overflows)
	var vb: VScrollBar = _menu_scroll.get_v_scroll_bar()
	if vb != null:
		vb.custom_minimum_size.x = 16.0 if GameManager.is_mobile_ui() else 12.0
		vb.mouse_filter = Control.MOUSE_FILTER_STOP
		var sb_track: StyleBoxFlat = StyleBoxFlat.new()
		sb_track.bg_color = Color("#12161e")
		sb_track.border_color = Color("#242d3a")
		sb_track.set_border_width_all(1)
		sb_track.set_corner_radius_all(3)
		var sb_grab: StyleBoxFlat = StyleBoxFlat.new()
		sb_grab.bg_color = Color("#8a5a20")
		sb_grab.border_color = Color("#d99b26")
		sb_grab.set_border_width_all(1)
		sb_grab.set_corner_radius_all(3)
		var sb_grab_hl: StyleBoxFlat = StyleBoxFlat.new()
		sb_grab_hl.bg_color = Color("#c92828")
		sb_grab_hl.border_color = Color("#ff5b5b")
		sb_grab_hl.set_border_width_all(1)
		sb_grab_hl.set_corner_radius_all(3)
		vb.add_theme_stylebox_override("scroll", sb_track)
		vb.add_theme_stylebox_override("grabber", sb_grab)
		vb.add_theme_stylebox_override("grabber_highlight", sb_grab_hl)
		vb.add_theme_stylebox_override("grabber_pressed", sb_grab_hl)
		if not vb.value_changed.is_connected(_on_menu_scroll_value_changed):
			vb.value_changed.connect(_on_menu_scroll_value_changed)

	var vp: Viewport = get_viewport()
	if vp != null:
		if not vp.size_changed.is_connected(_update_scroll_hint):
			vp.size_changed.connect(_update_scroll_hint)
		if not vp.gui_focus_changed.is_connected(_on_menu_focus_changed):
			vp.gui_focus_changed.connect(_on_menu_focus_changed)

	if scroll_down_hint_btn != null:
		scroll_down_hint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll_down_hint_btn.size_flags_vertical = Control.SIZE_SHRINK_END
		scroll_down_hint_btn.focus_mode = Control.FOCUS_NONE
		scroll_down_hint_btn.text = LocalizationManager.t("menu_scroll_more")
		scroll_down_hint_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.08, 0.06, 0.03, 0.94), Color("#8a5a20"), 4, 2))
		scroll_down_hint_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.18, 0.12, 0.05, 0.98), Color("#d99b26"), 4, 3))
		scroll_down_hint_btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.24, 0.08, 0.06, 1.0), Color("#c92828"), 4, 3))
		scroll_down_hint_btn.add_theme_color_override("font_color", Color("#f5c256"))
		scroll_down_hint_btn.add_theme_font_size_override("font_size", 13)
		if not scroll_down_hint_btn.pressed.is_connected(_on_scroll_down_hint_pressed):
			scroll_down_hint_btn.pressed.connect(_on_scroll_down_hint_pressed)

	_apply_header_and_hint_compact_sizes()


func _apply_header_and_hint_compact_sizes() -> void:
	var mob: bool = GameManager.is_mobile_ui()
	if logo_rect != null:
		logo_rect.custom_minimum_size = Vector2(340.0, 58.0 if mob else 68.0)
	for lb: Button in [ru_lang_btn, en_lang_btn]:
		if lb != null:
			lb.custom_minimum_size.y = 40.0 if mob else 32.0
	if scroll_down_hint_btn != null:
		scroll_down_hint_btn.custom_minimum_size.y = 38.0 if mob else 32.0
	if mob:
		for b: Button in [diff_easy_btn, diff_std_btn, diff_hard_btn, diff_night_btn, prev_shift_btn, next_shift_btn]:
			if b != null:
				b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 68.0)


func _on_menu_scroll_value_changed(_val: float) -> void:
	_update_scroll_hint()


func _on_menu_focus_changed(ctrl: Control) -> void:
	if _menu_scroll != null and menu_buttons_list != null and ctrl != null and menu_buttons_list.is_ancestor_of(ctrl):
		_menu_scroll.ensure_control_visible(ctrl)


func _on_scroll_down_hint_pressed() -> void:
	if _menu_scroll == null:
		return
	AudioManager.play_sfx_2d("ui_click", -5.0)
	var target: int = clampi(_menu_scroll.scroll_vertical + 240, 0, _get_max_scroll())
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	_scroll_velocity = 0.0
	_scroll_tween = create_tween()
	_scroll_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_scroll_tween.tween_property(_menu_scroll, "scroll_vertical", target, 0.22)
	_scroll_tween.tween_callback(func() -> void:
		_scroll_float = float(_menu_scroll.scroll_vertical)
		_update_scroll_hint()
	)


func _update_scroll_hint() -> void:
	if _menu_scroll == null or scroll_down_hint_btn == null:
		return
	var max_s: int = _get_max_scroll()
	var can_scroll: bool = max_s > 8
	var at_bottom: bool = _menu_scroll.scroll_vertical >= max_s - 8
	scroll_down_hint_btn.visible = can_scroll and not at_bottom
	if scroll_down_hint_btn.visible:
		scroll_down_hint_btn.modulate.a = 0.72 + 0.28 * absf(sin(_sway_time * 3.0))


func _enforce_overlay_mouse_filters() -> void:
	if crt_rect != null:
		crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for path: String in [
		"CrtLayer/MobileCrtTextureRect",
		"CctvOverlay/OverlayRoot",
		"ScreenAtmosphereLayer/AtmosphereRoot",
		"UI/Root/AchievementToast",
	]:
		var n: Node = get_node_or_null(path)
		if n != null:
			_set_ignore_recursive(n)
	if menu_buttons_list != null:
		_enforce_menu_list_mouse_filters(menu_buttons_list)


func _enforce_menu_list_mouse_filters(node: Node) -> void:
	if node is Button:
		(node as Button).mouse_filter = Control.MOUSE_FILTER_PASS
		if node is HorrorMenuButton:
			for ch: Node in node.get_children():
				_set_ignore_recursive(ch)
			return
	elif node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch: Node in node.get_children():
		_enforce_menu_list_mouse_filters(ch)


func _set_ignore_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch: Node in node.get_children():
		_set_ignore_recursive(ch)


func _build_screen_atmosphere() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ScreenAtmosphereLayer"
	layer.layer = 2
	add_child(layer)

	var root: Control = Control.new()
	root.name = "AtmosphereRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Edge dark vignette
	var vig_tex: GradientTexture2D = GradientTexture2D.new()
	vig_tex.width = 256
	vig_tex.height = 144
	vig_tex.fill = GradientTexture2D.FILL_RADIAL
	vig_tex.fill_from = Vector2(0.5, 0.5)
	vig_tex.fill_to = Vector2(1.0, 1.0)
	var vig_grad: Gradient = Gradient.new()
	vig_grad.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	vig_grad.add_point(0.55, Color(0.01, 0.015, 0.025, 0.18))
	vig_grad.set_color(vig_grad.get_point_count() - 1, Color(0.008, 0.01, 0.018, 0.72))
	vig_tex.gradient = vig_grad
	var vig_rect: TextureRect = TextureRect.new()
	vig_rect.texture = vig_tex
	vig_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig_rect.stretch_mode = TextureRect.STRETCH_SCALE
	vig_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vig_rect)

	# Procedural corner glass cracks
	var crack_sets: Array = [
		[Vector2(0, 16), Vector2(46, 38), Vector2(88, 22), Vector2(138, 62)],
		[Vector2(46, 38), Vector2(64, 92), Vector2(102, 128)],
		[Vector2(1920, 48), Vector2(1852, 74), Vector2(1816, 46), Vector2(1772, 110)],
		[Vector2(1852, 74), Vector2(1838, 134)],
		[Vector2(1920, 1020), Vector2(1840, 990), Vector2(1796, 1044)],
		[Vector2(0, 980), Vector2(68, 962), Vector2(114, 1026)],
	]
	for pts_arr: Array in crack_sets:
		var line: Line2D = Line2D.new()
		line.width = 1.4
		line.default_color = Color(0.76, 0.84, 0.92, 0.22)
		line.antialiased = true
		var p_vec: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in pts_arr:
			p_vec.append(pt)
		line.points = p_vec
		root.add_child(line)

	# Top telemetry bar
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.name = "TopTelemetryBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 44.0
	top_bar.offset_top = 18.0
	top_bar.offset_right = -420.0
	top_bar.offset_bottom = 42.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 18)
	root.add_child(top_bar)

	_term_header_lbl = Label.new()
	_term_header_lbl.add_theme_font_size_override("font_size", 13)
	_term_header_lbl.add_theme_color_override("font_color", Color(0.85, 0.61, 0.15, 0.84))
	_term_header_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(_term_header_lbl)

	_term_status_lbl = Label.new()
	_term_status_lbl.add_theme_font_size_override("font_size", 12)
	_term_status_lbl.add_theme_color_override("font_color", Color(0.88, 0.28, 0.22, 0.82))
	_term_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(_term_status_lbl)

	# Bottom-right 15 Hz oscilloscope + BUILD v4.5 tag
	var bot_box: HBoxContainer = HBoxContainer.new()
	bot_box.name = "BottomOscBox"
	bot_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bot_box.offset_left = -410.0
	bot_box.offset_top = -104.0
	bot_box.offset_right = -44.0
	bot_box.offset_bottom = -70.0
	bot_box.alignment = BoxContainer.ALIGNMENT_END
	bot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_box.add_theme_constant_override("separation", 12)
	root.add_child(bot_box)

	_oscilloscope = MenuOscilloscope.new()
	_oscilloscope.name = "MenuOscilloscope"
	bot_box.add_child(_oscilloscope)

	_build_tag_lbl = Label.new()
	_build_tag_lbl.add_theme_font_size_override("font_size", 12)
	_build_tag_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82, 0.78))
	_build_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_build_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_box.add_child(_build_tag_lbl)


func _configure_horror_buttons() -> void:
	var h_start: HorrorMenuButton = start_btn as HorrorMenuButton
	if h_start != null:
		h_start.configure_horror("01", LocalizationManager.t("menu_start"), LocalizationManager.t("menu_meta_start"), true, false, 1.0)
	var h_coop: HorrorMenuButton = coop_btn as HorrorMenuButton
	if h_coop != null:
		h_coop.configure_horror("02", LocalizationManager.t("menu_coop"), LocalizationManager.t("menu_meta_coop"), false, false, 2.1)
	var h_dos: HorrorMenuButton = dossier_btn as HorrorMenuButton
	if h_dos != null:
		h_dos.configure_horror("03", LocalizationManager.t("menu_dossier", [GameManager.get_collected_lore_count()]), LocalizationManager.t("menu_meta_dossier"), false, false, 3.2)
	var h_mut: HorrorMenuButton = mutators_btn as HorrorMenuButton
	if h_mut != null:
		h_mut.configure_horror("04", LocalizationManager.t("menu_mutators_btn", [0, 0]), LocalizationManager.t("menu_meta_mutators"), false, false, 4.3)
	var h_ach: HorrorMenuButton = achievements_btn as HorrorMenuButton
	if h_ach != null:
		h_ach.configure_horror("05", LocalizationManager.t("menu_achievements_btn", [0, 12]), LocalizationManager.t("menu_meta_ach"), false, false, 5.4)
	var h_brief: HorrorMenuButton = briefing_btn as HorrorMenuButton
	if h_brief != null:
		h_brief.configure_horror("06", LocalizationManager.t("menu_briefing"), LocalizationManager.t("menu_meta_briefing"), false, false, 6.5)
	var h_set: HorrorMenuButton = settings_btn as HorrorMenuButton
	if h_set != null:
		h_set.configure_horror("07", LocalizationManager.t("menu_settings"), LocalizationManager.t("menu_meta_settings"), false, false, 7.6)
	var h_intro: HorrorMenuButton = intro_btn as HorrorMenuButton
	if h_intro != null:
		h_intro.configure_horror("08", LocalizationManager.t("btn_watch_intro"), LocalizationManager.t("menu_meta_intro"), false, false, 8.2)
	var h_quit: HorrorMenuButton = quit_btn as HorrorMenuButton
	if h_quit != null:
		h_quit.configure_horror("09", LocalizationManager.t("menu_quit"), LocalizationManager.t("menu_meta_quit"), false, true, 8.7)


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
	render_scale_opt.add_item(LocalizationManager.t("scale_75"), 0)
	render_scale_opt.add_item(LocalizationManager.t("scale_85"), 1)
	render_scale_opt.add_item(LocalizationManager.t("scale_100"), 2)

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
	subtitle_label.text = LocalizationManager.t("menu_subtitle")
	diff_title_label.text = LocalizationManager.t("menu_diff_title")
	diff_easy_btn.text = LocalizationManager.t("diff_easy")
	diff_std_btn.text = LocalizationManager.t("diff_standard")
	diff_hard_btn.text = LocalizationManager.t("diff_hard")
	diff_night_btn.text = LocalizationManager.t("diff_nightmare")
	_sync_shift_selector_ui()
	if coop_btn != null:
		if coop_btn is HorrorMenuButton:
			(coop_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("menu_coop"), LocalizationManager.t("menu_meta_coop"))
		else:
			coop_btn.text = LocalizationManager.t("menu_coop")
	_refresh_mutator_ach_buttons()
	_refresh_mic_texts()
	if _term_header_lbl != null:
		_term_header_lbl.text = LocalizationManager.t("menu_term_header")
	if _term_status_lbl != null:
		_term_status_lbl.text = LocalizationManager.t("menu_term_status")
	if _build_tag_lbl != null:
		_build_tag_lbl.text = LocalizationManager.t("menu_build_tag")
	if _touch_customizer_btn != null:
		_touch_customizer_btn.text = LocalizationManager.t("set_touch_customizer_btn")
		_touch_customizer_btn.visible = GameManager.is_mobile_ui()
	if scroll_down_hint_btn != null:
		scroll_down_hint_btn.text = LocalizationManager.t("menu_scroll_more")
	if settings_btn is HorrorMenuButton:
		(settings_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("menu_settings"), LocalizationManager.t("menu_meta_settings"))
	else:
		settings_btn.text = LocalizationManager.t("menu_settings")
	if briefing_btn is HorrorMenuButton:
		(briefing_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("menu_briefing"), LocalizationManager.t("menu_meta_briefing"))
	else:
		briefing_btn.text = LocalizationManager.t("menu_briefing")
	if intro_btn != null:
		if intro_btn is HorrorMenuButton:
			(intro_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("btn_watch_intro"), LocalizationManager.t("menu_meta_intro"))
		else:
			intro_btn.text = LocalizationManager.t("btn_watch_intro")
	if _skip_intro_check != null:
		_skip_intro_check.text = LocalizationManager.t("setting_skip_launch_cutscene")
		_skip_intro_check.button_pressed = GameManager.skip_launch_cutscene
	if quit_btn is HorrorMenuButton:
		(quit_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("menu_quit"), LocalizationManager.t("menu_meta_quit"))
	else:
		quit_btn.text = LocalizationManager.t("menu_quit")
	settings_title.text = LocalizationManager.t("menu_settings")
	tabs.set_tab_title(0, LocalizationManager.t("tab_display"))
	tabs.set_tab_title(1, LocalizationManager.t("tab_game_audio"))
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
	close_settings_btn.text = LocalizationManager.t("btn_close")
	close_briefing_btn.text = LocalizationManager.t("btn_close")
	close_dossier_btn.text = LocalizationManager.t("btn_close")
	brief_title_lbl.text = LocalizationManager.t("brief_title")
	brief_ctrl_hdr.text = LocalizationManager.t("brief_controls_hdr")
	brief_ctrl_txt.text = LocalizationManager.t("brief_controls_body")
	brief_noise_hdr.text = LocalizationManager.t("brief_noise_hdr")
	brief_noise_txt.text = LocalizationManager.t("brief_noise_body")
	brief_sensor_hdr.text = LocalizationManager.t("brief_sensor_hdr")
	brief_sensor_txt.text = LocalizationManager.t("brief_sensor_body")

	_sync_lang_buttons()
	_populate_display_options()
	_sync_settings_ui()
	_sync_difficulty_ui()
	_rebuild_dossier()
	_update_status_line()


func _sync_lang_buttons() -> void:
	var is_ru: bool = LocalizationManager.current_locale == "ru"
	ru_lang_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.22, 0.16, 0.06, 0.96) if is_ru else Color(0.06, 0.075, 0.10, 0.90), Color("#d99b26") if is_ru else Color("#323d4c"), 6, 2 if is_ru else 1))
	en_lang_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.22, 0.16, 0.06, 0.96) if not is_ru else Color(0.06, 0.075, 0.10, 0.90), Color("#d99b26") if not is_ru else Color("#323d4c"), 6, 2 if not is_ru else 1))
	ru_lang_btn.add_theme_color_override("font_color", Color("#f5c256") if is_ru else Color("#aeb7c4"))
	en_lang_btn.add_theme_color_override("font_color", Color("#f5c256") if not is_ru else Color("#aeb7c4"))


func _make_nav_panel_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.027, 0.039, 0.059, 0.88)
	sb.border_color = Color("#242d3a")
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(2)
	return sb


func _make_panel_style(border_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.027, 0.039, 0.059, 0.90)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	return sb


func _make_button_style(bg: Color, border: Color, pad: int = 10, left_accent: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = left_accent
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_content_margin_all(pad)
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	var left_sb: StyleBoxFlat = _make_nav_panel_style()
	left_sb.border_color = Color("#d99b26")
	left_sb.border_width_left = 3
	left_sb.border_width_top = 1
	left_sb.border_width_right = 1
	left_sb.border_width_bottom = 1
	main_panel.add_theme_stylebox_override("panel", left_sb)

	diff_card.add_theme_stylebox_override("panel", _make_panel_style(Color("#2a3442")))
	settings_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#323d4d")))
	briefing_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#323d4d")))
	dossier_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#323d4d")))

	# Main left-column buttons use HorrorMenuButton shader; style industrial utility buttons
	for btn: Button in [prev_shift_btn, next_shift_btn, apply_display_btn, close_settings_btn, close_briefing_btn, close_dossier_btn]:
		btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 54.0 if GameManager.is_mobile_ui() else 44.0)
		btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.065, 0.082, 0.11, 0.92), Color("#333f50"), 10, 2))
		btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.14, 0.115, 0.07, 0.96), Color("#d99b26"), 10, 4))
		btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.22, 0.16, 0.06, 1.0), Color("#d99b26"), 10, 4))
		btn.add_theme_color_override("font_color", Color("#e2e7ee"))
		btn.add_theme_color_override("font_hover_color", Color("#f5c256"))


func _sync_difficulty_ui() -> void:
	var buttons: Array[Dictionary] = [
		{"btn": diff_easy_btn, "preset": GameManager.DifficultyPreset.EASY},
		{"btn": diff_std_btn, "preset": GameManager.DifficultyPreset.STANDARD},
		{"btn": diff_hard_btn, "preset": GameManager.DifficultyPreset.HARD},
		{"btn": diff_night_btn, "preset": GameManager.DifficultyPreset.NIGHTMARE},
	]
	for item: Dictionary in buttons:
		var b: Button = item["btn"] as Button
		var active: bool = (item["preset"] as GameManager.DifficultyPreset) == GameManager.current_difficulty
		if active:
			b.add_theme_stylebox_override("normal", _make_button_style(Color(0.22, 0.16, 0.06, 0.96), Color("#d99b26"), 8, 2))
			b.add_theme_color_override("font_color", Color("#f5c256"))
		else:
			b.add_theme_stylebox_override("normal", _make_button_style(Color(0.06, 0.075, 0.10, 0.90), Color("#323d4c"), 8, 1))
			b.add_theme_color_override("font_color", Color("#aeb7c4"))
		b.add_theme_stylebox_override("hover", _make_button_style(Color(0.16, 0.13, 0.08, 0.95), Color("#d99b26"), 8, 2))
	diff_card_label.text = GameManager.get_difficulty_card_text(GameManager.current_difficulty)


func _on_diff_selected(preset: GameManager.DifficultyPreset) -> void:
	GameManager.set_difficulty(preset)
	_sync_difficulty_ui()


func _sync_settings_ui() -> void:
	# Display tab
	win_mode_opt.selected = clampi(int(GameManager.settings.get("window_mode", 0)), 0, 2)
	var cur_res: String = str(GameManager.settings.get("resolution", "1920x1080"))
	var res_idx: int = GameManager.RESOLUTIONS.find(cur_res)
	res_opt.selected = res_idx if res_idx >= 0 else 6
	lang_opt.selected = 0 if LocalizationManager.current_locale == "ru" else 1
	gfx_quality_opt.selected = clampi(int(GameManager.settings.get("graphics_quality", 1)), 0, 2)
	var fps_cap: int = int(GameManager.settings.get("fps_limit", 60))
	fps_limit_opt.selected = 0 if fps_cap == 60 else (1 if fps_cap == 120 else 2)
	show_fps_check.button_pressed = bool(GameManager.settings.get("show_fps", true))
	var r_scale: float = float(GameManager.settings.get("render_scale", 0.85))
	if r_scale <= 0.78:
		render_scale_opt.selected = 0
	elif r_scale <= 0.90:
		render_scale_opt.selected = 1
	else:
		render_scale_opt.selected = 2
	vsync_check.button_pressed = bool(GameManager.settings.get("vsync", true))
	ui_scale_slider.value = float(GameManager.settings.get("ui_scale", 1.0))
	ui_scale_value.text = "%d%%" % int(round(ui_scale_slider.value * 100.0))

	# Game & Audio tab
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


func _update_crt_param() -> void:
	if crt_rect != null and crt_rect.material is ShaderMaterial:
		var sm: ShaderMaterial = crt_rect.material as ShaderMaterial
		sm.set_shader_parameter("crt_enabled", bool(GameManager.settings.get("crt_enabled", true)))
		sm.set_shader_parameter("danger_pulse", 0.0)


func _on_shift_step(delta_idx: int) -> void:
	var max_view: int = 11 if GameManager.campaign_completed else 10
	_selected_shift = clampi(_selected_shift + delta_idx, 1, max_view)
	_sync_shift_selector_ui()


func _sync_shift_selector_ui() -> void:
	var max_view: int = 11 if GameManager.campaign_completed else 10
	_selected_shift = clampi(_selected_shift, 1, max_view)
	var unlocked: bool = _selected_shift <= GameManager.max_unlocked_shift
	var cfg: Dictionary = ShiftCampaignData.get_shift_config(_selected_shift)
	var act: int = int(cfg.get("act", 1))
	var act_key: String = "act_endless" if act >= 4 else ("act_%d" % act)
	var shift_label: String = "11+" if _selected_shift >= 11 else ("%02d" % _selected_shift)
	shift_title_label.text = LocalizationManager.t("menu_shift_title")
	shift_name_label.text = "%s // %s — %s" % [
		shift_label,
		LocalizationManager.t(act_key),
		LocalizationManager.t(str(cfg.get("name_key", "shift_name_1"))),
	]
	var decay_cfg: Dictionary = ShiftDecayData.get_decay_config(_selected_shift)
	ProceduralMaterials.apply_shift_decay(maxf(float(decay_cfg.get("decay_level", 0.0)), 0.45), float(decay_cfg.get("bio_residue", 0.0)))
	_menu_flicker_mult = float(decay_cfg.get("flicker_mult", 0.0))
	var status_txt: String = LocalizationManager.t(str(decay_cfg.get("status_key", "decay_status_clean")))
	if unlocked:
		shift_mod_label.text = "%s\n%s" % [LocalizationManager.t(str(cfg.get("mod_key", "shift_mod_1"))), status_txt]
		shift_mod_label.modulate = Color(0.75, 0.84, 0.92, 0.95)
		start_btn.disabled = false
		var st_txt: String = LocalizationManager.t("menu_start_shift", [maxi(11, GameManager.best_shift_completed + 1) if _selected_shift >= 11 else _selected_shift])
		if start_btn is HorrorMenuButton:
			(start_btn as HorrorMenuButton).set_horror_texts(st_txt, LocalizationManager.t("menu_meta_start"))
		else:
			start_btn.text = st_txt
	else:
		shift_mod_label.text = LocalizationManager.t("menu_shift_locked", [_selected_shift - 1])
		shift_mod_label.modulate = Color(0.92, 0.42, 0.36, 0.95)
		start_btn.disabled = true
		if start_btn is HorrorMenuButton:
			(start_btn as HorrorMenuButton).set_horror_texts(LocalizationManager.t("menu_start"), "LOCKED")
		else:
			start_btn.text = LocalizationManager.t("menu_start")
	prev_shift_btn.disabled = _selected_shift <= 1
	next_shift_btn.disabled = _selected_shift >= max_view


var _is_launching_shift: bool = false


func _on_start_pressed() -> void:
	if _is_launching_shift or _selected_shift > GameManager.max_unlocked_shift:
		return
	_is_launching_shift = true
	if NetworkManager.is_online():
		NetworkManager.disconnect_session()
	var target: int = maxi(11, GameManager.best_shift_completed + 1) if _selected_shift >= 11 else _selected_shift
	GameManager.start_shift(target)


func _on_coop_pressed() -> void:
	settings_panel.visible = false
	briefing_panel.visible = false
	dossier_panel.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	if coop_lobby_ui != null:
		if coop_lobby_ui.visible:
			coop_lobby_ui.visible = false
		else:
			coop_lobby_ui.open_lobby()


func _on_settings_pressed() -> void:
	briefing_panel.visible = false
	dossier_panel.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false
	settings_panel.visible = not settings_panel.visible


func _on_briefing_pressed() -> void:
	settings_panel.visible = false
	dossier_panel.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false
	briefing_panel.visible = not briefing_panel.visible


func _on_dossier_pressed() -> void:
	settings_panel.visible = false
	briefing_panel.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false
	_rebuild_dossier()
	dossier_panel.visible = not dossier_panel.visible


func _on_mutators_pressed() -> void:
	settings_panel.visible = false
	briefing_panel.visible = false
	dossier_panel.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false
	if mutators_panel != null:
		if mutators_panel.visible:
			mutators_panel.visible = false
		else:
			mutators_panel.open_panel()


func _on_achievements_pressed() -> void:
	settings_panel.visible = false
	briefing_panel.visible = false
	dossier_panel.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false
	if achievements_ui != null:
		if achievements_ui.visible:
			achievements_ui.visible = false
		else:
			achievements_ui.open_achievements()


func _on_close_modals() -> void:
	settings_panel.visible = false
	briefing_panel.visible = false
	dossier_panel.visible = false
	if achievements_ui != null:
		achievements_ui.visible = false
	if mutators_panel != null:
		mutators_panel.visible = false
	if coop_lobby_ui != null:
		coop_lobby_ui.visible = false


func _refresh_mutator_ach_buttons() -> void:
	if mutators_btn != null:
		var pct: int = GameManager.get_mutator_bonus_pct()
		var m_txt: String = LocalizationManager.t("menu_mutators_btn", [GameManager.active_mutators.size(), pct])
		if mutators_btn is HorrorMenuButton:
			(mutators_btn as HorrorMenuButton).set_horror_texts(m_txt, "+%d%%" % pct if pct > 0 else LocalizationManager.t("menu_meta_mutators"))
		else:
			mutators_btn.text = m_txt
			mutators_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.08, 0.10, 0.13, 0.95), Color("#d9655b") if pct > 0 else Color("#4a525e"), 8, 2 if pct > 0 else 1))
	if achievements_btn != null:
		var a_txt: String = LocalizationManager.t("menu_achievements_btn", [GameManager.unlocked_achievements.size(), MutatorAchievementData.get_all_achievements().size()])
		if achievements_btn is HorrorMenuButton:
			(achievements_btn as HorrorMenuButton).set_horror_texts(a_txt, LocalizationManager.t("menu_meta_ach"))
		else:
			achievements_btn.text = a_txt


func _build_mic_controls() -> void:
	var host: VBoxContainer = get_node_or_null("UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox") as VBoxContainer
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
	_mic_mode_opt.add_theme_font_size_override("font_size", 15)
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
	var disp_vbox: VBoxContainer = get_node_or_null("UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ЭКРАН/VBox") as VBoxContainer
	if disp_vbox != null and GameManager.is_mobile_platform():
		for hide_n: String in ["ModeRow", "ResRow", "VsyncCheck"]:
			var node: CanvasItem = disp_vbox.get_node_or_null(hide_n) as CanvasItem
			if node != null:
				node.visible = false
		fps_limit_opt.clear()
		fps_limit_opt.add_item("30 FPS", 0)
		fps_limit_opt.add_item("60 FPS", 1)
		fps_limit_opt.add_item("120 FPS", 2)
		fps_limit_opt.select(0 if GameManager.mobile_fps_limit <= 30 else (2 if GameManager.mobile_fps_limit >= 120 else 1))
		render_scale_opt.clear()
		render_scale_opt.add_item("65%", 0)
		render_scale_opt.add_item("75%", 1)
		render_scale_opt.add_item("85%", 2)
		render_scale_opt.add_item("100%", 3)
		var rs: float = float(GameManager.settings.get("render_scale", 0.75))
		render_scale_opt.select(0 if rs <= 0.68 else (1 if rs <= 0.78 else (2 if rs <= 0.90 else 3)))

	if disp_vbox != null:
		for legacy_n: String in ["QualityRow", "FpsRow", "ScaleRow", "VsyncCheck"]:
			var ln: CanvasItem = disp_vbox.get_node_or_null(legacy_n) as CanvasItem
			if ln != null:
				ln.visible = false
		_custom_gfx_panel = CustomGraphicsPanel.new()
		_custom_gfx_panel.name = "CustomGraphicsPanel"
		_custom_gfx_panel.settings_changed.connect(func() -> void:
			GameManager.apply_custom_graphics($WorldEnvironment, null, crt_rect.material as ShaderMaterial)
			_update_status_line()
		)
		disp_vbox.add_child(_custom_gfx_panel)
		if apply_display_btn != null and apply_display_btn.get_parent() == disp_vbox:
			disp_vbox.move_child(_custom_gfx_panel, apply_display_btn.get_index())

		var dp_cb: CheckButton = CheckButton.new()
		dp_cb.name = "DetailedPerfCheck"
		dp_cb.text = LocalizationManager.t("set_detailed_perf")
		dp_cb.button_pressed = GameManager.detailed_perf_overlay
		dp_cb.toggled.connect(func(on: bool) -> void: GameManager.set_detailed_perf_overlay(on))
		disp_vbox.add_child(dp_cb)

	var game_vbox: VBoxContainer = get_node_or_null("UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox/Tabs/ИГРА И ЗВУК/VBox") as VBoxContainer
	if game_vbox == null:
		return
	_skip_intro_check = CheckButton.new()
	_skip_intro_check.name = "SkipIntroCheck"
	_skip_intro_check.text = LocalizationManager.t("setting_skip_launch_cutscene")
	_skip_intro_check.button_pressed = GameManager.skip_launch_cutscene
	_skip_intro_check.toggled.connect(func(on: bool) -> void: GameManager.set_skip_launch_cutscene(on))
	game_vbox.add_child(_skip_intro_check)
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
		game_vbox.add_child(prev_cb)
	else:
		var sens_row: HBoxContainer = HBoxContainer.new()
		sens_row.add_theme_constant_override("separation", 12)
		var slbl: Label = Label.new()
		slbl.custom_minimum_size = Vector2(210, 0)
		slbl.text = LocalizationManager.t("set_touch_sens")
		sens_row.add_child(slbl)
		var ts_sl: HSlider = HSlider.new()
		ts_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ts_sl.min_value = 0.15
		ts_sl.max_value = 1.40
		ts_sl.step = 0.05
		ts_sl.value = GameManager.touch_sensitivity
		ts_sl.value_changed.connect(func(v: float) -> void:
			GameManager.set_mobile_settings(v, GameManager.touch_controls_scale, GameManager.gyro_aim, GameManager.mobile_fps_limit)
		)
		sens_row.add_child(ts_sl)
		game_vbox.add_child(sens_row)

		var sc_row: HBoxContainer = HBoxContainer.new()
		sc_row.add_theme_constant_override("separation", 12)
		var sclbl: Label = Label.new()
		sclbl.custom_minimum_size = Vector2(210, 0)
		sclbl.text = LocalizationManager.t("set_touch_scale")
		sc_row.add_child(sclbl)
		var sc_sl: HSlider = HSlider.new()
		sc_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc_sl.min_value = 0.65
		sc_sl.max_value = 1.55
		sc_sl.step = 0.05
		sc_sl.value = GameManager.touch_controls_scale
		sc_sl.value_changed.connect(func(v: float) -> void:
			GameManager.set_mobile_settings(GameManager.touch_sensitivity, v, GameManager.gyro_aim, GameManager.mobile_fps_limit)
		)
		sc_row.add_child(sc_sl)
		game_vbox.add_child(sc_row)

		var gyro_cb: CheckButton = CheckButton.new()
		gyro_cb.text = LocalizationManager.t("set_gyro_aim")
		gyro_cb.button_pressed = GameManager.gyro_aim
		gyro_cb.toggled.connect(func(on: bool) -> void:
			GameManager.set_mobile_settings(GameManager.touch_sensitivity, GameManager.touch_controls_scale, on, GameManager.mobile_fps_limit)
		)
		game_vbox.add_child(gyro_cb)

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
	game_vbox.add_child(z_row)

	_touch_customizer_btn = Button.new()
	_touch_customizer_btn.name = "TouchCustomizerBtn"
	_touch_customizer_btn.custom_minimum_size = Vector2(0, 54)
	_touch_customizer_btn.set_meta("keep_compact_height", true)
	_touch_customizer_btn.text = LocalizationManager.t("set_touch_customizer_btn")
	_touch_customizer_btn.visible = GameManager.is_mobile_ui()
	_touch_customizer_btn.add_theme_font_size_override("font_size", 16)
	_touch_customizer_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.18, 0.12, 0.04, 0.96), Color("#d99b26"), 8, 3))
	_touch_customizer_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.28, 0.18, 0.06, 1.0), Color("#f5c256"), 8, 3))
	_touch_customizer_btn.add_theme_color_override("font_color", Color("#f5d27a"))
	_touch_customizer_btn.pressed.connect(func() -> void:
		if touch_customizer_ui != null:
			settings_panel.visible = false
			touch_customizer_ui.open_customizer()
	)
	var settings_outer_vbox: VBoxContainer = get_node_or_null("UI/Root/SafeMargin/Layout/RightArea/SettingsPanel/Margin/VBox") as VBoxContainer
	if settings_outer_vbox != null and close_settings_btn != null:
		settings_outer_vbox.add_child(_touch_customizer_btn)
		settings_outer_vbox.move_child(_touch_customizer_btn, close_settings_btn.get_index())
	else:
		game_vbox.add_child(_touch_customizer_btn)


func _on_touch_customizer_closed() -> void:
	if settings_panel != null:
		settings_panel.visible = true


func _setup_settings_panel_mobile_scroll() -> void:
	if tabs == null or settings_panel == null:
		return
	if close_settings_btn != null:
		close_settings_btn.set_meta("keep_compact_height", true)
		close_settings_btn.custom_minimum_size.y = 54.0 if GameManager.is_mobile_ui() else 44.0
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
	settings_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _rebuild_dossier() -> void:
	var count: int = GameManager.get_collected_lore_count()
	var d_txt: String = LocalizationManager.t("menu_dossier", [count])
	if dossier_btn is HorrorMenuButton:
		(dossier_btn as HorrorMenuButton).set_horror_texts(d_txt, LocalizationManager.t("menu_meta_dossier"))
	else:
		dossier_btn.text = d_txt
	dossier_title.text = LocalizationManager.t("dossier_title", [count])
	dossier_overview.text = LoreDatabase.get_project_overview()
	for c: Node in dossier_list.get_children():
		dossier_list.remove_child(c)
		c.queue_free()
	var entries: Array[Dictionary] = LoreDatabase.get_all_entries()
	for entry: Dictionary in entries:
		var lid: String = str(entry["id"])
		var code: String = str(entry["code"])
		var zone: String = str(entry["zone"])
		var unlocked: bool = GameManager.is_lore_collected(lid)
		var b: Button = Button.new()
		b.text = ("%s // %s" % [code, zone]) if unlocked else LocalizationManager.t("dossier_locked_btn", [code])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_stylebox_override("normal", _make_button_style(Color(0.06, 0.08, 0.11, 0.92), Color("#5fd987") if unlocked else Color("#333f50"), 6, 3 if unlocked else 1))
		b.add_theme_stylebox_override("hover", _make_button_style(Color(0.14, 0.12, 0.07, 0.96), Color("#d99b26"), 6, 3))
		b.pressed.connect(_select_dossier_entry.bind(lid))
		dossier_list.add_child(b)
	if not entries.is_empty():
		_select_dossier_entry(str(entries[0]["id"]))


func _select_dossier_entry(log_id: String) -> void:
	var entry: Dictionary = LoreDatabase.get_entry(log_id)
	if entry.is_empty():
		return
	var code: String = str(entry["code"])
	var zone: String = str(entry["zone"])
	if not GameManager.is_lore_collected(log_id):
		var u_shift: int = int(entry.get("unlock_shift", 1))
		if u_shift > 1:
			dossier_detail.text = LocalizationManager.t("dossier_locked_shift_body", [code, str(entry["title"]), zone, u_shift])
		else:
			dossier_detail.text = LocalizationManager.t("dossier_locked_body", [code, str(entry["title"]), zone])
		dossier_detail.modulate = Color("#c89e4a")
		return
	dossier_detail.text = "%s // %s\n%s\n%s\n\n%s" % [
		code, zone, str(entry["title"]), LocalizationManager.t("dossier_source", [str(entry["author"])]), str(entry["body"])
	]
	dossier_detail.modulate = Color("#e2e7ee")


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_ui_scale_changed(val: float) -> void:
	ui_scale_value.text = "%d%%" % int(round(val * 100.0))


func _on_gfx_quality_preview_changed(idx: int) -> void:
	render_scale_opt.selected = clampi(idx, 0, 2)


func _on_apply_display_pressed() -> void:
	GameManager.settings["window_mode"] = win_mode_opt.selected
	var r_idx: int = clampi(res_opt.selected, 0, GameManager.RESOLUTIONS.size() - 1)
	GameManager.settings["resolution"] = GameManager.RESOLUTIONS[r_idx]
	GameManager.set_show_fps(show_fps_check.button_pressed)
	GameManager.settings["ui_scale"] = ui_scale_slider.value
	GameManager.save_settings()
	GameManager.apply_display_settings()
	if _custom_gfx_panel != null:
		_custom_gfx_panel.sync_from_game_manager()
	GameManager.apply_graphics_settings($WorldEnvironment, null, crt_rect.material as ShaderMaterial)
	_update_status_line()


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
	GameManager.request_save_settings()
	_update_crt_param()


func _on_assist_toggled(enabled: bool) -> void:
	if GameManager.shift_level <= 1 and not GameManager.first_shift_completed:
		return
	GameManager.set_assist_enabled(enabled)
