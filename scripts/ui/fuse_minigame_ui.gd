class_name FuseMinigameUI
extends Control

@onready var panel: PanelContainer = $Center/CenterPanel
@onready var title_label: Label = $Center/CenterPanel/Margin/VBox/TitleLabel
@onready var code_label: Label = $Center/CenterPanel/Margin/VBox/CodeLabel
@onready var status_label: Label = $Center/CenterPanel/Margin/VBox/StatusLabel
@onready var btn_1: Button = $Center/CenterPanel/Margin/VBox/SwitchRow/Btn1
@onready var btn_2: Button = $Center/CenterPanel/Margin/VBox/SwitchRow/Btn2
@onready var btn_3: Button = $Center/CenterPanel/Margin/VBox/SwitchRow/Btn3
@onready var btn_4: Button = $Center/CenterPanel/Margin/VBox/SwitchRow/Btn4
@onready var close_btn: Button = $Center/CenterPanel/Margin/VBox/CloseButton

var _active_fuse_box: FuseBox = null
var _entered_step: int = 0
var _last_status_key: String = "fuse_enter"


func _ready() -> void:
	add_to_group("fuse_minigame_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_apply_styles()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	refresh_texts()
	btn_1.pressed.connect(_on_switch_pressed.bind(1))
	btn_2.pressed.connect(_on_switch_pressed.bind(2))
	btn_3.pressed.connect(_on_switch_pressed.bind(3))
	btn_4.pressed.connect(_on_switch_pressed.bind(4))
	close_btn.pressed.connect(close_minigame)


func refresh_texts() -> void:
	if title_label != null:
		title_label.text = LocalizationManager.t("fuse_title")
	close_btn.text = LocalizationManager.t("fuse_close")
	if _active_fuse_box != null:
		var seq: Array[int] = _active_fuse_box.sequence
		code_label.text = LocalizationManager.t("fuse_code", [seq[0], seq[1], seq[2], seq[3]])
		if _last_status_key == "fuse_ok":
			status_label.text = LocalizationManager.t("fuse_ok", [_entered_step])
		else:
			status_label.text = LocalizationManager.t(_last_status_key)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_minigame()


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.043, 0.055, 0.075, 0.92)
	sb.border_color = Color("#d99b26")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	for b: Button in [btn_1, btn_2, btn_3, btn_4, close_btn]:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 64.0)
		var n: StyleBoxFlat = StyleBoxFlat.new()
		n.bg_color = Color(0.10, 0.12, 0.16, 0.96)
		n.border_color = Color("#4a525e")
		n.set_border_width_all(1)
		n.set_content_margin_all(10)
		b.add_theme_stylebox_override("normal", n)
		var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
		h.border_color = Color("#d99b26")
		b.add_theme_stylebox_override("hover", h)


func open_for_fuse_box(fuse_box: FuseBox) -> void:
	if fuse_box == null or fuse_box.is_fixed:
		return
	_active_fuse_box = fuse_box
	_entered_step = 0
	var seq: Array[int] = fuse_box.sequence
	_last_status_key = "fuse_enter"
	code_label.text = LocalizationManager.t("fuse_code", [seq[0], seq[1], seq[2], seq[3]])
	status_label.text = LocalizationManager.t("fuse_enter")
	status_label.modulate = Color("#d2d6dc")
	visible = true
	# World must NOT pause during fuse minigame!
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_minigame() -> void:
	visible = false
	_active_fuse_box = null
	_entered_step = 0
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func _on_switch_pressed(num: int) -> void:
	if _active_fuse_box == null or _active_fuse_box.is_fixed:
		close_minigame()
		return
	var seq: Array[int] = _active_fuse_box.sequence
	if _entered_step < seq.size() and seq[_entered_step] == num:
		_entered_step += 1
		_active_fuse_box.on_switch_flipped()
		_last_status_key = "fuse_ok"
		status_label.text = LocalizationManager.t("fuse_ok", [_entered_step])
		status_label.modulate = Color("#5fd987")
		if _entered_step >= seq.size():
			var solved_box: FuseBox = _active_fuse_box
			close_minigame()
			solved_box.on_minigame_solved()
	else:
		_entered_step = 0
		_active_fuse_box.on_wrong_switch()
		_last_status_key = "fuse_err"
		status_label.text = LocalizationManager.t("fuse_err")
		status_label.modulate = Color("#d92626")
