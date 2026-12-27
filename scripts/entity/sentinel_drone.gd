class_name SentinelDrone
extends Node3D

enum State { PATROL, LOCKING, ALARM, DISABLED }

const PATROL_HEIGHT: float = 4.35
const PATROL_SPEED: float = 2.6
const SCAN_RANGE: float = 9.0
const SCAN_ANGLE_DEG: float = 28.0
const LOCK_TIME: float = 1.2
const ALARM_DURATION: float = 3.0
const DISABLE_DURATION: float = 15.0

var route_waypoints: Array[Vector3] = []
var drone_id: String = "sentinel_a"

var current_state: State = State.PATROL
var net_pos: Vector3 = Vector3.ZERO
var net_yaw: float = 0.0
var net_state: int = State.PATROL
var net_disabled_timer: float = 0.0

var _wp_idx: int = 0
var _lock_timer: float = 0.0
var _alarm_timer: float = 0.0
var _disabled_timer: float = 0.0
var _scan_timer: float = 0.0
var _base_y: float = PATROL_HEIGHT
var _bob_time: float = 0.0
var _last_alert_pos: Vector3 = Vector3.ZERO

var _visual: Node3D = null
var _spot: SpotLight3D = null
var _eye_mi: MeshInstance3D = null
var _eye_mat: StandardMaterial3D = null
var _hum_player: AudioStreamPlayer3D = null
var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _enter_tree() -> void:
	if NetworkManager != null and NetworkManager.is_online():
		set_multiplayer_authority(1)
	var sync: MultiplayerSynchronizer = get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if sync == null:
		sync = MultiplayerSynchronizer.new()
		sync.name = "MultiplayerSynchronizer"
		add_child(sync)
	var cfg: SceneReplicationConfig = SceneReplicationConfig.new()
	for p_always: String in ["net_pos", "net_yaw"]:
		var np: NodePath = NodePath(".:" + p_always)
		cfg.add_property(np)
		cfg.property_set_replication_mode(np, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for p_chg: String in ["net_state", "net_disabled_timer"]:
		var np2: NodePath = NodePath(".:" + p_chg)
		cfg.add_property(np2)
		cfg.property_set_replication_mode(np2, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg


func _ready() -> void:
	add_to_group("sentinel_drone")
	if route_waypoints.is_empty():
		route_waypoints = [
			Vector3(23.25, PATROL_HEIGHT, 6.0),
			Vector3(23.25, PATROL_HEIGHT, 30.0),
		]
	global_position = route_waypoints[0]
	_base_y = PATROL_HEIGHT
	net_pos = global_position
	net_yaw = rotation.y

	_visual = MeshFactory.create_sentinel_drone()
	add_child(_visual)
	_spot = _visual.find_child("ScannerSpot", true, false) as SpotLight3D
	_eye_mi = _visual.find_child("EyeLens", true, false) as MeshInstance3D
	if _eye_mi != null and _eye_mi.material_override is StandardMaterial3D:
		_eye_mat = _eye_mi.material_override as StandardMaterial3D

	# Thrown-crate knockdown hitbox (layer 0, mask 16 Carryable)
	var hitbox: Area3D = Area3D.new()
	hitbox.name = "CrateHitbox"
	hitbox.collision_layer = 0
	hitbox.collision_mask = 16
	hitbox.monitoring = true
	hitbox.monitorable = false
	var hcol: CollisionShape3D = CollisionShape3D.new()
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.85
	hcol.shape = sph
	hitbox.add_child(hcol)
	hitbox.body_entered.connect(_on_crate_hit)
	add_child(hitbox)

	_hum_player = AudioStreamPlayer3D.new()
	_hum_player.name = "DroneHum3D"
	_hum_player.bus = "WarehouseSFX"
	_hum_player.unit_size = 3.5
	_hum_player.max_distance = 18.0
	_hum_player.volume_db = -9.0
	var hum_stream: AudioStream = AudioManager.get_stream("drone_hum")
	if hum_stream != null:
		_hum_player.stream = hum_stream
	add_child(_hum_player)
	if hum_stream != null and DisplayServer.get_name() != "headless":
		_hum_player.play()

	_ray_query.collision_mask = 1
	_apply_state_visuals()


func _is_server_sim() -> bool:
	return (NetworkManager == null or not NetworkManager.is_online()) or NetworkManager.is_authority()


func _process(delta: float) -> void:
	_bob_time += delta
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	if not _is_server_sim():
		global_position = global_position.lerp(net_pos, minf(1.0, delta * 10.0))
		rotation.y = lerp_angle(rotation.y, net_yaw, minf(1.0, delta * 10.0))
		var target_s: State = net_state as State
		if current_state != target_s:
			current_state = target_s
			_apply_state_visuals()
		_update_visual_tilt(delta)
		return

	if current_state == State.DISABLED:
		_disabled_timer -= delta
		net_disabled_timer = maxf(0.0, _disabled_timer)
		if _disabled_timer <= 0.0:
			current_state = State.PATROL
			_lock_timer = 0.0
			_apply_state_visuals()
			if _hum_player != null and _hum_player.stream != null and DisplayServer.get_name() != "headless":
				_hum_player.play()
		_update_visual_tilt(delta)
		net_pos = global_position
		net_yaw = rotation.y
		net_state = int(current_state)
		return

	if current_state == State.ALARM:
		_alarm_timer -= delta
		if _alarm_timer <= 0.0:
			current_state = State.PATROL
			_lock_timer = 0.0
			_apply_state_visuals()
		_update_visual_tilt(delta)
		net_pos = global_position
		net_yaw = rotation.y
		net_state = int(current_state)
		return

	# Patrol flight along ceiling waypoints
	if route_waypoints.size() >= 2:
		var target_wp: Vector3 = route_waypoints[_wp_idx]
		var to_wp: Vector3 = target_wp - global_position
		to_wp.y = 0.0
		var dist: float = to_wp.length()
		if dist < 0.45:
			_wp_idx = (_wp_idx + 1) % route_waypoints.size()
		else:
			var move_dir: Vector3 = to_wp / dist
			var spd: float = PATROL_SPEED * (0.42 if current_state == State.LOCKING else 1.0)
			global_position.x += move_dir.x * spd * delta
			global_position.z += move_dir.z * spd * delta
			var want_yaw: float = atan2(-move_dir.x, -move_dir.z)
			rotation.y = lerp_angle(rotation.y, want_yaw, minf(1.0, delta * 3.8))
	global_position.y = _base_y + sin(_bob_time * 2.2) * 0.07

	# Throttled scanner detection (10 Hz)
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.10
		var seen_player: Node3D = _find_spotted_player()
		if seen_player != null:
			_last_alert_pos = seen_player.global_position
			if current_state != State.LOCKING:
				current_state = State.LOCKING
				_apply_state_visuals()
			_lock_timer += 0.10
			if _lock_timer >= LOCK_TIME:
				_trigger_alarm(_last_alert_pos)
		else:
			_lock_timer = maxf(0.0, _lock_timer - 0.12)
			if _lock_timer <= 0.0 and current_state == State.LOCKING:
				current_state = State.PATROL
				_apply_state_visuals()

	_update_visual_tilt(delta)
	net_pos = global_position
	net_yaw = rotation.y
	net_state = int(current_state)


func _update_visual_tilt(delta: float) -> void:
	if _visual == null:
		return
	var target_y: float = -0.25 if current_state == State.DISABLED else 0.0
	var target_rot_x: float = deg_to_rad(-18.0) if current_state == State.DISABLED else 0.0
	var target_rot_z: float = deg_to_rad(14.0) if current_state == State.DISABLED else sin(_bob_time * 1.4) * deg_to_rad(2.5)
	_visual.position.y = lerpf(_visual.position.y, target_y, minf(1.0, delta * 6.0))
	_visual.rotation.x = lerpf(_visual.rotation.x, target_rot_x, minf(1.0, delta * 6.0))
	_visual.rotation.z = lerpf(_visual.rotation.z, target_rot_z, minf(1.0, delta * 6.0))


func _find_spotted_player() -> Node3D:
	var spot_pos: Vector3 = _spot.global_position if _spot != null else global_position
	var spot_fwd: Vector3 = (-_spot.global_transform.basis.z).normalized() if _spot != null else Vector3(0.0, -0.88, -0.47).normalized()
	var cos_limit: float = cos(deg_to_rad(SCAN_ANGLE_DEG))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null

	for pnode: Node in get_tree().get_nodes_in_group("player"):
		if not (pnode is Node3D):
			continue
		var p3: Node3D = pnode as Node3D
		if not bool(p3.get("net_is_alive")):
			continue
		if p3.has_method("is_in_locker") and bool(p3.call("is_in_locker")):
			continue
		if bool(p3.get("is_in_crawlway")):
			continue
		var crouching: bool = bool(p3.get("is_crouching")) or bool(p3.get("net_crouching"))
		var fl_on: bool = bool(p3.get("net_flashlight_on"))
		var max_r: float = SCAN_RANGE
		if crouching and not fl_on:
			max_r = 4.0
		var pt: Vector3 = p3.global_position + Vector3(0.0, 0.7 if crouching else 1.25, 0.0)
		var to_p: Vector3 = pt - spot_pos
		var d: float = to_p.length()
		if d > max_r or d < 0.2:
			continue
		if spot_fwd.dot(to_p / d) < cos_limit:
			continue
		if space != null:
			_ray_query.from = spot_pos
			_ray_query.to = pt
			var hit: Dictionary = space.intersect_ray(_ray_query)
			if not hit.is_empty():
				continue
		return p3
	return null


func _trigger_alarm(pos: Vector3) -> void:
	current_state = State.ALARM
	_alarm_timer = ALARM_DURATION
	_apply_state_visuals()
	AudioManager.play_sfx_3d_synced("sentinel_alarm", global_position, 32.0, 1.5, 1.0)
	NoiseBus.emit_noise(pos, 26.0, 98.0, "sentinel_alarm")


func _apply_state_visuals() -> void:
	var col: Color = Color("#80e8ff")
	var energy: float = 3.2
	var spot_on: bool = true
	if current_state == State.LOCKING:
		col = Color("#ffaa20")
		energy = 4.5
	elif current_state == State.ALARM:
		col = Color("#ff2424")
		energy = 5.6
	elif current_state == State.DISABLED:
		col = Color("#222630")
		energy = 0.0
		spot_on = false
	if _spot != null:
		_spot.visible = spot_on
		_spot.light_color = col
		_spot.light_energy = energy
	if _eye_mat != null:
		_eye_mat.albedo_color = col
		_eye_mat.emission = col
		_eye_mat.emission_energy_multiplier = 0.0 if not spot_on else 2.8


func _on_crate_hit(body: Node3D) -> void:
	if not _is_server_sim() or current_state == State.DISABLED:
		return
	if body is RigidBody3D:
		var rb: RigidBody3D = body as RigidBody3D
		if rb.linear_velocity.length() > 2.5:
			disable_drone(true)


func disable_drone(by_crate: bool = false) -> void:
	if current_state == State.DISABLED:
		return
	current_state = State.DISABLED
	_disabled_timer = DISABLE_DURATION
	net_disabled_timer = _disabled_timer
	net_state = int(State.DISABLED)
	_lock_timer = 0.0
	_alarm_timer = 0.0
	_apply_state_visuals()
	if _hum_player != null and _hum_player.playing:
		_hum_player.stop()
	AudioManager.play_sfx_3d_synced("drone_disable", global_position, 24.0, 0.5, 1.0)
	if by_crate and GameManager.has_method("unlock_achievement"):
		GameManager.call("unlock_achievement", "ach_sky_down")


func request_disable_from_client(by_crate: bool) -> void:
	if _is_server_sim():
		disable_drone(by_crate)
	else:
		_rpc_req_disable_drone.rpc_id(1, by_crate)


@rpc("any_peer", "call_local", "reliable")
func _rpc_req_disable_drone(by_crate: bool) -> void:
	if not _is_server_sim():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		disable_drone(by_crate)
		return
	for pnode: Node in get_tree().get_nodes_in_group("player"):
		if int(pnode.get("peer_id")) == sender_id and pnode is Node3D:
			if (pnode as Node3D).global_position.distance_to(global_position) <= 16.0:
				disable_drone(by_crate)
			break
