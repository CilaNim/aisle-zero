class_name ScanMathMinigameUI
extends Control

signal math_solved(desk: Node, crate: Node)
signal cheat_detected(reason: String)

const TOTAL_LEVELS: int = 5

@onready var panel: PanelContainer = $Center/CenterPanel
@onready var title_label: Label = $Center/CenterPanel/Margin/VBox/TitleLabel
@onready var level_label: Label = $Center/CenterPanel/Margin/VBox/LevelLabel
@onready var expr_label: Label = $Center/CenterPanel/Margin/VBox/ExprLabel
@onready var input_label: Label = $Center/CenterPanel/Margin/VBox/InputLabel
@onready var status_label: Label = $Center/CenterPanel/Margin/VBox/StatusLabel
@onready var keypad_grid: GridContainer = $Center/CenterPanel/Margin/VBox/KeypadGrid
@onready var close_btn: Button = $Center/CenterPanel/Margin/VBox/CloseButton

var _active_desk: ScanningDesk = null
var _active_crate: CargoCrate = null
var _current_level: int = 1
var _expected_answer: int = 0
var _typed: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _calc_check_done: bool = false


func _ready() -> void:
	add_to_group("scan_math_minigame_ui")
	visible = false
	SafeAreaMargin.wrap_control(self, $Center)
	_rng.randomize()
	_build_keypad()
	_apply_styles()
	GameManager.apply_mobile_touch_sizing(self)
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	GameManager.state_changed.connect(_on_game_state_changed)
	close_btn.pressed.connect(close_minigame)
	refresh_texts()


func _on_game_state_changed(new_state: GameManager.GameState) -> void:
	if new_state == GameManager.GameState.JUMPSCARE or new_state == GameManager.GameState.GAME_OVER or new_state == GameManager.GameState.VICTORY or new_state == GameManager.GameState.MENU:
		force_close_on_death()


func _build_keypad() -> void:
	for ch: Node in keypad_grid.get_children():
		ch.queue_free()
	var keys: Array[String] = ["7", "8", "9", "4", "5", "6", "1", "2", "3", "-", "0", "DEL", "OK"]
	for k: String in keys:
		var b: Button = Button.new()
		b.text = k
		b.custom_minimum_size = Vector2(96.0, 64.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_on_key_pressed.bind(k))
		keypad_grid.add_child(b)


func _apply_styles() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.048, 0.068, 0.94)
	sb.border_color = Color("#4ae8ff")
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", sb)


func refresh_texts() -> void:
	if title_label != null:
		title_label.text = LocalizationManager.t("math_title")
	if close_btn != null:
		close_btn.text = LocalizationManager.t("fuse_close")
	if level_label != null:
		level_label.text = LocalizationManager.t("math_level", [_current_level, TOTAL_LEVELS])
	if input_label != null:
		input_label.text = "> " + (_typed if _typed != "" else "_")


func open_for_desk(desk: ScanningDesk, crate: CargoCrate) -> void:
	if desk == null or crate == null:
		return
	_active_desk = desk
	_active_crate = crate
	_current_level = 1
	_typed = ""
	_calc_check_done = false
	_generate_level(_current_level)
	status_label.text = LocalizationManager.t("math_hint")
	status_label.modulate = Color("#c8d8e8")
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_minigame() -> void:
	visible = false
	_active_desk = null
	_active_crate = null
	_typed = ""
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)


func close_minigame_for_desk(desk: ScanningDesk) -> void:
	if visible and _active_desk == desk:
		close_minigame()


func force_close_on_death() -> void:
	visible = false
	_active_desk = null
	_active_crate = null
	_typed = ""


func _generate_level(lvl: int) -> void:
	var a: int = 0
	var b: int = 0
	var c: int = 0
	var d: int = 0
	var e: int = 0
	match lvl:
		1:
			a = _rng.randi_range(12, 58)
			b = _rng.randi_range(11, 49)
			_expected_answer = a + b
			expr_label.text = "%d + %d = ?" % [a, b]
		2:
			a = _rng.randi_range(28, 72)
			b = _rng.randi_range(14, 42)
			c = _rng.randi_range(10, 29)
			_expected_answer = a + b - c
			expr_label.text = "%d + %d - %d = ?" % [a, b, c]
		3:
			a = _rng.randi_range(6, 16)
			b = _rng.randi_range(4, 9)
			c = _rng.randi_range(11, 35)
			_expected_answer = a * b + c
			expr_label.text = "%d × %d + %d = ?" % [a, b, c]
		4:
			d = _rng.randi_range(2, 6)
			var q: int = _rng.randi_range(6, 19)
			b = _rng.randi_range(12, 34)
			a = b + q * d
			c = _rng.randi_range(12, 42)
			_expected_answer = q + c
			expr_label.text = "(%d - %d) / %d + %d = ?" % [a, b, d, c]
		_:
			a = _rng.randi_range(12, 22)
			b = _rng.randi_range(5, 9)
			e = _rng.randi_range(3, 6)
			var dq: int = _rng.randi_range(4, 15)
			d = dq * e
			c = _rng.randi_range(12, 36)
			_expected_answer = a * b - dq + c
			expr_label.text = "%d × %d - (%d / %d) + %d = ?" % [a, b, d, e, c]
	if level_label != null:
		level_label.text = LocalizationManager.t("math_level", [lvl, TOTAL_LEVELS])
	_typed = ""
	if input_label != null:
		input_label.text = "> _"


func get_expected_answer() -> int:
	return _expected_answer


func submit_answer_value(val: int) -> bool:
	if not visible:
		return false
	if val == _expected_answer:
		AudioManager.play_sfx_2d("math_accept_chime", -4.0)
		if _current_level >= TOTAL_LEVELS:
			var d: ScanningDesk = _active_desk
			var c: CargoCrate = _active_crate
			close_minigame()
			if d != null:
				d.on_math_solved()
			math_solved.emit(d, c)
			return true
		_current_level += 1
		_generate_level(_current_level)
		status_label.text = LocalizationManager.t("math_ok")
		status_label.modulate = Color("#5fd987")
		return true
	AudioManager.play_sfx_2d("math_reject_buzz", -2.0)
	_typed = ""
	if input_label != null:
		input_label.text = "> _"
	status_label.text = LocalizationManager.t("math_err")
	status_label.modulate = Color("#ff594d")
	_trigger_punish("math_wrong")
	return false


func _on_key_pressed(k: String) -> void:
	if k == "DEL":
		_typed = _typed.left(maxi(0, _typed.length() - 1))
	elif k == "OK":
		if _typed == "" or _typed == "-":
			return
		submit_answer_value(int(_typed))
		return
	elif k == "-":
		if _typed == "":
			_typed = "-"
	elif _typed.length() < 6:
		_typed += k
	if input_label != null:
		input_label.text = "> " + (_typed if _typed != "" else "_")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_game") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_minigame()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			_on_key_pressed("OK")
		elif ke.keycode == KEY_BACKSPACE:
			_on_key_pressed("DEL")
		elif ke.keycode == KEY_MINUS or ke.keycode == KEY_KP_SUBTRACT:
			_on_key_pressed("-")
		elif ke.keycode >= KEY_0 and ke.keycode <= KEY_9:
			_on_key_pressed(str(ke.keycode - KEY_0))
		elif ke.keycode >= KEY_KP_0 and ke.keycode <= KEY_KP_9:
			_on_key_pressed(str(ke.keycode - KEY_KP_0))
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if not visible or _calc_check_done:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_check_calculator_cheat()


func _check_calculator_cheat() -> void:
	if _calc_check_done:
		return
	_calc_check_done = true
	var reason: String = "focus_switch"
	if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless":
		var out: Array = []
		OS.execute("tasklist", ["/FI", "IMAGENAME eq CalculatorApp.exe", "/NH"], out, true)
		var out_str: String = "".join(PackedStringArray(out)).to_lower()
		if out_str.contains("calculatorapp.exe"):
			reason = "calculator_exe"
		else:
			var out2: Array = []
			OS.execute("tasklist", ["/FI", "IMAGENAME eq calc.exe", "/NH"], out2, true)
			if "".join(PackedStringArray(out2)).to_lower().contains("calc.exe"):
				reason = "calculator_exe"
	debug_trigger_calculator_detected(reason)


func debug_trigger_calculator_detected(reason: String = "calculator_exe") -> void:
	AudioManager.play_sfx_2d("math_cheat_alarm", 0.0)
	if get_tree() != null:
		get_tree().call_group("hud", "show_cheat_alert")
	cheat_detected.emit(reason)
	_trigger_punish("math_cheat")


func _trigger_punish(reason: String) -> void:
	var player: Node = get_tree().get_first_node_in_group("player") if get_tree() != null else null
	var ent: Node = get_tree().get_first_node_in_group("entity") if get_tree() != null else null
	if ent != null and ent.has_method("trigger_mistake_punishment"):
		ent.call("trigger_mistake_punishment", player, reason)
