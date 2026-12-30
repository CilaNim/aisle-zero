class_name ManualBookUI
extends Control

@onready var book_panel: PanelContainer = $OuterMargin/Center/BookPanel
@onready var stamp_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/HeaderRow/StampLabel
@onready var pause_badge_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/HeaderRow/PauseBadgeLabel
@onready var tab_grid: GridContainer = $OuterMargin/Center/BookPanel/Margin/VBox/TabGrid
@onready var page_title_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/PageTitleLabel
@onready var left_hdr_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/LeftPage/Margin/Scroll/VBox/LeftHeading
@onready var left_body_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/LeftPage/Margin/Scroll/VBox/LeftBody
@onready var right_hdr_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/RightPage/Margin/Scroll/VBox/RightHeading
@onready var right_body_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/RightPage/Margin/Scroll/VBox/RightBody
@onready var left_scroll: ScrollContainer = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/LeftPage/Margin/Scroll
@onready var right_scroll: ScrollContainer = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/RightPage/Margin/Scroll
@onready var note_panel: PanelContainer = $OuterMargin/Center/BookPanel/Margin/VBox/MarginNotePanel
@onready var note_author_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/MarginNotePanel/Margin/VBox/NoteAuthor
@onready var note_body_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/MarginNotePanel/Margin/VBox/NoteBody
@onready var prev_btn: Button = $OuterMargin/Center/BookPanel/Margin/VBox/FooterRow/PrevButton
@onready var page_counter_label: Label = $OuterMargin/Center/BookPanel/Margin/VBox/FooterRow/PageCounterLabel
@onready var next_btn: Button = $OuterMargin/Center/BookPanel/Margin/VBox/FooterRow/NextButton
@onready var close_btn: Button = $OuterMargin/Center/BookPanel/Margin/VBox/FooterRow/CloseButton

var _is_open: bool = false
var _current_page: int = 0
var _tab_buttons: Array[Button] = []
var _swipe_touch_idx: int = -1
var _swipe_start_pos: Vector2 = Vector2.ZERO
var _tab_active_sb: StyleBoxFlat = null
var _tab_inactive_sb: StyleBoxFlat = null
var _tab_hover_sb: StyleBoxFlat = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("manual_book_ui")
	visible = false
	_apply_styles()
	_build_tabs()
	GameManager.apply_mobile_touch_sizing(self)
	prev_btn.pressed.connect(func() -> void: set_page(_current_page - 1, true))
	next_btn.pressed.connect(func() -> void: set_page(_current_page + 1, true))
	close_btn.pressed.connect(close_manual)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	resized.connect(_fit_panel_to_viewport)
	_fit_panel_to_viewport()
	refresh_texts()


func _fit_panel_to_viewport() -> void:
	if book_panel == null:
		return
	var sz: Vector2 = get_viewport_rect().size
	if sz.x < 100.0 or sz.y < 100.0:
		return
	book_panel.custom_minimum_size = Vector2(minf(1320.0, maxf(600.0, sz.x - 64.0)), minf(760.0, maxf(420.0, sz.y - 48.0)))


func _make_box_style(bg: Color, border: Color, left_w: int = 1, pad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_left = left_w
	sb.set_content_margin_all(pad)
	sb.set_corner_radius_all(2)
	return sb


func _apply_styles() -> void:
	var frame_sb: StyleBoxFlat = _make_box_style(Color(0.055, 0.066, 0.082, 0.98), Color("#5a4d36"), 4, 2)
	book_panel.add_theme_stylebox_override("panel", frame_sb)

	var page_sb: StyleBoxFlat = _make_box_style(Color(0.086, 0.092, 0.102, 0.98), Color("#2d333d"), 1, 0)
	var left_page: PanelContainer = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/LeftPage as PanelContainer
	var right_page: PanelContainer = $OuterMargin/Center/BookPanel/Margin/VBox/SpreadRow/RightPage as PanelContainer
	left_page.add_theme_stylebox_override("panel", page_sb)
	right_page.add_theme_stylebox_override("panel", page_sb)

	var note_sb: StyleBoxFlat = _make_box_style(Color(0.11, 0.082, 0.075, 0.96), Color("#c9362b"), 4, 2)
	note_panel.add_theme_stylebox_override("panel", note_sb)

	var bn: StyleBoxFlat = _make_box_style(Color(0.09, 0.11, 0.14, 0.96), Color("#4a525e"), 1, 10)
	var bh: StyleBoxFlat = _make_box_style(Color(0.18, 0.14, 0.07, 0.98), Color("#d99b26"), 1, 10)
	var bd: StyleBoxFlat = _make_box_style(Color(0.05, 0.06, 0.07, 0.7), Color("#2a3038"), 1, 10)
	for b: Button in [prev_btn, next_btn, close_btn]:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 56.0)
		b.add_theme_stylebox_override("normal", bn)
		b.add_theme_stylebox_override("hover", bh)
		b.add_theme_stylebox_override("disabled", bd)
	_tab_active_sb = _make_box_style(Color(0.22, 0.16, 0.06, 0.98), Color("#d99b26"), 1, 8)
	_tab_inactive_sb = _make_box_style(Color(0.07, 0.085, 0.11, 0.92), Color("#3c4450"), 1, 8)
	_tab_hover_sb = _make_box_style(Color(0.16, 0.13, 0.07, 0.96), Color("#d99b26"), 1, 8)


func _build_tabs() -> void:
	for c: Node in tab_grid.get_children():
		c.queue_free()
	_tab_buttons.clear()
	var count: int = ManualBookData.get_page_count()
	for i: int in range(count):
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(set_page.bind(i, true))
		tab_grid.add_child(btn)
		_tab_buttons.append(btn)


func _sync_tab_styles() -> void:
	var pages: Array[Dictionary] = ManualBookData.get_pages()
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var p: Dictionary = pages[i]
		btn.text = LocalizationManager.t(str(p["tab_key"]))
		var active: bool = (i == _current_page)
		if active:
			btn.add_theme_stylebox_override("normal", _tab_active_sb)
			btn.add_theme_color_override("font_color", Color("#f7cc68"))
		else:
			btn.add_theme_stylebox_override("normal", _tab_inactive_sb)
			btn.add_theme_color_override("font_color", Color("#b8c2cf"))
		btn.add_theme_stylebox_override("hover", _tab_hover_sb)


func open_manual(start_page: int = 0) -> void:
	_current_page = clampi(start_page, 0, ManualBookData.get_page_count() - 1)
	_is_open = true
	visible = true
	# Set MINIGAME state first, then pause ONLY in Solo so online teammates keep playing
	GameManager.set_state(GameManager.GameState.MINIGAME)
	get_tree().paused = not NetworkManager.is_online()
	GameManager.set_cursor_captured_safe(false)
	AudioManager.play_sfx_2d("book_open", -4.0, 1.0)
	refresh_texts()


func close_manual() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	AudioManager.play_sfx_2d("book_open", -5.0, 0.92)
	if not NetworkManager.is_online():
		get_tree().paused = false
	GameManager.set_state(GameManager.GameState.PLAYING)


func set_page(idx: int, play_sfx: bool = true) -> void:
	var count: int = ManualBookData.get_page_count()
	var target: int = clampi(idx, 0, count - 1)
	if play_sfx and target != _current_page:
		AudioManager.play_sfx_2d("page_flip", -4.0, randf_range(0.96, 1.05))
	_current_page = target
	_render_page()


func refresh_texts() -> void:
	stamp_label.text = LocalizationManager.t("manual_stamp")
	var online: bool = NetworkManager != null and NetworkManager.is_online()
	pause_badge_label.text = LocalizationManager.t("manual_live_coop_badge" if online else "manual_pause_badge")
	pause_badge_label.add_theme_color_override("font_color", Color("#f29d4b") if online else Color("#73e08f"))
	prev_btn.text = LocalizationManager.t("manual_prev_btn")
	next_btn.text = LocalizationManager.t("manual_next_btn")
	close_btn.text = LocalizationManager.t("manual_close_btn")
	_render_page()


func _render_page() -> void:
	var count: int = ManualBookData.get_page_count()
	var p: Dictionary = ManualBookData.get_page(_current_page)
	_sync_tab_styles()
	page_title_label.text = LocalizationManager.t(str(p["title_key"]))
	left_hdr_label.text = LocalizationManager.t(str(p["left_heading_key"]))
	left_body_label.text = LocalizationManager.t(str(p["left_body_key"]))
	right_hdr_label.text = LocalizationManager.t(str(p["right_heading_key"]))
	right_body_label.text = LocalizationManager.t(str(p["right_body_key"]))
	note_author_label.text = LocalizationManager.t(str(p["margin_note_author_key"]))
	note_body_label.text = LocalizationManager.t(str(p["margin_note_key"]))
	page_counter_label.text = LocalizationManager.t("manual_page_fmt", [_current_page + 1, count])
	prev_btn.disabled = (_current_page <= 0)
	next_btn.disabled = (_current_page >= count - 1)
	if left_scroll != null:
		left_scroll.scroll_vertical = 0
	if right_scroll != null:
		right_scroll.scroll_vertical = 0


func is_open() -> bool:
	return _is_open


func get_current_page() -> int:
	return _current_page


func _input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and _swipe_touch_idx == -1:
			_swipe_touch_idx = st.index
			_swipe_start_pos = st.position
		elif not st.pressed and st.index == _swipe_touch_idx:
			var delta_v: Vector2 = st.position - _swipe_start_pos
			_swipe_touch_idx = -1
			if absf(delta_v.x) > 70.0 and absf(delta_v.x) > absf(delta_v.y) * 1.4:
				set_page(_current_page - 1 if delta_v.x > 0.0 else _current_page + 1, true)
		return
	if event.is_echo():
		return
	if (
		event.is_action_pressed("pause_game")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("toggle_clipboard")
	):
		get_viewport().set_input_as_handled()
		close_manual()
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		set_page(_current_page - 1, true)
		return
	if event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		set_page(_current_page + 1, true)
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).keycode
		if kc >= KEY_1 and kc <= KEY_8:
			get_viewport().set_input_as_handled()
			set_page(int(kc - KEY_1), true)
