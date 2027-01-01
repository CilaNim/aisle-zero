class_name PCScanMathUI
extends Control

signal math_solved(desk: Node, crate: Node)
signal minigame_completed(desk: Node)
signal minigame_cancelled(desk: Node)
signal cheat_detected(reason: String)

const TOTAL_LEVELS: int = 5

var _title_lbl: Label
var _level_lbl: Label
var _expr_lbl: Label
var _input_lbl: Label
var _status_lbl: Label
var _close_btn: Button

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
	_rng.randomize()
	_build_ui()
	LocalizationManager.language_changed.connect(_on_language_changed)
	GameManager.state_changed.connect(_on_game_state_changed)
	refresh_texts()


func _exit_tree() -> void:
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)
	if GameManager != null and GameManager.state_changed.is_connected(_on_game_state_changed):
		GameManager.state_changed.disconnect(_on_game_state_changed)


func _on_language_changed(_lang: String) -> void:
	refresh_texts()


func _on_game_state_changed(ns: GameManager.GameState) -> void:
	if ns == GameManager.GameState.JUMPSCARE or ns == GameManager.GameState.GAME_OVER or ns == GameManager.GameState.VICTORY or ns == GameManager.GameState.MENU:
		force_close_on_death()


func _sb(bg: Color, br: Color, lw: int = 2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(1)
	s.border_width_left = lw
	s.set_corner_radius_all(2)
	s.set_content_margin_all(14)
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
	panel.custom_minimum_size = Vector2(460.0, 0.0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.032, 0.046, 0.068, 0.96), Color("#4ae8ff"), 3))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.modulate = Color("#4ae8ff")
	vb.add_child(_title_lbl)

	_level_lbl = Label.new()
	vb.add_child(_level_lbl)

	_expr_lbl = Label.new()
	_expr_lbl.add_theme_font_size_override("font_size", 28)
	_expr_lbl.modulate = Color("#f5d27a")
	vb.add_child(_expr_lbl)

	_input_lbl = Label.new()
	_input_lbl.add_theme_font_size_override("font_size", 24)
	vb.add_child(_input_lbl)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_lbl)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	for k: String in ["7", "8", "9", "4", "5", "6", "1", "2", "3", "-", "0", "DEL", "OK"]:
		var b: Button = Button.new()
		b.text = k
		b.custom_minimum_size = Vector2(96.0, 48.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_key_pressed.bind(k))
		grid.add_child(b)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0.0, 42.0)
	_close_btn.pressed.connect(close_minigame)
	vb.add_child(_close_btn)


func refresh_texts() -> void:
	if _title_lbl != null: _title_lbl.text = LocalizationManager.t("math_title")
	if _close_btn != null: _close_btn.text = LocalizationManager.t("fuse_close")
	if _level_lbl != null: _level_lbl.text = LocalizationManager.t("math_level", [_current_level, TOTAL_LEVELS])
	if _input_lbl != null: _input_lbl.text = "> " + (_typed if _typed != "" else "_")


func open_for_desk(desk: Node, crate: Node = null) -> void:
	var sd: ScanningDesk = desk as ScanningDesk
	if sd == null:
		return
	var cc: CargoCrate = (crate if crate != null else sd.mounted_crate) as CargoCrate
	if cc == null:
		return
	if visible and _active_desk == sd:
		return
	_active_desk = sd
	_active_crate = cc
	_current_level = 1
	_typed = ""
	_calc_check_done = false
	_generate_level(_current_level)
	_status_lbl.text = LocalizationManager.t("math_hint")
	_status_lbl.modulate = Color("#c8d8e8")
	visible = true
	GameManager.set_state(GameManager.GameState.MINIGAME)


func close_safely(emit_cancel: bool = false) -> void:
	var d: ScanningDesk = _active_desk
	var was_visible: bool = visible
	visible = false
	_active_desk = null
	_active_crate = null
	_typed = ""
	if GameManager.current_state == GameManager.GameState.MINIGAME:
		GameManager.set_state(GameManager.GameState.PLAYING)
	if emit_cancel and was_visible and d != null and is_instance_valid(d):
		if d.has_method("on_minigame_cancelled"):
			d.call("on_minigame_cancelled")
		minigame_cancelled.emit(d)


func close_minigame() -> void:
	close_safely(true)


func close_minigame_for_desk(desk: Node) -> void:
	if visible and (desk == null or _active_desk == desk):
		close_safely(false)


func force_close_on_death() -> void:
	visible = false
	_active_desk = null
	_active_crate = null
	_typed = ""


func _generate_level(lvl: int) -> void:
	var a: int = 0
	var b: int = 0
	var c: int = 0
	match lvl:
		1:
			a = _rng.randi_range(12, 58)
			b = _rng.randi_range(11, 49)
			_expected_answer = a + b
			_expr_lbl.text = "%d + %d = ?" % [a, b]
		2:
			a = _rng.randi_range(28, 72)
			b = _rng.randi_range(14, 42)
			c = _rng.randi_range(10, 29)
			_expected_answer = a + b - c
			_expr_lbl.text = "%d + %d - %d = ?" % [a, b, c]
		3:
			a = _rng.randi_range(6, 16)
			b = _rng.randi_range(4, 9)
			c = _rng.randi_range(11, 35)
			_expected_answer = a * b + c
			_expr_lbl.text = "%d × %d + %d = ?" % [a, b, c]
		4:
			var d: int = _rng.randi_range(2, 6)
			var q: int = _rng.randi_range(6, 19)
			b = _rng.randi_range(12, 34)
			a = b + q * d
			c = _rng.randi_range(12, 42)
			_expected_answer = q + c
			_expr_lbl.text = "(%d - %d) / %d + %d = ?" % [a, b, d, c]
		_:
			a = _rng.randi_range(12, 22)
			b = _rng.randi_range(5, 9)
			var e: int = _rng.randi_range(3, 6)
			var dq: int = _rng.randi_range(4, 15)
			var d2: int = dq * e
			c = _rng.randi_range(12, 36)
			_expected_answer = a * b - dq + c
			_expr_lbl.text = "%d × %d - (%d / %d) + %d = ?" % [a, b, d2, e, c]
	_level_lbl.text = LocalizationManager.t("math_level", [lvl, TOTAL_LEVELS])
	_typed = ""
	_input_lbl.text = "> _"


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
			close_safely(false)
			if d != null and is_instance_valid(d):
				d.on_math_solved()
			minigame_completed.emit(d)
			math_solved.emit(d, c)
			return true
		_current_level += 1
		_generate_level(_current_level)
		_status_lbl.text = LocalizationManager.t("math_ok")
		_status_lbl.modulate = Color("#5fd987")
		return true
	AudioManager.play_sfx_2d("math_reject_buzz", -2.0)
	_typed = ""
	_input_lbl.text = "> _"
	_status_lbl.text = LocalizationManager.t("math_err")
	_status_lbl.modulate = Color("#ff594d")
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
	_input_lbl.text = "> " + (_typed if _typed != "" else "_")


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
		if "".join(PackedStringArray(out)).to_lower().contains("calculatorapp.exe"):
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
		get_tree().call_group("hud_ui", "show_cheat_alert")
	cheat_detected.emit(reason)
	_trigger_punish("math_cheat")


func _trigger_punish(reason: String) -> void:
	var player: Node = get_tree().get_first_node_in_group("player") if get_tree() != null else null
	var ent: Node = get_tree().get_first_node_in_group("entity") if get_tree() != null else null
	if ent != null and ent.has_method("trigger_mistake_punishment"):
		ent.call("trigger_mistake_punishment", player, reason)
