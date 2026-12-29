class_name FuseMinigameUI
extends Control

const WIRE_COLORS: Array[String] = ["red", "blue", "yellow", "green"]
const COLOR_VALUES: Dictionary = {
	"red": Color("#e03c31"),
	"blue": Color("#2e86de"),
	"yellow": Color("#f5c23b"),
	"green": Color("#26c26e"),
}

@onready var panel: PanelContainer = $Center/CenterPanel
@onready var title_label: Label = $Center/CenterPanel/Margin/VBox/TitleLabel
@onready var code_label: Label = $Center/CenterPanel/Margin/VBox/CodeLabel
@onready var status_label: Label = $Center/CenterPanel/Margin/VBox/StatusLabel
@onready var close_btn: Button = $Center/CenterPanel/Margin/VBox/CloseButton

var _active_fuse_box: FuseBox = null
var _left_order: Array[String] = []
var _right_order: Array[String] = []
var _matched: Dictionary = {}  # left_idx -> right_idx
var _selected_left: int = -1
var _left_btns: Array[Button] = []
var _right_btns: Array[Button] = []
var _board_area: Control = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sfx_handle: int = -1
var _feedback_timer: float = 0.0


func get_cut_feedback_duration() -> float:
	return AudioManager.get_sfx_duration("wire_snip_cut", 0.45)


func get_zap_feedback_duration() -> float:
	return AudioManager.get_sfx_duration("wire_short_zap", 0.9)


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(0.0, _feedback_timer - delta)


func _ready() -> void:
	add_to_group("fuse_minigame_ui")
	visible = false
	_rng.randomize()
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	_build_wire_board()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	close_btn.pressed.connect(close_minigame)
	refresh_texts()


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.043, 0.055, 0.075, 0.94)
	sb.border_color = Color("#d99b26")
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)


func _build_wire_board() -> void:
	var vbox: VBoxContainer = title_label.get_parent() as VBoxContainer
	if vbox == null:
		return
	var old_row: Node = vbox.get_node_or_null("SwitchRow")
	if old_row != null:
		old_row.visible = false
	_board_area = Control.new()
	_board_area.name = "WireMatchBoard"
	_board_area.custom_minimum_size = Vector2(520.0, 320.0)
	_board_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_area.draw.connect(_on_board_draw)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 120)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_area.add_child(hbox)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(left_col)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_col)

	_left_btns.clear()
	_right_btns.clear()
	for i: int in range(4):
		var lb: Button = Button.new()
		lb.custom_minimum_size = Vector2(180.0, 68.0)
		lb.mouse_filter = Control.MOUSE_FILTER_PASS
		lb.pressed.connect(_on_left_pressed.bind(i))
		left_col.add_child(lb)
		_left_btns.append(lb)

		var rb: Button = Button.new()
		rb.custom_minimum_size = Vector2(180.0, 68.0)
		rb.mouse_filter = Control.MOUSE_FILTER_PASS
		rb.pressed.connect(_on_right_pressed.bind(i))
		right_col.add_child(rb)
		_right_btns.append(rb)

	vbox.add_child(_board_area)
	vbox.move_child(_board_area, close_btn.get_index())


func _style_wire_btn(btn: Button, color_id: String, selected: bool) -> void:
	var c: Color = COLOR_VALUES.get(color_id, Color.WHITE) as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = c.darkened(0.25 if selected else 0.55)
	sb.border_color = Color.WHITE if selected else c
	sb.set_border_width_all(3 if selected else 2)
	sb.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", sb)
	btn.text = LocalizationManager.t("wire_color_" + color_id)


func refresh_texts() -> void:
	if title_label != null:
		title_label.text = LocalizationManager.t("fuse_title")
	if code_label != null:
		code_label.text = LocalizationManager.t("fuse_match_hint")
	if close_btn != null:
		close_btn.text = LocalizationManager.t("fuse_close")
	for i: int in range(mini(_left_btns.size(), _left_order.size())):
		_style_wire_btn(_left_btns[i], _left_order[i], i == _selected_left)
	for j: int in range(mini(_right_btns.size(), _right_order.size())):
		_style_wire_btn(_right_btns[j], _right_order[j], false)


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
	status_label.text = LocalizationManager.t("fuse_match_progress", [0, 4])
	status_label.modulate = Color("#d2d6dc")
	if _board_area != null:
		_board_area.queue_redraw()
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_minigame() -> void:
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.06)
		_sfx_handle = -1
	_feedback_timer = 0.0
	visible = false
	_active_fuse_box = null
	_selected_left = -1
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func _on_left_pressed(idx: int) -> void:
	if _matched.has(idx):
		return
	_selected_left = idx
	refresh_texts()
	if _board_area != null:
		_board_area.queue_redraw()


func _on_right_pressed(idx: int) -> void:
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
		if _sfx_handle != -1:
			AudioManager.stop_managed_sfx(_sfx_handle, 0.04)
		_sfx_handle = AudioManager.play_managed_sfx("wire_snip_cut", Vector3.ZERO, true, false, -3.5)
		_feedback_timer = get_cut_feedback_duration()
		if _active_fuse_box != null:
			_active_fuse_box.on_switch_flipped()
		status_label.text = LocalizationManager.t("fuse_match_progress", [_matched.size(), 4])
		status_label.modulate = Color("#5fd987")
		if _board_area != null:
			_board_area.queue_redraw()
		if _matched.size() >= 4:
			var solved_box: FuseBox = _active_fuse_box
			visible = false
			_active_fuse_box = null
			_selected_left = -1
			if GameManager.current_state == GameManager.GameState.MINIGAME:
				GameManager.set_state(GameManager.GameState.PLAYING)
			if solved_box != null:
				solved_box.on_minigame_solved()
		return true
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.04)
	_sfx_handle = AudioManager.play_managed_sfx("wire_short_zap", Vector3.ZERO, true, false, 0.0)
	_feedback_timer = get_zap_feedback_duration()
	if _active_fuse_box != null:
		_active_fuse_box.on_wrong_switch()
	status_label.text = LocalizationManager.t("fuse_err")
	status_label.modulate = Color("#ff594d")
	var player: Node = get_tree().get_first_node_in_group("player") if get_tree() != null else null
	var ent: Node = get_tree().get_first_node_in_group("entity") if get_tree() != null else null
	if ent != null and ent.has_method("trigger_mistake_punishment"):
		ent.call("trigger_mistake_punishment", player, "fuse_wire")
	return false


func _on_board_draw() -> void:
	if _board_area == null:
		return
	for li: int in _matched.keys():
		var ri: int = int(_matched[li])
		var lb: Button = _left_btns[li]
		var rb: Button = _right_btns[ri]
		var p1: Vector2 = lb.global_position - _board_area.global_position + Vector2(lb.size.x, lb.size.y * 0.5)
		var p2: Vector2 = rb.global_position - _board_area.global_position + Vector2(0.0, rb.size.y * 0.5)
		var c: Color = COLOR_VALUES.get(_left_order[li], Color.WHITE) as Color
		_board_area.draw_line(p1, p2, c, 8.0, true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_minigame()
