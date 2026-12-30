class_name MobileBookUI
extends Control

signal book_closed()

var _sec_lore_btn: Button
var _sec_guide_btn: Button
var _title_lbl: Label
var _page_counter_lbl: Label
var _body_lbl: Label
var _note_lbl: Label
var _prev_btn: Button
var _next_btn: Button
var _close_btn: Button

var _section: int = 0 # 0 = Lore (8), 1 = Guide (4)
var _page_idx: int = 0
var _swipe_start: Dictionary = {}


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
	s.set_corner_radius_all(6)
	s.set_content_margin_all(12)
	return s


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.014, 0.022, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var safe: SafeAreaMargin = SafeAreaMargin.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	safe.add_child(root_v)

	# Header bar: 2-section toggle + Close
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root_v.add_child(top)

	_sec_lore_btn = Button.new()
	_sec_lore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sec_lore_btn.custom_minimum_size.y = 66.0
	_sec_lore_btn.focus_mode = Control.FOCUS_NONE
	_sec_lore_btn.add_theme_font_size_override("font_size", 20)
	_sec_lore_btn.pressed.connect(func() -> void: set_section(0, 0))
	top.add_child(_sec_lore_btn)

	_sec_guide_btn = Button.new()
	_sec_guide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sec_guide_btn.custom_minimum_size.y = 66.0
	_sec_guide_btn.focus_mode = Control.FOCUS_NONE
	_sec_guide_btn.add_theme_font_size_override("font_size", 20)
	_sec_guide_btn.pressed.connect(func() -> void: set_section(1, 0))
	top.add_child(_sec_guide_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(128.0, 66.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.add_theme_font_size_override("font_size", 20)
	_close_btn.pressed.connect(close_manual)
	top.add_child(_close_btn)

	# Middle row: 90x120 side arrows + single-page readable content (>= 22 px font!)
	var mid: HBoxContainer = HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	root_v.add_child(mid)

	_prev_btn = Button.new()
	_prev_btn.text = "<"
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.custom_minimum_size = Vector2(90.0, 120.0)
	_prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prev_btn.add_theme_font_size_override("font_size", 42)
	_prev_btn.pressed.connect(func() -> void: _turn_page(-1))
	mid.add_child(_prev_btn)

	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.055, 0.045, 0.96), Color("#d99b26"), 4))
	mid.add_child(card)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	var hdr_row: HBoxContainer = HBoxContainer.new()
	cv.add_child(hdr_row)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.modulate = Color("#f5c256")
	hdr_row.add_child(_title_lbl)

	_page_counter_lbl = Label.new()
	_page_counter_lbl.add_theme_font_size_override("font_size", 20)
	_page_counter_lbl.modulate = Color("#c8b89a")
	hdr_row.add_child(_page_counter_lbl)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_child(sc)

	var body_v: VBoxContainer = VBoxContainer.new()
	body_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_v.add_theme_constant_override("separation", 14)
	sc.add_child(body_v)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_size_override("font_size", 22) # >= 22 px mobile readability
	_body_lbl.modulate = Color("#f2ece0")
	body_v.add_child(_body_lbl)

	_note_lbl = Label.new()
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_lbl.add_theme_font_size_override("font_size", 20)
	_note_lbl.modulate = Color("#e0985c")
	body_v.add_child(_note_lbl)

	_next_btn = Button.new()
	_next_btn.text = ">"
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.custom_minimum_size = Vector2(90.0, 120.0)
	_next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_btn.add_theme_font_size_override("font_size", 42)
	_next_btn.pressed.connect(func() -> void: _turn_page(1))
	mid.add_child(_next_btn)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_swipe_start[st.index] = st.position
		elif _swipe_start.has(st.index):
			var p0: Vector2 = _swipe_start[st.index] as Vector2
			_swipe_start.erase(st.index)
			var dx: float = st.position.x - p0.x
			if absf(dx) >= 64.0 and absf(dx) > absf(st.position.y - p0.y):
				_turn_page(-1 if dx > 0.0 else 1)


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
	return (_title_lbl.text if _title_lbl != null else "") + "\n" + (_body_lbl.text if _body_lbl != null else "") + "\n" + (_note_lbl.text if _note_lbl != null else "")


func _render_page() -> void:
	if _sec_lore_btn != null:
		_sec_lore_btn.text = LocalizationManager.t("book_sec_lore")
		_sec_lore_btn.add_theme_stylebox_override("normal", _sb(Color(0.24, 0.16, 0.05, 0.96) if _section == 0 else Color(0.06, 0.08, 0.11, 0.92), Color("#f5c256") if _section == 0 else Color("#3c4b5f"), 4 if _section == 0 else 1))
	if _sec_guide_btn != null:
		_sec_guide_btn.text = LocalizationManager.t("book_sec_guide")
		_sec_guide_btn.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.22, 0.26, 0.96) if _section == 1 else Color(0.06, 0.08, 0.11, 0.92), Color("#4ae8ff") if _section == 1 else Color("#3c4b5f"), 4 if _section == 1 else 1))
	if _close_btn != null:
		_close_btn.text = LocalizationManager.t("btn_close")
	var cnt: int = ManualBookData.get_page_count() if _section == 0 else ManualBookData.get_guide_page_count()
	_page_idx = clampi(_page_idx, 0, maxi(0, cnt - 1))
	var p: Dictionary = ManualBookData.get_page(_page_idx) if _section == 0 else ManualBookData.get_guide_page(_page_idx)
	_title_lbl.text = PlatformRouter.sanitize_mobile_text(LocalizationManager.t(str(p["title_key"])))
	_page_counter_lbl.text = "%d / %d" % [_page_idx + 1, cnt]
	var l_hdr: String = LocalizationManager.t(str(p["left_heading_key"]))
	var l_body: String = LocalizationManager.t(str(p["left_body_key"]))
	var r_hdr: String = LocalizationManager.t(str(p["right_heading_key"]))
	var r_body: String = LocalizationManager.t(str(p["right_body_key"]))
	var combined: String = "%s\n%s\n\n%s\n%s" % [l_hdr, l_body, r_hdr, r_body]
	_body_lbl.text = ManualBookData.format_platform_text(combined, PlatformRouter)
	var n_auth: String = LocalizationManager.t(str(p["margin_note_author_key"]))
	var n_body: String = LocalizationManager.t(str(p["margin_note_key"]))
	_note_lbl.text = ManualBookData.format_platform_text("%s: %s" % [n_auth, n_body], PlatformRouter)
	_prev_btn.disabled = (_page_idx <= 0)
	_next_btn.disabled = (_page_idx >= cnt - 1)
