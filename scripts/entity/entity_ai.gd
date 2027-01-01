class_name EntityAI
extends CharacterBody3D

enum State { INTRO_SCARE, PATROL, STALK, INVESTIGATE, CHECK_LOCKER, ALERT, CHASE, SEARCH, STUNNED, FALSE_RETREAT, LETHAL_PUNISH }

const GRACE_PERIOD: float = 15.0
const SPEED_PATROL: float = 2.4
const SPEED_STALK: float = 2.9
const SPEED_INVESTIGATE: float = 3.8
const SPEED_CHASE_BASE: float = 5.3
const SPEED_SEARCH: float = 3.2

const WAYPOINT_PAUSE: float = 1.5
const INVESTIGATE_PAUSE: float = 4.0
const CHECK_LOCKER_DURATION: float = 3.6
const ALERT_DURATION: float = 0.45
const LOST_SIGHT_TIMEOUT: float = 3.5
const SEARCH_DURATION: float = 5.0
const SEARCH_RADIUS: float = 6.0
const CAPTURE_DISTANCE: float = 1.48
const STEP_INTERVAL: float = 0.65
const VISION_INTERVAL: float = 0.10
const VISION_HALF_ANGLE_RAD: float = deg_to_rad(70.0)
const ANTI_CAMP_TIMEOUT: float = 8.0

const PATROL_POINTS: Array[Vector3] = [
	Vector3(13.0, 0.0, 8.0),
	Vector3(13.0, 0.0, 27.0),
	Vector3(23.0, 0.0, 15.0),
	Vector3(23.0, 0.0, 33.0),
	Vector3(34.0, 0.0, 8.0),
	Vector3(34.0, 0.0, 27.0),
	Vector3(40.0, 0.0, 18.0),
	Vector3(30.0, 0.0, 42.0),
	Vector3(18.0, 0.0, 42.0),
	Vector3(9.0, 0.0, 38.0),
]

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var vision_ray: RayCast3D = $VisionRayCast
@onready var hearing_ray: RayCast3D = $HearingRayCast
@onready var visuals: EntityVisuals = $Visuals

var current_state: State = State.INTRO_SCARE
var grace_timer: float = GRACE_PERIOD
var memory: EntityMemory = EntityMemory.new()
var _patrol_points: Array[Vector3] = PATROL_POINTS.duplicate()
var _intro_retreat_active: bool = false
var _retreat_tween: Tween = null

var _patrol_index: int = 7 # Start near COLD STORAGE waypoints
var _state_timer: float = 0.0
var _waypoint_pause_timer: float = 0.0
var _investigate_pos: Vector3 = Vector3.ZERO
var _investigate_pause_duration: float = INVESTIGATE_PAUSE
var _investigate_arrived: bool = false
var _sonar_played: bool = false
var _last_known_player_pos: Vector3 = Vector3.ZERO
var _lost_sight_timer: float = 0.0
var _chase_refresh_timer: float = 0.0
var _search_shifts_done: int = 0
var _search_target: Vector3 = Vector3.ZERO
var _suspicion: float = 0.0

var _target_locker: Node3D = null
var _locker_arrived: bool = false
var _locker_check_timer: float = 0.0
var _stalk_timer: float = 0.0
var _stun_timer: float = 0.0
var _mimic_timer: float = 28.0
var _mimic_pause_timer: float = 0.0
var _shutter_slam_cooldown: float = 0.0
var horror_stage: float = 0.0
var horror_tier: int = 1
var _rasp_breath_timer: float = 7.0
var _jaw_click_timer: float = 11.0
var _apex_screech_cooldown: float = 0.0
var _aura_update_timer: float = 0.0
var _cached_zone_culler: Node = null
var _false_retreat_phase: int = 0
var _false_retreat_timer: float = 0.0
var _false_retreat_return_pos: Vector3 = Vector3.ZERO
var _punish_speed_timer: float = 0.0
var _punish_speed_mult: float = 1.0
var _lethal_punish_target: Node3D = null
var _lethal_punish_timer: float = 0.0
var _claw_drag_timer: float = 8.0
var _move_sfx_handle: int = -1
var _servo_sfx_timer: float = 0.0
var _claw_sfx_handle: int = -1
var _lunge_sfx_handle: int = -1

var _vision_timer: float = 0.0
var _can_see_player: bool = false
var _step_timer: float = 0.0
var _security_camp_timer: float = 0.0
var _look_yaw_offset: float = 0.0
var _jumpscare_triggered: bool = false
var _jumpscare_timer: float = 0.0
var _sim_time: float = 0.0
var _gravity: float = 18.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wall_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _vision_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

# Multiplayer sync state (host authority -> clients interpolate visuals)
var _target_player: Node3D = null
var net_position: Vector3 = Vector3.ZERO
var net_rot_y: float = 0.0
var net_state_int: int = 0
var net_look_yaw: float = 0.0
var net_aggression: float = 0.0
var net_speed: float = 0.0
var _post_capture_pause_timer: float = 0.0
var _nav_recalc_cooldown: float = 0.0
var _last_nav_target: Vector3 = Vector3(9999.0, 0.0, 9999.0)
var _cached_shutters: Array[Node] = []
var _cached_uv_nodes: Array[Node] = []
var _group_cache_timer: float = 0.0


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync: MultiplayerSynchronizer = get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if sync != null:
		sync.replication_interval = 0.05
		var cfg: SceneReplicationConfig = SceneReplicationConfig.new()
		for prop_always: String in ["net_position", "net_rot_y", "net_look_yaw", "net_speed"]:
			var np: NodePath = NodePath(".:" + prop_always)
			cfg.add_property(np)
			cfg.property_set_replication_mode(np, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop_change: String in ["net_state_int", "net_aggression"]:
			var np2: NodePath = NodePath(".:" + prop_change)
			cfg.add_property(np2)
			cfg.property_set_replication_mode(np2, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = cfg


func get_alive_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if get_tree() == null:
		return out
	for p: Node in get_tree().get_nodes_in_group("player"):
		if not (p is Node3D):
			continue
		var alive_val: Variant = p.get("net_is_alive")
		if alive_val == null or bool(alive_val):
			out.append(p as Node3D)
	return out


func get_horror_stage() -> float:
	return horror_stage


func get_horror_tier() -> int:
	return horror_tier


func _compute_horror_tier(shift_lvl: int) -> int:
	if shift_lvl >= 9:
		return 5
	if shift_lvl >= 7:
		return 4
	if shift_lvl >= 5:
		return 3
	if shift_lvl >= 3:
		return 2
	return 1


func _ready() -> void:
	add_to_group("entity")
	_rng.randomize()
	var s_lvl: int = GameManager.shift_level if GameManager != null else 1
	horror_stage = clampf(float(s_lvl - 1) / 9.0, 0.0, 1.0)
	horror_tier = _compute_horror_tier(s_lvl)
	if visuals != null and visuals.has_method("set_horror_stage"):
		visuals.call("set_horror_stage", horror_stage)
	var mods: Dictionary = GameManager.get_effective_modifiers()
	grace_timer = float(mods["grace_period"])
	memory.set_initial_aggression(float(mods.get("start_aggression", 0.0)))
	memory.zone_heat_mult = float(mods.get("zone_heat_mult", 1.0))
	nav_agent.debug_enabled = false
	nav_agent.path_desired_distance = 0.85
	nav_agent.target_desired_distance = 1.05
	_wall_ray_query.collision_mask = 1
	_vision_ray_query.collision_mask = 3
	_vision_ray_query.exclude = [get_rid()]
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	TaskManager.task_updated.connect(_on_task_updated)
	_set_nav_target(_patrol_points[_patrol_index])
	reset_physics_interpolation()


func adjust_patrol_points_for_obstacles(obstacles: Array[Dictionary]) -> void:
	_patrol_points = PATROL_POINTS.duplicate()
	if obstacles.is_empty():
		return
	var nav_map: RID = get_world_3d().navigation_map if get_world_3d() != null else RID()
	var nav_ready: bool = nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0
	for i: int in range(_patrol_points.size()):
		var pt: Vector3 = _patrol_points[i]
		for obs: Dictionary in obstacles:
			var opos: Vector3 = obs["pos"] as Vector3
			var flat_d: float = Vector2(pt.x - opos.x, pt.z - opos.z).length()
			if flat_d < 2.4:
				var push: Vector3 = Vector3(pt.x - opos.x, 0.0, pt.z - opos.z)
				if push.length_squared() < 0.01:
					push = Vector3(0.0, 0.0, 1.0)
				push = push.normalized()
				var cand: Vector3 = Vector3(clampf(opos.x + push.x * 2.8, 2.0, 46.0), 0.0, clampf(opos.z + push.z * 2.8, 2.0, 46.0))
				if nav_ready:
					cand = NavigationServer3D.map_get_closest_point(nav_map, cand)
				pt = Vector3(cand.x, 0.0, cand.z)
		_patrol_points[i] = pt
	if _patrol_index >= 0 and _patrol_index < _patrol_points.size():
		_set_nav_target(_patrol_points[_patrol_index])


func _exit_tree() -> void:
	_stop_entity_sfx()
	if _retreat_tween != null and _retreat_tween.is_valid():
		_retreat_tween.kill()
		_retreat_tween = null
	if NoiseBus != null and NoiseBus.noise_emitted.is_connected(_on_noise_emitted):
		NoiseBus.noise_emitted.disconnect(_on_noise_emitted)
	if TaskManager != null and TaskManager.task_updated.is_connected(_on_task_updated):
		TaskManager.task_updated.disconnect(_on_task_updated)


func _stop_entity_sfx() -> void:
	if _move_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_move_sfx_handle, 0.08)
		_move_sfx_handle = -1
	if _claw_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_claw_sfx_handle, 0.08)
		_claw_sfx_handle = -1
	if _lunge_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_lunge_sfx_handle, 0.04)
		_lunge_sfx_handle = -1


func _on_task_updated(_task_id: String, completed: bool) -> void:
	if completed:
		var mods: Dictionary = GameManager.get_effective_modifiers()
		memory.add_aggression(12.0, float(mods["aggression_gain_mult"]))


func _get_state_name() -> String:
	match current_state:
		State.INTRO_SCARE: return "INTRO_SCARE"
		State.PATROL: return "PATROL"
		State.STALK: return "STALK"
		State.INVESTIGATE: return "INVESTIGATE"
		State.CHECK_LOCKER: return "CHECK_LOCKER"
		State.ALERT: return "ALERT"
		State.CHASE: return "CHASE"
		State.SEARCH: return "SEARCH"
		State.STUNNED: return "STUNNED"
		State.FALSE_RETREAT: return "STALK"
		State.LETHAL_PUNISH: return "CHASE"
	return "PATROL"


func _physics_process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_sim_time += delta

	if NetworkManager.is_online() and not NetworkManager.is_authority():
		var lt: float = 1.0 - exp(-14.0 * delta)
		global_position = global_position.lerp(net_position, lt)
		rotation.y = lerp_angle(rotation.y, net_rot_y, lt)
		current_state = clampi(net_state_int, 0, State.LETHAL_PUNISH) as State
		memory.aggression = net_aggression
		visuals.update_animation_state(delta, net_speed, _get_state_name(), net_look_yaw)
		return

	if _post_capture_pause_timer > 0.0:
		_post_capture_pause_timer -= delta
		velocity = Vector3.ZERO
		visuals.update_animation_state(delta, 0.0, "CHASE", 0.0)
		if _post_capture_pause_timer <= 0.0:
			_jumpscare_triggered = false
			if not NetworkManager.get_alive_peer_ids().is_empty():
				current_state = State.PATROL
				_set_nav_target(_patrol_points[_patrol_index])
		_write_net_state(0.0)
		return

	if GameManager.current_state == GameManager.GameState.JUMPSCARE:
		velocity = Vector3.ZERO
		if _move_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_move_sfx_handle, 0.06)
			_move_sfx_handle = -1
		if _claw_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_claw_sfx_handle, 0.06)
			_claw_sfx_handle = -1
		if _jumpscare_triggered:
			_jumpscare_timer += delta
			visuals.update_animation_state(delta, 0.0, "CHASE", 0.0)
			if _jumpscare_timer >= maxf(1.5, AudioManager.get_sfx_duration("robot_kill_impact", 1.5)):
				GameManager.trigger_game_over()
		return

	if GameManager.current_state != GameManager.GameState.PLAYING and GameManager.current_state != GameManager.GameState.MINIGAME:
		if _move_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_move_sfx_handle, 0.08)
			_move_sfx_handle = -1
		if _claw_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_claw_sfx_handle, 0.08)
			_claw_sfx_handle = -1
		return

	if current_state == State.INTRO_SCARE:
		velocity = Vector3.ZERO
		if _move_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_move_sfx_handle, 0.08)
			_move_sfx_handle = -1
		visuals.update_animation_state(delta, 5.2 if _intro_retreat_active else 0.0, "CHASE" if _intro_retreat_active else "PATROL", 0.0)
		return

	memory.decay(delta)
	if _suspicion > 0.0:
		_suspicion = maxf(0.0, _suspicion - 6.0 * delta)
	if grace_timer > 0.0:
		grace_timer = maxf(0.0, grace_timer - delta)
	if _shutter_slam_cooldown > 0.0:
		_shutter_slam_cooldown = maxf(0.0, _shutter_slam_cooldown - delta)
	if _apex_screech_cooldown > 0.0:
		_apex_screech_cooldown = maxf(0.0, _apex_screech_cooldown - delta)
	if _punish_speed_timer > 0.0:
		_punish_speed_timer = maxf(0.0, _punish_speed_timer - delta)
		if _punish_speed_timer <= 0.0:
			_punish_speed_mult = 1.0

	_tick_horror_audio_and_aura(delta)

	_vision_timer += delta
	if _vision_timer >= VISION_INTERVAL:
		_vision_timer -= VISION_INTERVAL
		_update_vision()

	_update_anti_camping(delta)
	_tick_mimicry(delta)

	match current_state:
		State.PATROL:
			_tick_patrol(delta)
		State.STALK:
			_tick_stalk(delta)
		State.INVESTIGATE:
			_tick_investigate(delta)
		State.CHECK_LOCKER:
			_tick_check_locker(delta)
		State.ALERT:
			_tick_alert(delta)
		State.CHASE:
			_tick_chase(delta)
		State.SEARCH:
			_tick_search(delta)
		State.STUNNED:
			_tick_stunned(delta)
		State.FALSE_RETREAT:
			_tick_false_retreat(delta)
		State.LETHAL_PUNISH:
			_tick_lethal_punish(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_moving_active: bool = horiz_speed > 0.3 and current_state != State.STUNNED and current_state != State.INTRO_SCARE
	if _servo_sfx_timer > 0.0:
		_servo_sfx_timer = maxf(0.0, _servo_sfx_timer - delta)
	if is_moving_active:
		var target_yaw: float = atan2(-velocity.x, -velocity.z)
		rotation.y = DeviceParityManager.damp_angle(rotation.y, target_yaw, 7.5, delta)
		var step_vol: float = -7.5 if current_state == State.STALK else 0.5
		if AudioManager.is_sfx_continuous("robot_move_step"):
			if _move_sfx_handle == -1 or not AudioManager.is_managed_sfx_playing(_move_sfx_handle):
				_move_sfx_handle = AudioManager.play_managed_sfx("robot_move_step", global_position, false, true, step_vol, 36.0)
			else:
				AudioManager.update_managed_sfx_pos(_move_sfx_handle, global_position)
				AudioManager.set_managed_sfx_volume(_move_sfx_handle, step_vol)
		if _servo_sfx_timer <= 0.0:
			_servo_sfx_timer = maxf(1.2, AudioManager.get_sfx_duration("robot_servo_whir", 3.0) + 0.4)
			AudioManager.play_sfx_3d("robot_servo_whir", global_position + Vector3(0.0, 1.4, 0.0), 20.0, step_vol - 5.0, 1.0)
		_step_timer -= delta
		if _step_timer <= 0.0:
			var step_mult: float = 0.65 if current_state == State.CHASE else (1.25 if current_state == State.STALK else 1.0)
			_step_timer = STEP_INTERVAL * step_mult
			if not AudioManager.is_sfx_continuous("robot_move_step"):
				AudioManager.play_sfx_3d("robot_move_step", global_position, 26.0, step_vol, 1.0)
			var fwd_dir: Vector3 = -global_transform.basis.z
			for uvn: Node in _cached_uv_nodes:
				if is_instance_valid(uvn) and uvn.has_method("record_monster_step"):
					uvn.call("record_monster_step", global_position, fwd_dir)
	else:
		if _move_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_move_sfx_handle, 0.10)
			_move_sfx_handle = -1

	visuals.update_animation_state(
		delta,
		horiz_speed,
		_get_state_name(),
		_look_yaw_offset
	)
	_write_net_state(horiz_speed)


func _write_net_state(horiz_speed: float) -> void:
	net_position = global_position
	net_rot_y = rotation.y
	net_state_int = int(current_state)
	net_look_yaw = _look_yaw_offset
	net_aggression = memory.aggression
	net_speed = horiz_speed


func _on_noise_emitted(pos: Vector3, radius: float, intensity: float, source_type: String) -> void:
	if current_state == State.INTRO_SCARE or current_state == State.CHASE or current_state == State.ALERT or current_state == State.STUNNED or _jumpscare_triggered:
		return
	if source_type == "entity":
		return
	# Ignore Security Post noise during grace period
	if grace_timer > 0.0 and pos.x < 10.5 and pos.z < 10.5:
		return
	# Intercom forces immediate high-priority investigation across facility
	if source_type == "intercom":
		_release_locker_inspection()
		_investigate_pause_duration = INVESTIGATE_PAUSE * 1.35
		_enter_investigate(pos, false)
		return

	var mods: Dictionary = GameManager.get_effective_modifiers()
	var dist_sq: float = global_position.distance_squared_to(pos)
	var effective_radius: float = radius * float(mods["hearing_mult"])
	if _is_wall_between(global_position + Vector3(0.0, 1.8, 0.0), pos + Vector3(0.0, 1.0, 0.0)):
		effective_radius *= float(mods["wall_penetration"])

	memory.add_heat_at_pos(pos, clampf(intensity * 0.25, 2.0, 26.0))
	if intensity >= 60.0:
		memory.add_aggression(8.0, float(mods["aggression_gain_mult"]))

	if source_type == "locker":
		var lk: Node3D = _find_nearest_locker(pos, 2.8)
		if lk != null:
			memory.mark_locker_suspicious(lk.get_instance_id(), 45.0)

	if dist_sq <= effective_radius * effective_radius:
		var target_pos: Vector3 = pos
		var pause_dur: float = INVESTIGATE_PAUSE
		if source_type == "crate_throw":
			var res: Dictionary = memory.register_crate_throw(_sim_time)
			pause_dur = float(res["inspect_duration"])
			if bool(res["flank"]):
				var player: Node3D = _get_player()
				if player != null:
					var flank_dir: Vector3 = (player.global_position - pos)
					flank_dir.y = 0.0
					if flank_dir.length_squared() > 0.1:
						target_pos = pos + flank_dir.normalized() * 3.5
		_investigate_pause_duration = pause_dur
		_enter_investigate(target_pos, true)
	elif dist_sq <= (effective_radius * 1.45) * (effective_radius * 1.45) and intensity < 35.0:
		_suspicion = clampf(_suspicion + intensity * 0.9, 0.0, 100.0)
		if _suspicion >= 80.0:
			_suspicion = 0.0
			_investigate_pause_duration = INVESTIGATE_PAUSE * 0.75
			_enter_investigate(pos, true)


func _is_wall_between(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_wall_ray_query.from = from_pos
	_wall_ray_query.to = to_pos
	var hit: Dictionary = space_state.intersect_ray(_wall_ray_query)
	return not hit.is_empty()


func _update_vision() -> void:
	_can_see_player = false
	var alive_players: Array[Node3D] = get_alive_players()
	if alive_players.is_empty():
		_target_player = null
		return

	var mods: Dictionary = GameManager.get_effective_modifiers()
	var beam_range: float = float(mods["flashlight_beam_range"])
	var v_mult: float = float(mods["vision_mult"])
	var eye_pos: Vector3 = global_position + Vector3(0.0, 2.1, 0.0)
	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best_player: Node3D = null
	var best_dist: float = INF

	for player: Node3D in alive_players:
		# Flashlight beam spotting on STANDARD/HARD/NIGHTMARE
		if beam_range > 0.01 and current_state != State.CHASE and current_state != State.ALERT and current_state != State.CHECK_LOCKER:
			if player.has_method("get_flashlight_beam_hit_point"):
				var beam: Dictionary = player.call("get_flashlight_beam_hit_point") as Dictionary
				if bool(beam.get("active", false)):
					var b_origin: Vector3 = beam["origin"] as Vector3
					var b_dir: Vector3 = beam["direction"] as Vector3
					var b_dist_hit: float = float(beam.get("distance", 20.0))
					var ent_center: Vector3 = global_position + Vector3(0.0, 1.4, 0.0)
					var to_ent: Vector3 = ent_center - b_origin
					var proj: float = to_ent.dot(b_dir)
					if proj > 0.5 and proj < minf(beam_range, b_dist_hit + 0.5):
						var closest: Vector3 = b_origin + b_dir * proj
						if closest.distance_to(ent_center) < 2.2:
							if proj < 6.0 and not _is_wall_between(eye_pos, b_origin):
								_target_player = player
								_last_known_player_pos = player.global_position
								_enter_alert()
								return
							else:
								_enter_investigate(b_origin, true)

		# Check hidden in locker unseen
		var vision_range: float = 7.5
		if player.has_method("is_in_locker") and bool(player.call("is_in_locker")):
			var locker: Node = player.call("get_current_locker") as Node
			if locker != null and bool(locker.get("entered_unseen")):
				vision_range = 0.0
		else:
			var fl_on: bool = player.has_method("is_flashlight_on") and bool(player.call("is_flashlight_on"))
			var crouching: bool = bool(player.get("is_crouching"))
			if fl_on:
				vision_range = 15.0 * v_mult
			elif crouching:
				vision_range = 3.5 * v_mult
			else:
				vision_range = 7.5 * v_mult
			var exp_val: Variant = player.get("current_light_exposure")
			if exp_val != null:
				vision_range *= StealthVisibility.get_vision_multiplier(float(exp_val), crouching)

		if vision_range <= 0.01:
			continue

		var target_pos: Vector3 = player.global_position + Vector3(0.0, 1.25, 0.0)
		var to_player: Vector3 = target_pos - eye_pos
		var dist: float = to_player.length()
		if dist > vision_range:
			continue

		var flat_to: Vector3 = Vector3(to_player.x, 0.0, to_player.z)
		if flat_to.length_squared() > 0.001 and forward.length_squared() > 0.001:
			var angle: float = forward.normalized().angle_to(flat_to.normalized())
			if angle > VISION_HALF_ANGLE_RAD and dist > 2.2:
				continue

		_vision_ray_query.from = eye_pos
		_vision_ray_query.to = target_pos
		var hit: Dictionary = space_state.intersect_ray(_vision_ray_query)
		if not hit.is_empty():
			var collider: Object = hit.get("collider")
			if collider == player or (collider is Node and (collider as Node).is_in_group("player")):
				if dist < best_dist:
					best_dist = dist
					best_player = player

	if best_player != null:
		_can_see_player = true
		_target_player = best_player
		_last_known_player_pos = best_player.global_position
		_lost_sight_timer = 0.0
		memory.add_heat_at_pos(best_player.global_position, 8.0)
		if current_state != State.CHASE and current_state != State.ALERT:
			_enter_alert()


func _update_anti_camping(delta: float) -> void:
	if grace_timer > 0.0 or _can_see_player or current_state == State.CHASE or current_state == State.ALERT:
		_security_camp_timer = 0.0
		return
	var player: Node3D = _get_player()
	if player == null:
		return
	if player.global_position.x < 10.5 and player.global_position.z < 10.5:
		_security_camp_timer += delta
		if _security_camp_timer >= ANTI_CAMP_TIMEOUT:
			_security_camp_timer = 0.0
			_enter_investigate(Vector3(11.0, 0.0, 8.1), false)
	else:
		_security_camp_timer = 0.0


func _pick_heat_weighted_patrol_index() -> int:
	if grace_timer > 0.0:
		return 7 if _patrol_index == 8 else 8
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var cold_bias: float = float(mods.get("cold_storage_bias", 1.0))
	var incomplete_objs: Array[Vector3] = TaskManager.get_incomplete_task_positions() if (horror_tier >= 5 and TaskManager.has_method("get_incomplete_task_positions")) else []
	var total_w: float = 0.0
	var weights: Array[float] = []
	for i: int in range(_patrol_points.size()):
		var wp: Vector3 = _patrol_points[i]
		var zone: String = EntityMemory.get_zone_for_pos(wp)
		var w: float = 1.0 + memory.get_zone_heat(zone) * 0.06
		if zone == "cold_storage":
			w *= cold_bias
		if not incomplete_objs.is_empty():
			for obj_p: Vector3 in incomplete_objs:
				if Vector2(wp.x - obj_p.x, wp.z - obj_p.z).length() <= 11.0:
					w += 3.5
					break
		if i == _patrol_index:
			w *= 0.2
		weights.append(w)
		total_w += w
	var pick: float = _rng.randf() * total_w
	var accum: float = 0.0
	for i: int in range(weights.size()):
		accum += weights[i]
		if pick <= accum:
			return i
	return (_patrol_index + 1) % _patrol_points.size()


func _tick_patrol(delta: float) -> void:
	_look_yaw_offset = DeviceParityManager.damp(_look_yaw_offset, 0.0, 5.0, delta)
	if _waypoint_pause_timer > 0.0:
		_waypoint_pause_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		return

	if nav_agent.is_navigation_finished():
		_waypoint_pause_timer = WAYPOINT_PAUSE
		var mods: Dictionary = GameManager.get_effective_modifiers()
		if grace_timer <= 0.0 and memory.aggression > 40.0 and _rng.randf() < float(mods["stalk_chance"]):
			_enter_stalk()
			return
		_patrol_index = _pick_heat_weighted_patrol_index()
		_set_nav_target(_patrol_points[_patrol_index])
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var mods: Dictionary = GameManager.get_effective_modifiers()
	_move_along_nav(float(mods["patrol_speed"]))


func _enter_stalk() -> void:
	current_state = State.STALK
	_stalk_timer = 10.0
	var target: Vector3 = _patrol_points[_pick_heat_weighted_patrol_index()]
	var player: Node3D = _get_player()
	if player != null and grace_timer <= 0.0:
		var hot_zone: String = memory.get_hottest_zone()
		if memory.get_zone_heat(hot_zone) > 12.0:
			for wp: Vector3 in _patrol_points:
				if EntityMemory.get_zone_for_pos(wp) == hot_zone:
					target = wp
					break
		else:
			target = player.global_position
	_set_nav_target(target)


func _tick_stalk(delta: float) -> void:
	_stalk_timer -= delta
	_look_yaw_offset = sin(_sim_time * 1.4) * deg_to_rad(25.0)
	if nav_agent.is_navigation_finished() or _stalk_timer <= 0.0:
		current_state = State.PATROL
		_patrol_index = _pick_heat_weighted_patrol_index()
		_set_nav_target(_patrol_points[_patrol_index])
		return
	_move_along_nav(SPEED_STALK)


func _find_nearest_locker(pos: Vector3, max_dist: float) -> Node3D:
	var lockers: Array[Node] = get_tree().get_nodes_in_group("locker")
	var best: Node3D = null
	var best_d_sq: float = max_dist * max_dist
	for n: Node in lockers:
		if not (n is Node3D):
			continue
		var lk: Node3D = n as Node3D
		var d_sq: float = lk.global_position.distance_squared_to(pos)
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			best = lk
	return best


func _tick_investigate(delta: float) -> void:
	if not _investigate_arrived:
		_look_yaw_offset = 0.0
		if nav_agent.is_navigation_finished():
			_investigate_arrived = true
			_state_timer = _investigate_pause_duration
			if not _sonar_played:
				_sonar_played = true
				AudioManager.play_sfx_3d("entity_sonar", global_position + Vector3(0.0, 2.0, 0.0), 30.0, 1.0, 1.0)
			velocity.x = 0.0
			velocity.z = 0.0

			# Check nearby locker based on difficulty chance or locker suspicion memory
			var near_locker: Node3D = _find_nearest_locker(global_position, 3.6)
			if near_locker != null:
				var mods: Dictionary = GameManager.get_effective_modifiers()
				var susp: float = memory.get_locker_suspicion(near_locker.get_instance_id())
				if susp > 25.0 or _rng.randf() < float(mods["locker_check_chance"]):
					_enter_check_locker(near_locker)
					return
		else:
			var mods: Dictionary = GameManager.get_effective_modifiers()
			_move_along_nav(float(mods["investigate_speed"]))
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_state_timer -= delta
		# Head scan ±70 deg
		_look_yaw_offset = sin((_investigate_pause_duration - _state_timer) * 2.1) * deg_to_rad(70.0)
		if _state_timer <= 0.0:
			if horror_tier >= 4 and _try_begin_false_retreat(_investigate_pos):
				return
			current_state = State.PATROL
			_look_yaw_offset = 0.0
			_set_nav_target(_patrol_points[_patrol_index])


func _enter_check_locker(locker: Node3D) -> void:
	_target_locker = locker
	_locker_arrived = false
	_locker_check_timer = 0.0
	current_state = State.CHECK_LOCKER
	var front_pos: Vector3 = locker.global_position + locker.global_transform.basis.z.normalized() * 1.25
	_set_nav_target(front_pos)


func _release_locker_inspection() -> void:
	if _target_locker != null and is_instance_valid(_target_locker) and _target_locker.has_method("set_being_inspected"):
		_target_locker.call("set_being_inspected", false)


func request_flash_stun_from_client(origin: Vector3, forward: Vector3) -> void:
	if NetworkManager.is_online() and not NetworkManager.is_authority():
		_rpc_try_flash_stun.rpc_id(1, origin, forward)
	else:
		_validate_and_apply_flash_stun(origin, forward)


@rpc("any_peer", "call_local", "reliable")
func _rpc_try_flash_stun(origin: Vector3, forward: Vector3) -> void:
	if not multiplayer.is_server():
		return
	_validate_and_apply_flash_stun(origin, forward)


func _validate_and_apply_flash_stun(origin: Vector3, forward: Vector3) -> void:
	var target_pt: Vector3 = global_position + Vector3(0.0, 1.9, 0.0)
	var to_e: Vector3 = target_pt - origin
	var dist: float = to_e.length()
	if dist > 14.0 or dist < 0.05:
		return
	if forward.normalized().dot(to_e / dist) < cos(deg_to_rad(32.0)):
		return
	if _is_wall_between(origin, target_pt):
		return
	apply_flash_stun(1.8)


func apply_flash_stun(duration: float = 1.8) -> void:
	if current_state == State.INTRO_SCARE or _jumpscare_triggered:
		return
	_release_locker_inspection()
	_target_locker = null
	current_state = State.STUNNED
	_stun_timer = duration
	velocity.x = 0.0
	velocity.z = 0.0
	AudioManager.play_sfx_3d("entity_stun", global_position + Vector3(0.0, 2.0, 0.0), 30.0, 1.5, 1.0)
	if visuals != null and visuals.has_method("play_stun_pose"):
		visuals.call("play_stun_pose", true)
	GameManager.unlock_achievement("ach_blinding_light")


func _tick_stunned(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_stun_timer -= delta
	if _stun_timer <= 0.0:
		if visuals != null and visuals.has_method("play_stun_pose"):
			visuals.call("play_stun_pose", false)
		var mods: Dictionary = GameManager.get_effective_modifiers()
		memory.add_aggression(25.0, float(mods["aggression_gain_mult"]))
		var player: Node3D = _get_player()
		if player != null and _can_see_player:
			_last_known_player_pos = player.global_position
			current_state = State.CHASE
			_lost_sight_timer = 0.0
		else:
			_enter_search()


func is_mimicry_enabled() -> bool:
	return GameManager.shift_level >= 6


func _tick_mimicry(delta: float) -> void:
	if not is_mimicry_enabled():
		return
	if _mimic_pause_timer > 0.0:
		_mimic_pause_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if current_state != State.PATROL and current_state != State.STALK and current_state != State.SEARCH:
		return
	if _can_see_player:
		return
	var player: Node3D = _get_player()
	if player == null:
		return
	var dist: float = global_position.distance_to(player.global_position)
	if dist < 10.0 or dist > 26.0:
		return
	_mimic_timer -= delta
	if _mimic_timer <= 0.0:
		var is_hard: bool = int(GameManager.current_difficulty) >= 2
		_mimic_timer = _rng.randf_range(20.0, 32.0) if is_hard else _rng.randf_range(26.0, 42.0)
		_mimic_pause_timer = 0.5
		if visuals != null and visuals.has_method("trigger_mimic_twitch"):
			visuals.call("trigger_mimic_twitch")
		var pool: Array[String] = ["scanner_beep", "upload_ping", "breaker_switch", "entity_sonar"]
		var sfx: String = pool[_rng.randi_range(0, pool.size() - 1)]
		AudioManager.play_sfx_3d(sfx, global_position + Vector3(0.0, 1.9, 0.0), 30.0, -3.5, _rng.randf_range(0.78, 0.88))


func _tick_check_locker(delta: float) -> void:
	if _target_locker == null or not is_instance_valid(_target_locker):
		_enter_search()
		return

	if not _locker_arrived:
		if nav_agent.is_navigation_finished() or global_position.distance_to(_target_locker.global_position) < 2.1:
			_locker_arrived = true
			_locker_check_timer = 0.0
			if _target_locker.has_method("set_being_inspected"):
				_target_locker.call("set_being_inspected", true)
			AudioManager.play_sfx_3d("entity_sonar", global_position + Vector3(0.0, 2.0, 0.0), 22.0, 1.5, 0.88)
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			_move_along_nav(SPEED_PATROL)
		return

	velocity.x = 0.0
	velocity.z = 0.0
	var to_lk: Vector3 = _target_locker.global_position - global_position
	if to_lk.length_squared() > 0.01:
		rotation.y = DeviceParityManager.damp_angle(rotation.y, atan2(-to_lk.x, -to_lk.z), 9.0, delta)
	_locker_check_timer += delta
	var compromised_now: bool = _target_locker.has_method("is_player_compromised") and bool(_target_locker.call("is_player_compromised"))
	if compromised_now and _locker_check_timer >= 0.45:
		_release_locker_inspection()
		if _target_locker.has_method("force_open_by_entity"):
			_target_locker.call("force_open_by_entity")
		var player: Node3D = _get_player()
		_target_locker = null
		if player != null and global_position.distance_to(player.global_position) < 3.2:
			_trigger_jumpscare(player)
		else:
			current_state = State.CHASE
		return
	if _locker_check_timer >= CHECK_LOCKER_DURATION:
		_release_locker_inspection()
		if compromised_now:
			if _target_locker.has_method("force_open_by_entity"):
				_target_locker.call("force_open_by_entity")
			var player2: Node3D = _get_player()
			_target_locker = null
			if player2 != null and global_position.distance_to(player2.global_position) < 3.2:
				_trigger_jumpscare(player2)
			else:
				current_state = State.CHASE
		else:
			if _target_locker != null and bool(_target_locker.get("is_occupied")):
				GameManager.unlock_achievement("ach_last_breath")
			_target_locker = null
			_enter_search()


func _tick_alert(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_look_yaw_offset = 0.0
	var player: Node3D = _get_player()
	if player != null:
		var dir: Vector3 = player.global_position - global_position
		if dir.length_squared() > 0.01:
			rotation.y = DeviceParityManager.damp_angle(rotation.y, atan2(-dir.x, -dir.z), 10.0, delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		current_state = State.CHASE
		_lost_sight_timer = 0.0
		_chase_refresh_timer = 0.0


func _tick_chase(delta: float) -> void:
	_look_yaw_offset = 0.0
	var player: Node3D = _get_player()
	if player == null:
		_enter_search()
		return

	var dist: float = global_position.distance_to(player.global_position)
	if dist < CAPTURE_DISTANCE and _can_see_player:
		_trigger_jumpscare(player)
		return

	_chase_refresh_timer -= delta
	if _chase_refresh_timer <= 0.0:
		_chase_refresh_timer = 0.15
		if _can_see_player:
			var lead_target: Vector3 = player.global_position
			if player is CharacterBody3D:
				lead_target += (player as CharacterBody3D).velocity * 0.35
			_set_nav_target(lead_target)
		else:
			_set_nav_target(_last_known_player_pos)

	if not _can_see_player:
		_lost_sight_timer += delta
		if _lost_sight_timer >= LOST_SIGHT_TIMEOUT:
			_enter_search()
			return
	else:
		_lost_sight_timer = 0.0

	var mods: Dictionary = GameManager.get_effective_modifiers()
	_move_along_nav(float(mods["chase_speed"]) * _punish_speed_mult)


func _tick_search(delta: float) -> void:
	_state_timer -= delta
	_look_yaw_offset = sin(_state_timer * 2.8) * deg_to_rad(55.0)
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var max_probes: int = int(mods["search_probes"])
	if nav_agent.is_navigation_finished():
		if _search_shifts_done < max_probes:
			_search_shifts_done += 1
			var offset: Vector3 = Vector3(
				_rng.randf_range(-SEARCH_RADIUS, SEARCH_RADIUS),
				0.0,
				_rng.randf_range(-SEARCH_RADIUS, SEARCH_RADIUS)
			)
			_search_target = Vector3(
				clampf(_last_known_player_pos.x + offset.x, 1.5, 46.5),
				0.0,
				clampf(_last_known_player_pos.z + offset.z, 1.5, 46.5)
			)
			_set_nav_target(_search_target)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		_move_along_nav(SPEED_SEARCH)

	if _state_timer <= 0.0:
		if horror_tier >= 4 and _try_begin_false_retreat(_last_known_player_pos):
			return
		current_state = State.PATROL
		_look_yaw_offset = 0.0
		_set_nav_target(_patrol_points[_patrol_index])


func _try_begin_false_retreat(origin_pos: Vector3) -> bool:
	var chance: float = 0.55 if horror_tier >= 5 else 0.35
	if _rng.randf() >= chance:
		return false
	var away_dir: Vector3 = global_position - origin_pos
	away_dir.y = 0.0
	if away_dir.length_squared() < 0.01:
		away_dir = global_transform.basis.z
	away_dir = away_dir.normalized()
	var retreat_pt: Vector3 = Vector3(
		clampf(global_position.x + away_dir.x * 5.5, 2.0, 46.0),
		0.0,
		clampf(global_position.z + away_dir.z * 5.5, 2.0, 46.0)
	)
	_false_retreat_return_pos = Vector3(clampf(origin_pos.x, 2.0, 46.0), 0.0, clampf(origin_pos.z, 2.0, 46.0))
	_false_retreat_phase = 0
	_false_retreat_timer = 2.4
	current_state = State.FALSE_RETREAT
	_set_nav_target(retreat_pt)
	return true


func _tick_false_retreat(delta: float) -> void:
	if _false_retreat_phase == 0:
		if nav_agent.is_navigation_finished():
			_false_retreat_phase = 1
			_false_retreat_timer = 2.4
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			_move_along_nav(SPEED_PATROL)
	elif _false_retreat_phase == 1:
		velocity.x = 0.0
		velocity.z = 0.0
		_false_retreat_timer -= delta
		if _false_retreat_timer <= 0.0:
			_false_retreat_phase = 2
			_set_nav_target(_false_retreat_return_pos)
			if horror_tier >= 3:
				AudioManager.play_sfx_3d("monster_jaw_click", global_position + Vector3(0.0, 2.0, 0.0), 20.0, -3.5, _rng.randf_range(0.92, 1.08))
	else:
		if nav_agent.is_navigation_finished():
			current_state = State.PATROL
			_patrol_index = _pick_heat_weighted_patrol_index()
			_set_nav_target(_patrol_points[_patrol_index])
		else:
			_move_along_nav(SPEED_STALK)


func _tick_horror_audio_and_aura(delta: float) -> void:
	# Stage 4+ ceiling lamp flicker/dim aura (7.5 m, 0.25 s tick, zero-alloc)
	if horror_tier >= 4:
		_aura_update_timer -= delta
		if _aura_update_timer <= 0.0:
			_aura_update_timer = 0.25
			if (_cached_zone_culler == null or not is_instance_valid(_cached_zone_culler)) and get_tree() != null:
				var cullers: Array[Node] = get_tree().get_nodes_in_group("zone_light_culler")
				if not cullers.is_empty():
					_cached_zone_culler = cullers[0]
			if _cached_zone_culler != null and _cached_zone_culler.has_method("set_monster_aura"):
				_cached_zone_culler.call("set_monster_aura", global_position, current_state != State.STUNNED)

	var p: Node3D = _get_player()
	if p == null or current_state == State.STUNNED or current_state == State.INTRO_SCARE:
		return
	var dist: float = global_position.distance_to(p.global_position)
	if horror_tier >= 2 and dist <= 18.0:
		_rasp_breath_timer -= delta
		if _rasp_breath_timer <= 0.0:
			_rasp_breath_timer = _rng.randf_range(6.5, 10.5)
			AudioManager.play_sfx_3d("monster_rasp_breath", global_position + Vector3(0.0, 2.0, 0.0), 22.0, -4.5, _rng.randf_range(0.90, 1.06))
	if horror_tier >= 3 and dist <= 22.0 and (current_state == State.INVESTIGATE or current_state == State.SEARCH or current_state == State.STALK):
		_jaw_click_timer -= delta
		if _jaw_click_timer <= 0.0:
			_jaw_click_timer = _rng.randf_range(9.0, 14.0)
			AudioManager.play_sfx_3d("monster_jaw_click", global_position + Vector3(0.0, 2.1, 0.0), 24.0, -2.5, _rng.randf_range(0.92, 1.12))
	if dist <= 24.0 and (current_state == State.STALK or current_state == State.SEARCH):
		_claw_drag_timer -= delta
		if _claw_drag_timer <= 0.0:
			_claw_drag_timer = AudioManager.get_sfx_duration("robot_claw_drag", 8.0) + _rng.randf_range(1.5, 4.0)
			if _claw_sfx_handle != -1:
				AudioManager.stop_managed_sfx(_claw_sfx_handle, 0.04)
			_claw_sfx_handle = AudioManager.play_managed_sfx("robot_claw_drag", global_position + Vector3(0.0, 0.6, 0.0), false, false, -4.5, 22.0)
	elif _claw_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_claw_sfx_handle, 0.10)
		_claw_sfx_handle = -1


func is_punishment_active() -> bool:
	return _punish_speed_timer > 0.0 or current_state == State.LETHAL_PUNISH


func is_lethal_punish_active() -> bool:
	return current_state == State.LETHAL_PUNISH


func trigger_mistake_punishment(target_player: Node, reason: String = "mistake") -> void:
	if target_player == null or not (target_player is Node3D):
		target_player = _get_player()
	if target_player == null:
		return
	var p3: Node3D = target_player as Node3D
	if NetworkManager.is_online() and not NetworkManager.is_authority():
		_rpc_req_mistake_punishment.rpc_id(1, int(p3.get("peer_id")), reason)
		return
	_apply_mistake_punishment(p3, reason)


@rpc("any_peer", "reliable")
func _rpc_req_mistake_punishment(peer_id: int, reason: String) -> void:
	if not multiplayer.is_server():
		return
	for p: Node3D in get_alive_players():
		if int(p.get("peer_id")) == peer_id:
			_apply_mistake_punishment(p, reason)
			return


func _apply_mistake_punishment(p3: Node3D, _reason: String) -> void:
	var diff_i: int = int(GameManager.current_difficulty) if GameManager != null else 1
	var mods: Dictionary = GameManager.get_effective_modifiers()
	memory.add_aggression(25.0, float(mods.get("aggression_gain_mult", 1.0)))
	_target_player = p3
	_last_known_player_pos = p3.global_position
	if _lunge_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_lunge_sfx_handle, 0.0)
	_lunge_sfx_handle = AudioManager.play_managed_sfx("robot_attack_lunge", p3.global_position + Vector3(0.0, 1.6, 0.0), false, false, 2.0, 38.0)
	if diff_i >= 2:
		# HARD / NIGHTMARE: Lethal interception lunge behind player
		current_state = State.LETHAL_PUNISH
		_lethal_punish_target = p3
		_lethal_punish_timer = 0.55
		var behind: Vector3 = p3.global_position + p3.global_transform.basis.z.normalized() * 2.4
		behind.y = 0.0
		if get_world_3d() != null and get_world_3d().navigation_map.is_valid() and NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0:
			behind = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, behind)
		global_position = Vector3(behind.x, 0.0, behind.z)
		reset_physics_interpolation()
		_set_nav_target(p3.global_position)
	else:
		# EASY / STANDARD: Enraged 1.45x speed chase straight toward player synced to lunge audio
		_punish_speed_timer = maxf(5.5, AudioManager.get_sfx_duration("robot_attack_lunge", 5.5))
		_punish_speed_mult = 1.45
		current_state = State.CHASE
		_lost_sight_timer = 0.0
		_set_nav_target(p3.global_position)


func _tick_lethal_punish(delta: float) -> void:
	if _lethal_punish_target == null or not is_instance_valid(_lethal_punish_target):
		current_state = State.SEARCH
		return
	var target_p: Node3D = _lethal_punish_target
	_lethal_punish_timer -= delta
	_set_nav_target(target_p.global_position)
	_move_along_nav(9.5)
	if _lethal_punish_timer <= 0.0 or global_position.distance_to(target_p.global_position) <= 1.85:
		_trigger_jumpscare(target_p)


func _enter_investigate(pos: Vector3, is_noise_alert: bool) -> void:
	if is_noise_alert:
		GameManager.register_noise_alert()
	_investigate_pos = Vector3(clampf(pos.x, 1.5, 46.5), 0.0, clampf(pos.z, 1.5, 46.5))
	_investigate_arrived = false
	_sonar_played = false
	current_state = State.INVESTIGATE
	_set_nav_target(_investigate_pos)
	if horror_tier >= 3:
		AudioManager.play_sfx_3d("monster_jaw_click", global_position + Vector3(0.0, 2.1, 0.0), 24.0, -2.0, _rng.randf_range(0.92, 1.08))


func _enter_alert() -> void:
	var mods: Dictionary = GameManager.get_effective_modifiers()
	current_state = State.ALERT
	_state_timer = float(mods["alert_delay"])
	if horror_tier >= 5 and _apex_screech_cooldown <= 0.0:
		_apex_screech_cooldown = 12.0
		AudioManager.play_sfx_3d("monster_apex_screech", global_position + Vector3(0.0, 2.1, 0.0), 38.0, 2.5, 1.0)
	else:
		AudioManager.play_sfx_3d("entity_alert", global_position + Vector3(0.0, 2.0, 0.0), 34.0, 2.0, 1.0)
	GameManager.register_detection()
	memory.add_aggression(20.0, float(mods["aggression_gain_mult"]))

	var player: Node3D = _get_player()
	if player != null:
		var eye_pos: Vector3 = visuals.get_eye_world_position()
		var p_head: Node3D = player.get_node_or_null("Head") as Node3D
		var p_eye: Vector3 = p_head.global_position if p_head != null else (player.global_position + Vector3(0.0, 1.6, 0.0))
		var dist: float = p_eye.distance_to(eye_pos)
		var p_fwd: Vector3 = -p_head.global_transform.basis.z.normalized() if p_head != null else -player.global_transform.basis.z.normalized()
		var to_ent: Vector3 = (eye_pos - p_eye).normalized()
		if p_fwd.dot(to_ent) > 0.88 and dist < 16.0:
			if player.has_method("on_eye_contact_horror"):
				player.call("on_eye_contact_horror", eye_pos)
			visuals.trigger_eye_contact_react(p_eye)


func _enter_search() -> void:
	current_state = State.SEARCH
	_state_timer = SEARCH_DURATION
	_search_shifts_done = 0
	_set_nav_target(_last_known_player_pos)


func _trigger_jumpscare(player: Node3D) -> void:
	if _jumpscare_triggered:
		return
	_jumpscare_triggered = true
	_jumpscare_timer = 0.0
	if NetworkManager.is_online() and NetworkManager.is_authority():
		if player.has_method("force_drop_carried_item_for_network"):
			player.call("force_drop_carried_item_for_network")
		var target_pid: int = int(player.get("peer_id"))
		player.set("net_is_alive", false)
		NetworkManager.mark_player_captured(target_pid)
		AudioManager.play_sfx_3d_synced("capture_crunch", global_position + Vector3(0.0, 1.8, 0.0), 30.0, 0.0, 1.0)
		if player.has_method("_rpc_play_local_capture_and_spectate"):
			player.call("rpc_id", target_pid, "_rpc_play_local_capture_and_spectate", visuals.get_eye_world_position())
		if NetworkManager.get_alive_peer_ids().is_empty():
			GameManager.trigger_game_over("all_captured")
		else:
			_post_capture_pause_timer = 1.5
		return
	if player.has_method("start_capture_sequence"):
		player.call("start_capture_sequence", self)
	else:
		GameManager.set_state(GameManager.GameState.JUMPSCARE)
		AudioManager.play_sfx_2d("robot_kill_impact", 1.5, 1.0)
		if player.has_method("trigger_jumpscare_camera"):
			player.call("trigger_jumpscare_camera", visuals.get_eye_world_position())


func _set_nav_target(pos: Vector3) -> void:
	var flat_pos: Vector3 = Vector3(pos.x, 0.0, pos.z)
	if _nav_recalc_cooldown > 0.0 and flat_pos.distance_squared_to(_last_nav_target) < 2.25:
		return
	_last_nav_target = flat_pos
	_nav_recalc_cooldown = 0.25 if (GameManager != null and GameManager.is_mobile_ui()) else 0.22
	nav_agent.target_position = flat_pos


func _move_along_nav(speed: float) -> void:
	var dt: float = get_physics_process_delta_time()
	if _nav_recalc_cooldown > 0.0:
		_nav_recalc_cooldown = maxf(0.0, _nav_recalc_cooldown - dt)
	_group_cache_timer -= dt
	if _group_cache_timer <= 0.0:
		_group_cache_timer = 0.5
		if get_tree() != null:
			_cached_shutters = get_tree().get_nodes_in_group("fire_shutter")
			_cached_uv_nodes = get_tree().get_nodes_in_group("uv_reveal")
	# React to closed FireShutter doors by slamming and rerouting around AISLE 00
	if _shutter_slam_cooldown <= 0.0:
		for sh_n: Node in _cached_shutters:
			if is_instance_valid(sh_n) and sh_n is Node3D and sh_n.has_method("is_closed") and bool(sh_n.call("is_closed")):
				var sh3: Node3D = sh_n as Node3D
				var w: float = float(sh3.get("door_width"))
				if absf(global_position.z - sh3.global_position.z) < 1.35 and absf(global_position.x - sh3.global_position.x) < w * 0.55:
					_shutter_slam_cooldown = 3.0
					AudioManager.play_sfx_3d("glass_slam", sh3.global_position + Vector3(0.0, 1.5, 0.0), 26.0, 1.5, 0.85)
					var mods: Dictionary = GameManager.get_effective_modifiers()
					memory.add_aggression(15.0, float(mods["aggression_gain_mult"]))
					var bypass: Vector3 = Vector3(23.25, 0.0, 22.0) if global_position.z < sh3.global_position.z else Vector3(23.25, 0.0, 32.0)
					_nav_recalc_cooldown = 0.0
					_set_nav_target(bypass)
					break

	var next_pos: Vector3 = nav_agent.get_next_path_position()
	var dir: Vector3 = next_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0025:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed


func _get_player() -> Node3D:
	if _target_player != null and is_instance_valid(_target_player):
		var av: Variant = _target_player.get("net_is_alive")
		if av == null or bool(av):
			return _target_player
	var alive: Array[Node3D] = get_alive_players()
	if alive.is_empty():
		return null
	var best: Node3D = alive[0]
	var best_d: float = global_position.distance_squared_to(best.global_position)
	for i: int in range(1, alive.size()):
		var d: float = global_position.distance_squared_to(alive[i].global_position)
		if d < best_d:
			best_d = d
			best = alive[i]
	_target_player = best
	return best


func enter_intro_scare(start_pos: Vector3) -> void:
	if _retreat_tween != null and _retreat_tween.is_valid():
		_retreat_tween.kill()
		_retreat_tween = null
	current_state = State.INTRO_SCARE
	_intro_retreat_active = false
	_can_see_player = false
	_jumpscare_triggered = false
	velocity = Vector3.ZERO
	global_position = start_pos
	reset_physics_interpolation()
	visuals.play_scare_pose(false)


func play_window_scare(window_pos: Vector3, look_target: Vector3) -> void:
	current_state = State.INTRO_SCARE
	_intro_retreat_active = false
	global_position = window_pos
	var dir: Vector3 = look_target - window_pos
	if dir.length_squared() > 0.001:
		rotation.y = atan2(-dir.x, -dir.z)
	reset_physics_interpolation()
	visuals.play_scare_pose(true)


func begin_intro_retreat(retreat_target: Vector3, duration: float = 0.9) -> void:
	_intro_retreat_active = true
	visuals.play_scare_pose(false)
	var dir: Vector3 = retreat_target - global_position
	if dir.length_squared() > 0.001:
		rotation.y = atan2(-dir.x, -dir.z)
	if _retreat_tween != null and _retreat_tween.is_valid():
		_retreat_tween.kill()
	_retreat_tween = create_tween()
	_retreat_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_retreat_tween.tween_property(self, "global_position", retreat_target, duration)


func finish_intro_scare(patrol_spawn_pos: Vector3, grace_seconds: float) -> void:
	if _retreat_tween != null and _retreat_tween.is_valid():
		_retreat_tween.kill()
		_retreat_tween = null
	_intro_retreat_active = false
	visuals.play_scare_pose(false)
	global_position = patrol_spawn_pos
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	grace_timer = grace_seconds
	var mods: Dictionary = GameManager.get_effective_modifiers()
	memory.set_initial_aggression(float(mods.get("start_aggression", 0.0)))
	memory.zone_heat_mult = float(mods.get("zone_heat_mult", 1.0))
	_patrol_index = 7
	current_state = State.PATROL
	_set_nav_target(_patrol_points[_patrol_index])


func apply_graphics_quality(quality: int) -> void:
	if visuals != null and visuals.has_method("apply_graphics_quality"):
		visuals.call("apply_graphics_quality", quality)
