class_name MobileControls
extends Control

const JOYSTICK_BASE_RADIUS: float = 125.0 # 250 px base diameter (>= 240 px requirement)
const JOYSTICK_KNOB_RADIUS: float = 52.0
const JOYSTICK_HIT_PAD: float = 28.0
const JOYSTICK_DEADZONE: float = 0.12
const SPRINT_THRESHOLD: float = 0.85

signal pause_requested()
signal tasks_toggle_requested()

var safe_area: SafeAreaMargin
var joystick_canvas: Control
var gameplay_root: Control
var action_btn: Button
var action_progress: ProgressBar
var crouch_btn: Button
var flash_btn: Button
var uv_btn: Button
var dynamo_btn: Button
var overload_btn: Button
var drop_btn: Button
var throw_btn: Button
var sprint_btn: Button
var breath_btn: Button
var mic_ptt_btn: Button
var tasks_btn: Button
var peek_left_btn: Button
var peek_right_btn: Button
var spectator_bar: PanelContainer
var spec_prev_btn: Button
var spec_next_btn: Button
var spec_team_btn: Button
var spec_ping_btn: Button
var spec_ic_btn: Button

var move_vector: Vector2 = Vector2.ZERO
var is_touch_sprinting: bool = false
var sprint_locked: bool = false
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
var _player: Node = null
var _spectator: Node = null
var _spectator_active: bool = false
var _preview_showcase: bool = false
var _is_crouching_ctx: bool = false
var _current_prompt: String = ""
var _has_explicit_action_state: bool = false
var _can_interact_now: bool = false
var _action_verb_key: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("mobile_controls_ui")
	_build_ui()
	_wire_buttons()
	GameManager.app_focus_lost.connect(reset_all_touches)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.touch_layout_changed.connect(apply_button_sizes)
	LocalizationManager.language_changed.connect(_on_language_changed)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(apply_button_sizes):
		get_viewport().size_changed.connect(apply_button_sizes)
	_refresh_visibility()
	refresh_texts()


func _exit_tree() -> void:
	if GameManager != null:
		if GameManager.app_focus_lost.is_connected(reset_all_touches):
			GameManager.app_focus_lost.disconnect(reset_all_touches)
		if GameManager.state_changed.is_connected(_on_state_changed):
			GameManager.state_changed.disconnect(_on_state_changed)
		if GameManager.touch_layout_changed.is_connected(apply_button_sizes):
			GameManager.touch_layout_changed.disconnect(apply_button_sizes)
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_language_changed):
		LocalizationManager.language_changed.disconnect(_on_language_changed)
	if get_viewport() != null and get_viewport().size_changed.is_connected(apply_button_sizes):
		get_viewport().size_changed.disconnect(apply_button_sizes)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		reset_all_touches()


func _on_state_changed(ns: GameManager.GameState) -> void:
	if ns != GameManager.GameState.PLAYING:
		reset_all_touches()
	_refresh_visibility()


func _on_language_changed(_lang: String) -> void:
	refresh_texts()


func _btn_style(bg: Color, border: Color, corner: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(corner)
	sb.set_content_margin_all(4)
	return sb


func _mk_btn(parent: Node, name_s: String, txt: String, font_sz: int = 18, accent: bool = false) -> Button:
	var b: Button = Button.new()
	b.name = name_s
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_sz)
	var bg: Color = Color(0.22, 0.16, 0.05, 0.80) if accent else Color(0.05, 0.07, 0.10, 0.66)
	var br: Color = Color("#d99b26") if accent else Color(0.56, 0.64, 0.74, 0.78)
	b.add_theme_stylebox_override("normal", _btn_style(bg, br, 14 if accent else 10))
	b.add_theme_stylebox_override("hover", _btn_style(bg, br, 14 if accent else 10))
	b.add_theme_stylebox_override("pressed", _btn_style(Color(0.28, 0.19, 0.06, 0.88), Color("#f5c256"), 14 if accent else 10))
	b.add_theme_color_override("font_color", Color("#f2f6fa"))
	parent.add_child(b)
	return b


func _build_ui() -> void:
	joystick_canvas = Control.new()
	joystick_canvas.name = "JoystickCanvas"
	joystick_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	joystick_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_canvas.draw.connect(_on_draw_joystick)
	add_child(joystick_canvas)

	safe_area = SafeAreaMargin.new()
	safe_area.name = "SafeAreaMargin"
	safe_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe_area)

	gameplay_root = Control.new()
	gameplay_root.name = "GameplayRoot"
	gameplay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gameplay_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe_area.add_child(gameplay_root)

	tasks_btn = _mk_btn(gameplay_root, "TasksBtn", "TASKS", 15, false)
	mic_ptt_btn = _mk_btn(gameplay_root, "MicPttBtn", "MIC", 15, false)
	sprint_btn = _mk_btn(gameplay_root, "SprintBtn", "RUN", 18, false)
	action_btn = _mk_btn(gameplay_root, "ActionBtn", "USE", 22, true)
	action_progress = ProgressBar.new()
	action_progress.visible = false
	action_progress.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	action_progress.offset_top = -12.0
	action_progress.show_percentage = false
	action_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_btn.add_child(action_progress)

	crouch_btn = _mk_btn(gameplay_root, "CrouchBtn", "CROUCH", 16, false)
	flash_btn = _mk_btn(gameplay_root, "FlashBtn", "LIGHT", 16, false)
	uv_btn = _mk_btn(gameplay_root, "UvBtn", "UV", 16, false)
	dynamo_btn = _mk_btn(gameplay_root, "DynamoBtn", "CRANK", 14, false)
	overload_btn = _mk_btn(gameplay_root, "OverloadBtn", "PULSE", 14, false)
	drop_btn = _mk_btn(gameplay_root, "DropBtn", "DROP", 15, false)
	throw_btn = _mk_btn(gameplay_root, "ThrowBtn", "THROW", 15, false)
	peek_left_btn = _mk_btn(gameplay_root, "PeekLeftBtn", "<", 28, false)
	peek_right_btn = _mk_btn(gameplay_root, "PeekRightBtn", ">", 28, false)
	breath_btn = _mk_btn(gameplay_root, "BreathBtn", "BREATH", 18, false)
	breath_btn.add_theme_stylebox_override("normal", _btn_style(Color(0.06, 0.16, 0.24, 0.86), Color("#5fbbe8"), 12))

	drop_btn.visible = false
	throw_btn.visible = false
	peek_left_btn.visible = false
	peek_right_btn.visible = false
	breath_btn.visible = false
	action_btn.visible = false

	# Spectator bar
	spectator_bar = PanelContainer.new()
	spectator_bar.name = "SpectatorTouchBar"
	spectator_bar.visible = false
	spectator_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	spectator_bar.offset_left = 12.0
	spectator_bar.offset_right = -12.0
	spectator_bar.offset_top = -102.0
	spectator_bar.offset_bottom = -8.0
	spectator_bar.add_theme_stylebox_override("panel", _btn_style(Color(0.03, 0.045, 0.068, 0.88), Color("#24b8d6"), 8))
	safe_area.add_child(spectator_bar)

	var sh: HBoxContainer = HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	spectator_bar.add_child(sh)
	spec_prev_btn = _mk_btn(sh, "PrevBtn", "< CAM", 18, false)
	spec_next_btn = _mk_btn(sh, "NextBtn", "CAM >", 18, false)
	spec_team_btn = _mk_btn(sh, "TeamBtn", "TEAM", 17, false)
	spec_ping_btn = _mk_btn(sh, "PingBtn", "PING", 17, false)
	spec_ic_btn = _mk_btn(sh, "IntercomBtn", "CALL", 17, false)
	for sb: Button in [spec_prev_btn, spec_next_btn]:
		sb.custom_minimum_size = Vector2(120.0, 84.0)
	for sb2: Button in [spec_team_btn, spec_ping_btn, spec_ic_btn]:
		sb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb2.custom_minimum_size = Vector2(110.0, 84.0)


func _wire_buttons() -> void:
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
	sprint_btn.pressed.connect(func() -> void:
		sprint_locked = not sprint_locked
		sprint_btn.modulate = Color("#f5c256") if sprint_locked else Color.WHITE
		is_touch_sprinting = sprint_locked or (-move_vector.y > SPRINT_THRESHOLD and move_vector.length() > SPRINT_THRESHOLD)
		if _player != null and _player.has_method("set_mobile_move_vector"):
			_player.call("set_mobile_move_vector", move_vector, is_touch_sprinting)
	)
	crouch_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_crouch_toggle"):
			_player.call("trigger_mobile_crouch_toggle")
	)
	flash_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_flashlight_toggle"):
			_player.call("trigger_mobile_flashlight_toggle")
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
	drop_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_drop"):
			_player.call("trigger_mobile_drop")
	)
	throw_btn.pressed.connect(func() -> void:
		if _player != null and _player.has_method("trigger_mobile_throw"):
			_player.call("trigger_mobile_throw")
	)
	peek_left_btn.button_down.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", -1.0)
	)
	peek_left_btn.button_up.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 0.0)
	)
	peek_right_btn.button_down.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 1.0)
	)
	peek_right_btn.button_up.connect(func() -> void:
		if _player != null and _player.has_method("set_mobile_peek_dir"):
			_player.call("set_mobile_peek_dir", 0.0)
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
	action_btn.button_down.connect(func() -> void:
		if _action_btn_touch_idx != -1 or (Time.get_ticks_msec() - _last_action_touch_ms) < 400:
			return
		hold_interact = true
		if _player != null:
			if _player.has_method("trigger_mobile_interact_press"):
				_player.call("trigger_mobile_interact_press")
			if _player.has_method("set_mobile_hold_interact"):
				_player.call("set_mobile_hold_interact", true)
	)
	action_btn.button_up.connect(func() -> void:
		if _action_btn_touch_idx != -1 or (Time.get_ticks_msec() - _last_action_touch_ms) < 400:
			return
		hold_interact = false
		if _player != null and _player.has_method("set_mobile_hold_interact"):
			_player.call("set_mobile_hold_interact", false)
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


func setup(player_node: Node, spectator_node: Node) -> void:
	_player = player_node
	_spectator = spectator_node
	_refresh_visibility()


func refresh_texts() -> void:
	tasks_btn.text = LocalizationManager.t("mob_tasks")
	mic_ptt_btn.text = LocalizationManager.t("mob_mic")
	sprint_btn.text = LocalizationManager.t("mob_sprint")
	crouch_btn.text = LocalizationManager.t("mob_crouch")
	flash_btn.text = LocalizationManager.t("mob_light")
	uv_btn.text = LocalizationManager.t("mob_uv")
	dynamo_btn.text = LocalizationManager.t("mob_dynamo")
	overload_btn.text = LocalizationManager.t("mob_flash")
	drop_btn.text = LocalizationManager.t("mob_drop")
	throw_btn.text = LocalizationManager.t("mob_throw")
	breath_btn.text = LocalizationManager.t("mob_breath")
	spec_prev_btn.text = "< " + LocalizationManager.t("mob_cam")
	spec_next_btn.text = LocalizationManager.t("mob_cam") + " >"
	spec_team_btn.text = LocalizationManager.t("mob_team")
	spec_ping_btn.text = LocalizationManager.t("mob_ping")
	spec_ic_btn.text = LocalizationManager.t("mob_intercom")


func _refresh_visibility() -> void:
	var is_mob: bool = PlatformRouter.is_mobile() or GameManager.is_mobile_ui()
	var show_ui: bool = _preview_showcase or (is_mob and (GameManager.current_state == GameManager.GameState.PLAYING or _spectator_active))
	visible = show_ui
	if gameplay_root != null:
		gameplay_root.visible = show_ui and (not _spectator_active or _preview_showcase)
	if spectator_bar != null:
		spectator_bar.visible = show_ui and _spectator_active and not _preview_showcase
	if mic_ptt_btn != null and VoiceManager != null:
		mic_ptt_btn.visible = _preview_showcase or (VoiceManager.get_mic_mode() == VoiceManager.MODE_PTT)
	apply_button_sizes()


func _place(b: Button, pos: Vector2, sz: Vector2) -> void:
	if b == null:
		return
	b.position = pos
	b.size = sz
	b.custom_minimum_size = sz


func apply_button_sizes() -> void:
	if gameplay_root == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(2400.0, 1080.0)
	var m_l: float = float(safe_area.get_theme_constant("margin_left")) if safe_area != null else 20.0
	var m_r: float = float(safe_area.get_theme_constant("margin_right")) if safe_area != null else 20.0
	var m_t: float = float(safe_area.get_theme_constant("margin_top")) if safe_area != null else 18.0
	var m_b: float = float(safe_area.get_theme_constant("margin_bottom")) if safe_area != null else 18.0
	var w: float = maxf(640.0, vp.x - m_l - m_r)
	var h: float = maxf(360.0, vp.y - m_t - m_b)
	var op: float = clampf(GameManager.touch_buttons_opacity, 0.30, 0.95)
	gameplay_root.modulate.a = op

	# Ergonomic non-overlapping arc layout verified on 2400x1080 & 2712x1220:
	# Defaults (touch_action_scale=1.15, touch_controls_scale=1.10) yield act=142, pri=108, sec=94, sprint=104.
	var cs_ratio: float = clampf(GameManager.touch_controls_scale / 1.10, 0.77, 1.64)
	var as_ratio: float = clampf(GameManager.touch_action_scale / 1.15, 0.74, 1.57)
	var gap: float = 14.0
	var max_cluster_w: float = w * 0.44
	var max_cluster_h: float = h * 0.62
	var raw_w: float = maxf(142.0 * as_ratio + 108.0 * cs_ratio * 2.0 + gap * 2.0 + 12.0, 94.0 * cs_ratio * 4.0 + gap * 3.0 + 12.0)
	var raw_h: float = 142.0 * as_ratio + 94.0 * cs_ratio * 2.0 + gap * 2.0 + 12.0
	var fit: float = minf(1.0, minf(max_cluster_w / maxf(1.0, raw_w), max_cluster_h / maxf(1.0, raw_h)))
	var act_s: float = maxf(136.0 if as_ratio >= 0.99 else 96.0, round(142.0 * as_ratio * fit))
	var pri_s: float = maxf(104.0 if cs_ratio >= 0.99 else 72.0, round(108.0 * cs_ratio * fit))
	var sec_s: float = maxf(94.0 if cs_ratio >= 0.99 else 64.0, round(94.0 * cs_ratio * fit))
	var spr_s: float = maxf(104.0 if cs_ratio >= 0.99 else 72.0, round(104.0 * cs_ratio * fit))
	if absf(cs_ratio - 1.0) < 0.01:
		pri_s = 108.0
		sec_s = 94.0
		spr_s = 104.0
	if absf(as_ratio - 1.0) < 0.01:
		act_s = 142.0

	# Right cluster (bottom-right)
	_place(action_btn, Vector2(w - act_s - 12.0, h - act_s - 12.0), Vector2(act_s, act_s))
	_place(flash_btn, Vector2(w - act_s - pri_s - 12.0 - gap, h - pri_s - 12.0), Vector2(pri_s, pri_s))
	_place(crouch_btn, Vector2(w - act_s - pri_s * 2.0 - 12.0 - gap * 2.0, h - pri_s - 12.0), Vector2(pri_s, pri_s))

	_place(uv_btn, Vector2(w - sec_s - 12.0, h - act_s - sec_s - 12.0 - gap), Vector2(sec_s, sec_s))
	_place(dynamo_btn, Vector2(w - sec_s * 2.0 - 12.0 - gap, h - act_s - sec_s - 12.0 - gap), Vector2(sec_s, sec_s))
	_place(overload_btn, Vector2(w - sec_s * 3.0 - 12.0 - gap * 2.0, h - act_s - sec_s - 12.0 - gap), Vector2(sec_s, sec_s))

	# Carry + Peek stacked cleanly ABOVE secondary row (0 overlap!)
	var row3_y: float = h - act_s - sec_s - 12.0 - gap * 2.0 - sec_s
	_place(drop_btn, Vector2(w - sec_s * 2.0 - 12.0 - gap, row3_y), Vector2(sec_s, sec_s))
	_place(throw_btn, Vector2(w - sec_s - 12.0, row3_y), Vector2(sec_s, sec_s))
	_place(peek_left_btn, Vector2(w - sec_s * 3.0 - 12.0 - gap * 2.0 - sec_s - gap, row3_y), Vector2(sec_s, sec_s))
	_place(peek_right_btn, Vector2(w - sec_s * 3.0 - 12.0 - gap * 2.0, row3_y), Vector2(sec_s, sec_s))

	# Breath button centered above right cluster
	_place(breath_btn, Vector2(w * 0.5 - 120.0, h - 110.0), Vector2(240.0, 94.0))

	# Left cluster: SPRINT toggle neatly above-right of 250px joystick
	var joy_d: float = get_joystick_diameter()
	_place(sprint_btn, Vector2(joy_d + 24.0, h - spr_s - 20.0), Vector2(spr_s, spr_s))

	# Top-center-left compact TASKS & MIC buttons (strictly clear of MobileHUD top-right BOOK & PAUSE!)
	_place(tasks_btn, Vector2(w - 310.0, 6.0), Vector2(114.0, 78.0))
	_place(mic_ptt_btn, Vector2(w - 434.0, 6.0), Vector2(112.0, 78.0))

	if joystick_canvas != null:
		joystick_canvas.queue_redraw()


func get_joystick_radius() -> float:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(2400.0, 1080.0)
	var raw_r: float = JOYSTICK_BASE_RADIUS * clampf(GameManager.touch_joystick_scale, 0.96, 1.45)
	return clampf(raw_r, 120.0, minf(vp.x * 0.14, vp.y * 0.24))


func get_joystick_diameter() -> float:
	return get_joystick_radius() * 2.0


func get_joystick_preview_center() -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(2400.0, 1080.0)
	var r: float = get_joystick_radius()
	var m_l: float = float(safe_area.get_theme_constant("margin_left")) if safe_area != null else 20.0
	var m_b: float = float(safe_area.get_theme_constant("margin_bottom")) if safe_area != null else 18.0
	return Vector2(m_l + r + 18.0, vp.y - m_b - r - 18.0)


func get_joystick_preview_rect() -> Rect2:
	var r: float = get_joystick_radius()
	var c: Vector2 = get_joystick_preview_center()
	return Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))


func get_active_button_rects() -> Dictionary:
	var out: Dictionary = {}
	var map: Dictionary = {
		"action": action_btn,
		"crouch": crouch_btn,
		"flash": flash_btn,
		"uv": uv_btn,
		"dynamo": dynamo_btn,
		"overload": overload_btn,
		"drop": drop_btn,
		"throw": throw_btn,
		"sprint": sprint_btn,
		"peek_l": peek_left_btn,
		"peek_r": peek_right_btn,
		"breath": breath_btn,
		"tasks": tasks_btn,
		"mic": mic_ptt_btn,
	}
	for k: Variant in map.keys():
		var b: Button = map[k] as Button
		if b != null and b.visible:
			out[str(k)] = b.get_global_rect()
	return out


func is_point_in_blocked_camera_zone(pos: Vector2) -> bool:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0:
		vp_size = Vector2(2400.0, 1080.0)
	var zone: int = GameManager.touch_camera_block_zone if GameManager != null else 0
	match zone:
		0: return pos.x < vp_size.x * 0.50
		1: return pos.x < vp_size.x * 0.60
		2: return pos.x >= vp_size.x * 0.50
		_: return false


func get_blocked_camera_zone_rect() -> Rect2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 10.0:
		vp_size = Vector2(2400.0, 1080.0)
	var zone: int = GameManager.touch_camera_block_zone if GameManager != null else 0
	match zone:
		0: return Rect2(0.0, 0.0, vp_size.x * 0.50, vp_size.y)
		1: return Rect2(0.0, 0.0, vp_size.x * 0.60, vp_size.y)
		2: return Rect2(vp_size.x * 0.50, 0.0, vp_size.x * 0.50, vp_size.y)
		_: return Rect2()


func is_touch_owned_by_controls(idx: int) -> bool:
	return idx == _joystick_touch_idx or _button_touch_indices.has(idx) or _blocked_zone_touch_indices.has(idx)


func _input(event: InputEvent) -> void:
	if _preview_showcase or not visible or not (PlatformRouter.is_mobile() or GameManager.is_mobile_ui()):
		return
	var vp: Viewport = get_viewport()
	var joy_hit: Rect2 = get_joystick_preview_rect().grow(JOYSTICK_HIT_PAD)
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if not _spectator_active and _joystick_touch_idx == -1 and joy_hit.has_point(st.position):
				_joystick_touch_idx = st.index
				_joystick_origin = st.position
				_joystick_pos = st.position
				_push_joystick(st.position)
				if joystick_canvas != null:
					joystick_canvas.queue_redraw()
				if vp != null:
					vp.set_input_as_handled()
				return
			var hb: Button = _hit_button(st.position)
			if hb != null:
				_button_touch_indices[st.index] = hb
				if hb == action_btn and _action_btn_touch_idx == -1:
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
			if is_point_in_blocked_camera_zone(st.position):
				_blocked_zone_touch_indices[st.index] = true
				if vp != null:
					vp.set_input_as_handled()
				return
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
			_push_joystick(sd.position)
			if joystick_canvas != null:
				joystick_canvas.queue_redraw()
			if vp != null:
				vp.set_input_as_handled()
		elif _button_touch_indices.has(sd.index) or _blocked_zone_touch_indices.has(sd.index):
			if vp != null:
				vp.set_input_as_handled()
		elif sd.index == _look_touch_idx:
			simulate_look_delta(sd.relative)


func _hit_button(pt: Vector2) -> Button:
	for b: Button in [action_btn, crouch_btn, flash_btn, uv_btn, dynamo_btn, overload_btn, drop_btn, throw_btn, sprint_btn, peek_left_btn, peek_right_btn, breath_btn, tasks_btn, mic_ptt_btn, spec_prev_btn, spec_next_btn, spec_team_btn, spec_ping_btn, spec_ic_btn]:
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(pt):
			return b
	return null


func _push_joystick(cur: Vector2) -> void:
	var r: float = get_joystick_radius()
	var off: Vector2 = cur - _joystick_origin
	if off.length() > r:
		off = off.normalized() * r
		_joystick_pos = _joystick_origin + off
	var norm: Vector2 = off / maxf(1.0, r)
	if norm.length() < JOYSTICK_DEADZONE:
		norm = Vector2.ZERO
	simulate_joystick_vector(norm)


func simulate_joystick_vector(vec: Vector2) -> void:
	move_vector = vec.limit_length(1.0)
	is_touch_sprinting = sprint_locked or (-move_vector.y > SPRINT_THRESHOLD and move_vector.length() > SPRINT_THRESHOLD)
	if _player != null and _player.has_method("set_mobile_move_vector"):
		_player.call("set_mobile_move_vector", move_vector, is_touch_sprinting)


func simulate_look_delta(delta_px: Vector2) -> void:
	var norm_s: float = DeviceParityManager.get_normalized_touch_scale(get_viewport_rect().size)
	var scaled: Vector2 = delta_px * GameManager.touch_sensitivity * norm_s
	if _spectator_active:
		if _spectator != null and _spectator.has_method("apply_mobile_look_delta"):
			_spectator.call("apply_mobile_look_delta", scaled)
	elif _player != null and _player.has_method("apply_mobile_look_delta"):
		_player.call("apply_mobile_look_delta", scaled)


func _on_draw_joystick() -> void:
	var r: float = get_joystick_radius()
	var op: float = clampf(GameManager.touch_buttons_opacity, 0.30, 0.95)
	var center: Vector2 = get_joystick_preview_center() if _joystick_touch_idx == -1 else _joystick_origin
	var knob: Vector2 = center if _joystick_touch_idx == -1 else _joystick_pos
	var col: Color = Color("#f5c256") if is_touch_sprinting else Color(0.86, 0.92, 0.98, op)
	joystick_canvas.draw_arc(center, r, 0.0, TAU, 44, col, 3.5)
	joystick_canvas.draw_circle(center, r, Color(0.04, 0.06, 0.09, op * 0.44))
	joystick_canvas.draw_circle(knob, JOYSTICK_KNOB_RADIUS, col)


func set_preview_showcase(enabled: bool) -> void:
	_preview_showcase = enabled
	for b: Button in [action_btn, crouch_btn, flash_btn, uv_btn, dynamo_btn, overload_btn, drop_btn, throw_btn, sprint_btn, peek_left_btn, peek_right_btn, breath_btn, tasks_btn, mic_ptt_btn]:
		if b != null:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE if enabled else Control.MOUSE_FILTER_STOP
			if enabled:
				b.visible = true
	if enabled:
		visible = true
		apply_button_sizes()
	else:
		drop_btn.visible = false
		throw_btn.visible = false
		peek_left_btn.visible = _is_crouching_ctx
		peek_right_btn.visible = _is_crouching_ctx
		breath_btn.visible = false
		if _has_explicit_action_state:
			action_btn.visible = _can_interact_now and not _spectator_active
			action_btn.disabled = not _can_interact_now
		else:
			action_btn.visible = _current_prompt != ""
		_refresh_visibility()


func set_action_button_state(can_act: bool, verb_key: String) -> void:
	_has_explicit_action_state = true
	_can_interact_now = can_act
	_action_verb_key = verb_key
	if action_btn != null:
		var show_btn: bool = can_act and (not _spectator_active)
		action_btn.visible = show_btn or _preview_showcase
		action_btn.disabled = (not can_act) and (not _preview_showcase)
		if verb_key != "":
			action_btn.text = LocalizationManager.t(verb_key)


func set_prompt_text(prompt: String) -> void:
	_current_prompt = prompt
	if _has_explicit_action_state:
		return
	if prompt == "" or _spectator_active:
		action_btn.visible = false
		return
	var low: String = prompt.to_lower()
	if "уже проверен" in low or "already scanned" in low or "сначала проверьте" in low or "scan first" in low or "положите целевой" in low or "target crate" in low or "нужен целевой" in low:
		action_btn.visible = false
		action_btn.disabled = true
		return
	var key: String = "mob_act_use"
	if "прервать" in low or "cancel" in low:
		key = "mob_act_cancel_scan"
	elif ("забрать" in low or "pick up" in low) and ("скан" in low or "scan" in low or "%" in low):
		key = "mob_act_cancel_scan"
	elif "забрать" in low or "pick up" in low:
		key = "mob_act_pickup"
	elif "сдать" in low or "deliver" in low or "drop" in low or "chute" in low or "приёмник" in low:
		key = "mob_act_deliver"
	elif "подтвер" in low or "провер" in low or "verify" in low or "confirm" in low:
		key = "mob_act_verify"
	elif "полож" in low or "place" in low or "помест" in low:
		key = "mob_act_place_scan"
	elif "шкаф" in low or "locker" in low or "hide" in low or "спрят" in low:
		key = "mob_act_hide"
	elif "руковод" in low or "manual" in low or "read" in low or "log" in low:
		key = "mob_act_read"
	elif "подня" in low or "взя" in low or "take" in low or "pick" in low:
		key = "mob_act_take"
	elif "держ" in low or "hold" in low or "вентил" in low or "valve" in low or "clamp" in low:
		key = "mob_act_hold"
	elif "откр" in low or "open" in low or "закры" in low or "close" in low:
		key = "mob_act_open"
	elif "скан" in low or "scan" in low:
		key = "mob_act_scan"
	action_btn.visible = true
	action_btn.disabled = false
	action_btn.text = LocalizationManager.t(key)


func set_hold_progress(progress: float) -> void:
	if action_progress != null:
		action_progress.visible = progress >= 0.0 and progress <= 1.0
		if action_progress.visible:
			action_progress.value = progress * 100.0


func set_context_state(carrying_crate: bool, carrying_beacon: bool, in_locker: bool, inspecting_locker: bool, battery_pct: float, is_crouching_now: bool, is_uv: bool, flash_cd: float) -> void:
	drop_btn.visible = (carrying_crate or carrying_beacon) and not in_locker
	throw_btn.visible = carrying_crate and not carrying_beacon and not in_locker
	breath_btn.visible = inspecting_locker
	crouch_btn.modulate = Color("#70f09c") if is_crouching_now else Color.WHITE
	_is_crouching_ctx = is_crouching_now
	peek_left_btn.visible = is_crouching_now and not in_locker and not _spectator_active
	peek_right_btn.visible = is_crouching_now and not in_locker and not _spectator_active
	uv_btn.modulate = Color("#c89bff") if is_uv else Color.WHITE
	dynamo_btn.modulate = Color("#f5c256") if battery_pct < 35.0 else Color.WHITE
	overload_btn.text = LocalizationManager.t("mob_flash") if flash_cd <= 0.05 else ("%ds" % int(ceil(flash_cd)))


func set_spectator_mode(info: Dictionary) -> void:
	_spectator_active = bool(info.get("active", false))
	_refresh_visibility()


func reset_all_touches() -> void:
	_joystick_touch_idx = -1
	_look_touch_idx = -1
	_action_btn_touch_idx = -1
	_button_touch_indices.clear()
	_blocked_zone_touch_indices.clear()
	move_vector = Vector2.ZERO
	sprint_locked = false
	is_touch_sprinting = false
	hold_interact = false
	hold_breath = false
	hold_dynamo = false
	hold_ptt = false
	if sprint_btn != null:
		sprint_btn.modulate = Color.WHITE
	if joystick_canvas != null:
		joystick_canvas.queue_redraw()
	if _player != null and _player.has_method("reset_mobile_inputs"):
		_player.call("reset_mobile_inputs")
	if VoiceManager != null:
		VoiceManager.mobile_ptt_held = false
