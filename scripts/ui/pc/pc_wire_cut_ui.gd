class_name PCWireCutUI
extends Control

const WIRE_TABLE: Dictionary = {
	"ALPHA": ["blue", "red"],
	"BETA": ["green", "yellow"],
	"GAMMA": ["white", "blue"],
	"DELTA": ["yellow", "red"],
}

const WIRE_COLORS: Dictionary = {
	"red": Color("#e03c31"),
	"blue": Color("#2e86de"),
	"green": Color("#26c26e"),
	"yellow": Color("#f5c23b"),
	"white": Color("#e6edf5"),
}

const WIRE_LIST: Array[String] = ["red", "blue", "green", "yellow", "white"]

var _title_lbl: Label
var _series_lbl: Label
var _status_lbl: Label
var _close_btn: Button
var _wire_btns: Dictionary = {}
var _active_socket: BeaconSocket = null
var _active_player: Node = null
var _series: String = "ALPHA"
var _cut_step: int = 0
var _sfx_handle: int = -1


func get_cut_feedback_duration() -> float:
	return AudioManager.get_sfx_duration("wire_snip_cut", 0.45)


func get_zap_feedback_duration() -> float:
	return AudioManager.get_sfx_duration("wire_short_zap", 0.9)


func _ready() -> void:
	add_to_group("beacon_wire_cut_ui")
	visible = false
	_build_ui()
	LocalizationManager.language_changed.connect(func(_l: String) -> void: refresh_texts())
	refresh_texts()


func _sb(bg: Color, br: Color, lw: int = 2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(2)
	s.border_width_left = lw
	s.set_corner_radius_all(2)
	s.set_content_margin_all(10)
	return s


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.025, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(440.0, 0.0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.036, 0.048, 0.068, 0.96), Color("#f5c23b"), 3))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.modulate = Color("#f5c23b")
	vb.add_child(_title_lbl)

	_series_lbl = Label.new()
	vb.add_child(_series_lbl)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_lbl)

	for i: int in range(WIRE_LIST.size()):
		var cid: String = WIRE_LIST[i]
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(380.0, 48.0)
		var col: Color = WIRE_COLORS[cid] as Color
		b.add_theme_stylebox_override("normal", _sb(col.darkened(0.45), col, 4))
		b.pressed.connect(cut_wire.bind(cid))
		vb.add_child(b)
		_wire_btns[cid] = b

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0.0, 42.0)
	_close_btn.pressed.connect(close_minigame)
	vb.add_child(_close_btn)


func refresh_texts() -> void:
	if _title_lbl != null: _title_lbl.text = LocalizationManager.t("wire_cut_title")
	if _series_lbl != null: _series_lbl.text = LocalizationManager.t("wire_cut_series", [_series])
	if _close_btn != null: _close_btn.text = LocalizationManager.t("fuse_close")
	for i: int in range(WIRE_LIST.size()):
		var cid: String = WIRE_LIST[i]
		if _wire_btns.has(cid):
			(_wire_btns[cid] as Button).text = "[%d] %s" % [i + 1, LocalizationManager.t("wire_color_" + cid)]


func open_for_socket(socket: BeaconSocket, player: Node, series_name: String = "ALPHA") -> void:
	if socket == null or socket.is_done:
		return
	_active_socket = socket
	_active_player = player
	_series = series_name if WIRE_TABLE.has(series_name) else "ALPHA"
	_cut_step = 0
	for cid: String in _wire_btns.keys():
		(_wire_btns[cid] as Button).disabled = false
	refresh_texts()
	_status_lbl.text = LocalizationManager.t("wire_cut_hint")
	_status_lbl.modulate = Color("#c8d8e8")
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_minigame() -> void:
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.06)
		_sfx_handle = -1
	visible = false
	_active_socket = null
	_active_player = null
	_cut_step = 0
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func cut_wire(color_id: String) -> bool:
	if not visible:
		return false
	var req: Array = WIRE_TABLE.get(_series, ["blue", "red"]) as Array
	if _cut_step < req.size() and str(req[_cut_step]) == color_id:
		if _sfx_handle != -1:
			AudioManager.stop_managed_sfx(_sfx_handle, 0.0)
		_sfx_handle = AudioManager.play_managed_sfx("wire_snip_cut", Vector3.ZERO, true, false, -2.0)
		if _wire_btns.has(color_id):
			(_wire_btns[color_id] as Button).disabled = true
		_cut_step += 1
		if _cut_step >= req.size():
			var sock: BeaconSocket = _active_socket
			var pl: Node = _active_player
			visible = false
			_active_socket = null
			_active_player = null
			_cut_step = 0
			if GameManager.current_state == GameManager.GameState.MINIGAME:
				GameManager.set_state(GameManager.GameState.PLAYING)
			if sock != null:
				sock.complete_mount_after_wires(pl)
			return true
		_status_lbl.text = LocalizationManager.t("wire_cut_step_ok", [_cut_step])
		_status_lbl.modulate = Color("#5fd987")
		return true
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.0)
	_sfx_handle = AudioManager.play_managed_sfx("wire_short_zap", Vector3.ZERO, true, false, 0.0)
	_status_lbl.text = LocalizationManager.t("wire_cut_wrong")
	_status_lbl.modulate = Color("#ff594d")
	_cut_step = 0
	for cid: String in _wire_btns.keys():
		(_wire_btns[cid] as Button).disabled = false
	var ent: Node = get_tree().get_first_node_in_group("entity") if get_tree() != null else null
	if ent != null and ent.has_method("trigger_mistake_punishment"):
		ent.call("trigger_mistake_punishment", _active_player, "beacon_wire")
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_minigame()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode >= KEY_1 and ke.keycode <= KEY_5:
			cut_wire(WIRE_LIST[ke.keycode - KEY_1])
			get_viewport().set_input_as_handled()
