class_name BeaconWireCutUI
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

@onready var panel: PanelContainer = $Center/CenterPanel
@onready var title_label: Label = $Center/CenterPanel/Margin/VBox/TitleLabel
@onready var series_label: Label = $Center/CenterPanel/Margin/VBox/SeriesLabel
@onready var status_label: Label = $Center/CenterPanel/Margin/VBox/StatusLabel
@onready var wires_box: VBoxContainer = $Center/CenterPanel/Margin/VBox/WiresBox
@onready var close_btn: Button = $Center/CenterPanel/Margin/VBox/CloseButton

var _active_socket: BeaconSocket = null
var _active_player: Node = null
var _series: String = "ALPHA"
var _cut_step: int = 0
var _cut_buttons: Dictionary = {}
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
	add_to_group("beacon_wire_cut_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	_build_wire_buttons()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	close_btn.pressed.connect(close_minigame)
	refresh_texts()


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.038, 0.048, 0.068, 0.94)
	sb.border_color = Color("#f5c23b")
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)


func _build_wire_buttons() -> void:
	for ch: Node in wires_box.get_children():
		ch.queue_free()
	_cut_buttons.clear()
	for cid: String in ["red", "blue", "green", "yellow", "white"]:
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(360.0, 68.0)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", 18)
		var col: Color = WIRE_COLORS[cid] as Color
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = col.darkened(0.45)
		sb.border_color = col
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		b.pressed.connect(cut_wire.bind(cid))
		wires_box.add_child(b)
		_cut_buttons[cid] = b


func refresh_texts() -> void:
	if title_label != null:
		title_label.text = LocalizationManager.t("wire_cut_title")
	if series_label != null:
		series_label.text = LocalizationManager.t("wire_cut_series", [_series])
	if close_btn != null:
		close_btn.text = LocalizationManager.t("fuse_close")
	for cid: String in _cut_buttons.keys():
		var b: Button = _cut_buttons[cid] as Button
		b.text = LocalizationManager.t("wire_color_" + cid)


func open_for_socket(socket: BeaconSocket, player: Node, series_name: String = "ALPHA") -> void:
	if socket == null or socket.is_done:
		return
	_active_socket = socket
	_active_player = player
	_series = series_name if WIRE_TABLE.has(series_name) else "ALPHA"
	_cut_step = 0
	for cid: String in _cut_buttons.keys():
		(_cut_buttons[cid] as Button).disabled = false
	refresh_texts()
	status_label.text = LocalizationManager.t("wire_cut_hint")
	status_label.modulate = Color("#c8d8e8")
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_minigame() -> void:
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.06)
		_sfx_handle = -1
	_feedback_timer = 0.0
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
			AudioManager.stop_managed_sfx(_sfx_handle, 0.04)
		_sfx_handle = AudioManager.play_managed_sfx("wire_snip_cut", Vector3.ZERO, true, false, -2.0)
		_feedback_timer = get_cut_feedback_duration()
		if _cut_buttons.has(color_id):
			(_cut_buttons[color_id] as Button).disabled = true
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
		status_label.text = LocalizationManager.t("wire_cut_step_ok", [_cut_step])
		status_label.modulate = Color("#5fd987")
		return true
	if _sfx_handle != -1:
		AudioManager.stop_managed_sfx(_sfx_handle, 0.04)
	_sfx_handle = AudioManager.play_managed_sfx("wire_short_zap", Vector3.ZERO, true, false, 0.0)
	_feedback_timer = get_zap_feedback_duration()
	status_label.text = LocalizationManager.t("wire_cut_wrong")
	status_label.modulate = Color("#ff594d")
	_cut_step = 0
	for cid: String in _cut_buttons.keys():
		(_cut_buttons[cid] as Button).disabled = false
	var ent: Node = get_tree().get_first_node_in_group("entity") if get_tree() != null else null
	if ent != null and ent.has_method("trigger_mistake_punishment"):
		ent.call("trigger_mistake_punishment", _active_player, "beacon_wire")
	return false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_minigame()
