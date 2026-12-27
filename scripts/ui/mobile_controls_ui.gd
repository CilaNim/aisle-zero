class_name MobileControlsUI
extends Control

const JOYSTICK_BASE_RADIUS: float = 92.0
const JOYSTICK_DEADZONE: float = 0.12
const SPRINT_THRESHOLD: float = 0.85
const FLASH_HOLD_UV_SEC: float = 0.35

signal pause_requested()
signal tasks_toggle_requested()

@onready var safe_area: SafeAreaMargin = $SafeAreaMargin
@onready var joystick_canvas: Control = $JoystickCanvas
@onready var gameplay_root: Control = $SafeAreaMargin/GameplayRoot
@onready var top_left_row: HBoxContainer = $SafeAreaMargin/GameplayRoot/TopLeftRow
@onready var pause_btn: Button = $SafeAreaMargin/GameplayRoot/TopLeftRow/PauseBtn
@onready var tasks_btn: Button = $SafeAreaMargin/GameplayRoot/TopLeftRow/TasksBtn
@onready var mic_ptt_btn: Button = $SafeAreaMargin/GameplayRoot/TopRightRow/MicPttBtn
@onready var action_btn: Button = $SafeAreaMargin/GameplayRoot/RightArc/ActionBtn
@onready var action_progress: ProgressBar = $SafeAreaMargin/GameplayRoot/RightArc/ActionBtn/HoldBar
@onready var drop_btn: Button = $SafeAreaMargin/GameplayRoot/CarryRow/DropBtn
@onready var throw_btn: Button = $SafeAreaMargin/GameplayRoot/CarryRow/ThrowBtn
@onready var crouch_btn: Button = $SafeAreaMargin/GameplayRoot/RightArc/BottomRow/CrouchBtn
@onready var flash_btn: Button = $SafeAreaMargin/GameplayRoot/RightArc/BottomRow/FlashBtn
@onready var uv_btn: Button = $SafeAreaMargin/GameplayRoot/RightArc/MidRow/UvBtn
@onready var dynamo_btn: Button = $SafeAreaMargin/GameplayRoot/RightArc/MidRow/DynamoBtn
@onready var overload_btn: Button = $SafeAreaMargin/GameplayRoot/RightArc/MidRow/OverloadBtn
@onready var breath_btn: Button = $SafeAreaMargin/GameplayRoot/BreathBtn

@onready var spectator_bar: PanelContainer = $SafeAreaMargin/SpectatorTouchBar
@onready var spec_prev_btn: Button = $SafeAreaMargin/SpectatorTouchBar/Margin/VBox/NavRow/PrevBtn
@onready var spec_next_btn: Button = $SafeAreaMargin/SpectatorTouchBar/Margin/VBox/NavRow/NextBtn
@onready var spec_team_btn: Button = $SafeAreaMargin/SpectatorTouchBar/Margin/VBox/NavRow/TeamBtn
@onready var spec_ping_btn: Button = $SafeAreaMargin/SpectatorTouchBar/Margin/VBox/NavRow/PingBtn
@onready var spec_ic_btn: Button = $SafeAreaMargin/SpectatorTouchBar/Margin/VBox/NavRow/IntercomBtn
@onready var spec_cam_row: HBoxContainer = $SafeAreaMargin/SpectatorTouchBar/Margin/VBox/CamRow

var move_vector: Vector2 = Vector2.ZERO
var is_touch_sprinting: bool = false
var hold_interact: bool = false
var hold_breath: bool = false
var hold_dynamo: bool = false
var hold_ptt: bool = false

var _joystick_touch_idx: int = -1
var _joystick_origin: Vector2 = Vector2.ZERO
var _joystick_pos: Vector2 = Vector2.ZERO
var _look_touch_idx: int = -1

var _flash_holding: bool = false
var _flash_hold_timer: float = 0.0
var _flash_uv_fired: bool = false

var _player: Node = null
var _spectator: Node = null
var _spectator_active: bool = false
var _current_prompt: String = ""
var _spec_cam_buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_industrial_styles()
	_build_spectator_cam_buttons()
	_wire_buttons()

	GameManager.app_focus_lost.connect(reset_all_touches)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.mobile_ui_mode_changed.connect(func(_e: bool) -> void: _refresh_scale_and_visibility())
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	if joystick_canvas != null:
		joystick_canvas.draw.connect(_on_draw_joystick)

	_refresh_scale_and_visibility()
	refresh_texts()


func setup(player_node: Node, spectator_node: Node) -> void:
	_player = player_node
	_spectator = spectator_node
	_refresh_scale_and_visibility()


func _make_btn_style(bg: Color, border: Color, corner: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(corner)
	sb.set_content_margin_all(6)
	return sb


func _apply_industrial_styles() -> void:
	var base_n: StyleBoxFlat = _make_btn_style(Color(0.05, 0.07, 0.10, 0.62), Color(0.56, 0.64, 0.74, 0.72), 10)
	var base_p: StyleBoxFlat = _make_btn_style(Color(0.24, 0.17, 0.06, 0.85), Color("#f5c256"), 10)
	var act_n: StyleBoxFlat = _make_btn_style(Color(0.20, 0.15, 0.05, 0.78), Color("#d99b26"), 14)
	var br_n: StyleBoxFlat = _make_btn_style(Color(0.06, 0.16, 0.24, 0.84), Color("#5fbbe8"), 12)
	var spec_sb: StyleBoxFlat = _make_btn_style(Color(0.03, 0.045, 0.068, 0.82), Color("#24b8d6"), 6)
	spectator_bar.add_theme_stylebox_override("panel", spec_sb)

	var all_btns: Array[Button] = [
		pause_btn, tasks_btn, mic_ptt_btn, action_btn, drop_btn, throw_btn,
		crouch_btn, flash_btn, uv_btn, dynamo_btn, overload_btn, breath_btn,
		spec_prev_btn, spec_next_btn, spec_team_btn, spec_ping_btn, spec_ic_btn,
	]
	for b: Button in all_btns:
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", base_n)
		b.add_theme_stylebox_override("hover", base_n)
		b.add_theme_stylebox_override("pressed", base_p)
		b.add_theme_color_override("font_color", Color("#edf2f7"))
	action_btn.add_theme_stylebox_override("normal", act_n)
	breath_btn.add_theme_stylebox_override("normal", br_n)


func _build_spectator_cam_buttons() -> void:
	for c: Node in spec_cam_row.get_children():
		c.queue_free()
	_spec_cam_buttons.clear()
	for i: int in range(6):
		var b: Button = Button.new()
		b.text = "CAM %d" % (i + 1)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", _make_btn_style(Color(0.06, 0.09, 0.12, 0.72), Color("#3f5569"), 6))
		b.add_theme_stylebox_override("pressed", _make_btn_style(Color(0.10, 0.24, 0.30, 0.9), Color("#24b8d6"), 6))
		var idx: int = i
		b.pressed.connect(func() -> void:
			if _spectator != null and _spectator.has_method("select_camera"):
				_spectator.call("select_camera", idx)
		)
		spec_cam_row.add_child(b)
		_spec_cam_buttons.append(b)


func _wire_buttons() -> void:
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	tasks_btn.pressed.connect(func() -> void: tasks_toggle_requested.emit())

	mic_ptt_btn.button_down.connect(func() -> void:
		hold_ptt = true
		if VoiceManager != null:
			VoiceManager.mobile_ptt_held = true
	)
	mic_ptt_btn.button_up.connect(func() -> void:
		hold_ptt = false
		if VoiceManager != null:
			VoiceManager.mobile_ptt_held = false
	)

	crouch_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_crouch_toggle"):
			_player.call("trigger_mobile_crouch_toggle")
	)

	flash_btn.button_down.connect(func() -> void:
		_flash_holding = true
		_flash_hold_timer = 0.0
		_flash_uv_fired = false
	)
	flash_btn.button_up.connect(func() -> void:
		if _flash_holding and not _flash_uv_fired and _player != null and _player.has_method("trigger_mobile_flashlight_toggle"):
			_player.call("trigger_mobile_flashlight_toggle")
		_flash_holding = false
		_flash_hold_timer = 0.0
		_flash_uv_fired = false
	)

	uv_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("toggle_uv_mode"):
			_player.call("toggle_uv_mode")
	)

	dynamo_btn.button_down.connect(func() -> void:
		hold_dynamo = true
		if _player != null and _player.has_method("set_mobile_hold_dynamo"):
			_player.call("set_mobile_hold_dynamo", true)
	)
	dynamo_btn.button_up.connect(func() -> void:
		hold_dynamo = false
		if _player != null and _player.has_method("set_mobile_hold_dynamo"):
			_player.call("set_mobile_hold_dynamo", false)
	)

	overload_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("try_flashlight_overload"):
			_player.call("try_flashlight_overload")
	)

	action_btn.button_down.connect(func() -> void:
		hold_interact = true
		if _player != null:
			if _player.has_method("trigger_mobile_interact_press"):
				_player.call("trigger_mobile_interact_press")
			if _player.has_method("set_mobile_hold_interact"):
				_player.call("set_mobile_hold_interact", true)
	)
	action_btn.button_up.connect(func() -> void:
		hold_interact = false
		if _player != null and _player.has_method("set_mobile_hold_interact"):
			_player.call("set_mobile_hold_interact", false)
	)

	drop_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_drop"):
			_player.call("trigger_mobile_drop")
	)
	throw_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_throw"):
			_player.call("trigger_mobile_throw")
	)

	breath_btn.button_down.connect(func() -> void:
		hold_breath = true
		if _player != null and _player.has_method("set_mobile_hold_breath"):
			_player.call("set_mobile_hold_breath", true)
	)
	breath_btn.button_up.connect(func() -> void:
		hold_breath = false
		if _player != null and _player.has_method("set_mobile_hold_breath"):
			_player.call("set_mobile_hold_breath", false)
	)

	spec_prev_btn.pressed.connect(func() -> void:
		if _spectator != null and _spectator.has_method("prev_camera"):
			_spectator.call("prev_camera")
	)
	spec_next_btn.pressed.connect(func() -> void:
		if _spectator != null and _spectator.has_method("next_camera"):
			_spectator.call("next_camera")
	)
	spec_team_btn.pressed.connect(func() -> void:
		if _spectator != null and _spectator.has_method("toggle_teammate_view"):
			_spectator.call("toggle_teammate_view")
	)
	spec_ping_btn.pressed.connect(func() -> void:
		if _spectator != null and _spectator.has_method("trigger_cctv_ping"):
			_spectator.call("trigger_cctv_ping")
	)
	spec_ic_btn.pressed.connect(func() -> void:
		if _spectator != null and _spectator.has_method("trigger_remote_intercom"):
			_spectator.call("trigger_remote_intercom")
	)


func refresh_texts() -> void:
	pause_btn.text = "II"
	tasks_btn.text = LocalizationManager.t("mob_tasks")
	mic_ptt_btn.text = LocalizationManager.t("mob_mic")
	drop_btn.text = LocalizationManager.t("mob_drop")
	throw_btn.text = LocalizationManager.t("mob_throw")
	crouch_btn.text = LocalizationManager.t("mob_crouch")
	flash_btn.text = LocalizationManager.t("mob_light")
	uv_btn.text = LocalizationManager.t("mob_uv")
	dynamo_btn.text = LocalizationManager.t("mob_dynamo")
	breath_btn.text = LocalizationManager.t("mob_breath")
	spec_prev_btn.text = "< " + LocalizationManager.t("mob_cam")
	spec_next_btn.text = LocalizationManager.t("mob_cam") + " >"
	spec_team_btn.text = LocalizationManager.t("mob_team")
	spec_ping_btn.text = LocalizationManager.t("mob_ping")
	spec_ic_btn.text = LocalizationManager.t("mob_intercom")


func _on_state_changed(new_state: GameManager.GameState) -> void:
	if new_state != GameManager.GameState.PLAYING:
		reset_all_touches()
	_refresh_scale_and_visibility()


func _refresh_scale_and_visibility() -> void:
	var show_ui: bool = GameManager.is_mobile_ui() and (GameManager.current_state == GameManager.GameState.PLAYING or _spectator_active)
	visible = show_ui
	gameplay_root.visible = show_ui and not _spectator_active
	spectator_bar.visible = show_ui and _spectator_active
	if mic_ptt_btn != null and VoiceManager != null:
		mic_ptt_btn.visible = VoiceManager.get_mic_mode() == VoiceManager.MODE_PTT

	var s: float = GameManager.touch_controls_scale
	crouch_btn.custom_minimum_size = Vector2(72.0 * s, 68.0 * s)
	flash_btn.custom_minimum_size = Vector2(72.0 * s, 68.0 * s)
	uv_btn.custom_minimum_size = Vector2(64.0 * s, 56.0 * s)
	dynamo_btn.custom_minimum_size = Vector2(68.0 * s, 56.0 * s)
	overload_btn.custom_minimum_size = Vector2(68.0 * s, 56.0 * s)
	action_btn.custom_minimum_size = Vector2(128.0 * s, 88.0 * s)
	drop_btn.custom_minimum_size = Vector2(118.0 * s, 60.0 * s)
	throw_btn.custom_minimum_size = Vector2(118.0 * s, 60.0 * s)
	pause_btn.custom_minimum_size = Vector2(64.0 * s, 56.0 * s)
	tasks_btn.custom_minimum_size = Vector2(96.0 * s, 56.0 * s)
	mic_ptt_btn.custom_minimum_size = Vector2(96.0 * s, 56.0 * s)


func _process(delta: float) -> void:
	if not visible:
		return
	if _flash_holding and not _flash_uv_fired:
		_flash_hold_timer += delta
		if _flash_hold_timer >= FLASH_HOLD_UV_SEC:
			_flash_uv_fired = true
			if _player != null and _player.has_method("toggle_uv_mode"):
				_player.call("toggle_uv_mode")
	if breath_btn.visible:
		var pulse: float = 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.01)
		breath_btn.modulate.a = pulse
	if joystick_canvas != null and _joystick_touch_idx != -1:
		joystick_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not GameManager.is_mobile_ui():
		return
	var vp_size: Vector2 = get_viewport_rect().size
	var split_x: float = vp_size.x * 0.44

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if not _spectator_active and st.position.x < split_x and _joystick_touch_idx == -1:
				if not _is_point_on_button(st.position):
					_joystick_touch_idx = st.index
					_joystick_origin = st.position
					_joystick_pos = st.position
					_push_joystick_from_pos(st.position)
					joystick_canvas.queue_redraw()
			elif st.position.x >= split_x and _look_touch_idx == -1:
				if not _is_point_on_button(st.position):
					_look_touch_idx = st.index
		else:
			if st.index == _joystick_touch_idx:
				_joystick_touch_idx = -1
				simulate_joystick_vector(Vector2.ZERO)
				joystick_canvas.queue_redraw()
			elif st.index == _look_touch_idx:
				_look_touch_idx = -1

	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _joystick_touch_idx:
			_joystick_pos = sd.position
			_push_joystick_from_pos(sd.position)
			joystick_canvas.queue_redraw()
		elif sd.index == _look_touch_idx:
			simulate_look_delta(sd.relative)


func _is_point_on_button(pt: Vector2) -> bool:
	var btns: Array[Button] = [
		pause_btn, tasks_btn, mic_ptt_btn, action_btn, drop_btn, throw_btn,
		crouch_btn, flash_btn, uv_btn, dynamo_btn, overload_btn, breath_btn,
		spec_prev_btn, spec_next_btn, spec_team_btn, spec_ping_btn, spec_ic_btn,
	]
	for b: Button in btns:
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(pt):
			return true
	for sb: Button in _spec_cam_buttons:
		if sb != null and sb.is_visible_in_tree() and sb.get_global_rect().has_point(pt):
			return true
	return false


func _push_joystick_from_pos(cur_pos: Vector2) -> void:
	var radius: float = JOYSTICK_BASE_RADIUS * GameManager.touch_controls_scale
	var offset: Vector2 = cur_pos - _joystick_origin
	if offset.length() > radius:
		offset = offset.normalized() * radius
		_joystick_pos = _joystick_origin + offset
	var norm: Vector2 = offset / maxf(1.0, radius)
	if norm.length() < JOYSTICK_DEADZONE:
		norm = Vector2.ZERO
	simulate_joystick_vector(norm)


func simulate_joystick_vector(vec: Vector2) -> void:
	move_vector = vec.limit_length(1.0)
	is_touch_sprinting = (-move_vector.y > SPRINT_THRESHOLD and move_vector.length() > SPRINT_THRESHOLD)
	if _player != null and _player.has_method("set_mobile_move_vector"):
		_player.call("set_mobile_move_vector", move_vector, is_touch_sprinting)


func simulate_look_delta(delta_px: Vector2) -> void:
	var scaled: Vector2 = delta_px * GameManager.touch_sensitivity
	if _spectator_active:
		if _spectator != null and _spectator.has_method("apply_mobile_look_delta"):
			_spectator.call("apply_mobile_look_delta", scaled)
	else:
		if _player != null and _player.has_method("apply_mobile_look_delta"):
			_player.call("apply_mobile_look_delta", scaled)


func _on_draw_joystick() -> void:
	if _joystick_touch_idx == -1:
		return
	var radius: float = JOYSTICK_BASE_RADIUS * GameManager.touch_controls_scale
	var ring_col: Color = Color("#f5c256") if is_touch_sprinting else Color(0.84, 0.90, 0.96, 0.55)
	joystick_canvas.draw_arc(_joystick_origin, radius, 0.0, TAU, 36, ring_col, 3.0)
	joystick_canvas.draw_circle(_joystick_origin, radius, Color(0.05, 0.07, 0.10, 0.28))
	joystick_canvas.draw_circle(_joystick_pos, 28.0 * GameManager.touch_controls_scale, ring_col)


func set_prompt_text(prompt: String) -> void:
	_current_prompt = prompt
	action_btn.visible = (prompt != "" and not _spectator_active)
	if prompt != "":
		var low: String = prompt.to_lower()
		var key: String = "mob_act_use"
		if "шкаф" in low or "locker" in low or "hide" in low or "спрят" in low:
			key = "mob_act_hide"
		elif "скан" in low or "scan" in low:
			key = "mob_act_scan"
		elif "руковод" in low or "manual" in low or "чита" in low or "read" in low or "log" in low or "журнал" in low:
			key = "mob_act_read"
		elif "подня" in low or "взя" in low or "take" in low or "pick" in low or "grab" in low:
			key = "mob_act_take"
		elif "держ" in low or "удерж" in low or "hold" in low or "вентил" in low or "valve" in low or "хомут" in low or "clamp" in low or "gener" in low:
			key = "mob_act_hold"
		elif "откр" in low or "open" in low or "закры" in low or "close" in low:
			key = "mob_act_open"
		action_btn.text = LocalizationManager.t(key)


func set_hold_progress(progress: float) -> void:
	if action_progress == null:
		return
	action_progress.visible = progress >= 0.0 and progress <= 1.0
	if action_progress.visible:
		action_progress.value = progress * 100.0


func set_context_state(
	carrying_crate: bool,
	carrying_beacon: bool,
	in_locker: bool,
	inspecting_locker: bool,
	battery_pct: float,
	is_crouching_now: bool,
	is_uv: bool,
	flash_cd: float
) -> void:
	drop_btn.visible = (carrying_crate or carrying_beacon) and not in_locker
	throw_btn.visible = carrying_crate and not carrying_beacon and not in_locker
	breath_btn.visible = inspecting_locker
	if not inspecting_locker and hold_breath:
		hold_breath = false
		if _player != null and _player.has_method("set_mobile_hold_breath"):
			_player.call("set_mobile_hold_breath", false)

	crouch_btn.modulate = Color("#70f09c") if is_crouching_now else Color.WHITE
	uv_btn.modulate = Color("#c89bff") if is_uv else Color.WHITE
	dynamo_btn.modulate = Color("#f5c256") if battery_pct < 35.0 else Color.WHITE
	overload_btn.modulate = Color(0.55, 0.58, 0.64, 0.65) if (battery_pct < 35.0 or flash_cd > 0.05) else Color("#7ce0ff")
	overload_btn.text = LocalizationManager.t("mob_flash") if flash_cd <= 0.05 else ("%ds" % int(ceil(flash_cd)))


func set_spectator_mode(info: Dictionary) -> void:
	_spectator_active = bool(info.get("active", false))
	_refresh_scale_and_visibility()
	if not _spectator_active:
		return
	var ping_cd: float = float(info.get("ping_cd", 0.0))
	var ic_cd: float = float(info.get("intercom_cd", 0.0))
	var has_ic: bool = bool(info.get("has_intercom", false))
	spec_ping_btn.text = LocalizationManager.t("mob_ping") if ping_cd <= 0.05 else ("%s (%ds)" % [LocalizationManager.t("mob_ping"), int(ceil(ping_cd))])
	spec_ic_btn.disabled = not has_ic or ic_cd > 0.05
	spec_ic_btn.text = LocalizationManager.t("mob_intercom") if ic_cd <= 0.05 else ("%s (%ds)" % [LocalizationManager.t("mob_intercom"), int(ceil(ic_cd))])


func reset_all_touches() -> void:
	_joystick_touch_idx = -1
	_look_touch_idx = -1
	_flash_holding = false
	_flash_hold_timer = 0.0
	_flash_uv_fired = false
	move_vector = Vector2.ZERO
	is_touch_sprinting = false
	hold_interact = false
	hold_breath = false
	hold_dynamo = false
	hold_ptt = false
	if joystick_canvas != null:
		joystick_canvas.queue_redraw()
	if _player != null and _player.has_method("reset_mobile_inputs"):
		_player.call("reset_mobile_inputs")
	if VoiceManager != null:
		VoiceManager.mobile_ptt_held = false
