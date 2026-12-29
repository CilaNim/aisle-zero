class_name HorrorMenuButton
extends Button

const BUTTON_SHADER: Shader = preload("res://shaders/ui_horror_button.gdshader")
static var suppress_press_until_msec: int = 0

var _bg_rect: ColorRect = null
var _shader_mat: ShaderMaterial = null
var _led_rect: ColorRect = null
var _code_lbl: Label = null
var _title_lbl: Label = null
var _meta_lbl: Label = null
var _title_box: MarginContainer = null

var _is_primary: bool = false
var _is_danger: bool = false
var _seed_offset: float = 0.0
var _hover_val: float = 0.0
var _press_val: float = 0.0
var _glitch_val: float = 0.0
var _built: bool = false


func _ready() -> void:
	_ensure_built()
	_apply_platform_size()
	mouse_entered.connect(_on_hover_in)
	mouse_exited.connect(_on_hover_out)
	button_down.connect(_on_press_down)
	button_up.connect(_on_press_up)
	focus_entered.connect(_on_hover_in)
	focus_exited.connect(_on_hover_out)
	if GameManager != null and GameManager.has_signal("mobile_ui_mode_changed"):
		GameManager.connect("mobile_ui_mode_changed", func(_e: bool) -> void: _apply_platform_size())


func _apply_platform_size() -> void:
	var mob: bool = GameManager != null and GameManager.is_mobile_ui()
	if mob:
		custom_minimum_size.y = maxf(custom_minimum_size.y, 96.0 if _is_primary else 82.0)
	else:
		custom_minimum_size.y = 74.0 if _is_primary else 62.0
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", (21 if mob else 18) if _is_primary else (18 if mob else 15))


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	text = ""
	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, empty_sb)
	clip_contents = false
	_apply_platform_size()

	_bg_rect = ColorRect.new()
	_bg_rect.name = "HorrorBg"
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = BUTTON_SHADER
	_shader_mat.set_shader_parameter("is_primary", 1.0 if _is_primary else 0.0)
	_shader_mat.set_shader_parameter("is_danger", 1.0 if _is_danger else 0.0)
	_shader_mat.set_shader_parameter("seed_offset", _seed_offset)
	_bg_rect.material = _shader_mat
	add_child(_bg_rect)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "HorrorMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(row)

	_led_rect = ColorRect.new()
	_led_rect.custom_minimum_size = Vector2(4.0, 26.0)
	_led_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_led_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_led_rect.color = _get_idle_led_color()
	row.add_child(_led_rect)

	_code_lbl = Label.new()
	_code_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_code_lbl.add_theme_font_size_override("font_size", 12)
	_code_lbl.add_theme_color_override("font_color", Color("#7e8a9c"))
	_code_lbl.custom_minimum_size = Vector2(46.0, 0.0)
	_code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_code_lbl)

	_title_box = MarginContainer.new()
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title_box)

	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 18 if _is_primary else 15)
	_title_lbl.add_theme_color_override("font_color", _get_idle_title_color())
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_box.add_child(_title_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meta_lbl.add_theme_font_size_override("font_size", 11)
	_meta_lbl.add_theme_color_override("font_color", Color("#7f8998"))
	_meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_meta_lbl)


func get_shader_material() -> ShaderMaterial:
	_ensure_built()
	return _shader_mat


func configure_horror(code: String, title_txt: String, meta_txt: String = "", primary: bool = false, danger: bool = false, seed_val: float = 0.0) -> void:
	_is_primary = primary
	_is_danger = danger
	_seed_offset = seed_val
	_ensure_built()
	_apply_platform_size()
	_shader_mat.set_shader_parameter("is_primary", 1.0 if _is_primary else 0.0)
	_shader_mat.set_shader_parameter("is_danger", 1.0 if _is_danger else 0.0)
	_shader_mat.set_shader_parameter("seed_offset", _seed_offset)
	_code_lbl.text = code
	_code_lbl.visible = code != ""
	_title_lbl.add_theme_color_override("font_color", _get_idle_title_color())
	_led_rect.color = _get_idle_led_color()
	set_horror_texts(title_txt, meta_txt)


func set_horror_texts(title_txt: String, meta_txt: String = "") -> void:
	_ensure_built()
	text = ""
	_title_lbl.text = title_txt
	_meta_lbl.text = meta_txt
	_meta_lbl.visible = meta_txt != ""


func _get_idle_led_color() -> Color:
	if _is_danger:
		return Color("#8f1c1c")
	if _is_primary:
		return Color("#d99b26")
	return Color("#6e4414")


func _get_idle_title_color() -> Color:
	if _is_primary:
		return Color("#f5d27a")
	if _is_danger:
		return Color("#df9b96")
	return Color("#dce2ea")


func _on_hover_in() -> void:
	if disabled:
		return
	AudioManager.play_sfx_2d("ui_horror_hover", -7.0, randf_range(0.95, 1.06))
	_animate_state(1.0, _press_val, 1.0)


func _on_hover_out() -> void:
	_animate_state(0.0, 0.0, 0.0)


func _gui_input(event: InputEvent) -> void:
	if Time.get_ticks_msec() < suppress_press_until_msec:
		if event is InputEventMouseButton or event is InputEventScreenTouch:
			accept_event()


func cancel_press_visual() -> void:
	_ensure_built()
	_hover_val = 0.0
	_press_val = 0.0
	_glitch_val = 0.0
	_shader_mat.set_shader_parameter("hover_amount", 0.0)
	_shader_mat.set_shader_parameter("press_amount", 0.0)
	_shader_mat.set_shader_parameter("glitch_burst", 0.0)
	_title_box.add_theme_constant_override("margin_left", 0)
	_led_rect.color = _get_idle_led_color()
	_title_lbl.add_theme_color_override("font_color", _get_idle_title_color())
	if has_focus():
		release_focus()


func _on_press_down() -> void:
	if disabled or Time.get_ticks_msec() < suppress_press_until_msec:
		return
	AudioManager.play_sfx_2d("ui_horror_press", -4.0, randf_range(0.96, 1.04))
	_animate_state(1.0, 1.0, 1.0)


func _on_press_up() -> void:
	_animate_state(1.0 if is_hovered() else 0.0, 0.0, 0.35 if is_hovered() else 0.0)


func _animate_state(h_tgt: float, p_tgt: float, g_burst: float) -> void:
	_ensure_built()
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float) -> void:
		_hover_val = v
		_shader_mat.set_shader_parameter("hover_amount", v)
	, _hover_val, h_tgt, 0.12)
	tw.tween_method(func(v: float) -> void:
		_press_val = v
		_shader_mat.set_shader_parameter("press_amount", v)
	, _press_val, p_tgt, 0.08)
	if g_burst > 0.01:
		_glitch_val = g_burst
		_shader_mat.set_shader_parameter("glitch_burst", g_burst)
		tw.tween_method(func(v: float) -> void:
			_glitch_val = v
			_shader_mat.set_shader_parameter("glitch_burst", v)
		, g_burst, 0.0, 0.14)
	_title_box.add_theme_constant_override("margin_left", 5 if h_tgt > 0.5 else 0)
	_led_rect.color = Color("#e02020") if h_tgt > 0.5 else _get_idle_led_color()
	_title_lbl.add_theme_color_override("font_color", Color("#ffdad6") if h_tgt > 0.5 else _get_idle_title_color())
