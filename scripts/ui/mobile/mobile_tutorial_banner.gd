class_name MobileTutorialBanner
extends Control

signal skip_requested()

var _panel: PanelContainer
var _step_lbl: Label
var _body_lbl: Label
var _skip_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	var safe: SafeAreaMargin = SafeAreaMargin.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)

	var host: Control = Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(host)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -330.0
	_panel.offset_right = 330.0
	_panel.offset_top = 86.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.048, 0.072, 0.88)
	sb.border_color = Color("#f5c256")
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	host.add_child(_panel)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vb)

	_step_lbl = Label.new()
	_step_lbl.add_theme_font_size_override("font_size", 18)
	_step_lbl.modulate = Color("#f5c256")
	vb.add_child(_step_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 16)
	_body_lbl.modulate = Color("#eef2f6")
	vb.add_child(_body_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = LocalizationManager.t("tut_skip")
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.custom_minimum_size = Vector2(128.0, 64.0)
	_skip_btn.add_theme_font_size_override("font_size", 18)
	_skip_btn.pressed.connect(func() -> void: skip_requested.emit())
	row.add_child(_skip_btn)


func show_step(step_num: int, total: int, title_txt: String, body_txt: String) -> void:
	if _step_lbl != null:
		_step_lbl.text = "[%d/%d] %s" % [step_num, total, PlatformRouter.sanitize_mobile_text(title_txt)]
	if _body_lbl != null:
		_body_lbl.text = PlatformRouter.sanitize_mobile_text(body_txt)
	if _skip_btn != null:
		_skip_btn.text = LocalizationManager.t("tut_skip")
	visible = true


func hide_banner() -> void:
	visible = false


func get_full_text() -> String:
	var s1: String = _step_lbl.text if _step_lbl != null else ""
	var s2: String = _body_lbl.text if _body_lbl != null else ""
	return s1 + "\n" + s2
