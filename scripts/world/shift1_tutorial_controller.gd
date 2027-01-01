class_name Shift1TutorialController
extends Node3D

signal step_changed(step_idx: int, step_id: String, title_text: String, body_text: String)
signal tutorial_finished(skipped: bool)

enum Step {
	MOVEMENT_AND_FLASHLIGHT = 0,
	PICKUP_CRATE = 1,
	SCAN_CRATE = 2,
	DELIVER_CRATE = 3,
	STEALTH_AND_LOCKER = 4,
	TOOLS_AND_UTILITIES = 5,
	EVACUATION = 6,
	COMPLETED = 7,
}

const STEP_IDS: Array[String] = [
	"MOVEMENT_AND_FLASHLIGHT",
	"PICKUP_CRATE",
	"SCAN_CRATE",
	"DELIVER_CRATE",
	"STEALTH_AND_LOCKER",
	"TOOLS_AND_UTILITIES",
	"EVACUATION",
	"COMPLETED",
]

static var _marker_tex: ImageTexture = null

var current_step: int = Step.COMPLETED
var active: bool = false
var _player: Node3D = null
var _warehouse: Node = null
var _banner: Control = null
var _marker_root: Node3D = null
var _marker_sprite: Sprite3D = null
var _marker_lbl: Label3D = null
var _check_timer: float = 0.0
var _start_pos: Vector3 = Vector3.ZERO
var _moved_ok: bool = false
var _flash_toggled_ok: bool = false
var _last_flash_state: bool = true
var _last_dist_int: int = -1
var _target_pos: Vector3 = Vector3.ZERO
var _has_target: bool = false


static func _get_diamond_texture() -> ImageTexture:
	if _marker_tex != null:
		return _marker_tex
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = 15.5
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = absf(float(x) - c) + absf(float(y) - c)
			if d <= 12.0 and d >= 7.0:
				img.set_pixel(x, y, Color(0.96, 0.76, 0.24, 0.95))
			elif d < 7.0:
				img.set_pixel(x, y, Color(0.96, 0.76, 0.24, 0.28))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_marker_tex = ImageTexture.create_from_image(img)
	return _marker_tex


func _ready() -> void:
	add_to_group("shift1_tutorial")
	_build_marker()


func _build_marker() -> void:
	_marker_root = Node3D.new()
	_marker_root.name = "TutorialMarker3D"
	_marker_root.visible = false
	add_child(_marker_root)

	_marker_sprite = Sprite3D.new()
	_marker_sprite.texture = _get_diamond_texture()
	_marker_sprite.pixel_size = 0.016
	_marker_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker_sprite.no_depth_test = true
	_marker_sprite.shaded = false
	_marker_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker_root.add_child(_marker_sprite)

	_marker_lbl = Label3D.new()
	_marker_lbl.position = Vector3(0.0, 0.42, 0.0)
	_marker_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker_lbl.no_depth_test = true
	_marker_lbl.font_size = 44
	_marker_lbl.pixel_size = 0.0065
	_marker_lbl.modulate = Color("#f5d27a")
	_marker_lbl.outline_modulate = Color(0.04, 0.05, 0.08, 0.95)
	_marker_lbl.outline_size = 8
	_marker_root.add_child(_marker_lbl)


func setup(player_node: Node3D, warehouse_node: Node, banner_node: Control, force_start: bool = false) -> void:
	_player = player_node
	_warehouse = warehouse_node
	_banner = banner_node
	if _banner != null:
		if _banner.has_signal("skip_requested") and not _banner.is_connected("skip_requested", skip_tutorial):
			_banner.connect("skip_requested", skip_tutorial)
	var should_run: bool = force_start or (GameManager.shift_level == 1 and not GameManager.tutorial_completed)
	if not should_run:
		active = false
		current_step = Step.COMPLETED
		if _marker_root != null:
			_marker_root.visible = false
		if _banner != null and _banner.has_method("hide_banner"):
			_banner.call("hide_banner")
		return
	start_tutorial()


func start_tutorial() -> void:
	active = true
	current_step = Step.MOVEMENT_AND_FLASHLIGHT
	_moved_ok = false
	_flash_toggled_ok = false
	if _player != null:
		_start_pos = _player.global_position
		_last_flash_state = bool(_player.get("flashlight_on")) if _player.get("flashlight_on") != null else true
	_enter_step(Step.MOVEMENT_AND_FLASHLIGHT)


func skip_tutorial() -> void:
	if not active and current_step == Step.COMPLETED:
		return
	active = false
	current_step = Step.COMPLETED
	_has_target = false
	if _marker_root != null:
		_marker_root.visible = false
	if _banner != null and _banner.has_method("hide_banner"):
		_banner.call("hide_banner")
	GameManager.set_tutorial_completed(true)
	tutorial_finished.emit(true)


func advance_step_for_test() -> int:
	if not active:
		return current_step
	var nxt: int = current_step + 1
	if nxt >= Step.COMPLETED:
		_complete_tutorial()
	else:
		_enter_step(nxt)
	return current_step


func _complete_tutorial() -> void:
	active = false
	current_step = Step.COMPLETED
	_has_target = false
	if _marker_root != null:
		_marker_root.visible = false
	if _banner != null and _banner.has_method("hide_banner"):
		_banner.call("hide_banner")
	GameManager.set_tutorial_completed(true)
	tutorial_finished.emit(false)


func _format_hints(raw: String) -> String:
	var out: String = raw
	var tokens: Dictionary = {
		"{MOVE}": "move", "{LOOK}": "look", "{FLASH}": "flash",
		"{ACT}": "act", "{DROP}": "drop", "{THROW}": "throw",
		"{CROUCH}": "crouch", "{SPRINT}": "sprint", "{BREATH}": "breath",
		"{UV}": "uv", "{PULSE}": "pulse", "{CRANK}": "crank",
		"{PEEK}": "peek", "{BOOK}": "book", "{TASKS}": "tasks",
	}
	for tok: String in tokens.keys():
		if out.find(tok) != -1:
			out = out.replace(tok, PlatformRouter.get_action_hint(str(tokens[tok])))
	if PlatformRouter.is_mobile():
		out = PlatformRouter.sanitize_mobile_text(out)
	return out


func _get_step_texts(idx: int) -> Dictionary:
	var t_key: String = "tut_s%d_title" % (idx + 1)
	var b_key: String = "tut_s%d_body" % (idx + 1)
	var t_txt: String = LocalizationManager.t(t_key)
	var b_txt: String = LocalizationManager.t(b_key)
	if t_txt == t_key:
		t_txt = STEP_IDS[clampi(idx, 0, STEP_IDS.size() - 1)]
	if b_txt == b_key:
		b_txt = STEP_IDS[clampi(idx, 0, STEP_IDS.size() - 1)]
	return {
		"title": _format_hints(t_txt),
		"body": _format_hints(b_txt),
	}


func _resolve_target_for_step(idx: int) -> void:
	_has_target = false
	if _warehouse == null:
		return
	var node: Node3D = null
	match idx:
		Step.PICKUP_CRATE:
			node = _warehouse.get_node_or_null("Crate_box_a14") as Node3D
			if node == null and get_tree() != null:
				for cc_n: Node in get_tree().get_nodes_in_group("cargo_crates"):
					if is_instance_valid(cc_n) and str(cc_n.get("task_id")) == "box_a14" and cc_n is Node3D:
						node = cc_n as Node3D
						break
		Step.SCAN_CRATE:
			node = _warehouse.get_node_or_null("ScanningDesk") as Node3D
		Step.DELIVER_CRATE:
			node = _warehouse.get_node_or_null("CargoReceiver_0") as Node3D
		Step.STEALTH_AND_LOCKER:
			node = _warehouse.get_node_or_null("Locker_1") as Node3D
		Step.TOOLS_AND_UTILITIES:
			node = _warehouse.get_node_or_null("ManualBook") as Node3D
		Step.EVACUATION:
			node = _warehouse.get_node_or_null("ExitAirlock") as Node3D
		_:
			node = null
	if node != null:
		_has_target = true
		_target_pos = node.global_position + Vector3(0.0, 2.15, 0.0)
	if _marker_root != null:
		_marker_root.visible = _has_target
		if _has_target:
			_marker_root.global_position = _target_pos
			_last_dist_int = -1


func _enter_step(idx: int) -> void:
	current_step = idx
	_resolve_target_for_step(idx)
	var txts: Dictionary = _get_step_texts(idx)
	var sid: String = STEP_IDS[clampi(idx, 0, STEP_IDS.size() - 1)]
	if _banner != null and _banner.has_method("show_step"):
		_banner.call("show_step", idx + 1, 7, str(txts["title"]), str(txts["body"]))
	step_changed.emit(idx, sid, str(txts["title"]), str(txts["body"]))


func get_step_id() -> String:
	return STEP_IDS[clampi(current_step, 0, STEP_IDS.size() - 1)]


func get_banner_text() -> String:
	if _banner != null and _banner.has_method("get_full_text"):
		return str(_banner.call("get_full_text"))
	return ""


func _process(delta: float) -> void:
	if not active or current_step >= Step.COMPLETED:
		return
	var dt: float = minf(delta, 0.05)
	_check_timer += dt
	if _check_timer < 0.125: # 8 Hz check (< 0.05 ms CPU!)
		return
	_check_timer = 0.0

	if _has_target and _player != null and is_instance_valid(_player) and _marker_lbl != null:
		var d_int: int = int(round(_player.global_position.distance_to(_target_pos)))
		if d_int != _last_dist_int:
			_last_dist_int = d_int
			_marker_lbl.text = "%d m" % d_int

	if _player == null or not is_instance_valid(_player):
		return

	match current_step:
		Step.MOVEMENT_AND_FLASHLIGHT:
			if _player.global_position.distance_squared_to(_start_pos) >= 9.0:
				_moved_ok = true
			var fl_now: bool = bool(_player.get("flashlight_on")) if _player.get("flashlight_on") != null else true
			if fl_now != _last_flash_state:
				_flash_toggled_ok = true
			if _moved_ok and _flash_toggled_ok:
				_enter_step(Step.PICKUP_CRATE)
		Step.PICKUP_CRATE:
			if _player.has_method("get_carried_crate") and _player.call("get_carried_crate") != null:
				_enter_step(Step.SCAN_CRATE)
		Step.SCAN_CRATE:
			var scanned_done: bool = false
			if TaskManager.get_completed_count() >= 1:
				scanned_done = true
			elif _warehouse != null:
				var desk: Node = _warehouse.get_node_or_null("ScanningDesk")
				if desk != null and int(desk.get("desk_state")) == 3:
					scanned_done = true
			if not scanned_done and _player.has_method("get_carried_crate"):
				var cc: Node = _player.call("get_carried_crate") as Node
				if cc != null and bool(cc.get("is_scanned")):
					scanned_done = true
			if scanned_done:
				_enter_step(Step.DELIVER_CRATE)
		Step.DELIVER_CRATE:
			if TaskManager.get_completed_count() >= 1:
				_enter_step(Step.STEALTH_AND_LOCKER)
		Step.STEALTH_AND_LOCKER:
			var cr: bool = bool(_player.get("is_crouching")) if _player.get("is_crouching") != null else false
			var lk: bool = bool(_player.get("in_locker")) if _player.get("in_locker") != null else false
			if cr or lk:
				_enter_step(Step.TOOLS_AND_UTILITIES)
		Step.TOOLS_AND_UTILITIES:
			var uv_on: bool = bool(_player.get("is_uv_mode")) if _player.get("is_uv_mode") != null else false
			if uv_on:
				_enter_step(Step.EVACUATION)
		Step.EVACUATION:
			if TaskManager.are_all_tasks_done():
				_complete_tutorial()
