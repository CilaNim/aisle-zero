class_name PCBookUI
extends Control

signal book_closed()

var _sec_lore_btn: Button
var _sec_guide_btn: Button
var _title_lbl: Label
var _page_counter_lbl: Label
var _left_hdr: Label
var _left_body: Label
var _right_hdr: Label
var _right_body: Label
var _note_lbl: Label
var _prev_btn: Button
var _next_btn: Button
var _close_btn: Button
var _section: int = 0
var _page_idx: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("manual_book_ui")
	visible = false
	_build_ui()
	LocalizationManager.language_changed.connect(func(_l: String) -> void: _render_page())


func _sb(bg: Color, br: Color, lw: int = 2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(3)
	s.set_content_margin_all(16)
	return s


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.014, 0.022, 0.84)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(1180.0, 680.0)
	frame.add_theme_stylebox_override("panel", _sb(Color(0.055, 0.050, 0.040, 0.98), Color("#d99b26"), 4))
	center.add_child(frame)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	frame.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	_sec_lore_btn = Button.new()
	_sec_lore_btn.custom_minimum_size = Vector2(260.0, 42.0)
	_sec_lore_btn.pressed.connect(func() -> void: set_section(0, 0))
	top.add_child(_sec_lore_btn)
	_sec_guide_btn = Button.new()
	_sec_guide_btn.custom_minimum_size = Vector2(260.0, 42.0)
	_sec_guide_btn.pressed.connect(func() -> void: set_section(1, 0))
	top.add_child(_sec_guide_btn)
	_page_counter_lbl = Label.new()
	_page_counter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_counter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_counter_lbl.add_theme_font_size_override("font_size", 18)
	top.add_child(_page_counter_lbl)
	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(110.0, 42.0)
	_close_btn.pressed.connect(close_manual)
	top.add_child(_close_btn)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.modulate = Color("#f5c256")
	vb.add_child(_title_lbl)

	# 2-page desktop spread
	var spread: HBoxContainer = HBoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spread.add_theme_constant_override("separation", 24)
	vb.add_child(spread)

	var left_p: PanelContainer = PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.add_theme_stylebox_override("panel", _sb(Color(0.085, 0.078, 0.062, 0.96), Color("#5c4e38"), 2))
	spread.add_child(left_p)
	var lsc: ScrollContainer = ScrollContainer.new()
	lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_p.add_child(lsc)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 10)
	lsc.add_child(lv)
	_left_hdr = Label.new()
	_left_hdr.add_theme_font_size_override("font_size", 19)
	_left_hdr.modulate = Color("#f5d27a")
	lv.add_child(_left_hdr)
	_left_body = Label.new()
	_left_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left_body.add_theme_font_size_override("font_size", 16)
	_left_body.modulate = Color("#f0e9da")
	lv.add_child(_left_body)

	var right_p: PanelContainer = PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", _sb(Color(0.085, 0.078, 0.062, 0.96), Color("#5c4e38"), 2))
	spread.add_child(right_p)
	var rsc: ScrollContainer = ScrollContainer.new()
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_p.add_child(rsc)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	rsc.add_child(rv)
	_right_hdr = Label.new()
	_right_hdr.add_theme_font_size_override("font_size", 19)
	_right_hdr.modulate = Color("#f5d27a")
	rv.add_child(_right_hdr)
	_right_body = Label.new()
	_right_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right_body.add_theme_font_size_override("font_size", 16)
	_right_body.modulate = Color("#f0e9da")
	rv.add_child(_right_body)
	_note_lbl = Label.new()
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.add_theme_font_size_override("font_size", 14)
	_note_lbl.modulate = Color("#e0985c")
	rv.add_child(_note_lbl)

	var nav: HBoxContainer = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 16)
	vb.add_child(nav)
	_prev_btn = Button.new()
	_prev_btn.custom_minimum_size = Vector2(180.0, 42.0)
	_prev_btn.text = "< [A]"
	_prev_btn.pressed.connect(func() -> void: _turn_page(-1))
	nav.add_child(_prev_btn)
	var hint_lbl: Label = Label.new()
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.text = "[A/D] / ← → | [1..8] | [ESC]"
	hint_lbl.modulate = Color("#9fb0c4")
	nav.add_child(hint_lbl)
	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(180.0, 42.0)
	_next_btn.text = "[D] >"
	_next_btn.pressed.connect(func() -> void: _turn_page(1))
	nav.add_child(_next_btn)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_manual()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ke.keycode == KEY_A or ke.keycode == KEY_LEFT:
			_turn_page(-1)
		elif ke.keycode == KEY_D or ke.keycode == KEY_RIGHT:
			_turn_page(1)
		elif ke.keycode >= KEY_1 and ke.keycode <= KEY_8:
			_page_idx = ke.keycode - KEY_1
			_render_page()
		get_viewport().set_input_as_handled()


func open_manual(start_page: int = 0, section: int = 0) -> void:
	_section = clampi(section, 0, 1)
	_page_idx = start_page
	visible = true
	if not NetworkManager.is_online():
		GameManager.set_state(GameManager.GameState.PAUSED)
	else:
		GameManager.set_cursor_captured_safe(false)
	_render_page()


func close_manual() -> void:
	visible = false
	if GameManager.current_state == GameManager.GameState.PAUSED or GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)
	else:
		GameManager.set_cursor_captured_safe(true)
	book_closed.emit()


func set_section(sec: int, page: int = 0) -> void:
	_section = clampi(sec, 0, 1)
	_page_idx = page
	_render_page()


func set_page(page: int, _play_sound: bool = true) -> void:
	_page_idx = page
	_render_page()


func get_current_page() -> int:
	return _page_idx


func _turn_page(delta_p: int) -> void:
	var cnt: int = ManualBookData.get_page_count() if _section == 0 else ManualBookData.get_guide_page_count()
	_page_idx = clampi(_page_idx + delta_p, 0, maxi(0, cnt - 1))
	_render_page()


func get_rendered_text() -> String:
	return (_title_lbl.text if _title_lbl != null else "") + "\n" + (_left_body.text if _left_body != null else "") + "\n" + (_right_body.text if _right_body != null else "")


func _render_page() -> void:
	if _sec_lore_btn != null:
		_sec_lore_btn.text = LocalizationManager.t("book_sec_lore")
	if _sec_guide_btn != null:
		_sec_guide_btn.text = LocalizationManager.t("book_sec_guide")
	if _close_btn != null:
		_close_btn.text = LocalizationManager.t("btn_close")
	var cnt: int = ManualBookData.get_page_count() if _section == 0 else ManualBookData.get_guide_page_count()
	_page_idx = clampi(_page_idx, 0, maxi(0, cnt - 1))
	var p: Dictionary = ManualBookData.get_page(_page_idx) if _section == 0 else ManualBookData.get_guide_page(_page_idx)
	_title_lbl.text = LocalizationManager.t(str(p["title_key"]))
	_page_counter_lbl.text = "%d / %d" % [_page_idx + 1, cnt]
	_left_hdr.text = LocalizationManager.t(str(p["left_heading_key"]))
	_left_body.text = ManualBookData.format_platform_text(LocalizationManager.t(str(p["left_body_key"])), PlatformRouter)
	_right_hdr.text = LocalizationManager.t(str(p["right_heading_key"]))
	_right_body.text = ManualBookData.format_platform_text(LocalizationManager.t(str(p["right_body_key"])), PlatformRouter)
	_note_lbl.text = ManualBookData.format_platform_text("%s: %s" % [
		LocalizationManager.t(str(p["margin_note_author_key"])),
		LocalizationManager.t(str(p["margin_note_key"])),
	], PlatformRouter)
	_prev_btn.disabled = (_page_idx <= 0)
	_next_btn.disabled = (_page_idx >= cnt - 1)
