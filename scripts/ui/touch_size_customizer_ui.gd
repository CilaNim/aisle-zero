class_name TouchSizeCustomizerUI
extends Control

signal closed()

@onready var card: PanelContainer = $SafeAreaMargin/TopCenterAnchor/Card
@onready var title_label: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/TitleLabel
@onready var preset_compact_btn: Button = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/PresetRow/CompactBtn
@onready var preset_std_btn: Button = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/PresetRow/StandardBtn
@onready var preset_large_btn: Button = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/PresetRow/LargeBtn
@onready var preset_max_btn: Button = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/PresetRow/MaxBtn

@onready var ctrl_lbl: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/CtrlRow/Label
@onready var ctrl_slider: HSlider = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/CtrlRow/Slider
@onready var ctrl_val: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/CtrlRow/Value

@onready var joy_lbl: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/JoyRow/Label
@onready var joy_slider: HSlider = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/JoyRow/Slider
@onready var joy_val: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/JoyRow/Value

@onready var act_lbl: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/ActRow/Label
@onready var act_slider: HSlider = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/ActRow/Slider
@onready var act_val: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/ActRow/Value

@onready var op_lbl: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/OpRow/Label
@onready var op_slider: HSlider = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/OpRow/Slider
@onready var op_val: Label = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/OpRow/Value

@onready var reset_btn: Button = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/ActionRow/ResetBtn
@onready var done_btn: Button = $SafeAreaMargin/TopCenterAnchor/Card/Margin/VBox/ActionRow/DoneBtn

var _own_preview: Control = null
var _external_preview: Control = null
var _syncing: bool = false
var _zone_row: HBoxContainer = null
var _zone_lbl: Label = null
var _zone_opt: OptionButton = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("touch_size_customizer_ui")
	visible = false
	_apply_styles()
	ctrl_slider.min_value = 0.85
	ctrl_slider.max_value = 1.80
	ctrl_slider.step = 0.05
	joy_slider.min_value = 0.85
	joy_slider.max_value = 1.80
	joy_slider.step = 0.05
	act_slider.min_value = 0.85
	act_slider.max_value = 1.80
	act_slider.step = 0.05
	for pb: Button in [preset_compact_btn, preset_std_btn, preset_large_btn, preset_max_btn]:
		pb.set_meta("keep_compact_height", true)
		pb.custom_minimum_size.y = 54.0
	for ab: Button in [reset_btn, done_btn]:
		ab.set_meta("keep_compact_height", true)
		ab.custom_minimum_size.y = 56.0
	for sl: HSlider in [ctrl_slider, joy_slider, act_slider, op_slider]:
		sl.custom_minimum_size.y = 42.0
		sl.focus_mode = Control.FOCUS_NONE
		sl.scrollable = true
	GameManager.apply_mobile_touch_sizing(self)
	_build_zone_selector()

	preset_compact_btn.pressed.connect(func() -> void: _on_preset("compact"))
	preset_std_btn.pressed.connect(func() -> void: _on_preset("standard"))
	preset_large_btn.pressed.connect(func() -> void: _on_preset("large"))
	preset_max_btn.pressed.connect(func() -> void: _on_preset("max"))

	ctrl_slider.value_changed.connect(_on_slider_changed)
	joy_slider.value_changed.connect(_on_slider_changed)
	act_slider.value_changed.connect(_on_slider_changed)
	op_slider.value_changed.connect(_on_slider_changed)

	reset_btn.pressed.connect(_on_reset_pressed)
	done_btn.pressed.connect(close_customizer)

	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	GameManager.touch_layout_changed.connect(_sync_from_game_manager)
	refresh_texts()
	_sync_from_game_manager()


func _make_style(bg: Color, border: Color, left_w: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_left = left_w
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(8)
	return sb


func _apply_styles() -> void:
	card.add_theme_stylebox_override("panel", _make_style(Color(0.024, 0.032, 0.048, 0.88), Color("#9e1717"), 3))
	for b: Button in [preset_compact_btn, preset_std_btn, preset_large_btn, preset_max_btn, reset_btn]:
		b.add_theme_stylebox_override("normal", _make_style(Color(0.06, 0.075, 0.105, 0.92), Color("#3c4654"), 2))
		b.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.08, 0.08, 0.96), Color("#d93829"), 2))
		b.add_theme_color_override("font_color", Color("#e2e8f0"))
	done_btn.add_theme_stylebox_override("normal", _make_style(Color(0.20, 0.13, 0.04, 0.96), Color("#d99b26"), 3))
	done_btn.add_theme_stylebox_override("hover", _make_style(Color(0.30, 0.19, 0.06, 1.0), Color("#f5c256"), 3))
	done_btn.add_theme_color_override("font_color", Color("#f5c256"))
	var sl_bg: StyleBoxFlat = StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.10, 0.13, 0.18, 0.95)
	sl_bg.border_color = Color("#3c4654")
	sl_bg.set_border_width_all(1)
	sl_bg.set_corner_radius_all(4)
	sl_bg.content_margin_top = 8
	sl_bg.content_margin_bottom = 8
	var sl_fill: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill.bg_color = Color("#c97e1c")
	sl_fill.set_corner_radius_all(4)
	sl_fill.content_margin_top = 8
	sl_fill.content_margin_bottom = 8
	for sl: HSlider in [ctrl_slider, joy_slider, act_slider, op_slider]:
		sl.add_theme_stylebox_override("slider", sl_bg)
		sl.add_theme_stylebox_override("grabber_area", sl_fill)
		sl.add_theme_stylebox_override("grabber_area_highlight", sl_fill)


func refresh_texts() -> void:
	title_label.text = LocalizationManager.t("tcustom_title")
	preset_compact_btn.text = LocalizationManager.t("tcustom_preset_compact")
	preset_std_btn.text = LocalizationManager.t("tcustom_preset_standard")
	preset_large_btn.text = LocalizationManager.t("tcustom_preset_large")
	preset_max_btn.text = LocalizationManager.t("tcustom_preset_max")
	ctrl_lbl.text = LocalizationManager.t("tcustom_ctrl_scale")
	joy_lbl.text = LocalizationManager.t("tcustom_joy_scale")
	act_lbl.text = LocalizationManager.t("tcustom_act_scale")
	op_lbl.text = LocalizationManager.t("tcustom_opacity")
	reset_btn.text = LocalizationManager.t("tcustom_reset")
	done_btn.text = LocalizationManager.t("tcustom_done")
	if _zone_lbl != null:
		_zone_lbl.text = LocalizationManager.t("set_cam_block_zone")
	if _zone_opt != null:
		var prev_z: int = GameManager.touch_camera_block_zone
		_zone_opt.clear()
		_zone_opt.add_item(LocalizationManager.t("cam_zone_left_half"), 0)
		_zone_opt.add_item(LocalizationManager.t("cam_zone_left_wide"), 1)
		_zone_opt.add_item(LocalizationManager.t("cam_zone_right_half"), 2)
		_zone_opt.add_item(LocalizationManager.t("cam_zone_controls_only"), 3)
		_zone_opt.select(clampi(prev_z, 0, 3))


func _build_zone_selector() -> void:
	var vb: VBoxContainer = card.get_node_or_null("Margin/VBox") as VBoxContainer
	if vb == null or _zone_opt != null:
		return
	_zone_row = HBoxContainer.new()
	_zone_row.name = "CamBlockZoneRow"
	_zone_row.add_theme_constant_override("separation", 10)
	_zone_lbl = Label.new()
	_zone_lbl.custom_minimum_size = Vector2(210, 0)
	_zone_lbl.text = LocalizationManager.t("set_cam_block_zone")
	_zone_row.add_child(_zone_lbl)
	_zone_opt = OptionButton.new()
	_zone_opt.name = "CamBlockZoneOpt"
	_zone_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_opt.custom_minimum_size.y = 48.0
	_zone_opt.focus_mode = Control.FOCUS_NONE
	_zone_opt.item_selected.connect(func(idx: int) -> void:
		if _syncing:
			return
		GameManager.set_touch_camera_block_zone(idx)
	)
	_zone_row.add_child(_zone_opt)
	var act_row: Node = vb.get_node_or_null("ActionRow")
	vb.add_child(_zone_row)
	if act_row != null:
		vb.move_child(_zone_row, act_row.get_index())


func _sync_from_game_manager() -> void:
	_syncing = true
	ctrl_slider.value = GameManager.touch_controls_scale
	joy_slider.value = GameManager.touch_joystick_scale
	act_slider.value = GameManager.touch_action_scale
	op_slider.value = GameManager.touch_buttons_opacity
	if _zone_opt != null:
		_zone_opt.select(clampi(GameManager.touch_camera_block_zone, 0, 3))
	_update_value_labels()
	_syncing = false


func _update_value_labels() -> void:
	ctrl_val.text = "%d%%" % int(round(ctrl_slider.value * 100.0))
	joy_val.text = "%d%%" % int(round(joy_slider.value * 100.0))
	act_val.text = "%d%%" % int(round(act_slider.value * 100.0))
	op_val.text = "%d%%" % int(round(op_slider.value * 100.0))


func _on_preset(preset_id: String) -> void:
	AudioManager.play_sfx_2d("ui_click", -4.0)
	GameManager.apply_touch_size_preset(preset_id)
	_sync_from_game_manager()


func _on_reset_pressed() -> void:
	AudioManager.play_sfx_2d("ui_click", -4.0)
	GameManager.reset_touch_layout()
	_sync_from_game_manager()


func _on_slider_changed(_val: float) -> void:
	if _syncing:
		return
	_update_value_labels()
	GameManager.set_touch_layout(ctrl_slider.value, joy_slider.value, act_slider.value, op_slider.value)


func open_customizer() -> void:
	visible = true
	refresh_texts()
	_sync_from_game_manager()
	var existing: Array[Node] = get_tree().get_nodes_in_group("mobile_controls_ui")
	_external_preview = null
	for n: Node in existing:
		if n != _own_preview and n is Control and n.has_method("set_preview_showcase"):
			_external_preview = n as Control
			break
	if _external_preview != null:
		_external_preview.call("set_preview_showcase", true)
	else:
		if _own_preview == null:
			var pr: Node = get_node_or_null("/root/PlatformRouter")
			if pr != null and pr.has_method("instantiate_ui"):
				_own_preview = pr.call("instantiate_ui", "mobile_controls", self, "LocalPreviewMobileControls", 1) as Control
			if _own_preview == null:
				var fb_ps: PackedScene = load("res://scenes/ui/mobile_controls_ui.tscn") as PackedScene
				if fb_ps != null:
					_own_preview = fb_ps.instantiate() as Control
					_own_preview.name = "LocalPreviewMobileControls"
					add_child(_own_preview)
			if _own_preview != null:
				move_child(_own_preview, 0)
		if _own_preview != null:
			_own_preview.call("set_preview_showcase", true)


func close_customizer() -> void:
	if not visible:
		return
	visible = false
	if _external_preview != null and is_instance_valid(_external_preview):
		_external_preview.call("set_preview_showcase", false)
		_external_preview = null
	if _own_preview != null and is_instance_valid(_own_preview):
		_own_preview.call("set_preview_showcase", false)
		_own_preview.visible = false
	closed.emit()
