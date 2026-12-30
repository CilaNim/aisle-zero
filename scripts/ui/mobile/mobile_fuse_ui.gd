class_name MobileFuseUI
extends Control

const WIRE_COLORS: Array[String] = ["red", "blue", "yellow", "green"]
const COLOR_VALUES: Dictionary = {
	"red": Color("#e03c31"),
	"blue": Color("#2e86de"),
	"yellow": Color("#f5c23b"),
	"green": Color("#26c26e"),
}

var _title_lbl: Label
var _status_lbl: Label
var _close_btn: Button
var _board: Control
var _left_btns: Array[Button] = []
var _right_btns: Array[Button] = []
var _active_fuse_box: FuseBox = null
var _left_order: Array[String] = []
var _right_order: Array[String] = []
var _matched: Dictionary = {}
var _selected_left: int = -1
var _sfx_handle: int = -1


func _ready() -> void:
	add_to_group("fuse_minigame_ui")
	visible = false
	_build_ui()
	LocalizationManager.language_changed.connect(func(_l: String) -> void: refresh_texts())
	refresh_texts()


func _style(bg: Color, br: Color, lw: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = br
	sb.set_border_width_all(3)
	sb.border_width_left = lw
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	return sb


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.025, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var safe: SafeAreaMargin = SafeAreaMargin.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	var center: CenterContainer = CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(760.0, 0.0)
	panel.add_theme_stylebox_override("panel", _style(Color(0.036, 0.048, 0.068, 0.96), Color("#d99b26"), 4))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.modulate = Color("#f5c256")
	vb.add_child(_title_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 18)
	vb.add_child(_status_lbl)

	_board = Control.new()
	_board.custom_minimum_size = Vector2(700.0, 420.0)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_on_draw_board)
	vb.add_child(_board)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 180)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(hb)

	var lcol: VBoxContainer = VBoxContainer.new()
	lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lcol.add_theme_constant_override("separation", 12)
	hb.add_child(lcol)
	var rcol: VBoxContainer = VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 12)
	hb.add_child(rcol)

	for i: int in range(4):
		var lb: Button = Button.new()
		lb.custom_minimum_size = Vector2(220.0, 96.0) # >= 96 px
		lb.focus_mode = Control.FOCUS_NONE
		lb.add_theme_font_size_override("font_size", 22)
		lb.pressed.connect(_on_left.bind(i))
		lcol.add_child(lb)
		_left_btns.append(lb)

		var rb: Button = Button.new()
		rb.custom_minimum_size = Vector2(220.0, 96.0) # >= 96 px
		rb.focus_mode = Control.FOCUS_NONE
		rb.add_theme_font_size_override("font_size", 22)
		rb.pressed.connect(_on_right.bind(i))
		rcol.add_child(rb)
		_right_btns.append(rb)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0.0, 72.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.add_theme_font_size_override("font_size", 20)
	_close_btn.pressed.connect(close_minigame)
	vb.add_child(_close_btn)


func _style_wire(btn: Button, cid: String, sel: bool) -> void:
	var c: Color = COLOR_VALUES.get(cid, Color.WHITE) as Color
	btn.add_theme_stylebox_override("normal", _style(c.darkened(0.20 if sel else 0.52), Color.WHITE if sel else c, 6 if sel else 3))
	btn.text = LocalizationManager.t("wire_color_" + cid)


func refresh_texts() -> void:
	if _title_lbl != null:
		_title_lbl.text = LocalizationManager.t("fuse_title")
	if _close_btn != null:
		_close_btn.text = LocalizationManager.t("fuse_close")
	for i: int in range(mini(_left_btns.size(), _left_order.size())):
		_style_wire(_left_btns[i], _left_order[i], i == _selected_left)
	for j: int in range(mini(_right_btns.size(), _right_order.size())):
		_style_wire(_right_btns[j], _right_order[j], false)


func open_for_fuse_box(fuse_box: FuseBox) -> void:
	if fuse_box == null or fuse_box.is_fixed:
		return
	_active_fuse_box = fuse_box
	_matched.clear()
	_selected_left = -1
	_left_order = WIRE_COLORS.duplicate()
	_right_order = WIRE_COLORS.duplicate()
	_left_order.shuffle()
	_right_order.shuffle()
	for i: int in range(4):
		_left_btns[i].disabled = false
		_right_btns[i].disabled = false
	refresh_texts()
	_status_lbl.text = LocalizationManager.t("fuse_match_progress", [0, 4])
	_status_lbl.modulate = Color("#d2d6dc")
	_board.queue_redraw()
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_minigame() -> void:
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.06)
		_sfx_handle = -1
	visible = false
	_active_fuse_box = null
	_selected_left = -1
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func _on_left(idx: int) -> void:
	if _matched.has(idx):
		return
	_selected_left = idx
	refresh_texts()
	_board.queue_redraw()


func _on_right(idx: int) -> void:
	if _selected_left < 0:
		return
	connect_pair(_selected_left, idx)
	_selected_left = -1
	refresh_texts()


func get_left_order() -> Array[String]:
	return _left_order


func get_right_order() -> Array[String]:
	return _right_order


func connect_pair(left_idx: int, right_idx: int) -> bool:
	if left_idx < 0 or left_idx >= _left_order.size() or right_idx < 0 or right_idx >= _right_order.size():
		return false
	if _matched.has(left_idx) or _matched.values().has(right_idx):
		return false
	if _left_order[left_idx] == _right_order[right_idx]:
		_matched[left_idx] = right_idx
		_left_btns[left_idx].disabled = true
		_right_btns[right_idx].disabled = true
		_sfx_handle = AudioManager.play_managed_sfx("wire_snip_cut", Vector3.ZERO, true, false, -2.0)
		if _active_fuse_box != null:
			_active_fuse_box.on_switch_flipped()
		_status_lbl.text = LocalizationManager.t("fuse_match_progress", [_matched.size(), 4])
		_status_lbl.modulate = Color("#5fd987")
		_board.queue_redraw()
		if _matched.size() >= 4:
			var solved: FuseBox = _active_fuse_box
			visible = false
			_active_fuse_box = null
			_selected_left = -1
			if GameManager.current_state == GameManager.GameState.MINIGAME:
				GameManager.set_state(GameManager.GameState.PLAYING)
			if solved != null:
				solved.on_minigame_solved()
		return true
	_sfx_handle = AudioManager.play_managed_sfx("wire_short_zap", Vector3.ZERO, true, false, 0.0)
	if _active_fuse_box != null:
		_active_fuse_box.on_wrong_switch()
	_status_lbl.text = LocalizationManager.t("fuse_err")
	_status_lbl.modulate = Color("#ff594d")
	var player: Node = get_tree().get_first_node_in_group("player") if get_tree() != null else null
	var ent: Node = get_tree().get_first_node_in_group("entity") if get_tree() != null else null
	if ent != null and ent.has_method("trigger_mistake_punishment"):
		ent.call("trigger_mistake_punishment", player, "fuse_wire")
	return false


func _on_draw_board() -> void:
	for li: int in _matched.keys():
		var ri: int = int(_matched[li])
		var lb: Button = _left_btns[li]
		var rb: Button = _right_btns[ri]
		var p1: Vector2 = lb.global_position - _board.global_position + Vector2(lb.size.x, lb.size.y * 0.5)
		var p2: Vector2 = rb.global_position - _board.global_position + Vector2(0.0, rb.size.y * 0.5)
		_board.draw_line(p1, p2, COLOR_VALUES.get(_left_order[li], Color.WHITE) as Color, 12.0, true)
