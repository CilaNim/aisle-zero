class_name SpectatorController
extends Node3D

signal spectator_state_updated(info: Dictionary)

const PING_COOLDOWN_SEC: float = 8.0
const PAN_MAX_YAW_RAD: float = deg_to_rad(22.0)
const TILT_MAX_PITCH_RAD: float = deg_to_rad(14.0)

const CAMERAS: Array[Dictionary] = [
	{"code": "CAM-01", "label": "SECURITY POST", "zone_id": "", "pos": Vector3(1.2, 4.8, 1.2), "look": Vector3(6.5, 1.2, 6.5)},
	{"code": "CAM-02", "label": "AISLE 00", "zone_id": "", "pos": Vector3(23.25, 5.2, 2.2), "look": Vector3(23.25, 1.2, 20.0)},
	{"code": "CAM-03", "label": "SECTOR A", "zone_id": "sector_a", "pos": Vector3(12.2, 5.0, 14.5), "look": Vector3(19.0, 1.2, 16.0)},
	{"code": "CAM-04", "label": "PACKING BAY", "zone_id": "packing_bay", "pos": Vector3(46.2, 5.0, 3.2), "look": Vector3(41.5, 1.0, 12.5)},
	{"code": "CAM-05", "label": "BREAKER ROOM", "zone_id": "", "pos": Vector3(12.8, 4.8, 35.8), "look": Vector3(3.5, 1.2, 42.0)},
	{"code": "CAM-06", "label": "COLD STORAGE", "zone_id": "cold_storage", "pos": Vector3(46.2, 5.0, 46.2), "look": Vector3(28.0, 1.2, 41.0)},
]

var spectator_camera: Camera3D = null
var night_vision_light: SpotLight3D = null

var _active: bool = false
var _helmet_mode: bool = false
var _cam_idx: int = 1 # Start at CAM-02 AISLE 00
var _teammate_idx: int = 0
var _pan_yaw: float = 0.0
var _tilt_pitch: float = 0.0
var _ping_cd: float = 0.0
var _warehouse: Node = null
var _local_player: Node3D = null
var _emit_timer: float = 0.0


func _ready() -> void:
	spectator_camera = Camera3D.new()
	spectator_camera.name = "SpectatorCamera"
	spectator_camera.fov = 76.0
	spectator_camera.far = 36.0 if GameManager.is_mobile_ui() else 75.0
	spectator_camera.current = false
	add_child(spectator_camera)

	# Client-only shadowless night vision light (0 shadows, 0 extra SubViewports)
	night_vision_light = SpotLight3D.new()
	night_vision_light.name = "SpectatorNightVision"
	night_vision_light.light_color = Color("#82cf9a")
	night_vision_light.light_energy = 1.5
	night_vision_light.shadow_enabled = false
	night_vision_light.spot_angle = 88.0
	night_vision_light.spot_range = 25.0
	night_vision_light.visible = false
	spectator_camera.add_child(night_vision_light)


func get_camera_count() -> int:
	return CAMERAS.size()


func is_active() -> bool:
	return _active


func is_helmet_mode() -> bool:
	return _helmet_mode


func get_current_camera_index() -> int:
	return _cam_idx


func activate(local_player: Node3D = null, warehouse: Node = null) -> void:
	_local_player = local_player
	_warehouse = warehouse
	_active = true
	_helmet_mode = false
	_pan_yaw = 0.0
	_tilt_pitch = 0.0
	if _local_player != null:
		var pcam: Camera3D = _local_player.find_child("Camera3D", true, false) as Camera3D
		if pcam != null:
			pcam.current = false
	if spectator_camera != null:
		spectator_camera.current = true
	if night_vision_light != null:
		night_vision_light.visible = true
	_apply_current_camera_pose()
	AudioManager.play_sfx_2d("cctv_switch", -4.0, 1.0)
	_emit_state()


func deactivate() -> void:
	_active = false
	if spectator_camera != null:
		spectator_camera.current = false
	if night_vision_light != null:
		night_vision_light.visible = false
	if _local_player != null and is_instance_valid(_local_player):
		var pcam: Camera3D = _local_player.find_child("Camera3D", true, false) as Camera3D
		if pcam != null:
			pcam.current = true
	_emit_state()


func select_camera(idx: int) -> void:
	_helmet_mode = false
	_cam_idx = posmod(idx, CAMERAS.size())
	_pan_yaw = 0.0
	_tilt_pitch = 0.0
	_apply_current_camera_pose()
	AudioManager.play_sfx_2d("cctv_switch", -5.0, randf_range(0.95, 1.06))
	_emit_state()


func cycle_camera(dir: int) -> void:
	if _helmet_mode:
		var alive: Array[Node3D] = _get_alive_teammates()
		if alive.is_empty():
			_helmet_mode = false
			select_camera(_cam_idx + dir)
			return
		_teammate_idx = posmod(_teammate_idx + dir, alive.size())
		AudioManager.play_sfx_2d("cctv_switch", -5.0, 1.05)
		_emit_state()
	else:
		select_camera(_cam_idx + dir)


func toggle_mode() -> void:
	var alive: Array[Node3D] = _get_alive_teammates()
	if not _helmet_mode and not alive.is_empty():
		_helmet_mode = true
		_teammate_idx = clampi(_teammate_idx, 0, alive.size() - 1)
	else:
		_helmet_mode = false
	AudioManager.play_sfx_2d("cctv_switch", -4.0, 1.12 if _helmet_mode else 0.94)
	_apply_current_camera_pose()
	_emit_state()


func next_camera() -> void:
	cycle_camera(1)


func prev_camera() -> void:
	cycle_camera(-1)


func toggle_teammate_view() -> void:
	toggle_mode()


func trigger_cctv_ping() -> bool:
	return trigger_ping()


func apply_mobile_look_delta(delta_px: Vector2) -> void:
	if not _active or _helmet_mode:
		return
	_pan_yaw = clampf(_pan_yaw - delta_px.x * 0.0045, -PAN_MAX_YAW_RAD, PAN_MAX_YAW_RAD)
	_tilt_pitch = clampf(_tilt_pitch - delta_px.y * 0.0040, -TILT_MAX_PITCH_RAD, TILT_MAX_PITCH_RAD)
	_apply_current_camera_pose()


func trigger_ping() -> bool:
	if _ping_cd > 0.0:
		return false
	_ping_cd = PING_COOLDOWN_SEC
	AudioManager.play_sfx_2d("cctv_ping", -3.0, 1.0)
	if _helmet_mode:
		var alive: Array[Node3D] = _get_alive_teammates()
		var tname: String = "TEAM"
		if not alive.is_empty():
			var pid: int = int(alive[clampi(_teammate_idx, 0, alive.size() - 1)].get("peer_id"))
			tname = NetworkManager.get_player_name(pid)
		NetworkManager.send_cctv_ping("HELMET", tname)
	else:
		var cam: Dictionary = CAMERAS[_cam_idx]
		NetworkManager.send_cctv_ping(str(cam["code"]), str(cam["label"]))
	GameManager.unlock_achievement("ach_coop_eyes")
	_emit_state()
	return true


func trigger_remote_intercom() -> bool:
	if _helmet_mode or _warehouse == null:
		return false
	var cam: Dictionary = CAMERAS[_cam_idx]
	var zone_id: String = str(cam["zone_id"])
	if zone_id == "":
		return false
	var console: Node = _warehouse.get_node_or_null("SecurityConsole")
	if console != null and console.has_method("trigger_intercom"):
		var ok: bool = bool(console.call("trigger_intercom", zone_id))
		_emit_state()
		return ok
	return false


func _get_alive_teammates() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if get_tree() == null:
		return out
	for p: Node in get_tree().get_nodes_in_group("player"):
		if not (p is Node3D) or p == _local_player:
			continue
		if bool(p.get("net_is_alive")):
			out.append(p as Node3D)
	return out


func _get_intercom_cd() -> float:
	if _warehouse == null:
		return 0.0
	var console: Node = _warehouse.get_node_or_null("SecurityConsole")
	return float(console.get("intercom_cooldown")) if console != null else 0.0


func _apply_current_camera_pose() -> void:
	if spectator_camera == null:
		return
	if _helmet_mode:
		var alive: Array[Node3D] = _get_alive_teammates()
		if alive.is_empty():
			_helmet_mode = false
		else:
			var t: Node3D = alive[clampi(_teammate_idx, 0, alive.size() - 1)]
			var back: Vector3 = t.global_transform.basis.z.normalized()
			var right: Vector3 = t.global_transform.basis.x.normalized()
			spectator_camera.global_position = t.global_position + Vector3(0.0, 1.85, 0.0) + back * 1.15 + right * 0.35
			var look_pt: Vector3 = t.global_position + Vector3(0.0, 1.55, 0.0) - back * 6.0
			spectator_camera.look_at(look_pt, Vector3.UP)
			return
	var cam: Dictionary = CAMERAS[_cam_idx]
	var pos: Vector3 = cam["pos"] as Vector3
	var look_t: Vector3 = cam["look"] as Vector3
	spectator_camera.global_position = pos
	spectator_camera.look_at(look_t, Vector3.UP)
	spectator_camera.rotate_object_local(Vector3.UP, _pan_yaw)
	spectator_camera.rotate_object_local(Vector3.RIGHT, _tilt_pitch)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseMotion:
		if not _helmet_mode:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_pan_yaw = clampf(_pan_yaw - mm.relative.x * 0.0025, -PAN_MAX_YAW_RAD, PAN_MAX_YAW_RAD)
			_tilt_pitch = clampf(_tilt_pitch - mm.relative.y * 0.0022, -TILT_MAX_PITCH_RAD, TILT_MAX_PITCH_RAD)
			_apply_current_camera_pose()
		return
	if event.is_echo():
		return
	if event.is_action_pressed("move_left"):
		cycle_camera(-1)
	elif event.is_action_pressed("move_right"):
		cycle_camera(1)
	elif event.is_action_pressed("breath_hold"):
		toggle_mode()
	elif event.is_action_pressed("flashlight_toggle"):
		trigger_ping()
	elif event.is_action_pressed("throw_item"):
		trigger_remote_intercom()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var bi: MouseButton = (event as InputEventMouseButton).button_index
		if bi == MOUSE_BUTTON_LEFT:
			cycle_camera(1)
		elif bi == MOUSE_BUTTON_RIGHT:
			cycle_camera(-1)
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).keycode
		if kc >= KEY_1 and kc <= KEY_6:
			select_camera(int(kc - KEY_1))


func _process(delta: float) -> void:
	if not _active:
		return
	if _ping_cd > 0.0:
		_ping_cd = maxf(0.0, _ping_cd - delta)
	if _helmet_mode:
		_apply_current_camera_pose()
	_emit_timer -= delta
	if _emit_timer <= 0.0:
		_emit_timer = 0.25
		_emit_state()


func _emit_state() -> void:
	var cam: Dictionary = CAMERAS[_cam_idx]
	var title: String = "%s // %s" % [str(cam["code"]), str(cam["label"])]
	var has_intercom: bool = (not _helmet_mode) and str(cam["zone_id"]) != ""
	if _helmet_mode:
		var alive: Array[Node3D] = _get_alive_teammates()
		if not alive.is_empty():
			var pid: int = int(alive[clampi(_teammate_idx, 0, alive.size() - 1)].get("peer_id"))
			title = "HELMET CAM // %s" % NetworkManager.get_player_name(pid)
	spectator_state_updated.emit({
		"active": _active,
		"title": title,
		"helmet_mode": _helmet_mode,
		"cam_idx": _cam_idx,
		"ping_cd": _ping_cd,
		"intercom_cd": _get_intercom_cd(),
		"has_intercom": has_intercom,
		"alive_count": NetworkManager.get_alive_peer_ids().size() if NetworkManager.is_online() else 0,
		"total_count": maxi(1, NetworkManager.players.size()) if NetworkManager.is_online() else 1,
	})
