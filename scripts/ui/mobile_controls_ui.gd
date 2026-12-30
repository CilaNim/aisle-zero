class_name MobileControlsUI
extends Control

const JOYSTICK_BASE_RADIUS: float = 115.0
const JOYSTICK_KNOB_RADIUS: float = 48.0
const JOYSTICK_HIT_PAD: float = 28.0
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
@onready var right_arc: VBoxContainer = $SafeAreaMargin/GameplayRoot/RightArc
@onready var mid_row: HBoxContainer = $SafeAreaMargin/GameplayRoot/RightArc/MidRow
@onready var bottom_row: HBoxContainer = $SafeAreaMargin/GameplayRoot/RightArc/BottomRow
@onready var carry_row: HBoxContainer = $SafeAreaMargin/GameplayRoot/CarryRow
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
var _button_touch_indices: Dictionary = {}
var _blocked_zone_touch_indices: Dictionary = {}
var _action_btn_touch_idx: int = -1
var _last_action_touch_ms: int = -1000

var _flash_holding: bool = false
var _flash_hold_timer: float = 0.0
var _flash_uv_fired: bool = false

var _player: Node = null
var _spectator: Node = null
var _spectator_active: bool = false
var _preview_showcase: bool = false
var _is_crouching_ctx: bool = false
var _current_prompt: String = ""
var _spec_cam_buttons: Array[Button] = []
var _peek_row: HBoxContainer = null
var _peek_left_btn: Button = null
var _peek_right_btn: Button = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("mobile_controls_ui")
	_apply_industrial_styles()
	_build_peek_buttons()
	_build_spectator_cam_buttons()
	_wire_buttons()

	GameManager.app_focus_lost.connect(reset_all_touches)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.touch_layout_changed.connect(apply_button_sizes)
	GameManager.mobile_ui_mode_changed.connect(func(_e: bool) -> void: _refresh_scale_and_visibility())
	LocalizationManager.language_changed.connect(func(_loc: String) -> void: refresh_texts())
	if get_viewport() != null and not get_viewport().size_changed.is_connected(apply_button_sizes):
		get_viewport().size_changed.connect(apply_button_sizes)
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


func _build_peek_buttons() -> void:
	if gameplay_root == null:
		return
	_peek_row = HBoxContainer.new()
	_peek_row.name = "PeekRow"
	_peek_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_peek_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek_row.visible = false
	_peek_row.add_theme_constant_override("separation", 10)
	gameplay_root.add_child(_peek_row)

	var peek_n: StyleBoxFlat = _make_btn_style(Color(0.05, 0.08, 0.12, 0.54), Color(0.56, 0.72, 0.84, 0.72), 12)
	var peek_p: StyleBoxFlat = _make_btn_style(Color(0.14, 0.24, 0.30, 0.82), Color("#6be0ff"), 12)

	_peek_left_btn = Button.new()
	_peek_left_btn.name = "PeekLeftBtn"
	_peek_left_btn.text = "<"
	_peek_left_btn.focus_mode = Control.FOCUS_NONE
	_peek_left_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_peek_left_btn.custom_minimum_size = Vector2(68, 68)
	_peek_left_btn.add_theme_stylebox_override("normal", peek_n)
	_peek_left_btn.add_theme_stylebox_override("hover", peek_n)
	_peek_left_btn.add_theme_stylebox_override("pressed", peek_p)
	_peek_left_btn.add_theme_font_size_override("font_size", 28)
	_peek_left_btn.button_down.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", -1.0)
	)
	_peek_left_btn.button_up.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 0.0)
	)
	_peek_row.add_child(_peek_left_btn)

	_peek_right_btn = Button.new()
	_peek_right_btn.name = "PeekRightBtn"
	_peek_right_btn.text = ">"
	_peek_right_btn.focus_mode = Control.FOCUS_NONE
	_peek_right_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_peek_right_btn.custom_minimum_size = Vector2(68, 68)
	_peek_right_btn.add_theme_stylebox_override("normal", peek_n)
	_peek_right_btn.add_theme_stylebox_override("hover", peek_n)
	_peek_right_btn.add_theme_stylebox_override("pressed", peek_p)
	_peek_right_btn.add_theme_font_size_override("font_size", 28)
	_peek_right_btn.button_down.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 1.0)
	)
	_peek_right_btn.button_up.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 0.0)
	)
	_peek_row.add_child(_peek_right_btn)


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
		if _action_btn_touch_idx != -1 or (Time.get_ticks_msec() - _last_action_touch_ms) < 350:
			return
		hold_interact = true
		if _player != null:
			if _player.has_method("trigger_mobile_interact_press"):
				_player.call("trigger_mobile_interact_press")
			if _player.has_method("set_mobile_hold_interact"):
				_player.call("set_mobile_hold_interact", true)
	)
	action_btn.button_up.connect(func() -> void:
		if _action_btn_touch_idx != -1 or (Time.get_ticks_msec() - _last_action_touch_ms) < 350:
			return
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
	var show_ui: bool = _preview_showcase or (GameManager.is_mobile_ui() and (GameManager.current_state == GameManager.GameState.PLAYING or _spectator_active))
	visible = show_ui
	gameplay_root.visible = show_ui and (not _spectator_active or _preview_showcase)
	spectator_bar.visible = show_ui and _spectator_active and not _preview_showcase
	if mic_ptt_btn != null and VoiceManager != null:
		mic_ptt_btn.visible = _preview_showcase or (VoiceManager.get_mic_mode() == VoiceManager.MODE_PTT)
	apply_button_sizes()


func set_preview_showcase(enabled: bool) -> void:
	_preview_showcase = enabled
	var mf: Control.MouseFilter = Control.MOUSE_FILTER_IGNORE if enabled else Control.MOUSE_FILTER_STOP
	for b: Button in [pause_btn, tasks_btn, mic_ptt_btn, action_btn, drop_btn, throw_btn, crouch_btn, flash_btn, uv_btn, dynamo_btn, overload_btn, breath_btn, _peek_left_btn, _peek_right_btn]:
		if b != null:
			b.mouse_filter = mf
	if enabled:
		reset_all_touches()
		visible = true
		gameplay_root.visible = true
		spectator_bar.visible = false
		action_btn.visible = true
		action_btn.text = LocalizationManager.t("mob_act_use")
		drop_btn.visible = true
		throw_btn.visible = true
		crouch_btn.visible = true
		flash_btn.visible = true
		uv_btn.visible = true
		dynamo_btn.visible = true
		overload_btn.visible = true
		breath_btn.visible = true
		mic_ptt_btn.visible = true
		if _peek_row != null:
			_peek_row.visible = true
		apply_button_sizes()
		if joystick_canvas != null:
			joystick_canvas.queue_redraw()
	else:
		breath_btn.visible = false
		drop_btn.visible = false
		throw_btn.visible = false
		if _peek_row != null:
			_peek_row.visible = _is_crouching_ctx and not _spectator_active
		action_btn.visible = (_current_prompt != "" and not _spectator_active)
		_refresh_scale_and_visibility()
		if joystick_canvas != null:
			joystick_canvas.queue_redraw()


func apply_button_sizes() -> void:
	if gameplay_root == null or right_arc == null:
		return
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(1280.0, 720.0)
	var m_l: float = float(safe_area.get_theme_constant("margin_left")) if safe_area != null else 20.0
	var m_r: float = float(safe_area.get_theme_constant("margin_right")) if safe_area != null else 20.0
	var m_t: float = float(safe_area.get_theme_constant("margin_top")) if safe_area != null else 18.0
	var m_b: float = float(safe_area.get_theme_constant("margin_bottom")) if safe_area != null else 18.0
	var avail_w: float = maxf(480.0, vp_size.x - m_l - m_r)
	var avail_h: float = maxf(300.0, vp_size.y - m_t - m_b)

	var raw_cs: float = clampf(GameManager.touch_controls_scale, 0.85, 1.80)
	var raw_js: float = clampf(GameManager.touch_joystick_scale, 0.85, 1.80)
	var raw_as: float = clampf(GameManager.touch_action_scale, 0.85, 1.80)
	var op: float = clampf(GameManager.touch_buttons_opacity, 0.30, 0.95)

	# Smart fit clamping so RightArc + CarryRow + PeekRow + Joystick never overlap or clip SafeArea (even at 180%)
	var max_arc_w: float = avail_w * 0.44
	var max_arc_h: float = avail_h * 0.68
	var base_sec: float = 86.0
	var base_pri: float = 96.0
	var base_act_w: float = 148.0
	var base_act_h: float = 124.0
	var raw_arc_w: float = maxf(base_act_w * raw_as, (base_sec * 3.0) * raw_cs + 20.0)
	var raw_arc_h: float = base_act_h * raw_as + base_sec * raw_cs + base_pri * raw_cs + 24.0
	var fit: float = minf(1.0, minf(max_arc_w / maxf(1.0, raw_arc_w), max_arc_h / maxf(1.0, raw_arc_h)))
	var cs: float = raw_cs * fit
	var as_: float = raw_as * fit

	# Enforce readable minimums while respecting Compact < Max growth
	var sec_sz: float = maxf(54.0, base_sec * cs)
	var pri_sz: float = maxf(60.0, base_pri * cs)
	var act_w: float = maxf(108.0, base_act_w * as_)
	var act_h: float = maxf(84.0, base_act_h * as_)

	crouch_btn.custom_minimum_size = Vector2(pri_sz, pri_sz)
	flash_btn.custom_minimum_size = Vector2(pri_sz, pri_sz)
	uv_btn.custom_minimum_size = Vector2(sec_sz, sec_sz)
	dynamo_btn.custom_minimum_size = Vector2(sec_sz, sec_sz)
	overload_btn.custom_minimum_size = Vector2(sec_sz, sec_sz)
	action_btn.custom_minimum_size = Vector2(act_w, act_h)
	drop_btn.custom_minimum_size = Vector2(maxf(86.0, 128.0 * cs), maxf(64.0, 86.0 * cs))
	throw_btn.custom_minimum_size = Vector2(maxf(86.0, 128.0 * cs), maxf(64.0, 86.0 * cs))
	pause_btn.custom_minimum_size = Vector2(maxf(62.0, 86.0 * cs), maxf(62.0, 86.0 * cs))
	tasks_btn.custom_minimum_size = Vector2(maxf(88.0, 118.0 * cs), maxf(62.0, 86.0 * cs))
	mic_ptt_btn.custom_minimum_size = Vector2(maxf(88.0, 118.0 * cs), maxf(62.0, 86.0 * cs))

	var gap: int = maxi(6, int(round(10.0 * fit)))
	right_arc.add_theme_constant_override("separation", gap)
	mid_row.add_theme_constant_override("separation", gap)
	bottom_row.add_theme_constant_override("separation", gap)
	carry_row.add_theme_constant_override("separation", gap)

	var arc_w: float = maxf(action_btn.custom_minimum_size.x, (uv_btn.custom_minimum_size.x + dynamo_btn.custom_minimum_size.x + overload_btn.custom_minimum_size.x + float(gap) * 2.0))
	var arc_h: float = action_btn.custom_minimum_size.y + uv_btn.custom_minimum_size.y + crouch_btn.custom_minimum_size.y + float(gap) * 2.0
	right_arc.offset_right = 0.0
	right_arc.offset_left = -arc_w
	right_arc.offset_bottom = -4.0
	right_arc.offset_top = -(arc_h + 4.0)

	if _peek_row != null and _peek_left_btn != null and _peek_right_btn != null:
		var ps: float = maxf(64.0, 86.0 * cs)
		_peek_left_btn.custom_minimum_size = Vector2(ps, ps)
		_peek_right_btn.custom_minimum_size = Vector2(ps, ps)
		var pw: float = ps * 2.0 + 10.0
		_peek_row.offset_right = -4.0
		_peek_row.offset_left = -4.0 - pw
		_peek_row.offset_bottom = right_arc.offset_top - 10.0
		_peek_row.offset_top = _peek_row.offset_bottom - ps

	var joy_d: float = get_joystick_diameter()
	var carry_w: float = drop_btn.custom_minimum_size.x + throw_btn.custom_minimum_size.x + float(gap)
	var carry_h: float = drop_btn.custom_minimum_size.y
	var carry_right: float = -(arc_w + 14.0)
	var min_carry_left: float = m_l + joy_d + 24.0
	if avail_w + carry_right - carry_w < min_carry_left - m_l:
		carry_row.offset_right = carry_right
		carry_row.offset_left = carry_right - carry_w
		carry_row.offset_bottom = -(arc_h + 16.0)
		carry_row.offset_top = carry_row.offset_bottom - carry_h
	else:
		carry_row.offset_right = carry_right
		carry_row.offset_left = carry_right - carry_w
		carry_row.offset_bottom = -8.0
		carry_row.offset_top = -(carry_h + 8.0)

	var br_w: float = minf(avail_w * 0.42, maxf(210.0, 300.0 * as_))
	var br_h: float = minf(avail_h * 0.20, maxf(72.0, 96.0 * as_))
	breath_btn.offset_left = -br_w * 0.5
	breath_btn.offset_right = br_w * 0.5
	var br_bot: float = carry_row.offset_top - 14.0 if carry_row.offset_bottom <= -100.0 else -(carry_h + 22.0)
	breath_btn.offset_bottom = br_bot
	breath_btn.offset_top = br_bot - br_h

	var top_w: float = pause_btn.custom_minimum_size.x + tasks_btn.custom_minimum_size.x + 12.0
	top_left_row.offset_left = minf(340.0, maxf(12.0, avail_w * 0.24))
	top_left_row.offset_right = top_left_row.offset_left + top_w
	top_left_row.offset_top = 4.0
	top_left_row.offset_bottom = 4.0 + pause_btn.custom_minimum_size.y

	for sb: Button in _spec_cam_buttons:
		sb.custom_minimum_size = Vector2(maxf(74.0, 74.0 * clampf(cs, 0.85, 1.35)), maxf(74.0, 74.0 * clampf(cs, 0.85, 1.35)))
	for nb: Button in [spec_prev_btn, spec_next_btn, spec_team_btn, spec_ping_btn, spec_ic_btn]:
		nb.custom_minimum_size.y = maxf(nb.custom_minimum_size.y, 74.0)

	gameplay_root.modulate.a = op
	spectator_bar.modulate.a = op
	if joystick_canvas != null:
		joystick_canvas.queue_redraw()


func get_active_button_rects() -> Dictionary:
	var out: Dictionary = {}
	var map: Dictionary = {
		"action": action_btn,
		"drop": drop_btn,
		"throw": throw_btn,
		"crouch": crouch_btn,
		"flash": flash_btn,
		"uv": uv_btn,
		"dynamo": dynamo_btn,
		"overload": overload_btn,
		"breath": breath_btn,
		"pause": pause_btn,
		"tasks": tasks_btn,
	}
	for k: Variant in map.keys():
		var b: Button = map[k] as Button
		if b != null and b.visible:
			out[str(k)] = b.get_global_rect()
	return out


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


func get_joystick_radius() -> float:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(1280.0, 720.0)
	var max_r: float = minf(vp_size.x * 0.16, vp_size.y * 0.26)
	var raw_r: float = JOYSTICK_BASE_RADIUS * clampf(GameManager.touch_joystick_scale, 0.85, 1.80)
	return minf(raw_r, maxf(90.0, max_r))


func get_joystick_diameter() -> float:
	return get_joystick_radius() * 2.0


func get_joystick_preview_center() -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(1280.0, 720.0)
	var r: float = get_joystick_radius()
	var m_l: float = float(safe_area.get_theme_constant("margin_left")) if safe_area != null else 20.0
	var m_b: float = float(safe_area.get_theme_constant("margin_bottom")) if safe_area != null else 18.0
	return Vector2(m_l + r + 20.0, vp_size.y - m_b - r - 20.0)


func get_joystick_preview_rect() -> Rect2:
	var r: float = get_joystick_radius()
	var c: Vector2 = get_joystick_preview_center()
	return Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))


func is_point_in_blocked_camera_zone(pos: Vector2) -> bool:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0:
		vp_size = Vector2(1920.0, 1080.0)
	var zone: int = GameManager.touch_camera_block_zone if GameManager != null else 0
	match zone:
		0: # LEFT_HALF
			return pos.x < vp_size.x * 0.50
		1: # LEFT_WIDE (60%)
			return pos.x < vp_size.x * 0.60
		2: # RIGHT_HALF
			return pos.x >= vp_size.x * 0.50
		_: # CONTROLS_ONLY
			return false


func get_blocked_camera_zone_rect() -> Rect2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0:
		vp_size = Vector2(1920.0, 1080.0)
	var zone: int = GameManager.touch_camera_block_zone if GameManager != null else 0
	match zone:
		0:
			return Rect2(0.0, 0.0, vp_size.x * 0.50, vp_size.y)
		1:
			return Rect2(0.0, 0.0, vp_size.x * 0.60, vp_size.y)
		2:
			return Rect2(vp_size.x * 0.50, 0.0, vp_size.x * 0.50, vp_size.y)
		_:
			return Rect2()


func is_touch_owned_by_controls(idx: int) -> bool:
	return idx == _joystick_touch_idx or _button_touch_indices.has(idx) or _blocked_zone_touch_indices.has(idx)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		reset_all_touches()


func _input(event: InputEvent) -> void:
	if _preview_showcase or not visible or not GameManager.is_mobile_ui():
		return
	var vp: Viewport = get_viewport()
	var joy_hit_rect: Rect2 = get_joystick_preview_rect().grow(JOYSTICK_HIT_PAD)

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			# 1. Floating joystick hit area (or bottom-left half when free & in left zone)
			var in_joy_area: bool = joy_hit_rect.has_point(st.position)
			if not _spectator_active and _joystick_touch_idx == -1 and in_joy_area:
				_joystick_touch_idx = st.index
				_joystick_origin = st.position
				_joystick_pos = st.position
				_push_joystick_from_pos(st.position)
				if joystick_canvas != null:
					joystick_canvas.queue_redraw()
				if vp != null:
					vp.set_input_as_handled()
				return
			# 2. On-screen buttons (strictly deduplicated touch-first path for ActionBtn)
			var hit_btn: Button = _get_button_at_point(st.position)
			if hit_btn != null:
				_button_touch_indices[st.index] = hit_btn
				if hit_btn == action_btn and _action_btn_touch_idx == -1:
					_action_btn_touch_idx = st.index
					_last_action_touch_ms = Time.get_ticks_msec()
					hold_interact = true
					if _player != null:
						if _player.has_method("trigger_mobile_interact_press"):
							_player.call("trigger_mobile_interact_press")
						if _player.has_method("set_mobile_hold_interact"):
							_player.call("set_mobile_hold_interact", true)
					if vp != null:
						vp.set_input_as_handled()
				return
			# 3. Entire blocked camera zone (blacklisted by finger ID — can NEVER spin camera even if dragged out)
			if is_point_in_blocked_camera_zone(st.position):
				_blocked_zone_touch_indices[st.index] = true
				if vp != null:
					vp.set_input_as_handled()
				return
			# 4. Single dedicated look finger
			if _look_touch_idx == -1:
				_look_touch_idx = st.index
		else:
			if st.index == _joystick_touch_idx:
				_joystick_touch_idx = -1
				simulate_joystick_vector(Vector2.ZERO)
				if joystick_canvas != null:
					joystick_canvas.queue_redraw()
				if vp != null:
					vp.set_input_as_handled()
			elif _button_touch_indices.has(st.index):
				_button_touch_indices.erase(st.index)
				if st.index == _action_btn_touch_idx:
					_action_btn_touch_idx = -1
					_last_action_touch_ms = Time.get_ticks_msec()
					hold_interact = false
					if _player != null and _player.has_method("set_mobile_hold_interact"):
						_player.call("set_mobile_hold_interact", false)
					if vp != null:
						vp.set_input_as_handled()
			elif _blocked_zone_touch_indices.has(st.index):
				_blocked_zone_touch_indices.erase(st.index)
				if vp != null:
					vp.set_input_as_handled()
			elif st.index == _look_touch_idx:
				_look_touch_idx = -1

	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _joystick_touch_idx:
			_joystick_pos = sd.position
			_push_joystick_from_pos(sd.position)
			if joystick_canvas != null:
				joystick_canvas.queue_redraw()
			if vp != null:
				vp.set_input_as_handled()
		elif _button_touch_indices.has(sd.index) or _blocked_zone_touch_indices.has(sd.index):
			if vp != null:
				vp.set_input_as_handled()
		elif sd.index == _look_touch_idx:
			simulate_look_delta(sd.relative)


func _get_button_at_point(pt: Vector2) -> Button:
	var btns: Array[Button] = [
		pause_btn, tasks_btn, mic_ptt_btn, action_btn, drop_btn, throw_btn,
		crouch_btn, flash_btn, uv_btn, dynamo_btn, overload_btn, breath_btn,
		spec_prev_btn, spec_next_btn, spec_team_btn, spec_ping_btn, spec_ic_btn,
		_peek_left_btn, _peek_right_btn,
	]
	for b: Button in btns:
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(pt):
			return b
	for sb: Button in _spec_cam_buttons:
		if sb != null and sb.is_visible_in_tree() and sb.get_global_rect().has_point(pt):
			return sb
	return null


func _is_point_on_button(pt: Vector2) -> bool:
	return _get_button_at_point(pt) != null


func _push_joystick_from_pos(cur_pos: Vector2) -> void:
	var radius: float = get_joystick_radius()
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
	var norm_scale: float = DeviceParityManager.get_normalized_touch_scale(get_viewport_rect().size)
	var scaled: Vector2 = delta_px * GameManager.touch_sensitivity * norm_scale
	if _spectator_active:
		if _spectator != null and _spectator.has_method("apply_mobile_look_delta"):
			_spectator.call("apply_mobile_look_delta", scaled)
	else:
		if _player != null and _player.has_method("apply_mobile_look_delta"):
			_player.call("apply_mobile_look_delta", scaled)


func _on_draw_joystick() -> void:
	var radius: float = get_joystick_radius()
	var knob_r: float = clampf(JOYSTICK_KNOB_RADIUS * (radius / JOYSTICK_BASE_RADIUS), 32.0, radius * 0.48)
	var op: float = clampf(GameManager.touch_buttons_opacity, 0.30, 0.95)
	if _preview_showcase:
		var bz: Rect2 = get_blocked_camera_zone_rect()
		if bz.size.x > 4.0 and bz.size.y > 4.0:
			joystick_canvas.draw_rect(bz, Color(0.85, 0.22, 0.28, 0.14), true)
			joystick_canvas.draw_rect(bz, Color(0.95, 0.36, 0.42, 0.55), false, 3.0)
			var fnt: Font = ThemeDB.fallback_font
			if fnt != null:
				var z_lbl: String = LocalizationManager.t("tcustom_cam_locked")
				var pos_t: Vector2 = Vector2(bz.position.x + 24.0, bz.position.y + bz.size.y * 0.45)
				joystick_canvas.draw_string(fnt, pos_t, z_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.65, 0.68, 0.92))
	if _joystick_touch_idx == -1:
		var preview_center: Vector2 = get_joystick_preview_center()
		var p_alpha: float = op * (0.95 if _preview_showcase else 0.40)
		var p_col: Color = Color(0.84, 0.90, 0.96, p_alpha)
		joystick_canvas.draw_arc(preview_center, radius, 0.0, TAU, 44, p_col, 4.0 if _preview_showcase else 2.5)
		joystick_canvas.draw_circle(preview_center, radius, Color(0.05, 0.07, 0.10, p_alpha * 0.42))
		joystick_canvas.draw_circle(preview_center, knob_r, p_col)
		return
	var ring_col: Color = Color("#f5c256") if is_touch_sprinting else Color(0.88, 0.92, 0.98, minf(1.0, op + 0.18))
	joystick_canvas.draw_arc(_joystick_origin, radius, 0.0, TAU, 44, ring_col, 4.0)
	joystick_canvas.draw_circle(_joystick_origin, radius, Color(0.05, 0.07, 0.10, op * 0.50))
	if move_vector.length() > 0.08:
		var ang: float = move_vector.angle()
		joystick_canvas.draw_arc(_joystick_origin, radius - 3.0, ang - 0.55, ang + 0.55, 16, Color(0.96, 0.76, 0.34, 0.85), 6.0)
	joystick_canvas.draw_circle(_joystick_pos, knob_r, ring_col)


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
	_is_crouching_ctx = is_crouching_now
	if _peek_row != null and not _preview_showcase:
		_peek_row.visible = is_crouching_now and not in_locker and not _spectator_active
		if not _peek_row.visible and _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 0.0)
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
	_action_btn_touch_idx = -1
	_button_touch_indices.clear()
	_blocked_zone_touch_indices.clear()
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
	if _player != null and _player.has_method("set_mobile_peek_dir"):
		_player.call("set_mobile_peek_dir", 0.0)
	if VoiceManager != null:
		VoiceManager.mobile_ptt_held = false
