class_name PlayerController
extends CharacterBody3D

signal prompt_updated(text: String)
signal interact_button_state_updated(can_act: bool, verb_key: String)
signal hold_progress_updated(progress: float)
signal hud_stats_updated(stamina: float, battery: float, carrying: bool)
signal dread_vfx_updated(aberration: float, signal_lost: float)
signal tactical_hud_updated(is_uv: bool, flash_cd: float, breath_air: float, inspecting: bool, holding_breath: bool)
signal local_player_captured()
signal mobile_context_updated(carrying_crate: bool, carrying_beacon: bool, in_locker: bool, inspecting_locker: bool, battery_pct: float, is_crouching_now: bool, is_uv: bool, flash_cd: float)
signal stealth_state_changed(state_id: int, exposure: float, floor_surface: String)
signal keycards_changed(count: int)
signal temperature_updated(temp_c: float, warning_level: int)

const SPEED_WALK: float = 3.6
const SPEED_SPRINT: float = 6.0
const SPEED_CROUCH: float = 1.8
const CARRY_SPEED_MULT: float = 0.75
const BEACON_CARRY_SPEED_MULT: float = 0.88

const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.0
const STAND_CAM_Y: float = 1.62
const CROUCH_CAM_Y: float = 0.88

const STAMINA_MAX: float = 100.0
const STAMINA_DRAIN: float = 22.0
const STAMINA_REGEN: float = 16.0
const STAMINA_REGEN_DELAY: float = 1.5
const STAMINA_EXHAUST_LOW: float = 15.0
const STAMINA_EXHAUST_RECOVER: float = 30.0

const BATTERY_DRAIN: float = 0.75
const CRANK_RATE: float = 18.0
const CRANK_NOISE_INTERVAL: float = 0.5
const FLASHLIGHT_BASE_ENERGY: float = 3.85
const FLASHLIGHT_SPILL_ENERGY: float = 0.36
const FLASHLIGHT_UV_ENERGY: float = 2.1
const FLASHLIGHT_UV_RANGE: float = 12.5
const FLASHLIGHT_UV_SPILL_ENERGY: float = 0.28
const FLASH_OVERLOAD_COST: float = 35.0
const FLASH_OVERLOAD_COOLDOWN: float = 25.0
const FLASH_OVERLOAD_RANGE: float = 14.0
const BREATH_DRAIN_RATE: float = 24.0
const BREATH_RECOVER_RATE: float = 45.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRayCast
@onready var carry_point: Marker3D = $Head/Camera3D/CarryPoint
@onready var flashlight_pivot: Node3D = $FlashlightPivot
@onready var flashlight: SpotLight3D = $FlashlightPivot/SpotLight3D
@onready var flashlight_spill: SpotLight3D = $FlashlightPivot/SpillLight3D
@onready var acoustic_sensor: AcousticSensor = $AcousticSensor

var stamina: float = STAMINA_MAX
var battery: float = 100.0
var max_battery: float = 100.0
var battery_drain_rate: float = BATTERY_DRAIN
var flashlight_on: bool = true
var is_uv_mode: bool = false
var overload_cooldown: float = 0.0
var _overload_strobe_timer: float = 0.0
var breath_air: float = 100.0
var _was_holding_breath: bool = false
var is_crouching: bool = false
var current_light_exposure: float = 0.5
var current_concealment_state: int = StealthVisibility.ConcealmentState.DIM_LIGHT
var current_floor_surface: String = "concrete"
var peek_amount: float = 0.0
var mobile_peek_dir: float = 0.0
var keycards: Array[String] = []
var player_temp_c: float = 36.6
var _cool_buff_timer: float = 0.0
var _heat_beep_timer: float = 0.0
var _heat_hb_timer: float = 0.0
var _last_temp_warn: int = -1
var _last_temp_emit: float = -1.0
var _fl_toggle_cd: float = 0.0
var _uv_sfx_handle: int = -1
var _uv_color_blend: float = 0.0
var _strobe_sfx_handle: int = -1
var _strobe_duration: float = 1.8
var _crank_sfx_handle: int = -1
var _flicker_sfx_timer: float = 0.0
var _footstep_sfx_handle: int = -1
var _footstep_sfx_slot: String = ""
var _pant_sfx_handle: int = -1
var _capture_duration: float = 1.35
var _kill_sfx_handle: int = -1

# Multiplayer synchronized state
var peer_id: int = 1
var net_position: Vector3 = Vector3.ZERO
var net_yaw: float = 0.0
var net_pitch: float = 0.0
var net_crouching: bool = false
var net_flashlight_on: bool = true
var net_uv_mode: bool = false
var net_is_alive: bool = true
var net_in_locker: bool = false
var net_carry_kind: int = 0
var _avatar_root: Node3D = null
var _remote_fl: SpotLight3D = null
var _remote_step_timer: float = 0.0
var _remote_last_pos: Vector3 = Vector3.ZERO
var _voice_player_3d: AudioStreamPlayer3D = null
var _voice_playback: AudioStreamGeneratorPlayback = null
var _ceiling_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _magnet_shape_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _magnet_sphere: SphereShape3D = SphereShape3D.new()
var is_in_crawlway: bool = false

# Mobile multitouch input channels
var mobile_move_vector: Vector2 = Vector2.ZERO
var mobile_sprint: bool = false
var mobile_hold_interact: bool = false
var mobile_hold_breath: bool = false
var mobile_hold_dynamo: bool = false

var _crouch_toggled: bool = false
var _crouch_blend: float = 0.0
var _crouch_nod: float = 0.0
var _exhausted: bool = false
var _stamina_delay_timer: float = 0.0
var _breath_noise_timer: float = 0.0
var _crank_noise_timer: float = 0.0
var _crank_active: bool = false
var _crank_phase: float = 0.0
var _flicker_timer: float = 0.0
var _bob_phase: float = 0.0
var _bob_prev_sin: float = 0.0
var _bob_step_cooldown: float = 0.0
var _idle_breath_time: float = 0.0
var _strafe_input: float = 0.0
var _cam_roll: float = 0.0
var _sprint_fov_offset: float = 0.0
var _is_sprinting_now: bool = false
var _is_moving_now: bool = false
var _horiz_speed: float = 0.0
var _was_on_floor: bool = true
var _landing_dip: float = 0.0
var _prev_yaw: float = 0.0
var _prev_pitch: float = 0.0
var _carry_lag_pos: Vector3 = Vector3.ZERO
var _carry_base_pos: Vector3 = Vector3(0.0, -0.22, -1.05)
var _fl_bob_offset: Vector3 = Vector3.ZERO
var _dust_particles: GPUParticles3D = null
var _gravity: float = 18.0

var _pitch: float = 0.0
var _fl_yaw: float = 0.0
var _fl_pitch: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _carried_crate: CargoCrate = null
var _carried_beacon: BeaconModule = null
var _carried_canister: Node3D = null
var _beacon_hum_timer: float = 0.0
var _stealth_timer: float = 0.0
var _last_emitted_stealth_state: int = -1
var _last_emitted_floor_surface: String = ""
var _cached_zone_culler: Node = null
var _cached_lighting_ctrl: Node = null
var _cached_uv_nodes: Array[Node] = []
var _uv_cache_timer: float = 0.0
var _peek_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _current_locker: Node = null
var _locker_base_yaw: float = 0.0

const INTERACT_COOLDOWN: float = 0.30

var _active_hold_target: Node = null
var _was_hold_pressed: bool = false
var _interact_cooldown: float = 0.0

var _jumpscare_active: bool = false
var _jumpscare_target: Vector3 = Vector3.ZERO
var _jumpscare_timer: float = 0.0
var _jumpscare_base_cam_pos: Vector3 = Vector3.ZERO

var _trauma: float = 0.0
var _trauma_time: float = 0.0
var _nudge_tween: Tween = null

var _eye_contact_cooldown: float = 0.0
var _chill_timer: float = 0.0
var _second_beat_timer: float = 0.0
var _fov_punch: float = 0.0
var _dread_aberration: float = 0.0
var _signal_lost: float = 0.0
var _last_emitted_aberration: float = -1.0
var _last_emitted_signal_lost: float = -1.0

var _capture_active: bool = false
var _capture_timer: float = 0.0
var _capture_phase: int = 0
var _capture_entity: Node3D = null
var _capture_entity_start_pos: Vector3 = Vector3.ZERO
var _capture_target_pos: Vector3 = Vector3.ZERO
var _capture_crunch_played: bool = false
var _capture_base_head_y: float = STAND_CAM_Y

var _last_prompt: String = ""
var _last_can_act: bool = false
var _last_verb_key: String = ""
var _has_emitted_btn_state: bool = false
var _last_hold_progress: float = -1.0

var _beam_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _capture_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _bounce_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _floor_bounce_light: OmniLight3D = null
var _bounce_timer: float = 0.0


func _enter_tree() -> void:
	var n_str: String = str(name)
	peer_id = int(n_str) if n_str.is_valid_int() else 1
	if NetworkManager != null and NetworkManager.is_online():
		set_multiplayer_authority(peer_id)
	var sync: MultiplayerSynchronizer = get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if sync != null:
		sync.replication_interval = 0.05
		var cfg: SceneReplicationConfig = SceneReplicationConfig.new()
		for prop_always: String in ["net_position", "net_yaw", "net_pitch"]:
			var np: NodePath = NodePath(".:" + prop_always)
			cfg.add_property(np)
			cfg.property_set_replication_mode(np, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop_change: String in ["net_crouching", "net_flashlight_on", "net_uv_mode", "net_is_alive", "net_in_locker", "net_carry_kind"]:
			var np2: NodePath = NodePath(".:" + prop_change)
			cfg.add_property(np2)
			cfg.property_set_replication_mode(np2, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = cfg


func is_local_player() -> bool:
	return (NetworkManager == null or not NetworkManager.is_online()) or is_multiplayer_authority()


func _ready() -> void:
	add_to_group("player")
	_rng.randomize()
	var slot_idx: int = NetworkManager.get_slot_for_peer(peer_id) if NetworkManager != null else 0
	var slot_col: Color = NetworkManager.get_slot_color(slot_idx) if NetworkManager != null else Color("#e0a820")
	_avatar_root = MeshFactory.create_contractor_avatar(slot_col)
	var n_lbl: Label3D = _avatar_root.find_child("NameLabel", true, false) as Label3D
	if n_lbl != null and NetworkManager != null:
		n_lbl.text = NetworkManager.get_player_name(peer_id)
	_remote_fl = _avatar_root.find_child("RemoteFlashlight", true, false) as SpotLight3D
	add_child(_avatar_root)

	net_position = global_position
	net_yaw = rotation.y
	net_pitch = _pitch
	_remote_last_pos = global_position

	if not is_local_player():
		_avatar_root.visible = true
		if camera != null:
			camera.current = false
		if interact_ray != null:
			interact_ray.enabled = false
		if flashlight != null:
			flashlight.visible = false
			flashlight.shadow_enabled = false
		if flashlight_spill != null:
			flashlight_spill.visible = false
		if acoustic_sensor != null:
			acoustic_sensor.set_process(false)
			acoustic_sensor.set_physics_process(false)
		_setup_remote_voice_player()
		reset_physics_interpolation()
		return

	_avatar_root.visible = false
	var mods: Dictionary = GameManager.get_effective_modifiers()
	max_battery = float(mods["max_battery"])
	battery_drain_rate = float(mods["battery_drain"])
	battery = max_battery
	camera.current = true
	camera.fov = float(GameManager.settings.get("fov", 78.0))
	camera.far = 36.0 if GameManager.is_mobile_ui() else 75.0
	_fl_yaw = rotation.y
	_fl_pitch = _pitch
	_prev_yaw = rotation.y
	_prev_pitch = _pitch
	if carry_point != null:
		_carry_base_pos = carry_point.position
	if interact_ray != null:
		interact_ray.hit_from_inside = true
	if flashlight_pivot != null:
		flashlight_pivot.top_level = true
		flashlight_pivot.global_position = head.global_position
		flashlight_pivot.rotation = Vector3(_fl_pitch, _fl_yaw, 0.0)
	if flashlight != null:
		flashlight.visible = flashlight_on
		flashlight.shadow_enabled = true
		flashlight.light_projector = LightProjectors.get_flashlight_gobo()
		flashlight.shadow_contact_shadows_allow = false
	if flashlight_spill != null:
		flashlight_spill.visible = flashlight_on
	_floor_bounce_light = OmniLight3D.new()
	_floor_bounce_light.name = "FloorBounceLight"
	_floor_bounce_light.top_level = true
	_floor_bounce_light.light_color = Color("#e8dac4")
	_floor_bounce_light.light_energy = 0.0
	_floor_bounce_light.omni_range = 6.5
	_floor_bounce_light.shadow_enabled = false
	_floor_bounce_light.distance_fade_enabled = true
	_floor_bounce_light.distance_fade_begin = 20.0
	_floor_bounce_light.distance_fade_length = 6.0
	add_child(_floor_bounce_light)
	_create_dust_particles()
	_beam_ray_query.collision_mask = 1
	_beam_ray_query.exclude = [get_rid()]
	_bounce_ray_query.collision_mask = 1
	_bounce_ray_query.exclude = [get_rid()]
	_ceiling_ray_query.collision_mask = 1
	_ceiling_ray_query.exclude = [get_rid()]
	_peek_ray_query.collision_mask = 1
	_peek_ray_query.exclude = [get_rid()]
	_magnet_sphere.radius = 0.15
	_magnet_shape_query.shape = _magnet_sphere
	_magnet_shape_query.collision_mask = 8
	_magnet_shape_query.collide_with_areas = true
	_magnet_shape_query.collide_with_bodies = false
	_capture_ray_query.collision_mask = 1
	reset_physics_interpolation()
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.upgrades_changed.connect(_on_upgrades_changed)
	GameManager.app_focus_lost.connect(reset_mobile_inputs)


func _on_upgrades_changed() -> void:
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var old_max: float = max_battery
	max_battery = float(mods["max_battery"])
	if max_battery > old_max:
		battery = minf(max_battery, battery + (max_battery - old_max))


func apply_graphics_quality(quality: int) -> void:
	var mobile: bool = GameManager.is_mobile_ui()
	var s_dict: Dictionary = GameManager.settings
	var view_d: float = float(s_dict.get("gfx_view_distance", 36 if mobile else 75))
	var sh_mode: int = int(s_dict.get("gfx_shadows_mode", 1 if mobile else 2))
	var l_qual: int = int(s_dict.get("gfx_lighting_quality", 1))
	var p_lvl: int = int(s_dict.get("gfx_particles_level", 1 if mobile else 2))
	if camera != null:
		camera.far = clampf(view_d, 22.0, 90.0)
	if flashlight != null:
		flashlight.shadow_enabled = sh_mode >= 1
		flashlight.shadow_normal_bias = 1.5
		flashlight.shadow_opacity = 0.92
		flashlight.shadow_contact_shadows_allow = (sh_mode >= 3 and not mobile)
	if _floor_bounce_light != null:
		var bounce_on: bool = (not mobile) and (l_qual >= 2)
		_floor_bounce_light.visible = bounce_on
		if not bounce_on:
			_floor_bounce_light.light_energy = 0.0
	if _dust_particles != null:
		if p_lvl <= 0:
			_dust_particles.emitting = false
		else:
			var caps: Array[int] = [0, 8, 16, 28]
			if mobile:
				caps[3] = 24
			_dust_particles.amount = caps[clampi(p_lvl, 0, 3)]
			_dust_particles.emitting = true


func _create_dust_particles() -> void:
	_dust_particles = VFXFactory.create_ambient_dust_particles()
	_dust_particles.amount = 16
	add_child(_dust_particles)


func is_holding_interaction() -> bool:
	return _active_hold_target != null


func _exit_tree() -> void:
	_stop_all_player_sfx(true)
	if _nudge_tween != null and _nudge_tween.is_valid():
		_nudge_tween.kill()
		_nudge_tween = null
	if GameManager != null:
		if GameManager.state_changed.is_connected(_on_state_changed):
			GameManager.state_changed.disconnect(_on_state_changed)
		if GameManager.upgrades_changed.is_connected(_on_upgrades_changed):
			GameManager.upgrades_changed.disconnect(_on_upgrades_changed)
		if GameManager.app_focus_lost.is_connected(reset_mobile_inputs):
			GameManager.app_focus_lost.disconnect(reset_mobile_inputs)


func _stop_all_player_sfx(include_kill: bool = false) -> void:
	if _footstep_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_footstep_sfx_handle, 0.04)
		_footstep_sfx_handle = -1
		_footstep_sfx_slot = ""
	if _pant_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_pant_sfx_handle, 0.08)
		_pant_sfx_handle = -1
	if _crank_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_crank_sfx_handle, 0.04)
		_crank_sfx_handle = -1
	if _uv_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_uv_sfx_handle, 0.04)
		_uv_sfx_handle = -1
	if _strobe_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_strobe_sfx_handle, 0.04)
		_strobe_sfx_handle = -1
	if include_kill and _kill_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_kill_sfx_handle, 0.04)
		_kill_sfx_handle = -1


func _on_state_changed(_new_state: GameManager.GameState) -> void:
	if _new_state != GameManager.GameState.PLAYING:
		_stop_all_player_sfx(_new_state != GameManager.GameState.JUMPSCARE)
		if _active_hold_target != null:
			if _active_hold_target.has_method("interact_release"):
				_active_hold_target.call("interact_release", self)
			_active_hold_target = null
			_emit_hold_progress(-1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player() or not net_is_alive:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING or _jumpscare_active:
		return

	if event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION or OS.has_feature("mobile") or GameManager.is_mobile_ui():
			return
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sens: float = float(GameManager.settings.get("sensitivity", 0.0022))
		if _current_locker != null:
			var yaw_delta: float = -mm.relative.x * sens
			var rel_yaw: float = wrapf(rotation.y + yaw_delta - _locker_base_yaw, -PI, PI)
			rel_yaw = clampf(rel_yaw, deg_to_rad(-35.0), deg_to_rad(35.0))
			rotation.y = _locker_base_yaw + rel_yaw
		else:
			rotate_y(-mm.relative.x * sens)
		_pitch = clampf(_pitch - mm.relative.y * sens, deg_to_rad(-72.0), deg_to_rad(72.0))
		head.rotation.x = _pitch
		return

	if event.is_action_pressed("flashlight_toggle") and not event.is_echo():
		_toggle_flashlight()
		return

	if event.is_action_pressed("flashlight_uv_toggle") and not event.is_echo():
		toggle_uv_mode()
		return

	if event.is_action_pressed("flashlight_overload") and not event.is_echo():
		try_flashlight_overload()
		return

	if event.is_action_pressed("crouch_toggle") and not event.is_echo() and _current_locker == null:
		_crouch_toggled = not _crouch_toggled
		return

	if event.is_action_pressed("drop_gentle") and not event.is_echo():
		if _carried_crate != null:
			_drop_crate_gentle()
			return
		if _carried_beacon != null:
			_drop_beacon_gentle()
			return
		if _carried_canister != null:
			_drop_canister_gentle()
			return

	if event.is_action_pressed("throw_item") and not event.is_echo():
		if _carried_crate != null:
			_throw_crate()
			return
		if _carried_beacon != null:
			_drop_beacon_gentle()
			return
		if _carried_canister != null:
			_throw_canister()
			return

	if event.is_action_pressed("interact") and not event.is_echo():
		try_interact_now()


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if not is_local_player():
		_update_remote_avatar(dt)
		return
	if not net_is_alive and not _capture_active:
		return
	if _fl_toggle_cd > 0.0:
		_fl_toggle_cd = maxf(0.0, _fl_toggle_cd - dt)
	if _interact_cooldown > 0.0:
		_interact_cooldown = maxf(0.0, _interact_cooldown - dt)
	if _eye_contact_cooldown > 0.0:
		_eye_contact_cooldown = maxf(0.0, _eye_contact_cooldown - dt)
	if _chill_timer > 0.0:
		_chill_timer = maxf(0.0, _chill_timer - dt)
	if _second_beat_timer > 0.0:
		_second_beat_timer -= dt
		if _second_beat_timer <= 0.0:
			AudioManager.play_sfx_2d("heartbeat", -2.5, 1.04)

	var target_sprint_fov: float = 4.5 if (_is_sprinting_now and _current_locker == null and GameManager.current_state == GameManager.GameState.PLAYING) else 0.0
	_sprint_fov_offset = DeviceParityManager.damp(_sprint_fov_offset, target_sprint_fov, 5.5, dt)
	_fov_punch = DeviceParityManager.damp(_fov_punch, 0.0, 5.0, dt)
	camera.fov = float(GameManager.settings.get("fov", 78.0)) + _fov_punch + _sprint_fov_offset

	if _capture_active:
		_update_capture_sequence(dt)
		_emit_dread_vfx()
		return

	if _jumpscare_active:
		_update_jumpscare(dt)
		return

	_dread_aberration = maxf(0.0, _dread_aberration - dt * 1.15)
	_signal_lost = maxf(0.0, _signal_lost - dt * 2.0)
	_emit_dread_vfx()

	if GameManager.is_mobile_platform() and GameManager.gyro_aim and GameManager.current_state == GameManager.GameState.PLAYING:
		var gyro: Vector3 = Input.get_gyroscope()
		if gyro.length_squared() > 0.0025:
			var g_yaw: float = gyro.y * dt * 0.55
			var g_pitch: float = gyro.x * dt * 0.45
			if _current_locker != null:
				var rel_y: float = wrapf(rotation.y + g_yaw - _locker_base_yaw, -PI, PI)
				rotation.y = _locker_base_yaw + clampf(rel_y, deg_to_rad(-35.0), deg_to_rad(35.0))
			else:
				rotate_y(g_yaw)
			_pitch = clampf(_pitch + g_pitch, deg_to_rad(-72.0), deg_to_rad(72.0))
			head.rotation.x = _pitch

	_update_locomotion_camera(dt)
	_update_trauma_shake(dt)
	_update_flashlight(dt)
	_update_breath_hold(dt)
	_update_carry_spring(dt)
	_update_stealth_visibility(dt)

	if GameManager.current_state == GameManager.GameState.PLAYING:
		_update_interaction_prompt(dt)
		if is_flashlight_on():
			GameManager.add_flashlight_time(dt)
	else:
		_emit_prompt("")
		_emit_interact_button_state(false, "")
		_emit_hold_progress(-1.0)

	var inspecting: bool = _current_locker != null and bool(_current_locker.get("is_being_inspected"))
	var holding_b: bool = inspecting and (Input.is_action_pressed("breath_hold") or mobile_hold_breath)
	tactical_hud_updated.emit(is_uv_mode, overload_cooldown, breath_air, inspecting, holding_b)
	hud_stats_updated.emit(stamina, battery, _carried_crate != null or _carried_beacon != null or _carried_canister != null)
	if GameManager.is_mobile_ui():
		mobile_context_updated.emit(
			_carried_crate != null or _carried_canister != null,
			_carried_beacon != null,
			_current_locker != null,
			inspecting,
			battery,
			is_crouching,
			is_uv_mode,
			overload_cooldown
		)

	net_position = global_position
	net_yaw = rotation.y
	net_pitch = _pitch
	net_crouching = is_crouching
	net_flashlight_on = is_flashlight_on()
	net_uv_mode = is_uv_mode
	net_in_locker = (_current_locker != null)
	net_carry_kind = 1 if _carried_crate != null else (2 if (_carried_beacon != null or _carried_canister != null) else 0)


func _update_remote_avatar(delta: float) -> void:
	var lt: float = 1.0 - exp(-14.0 * delta)
	global_position = global_position.lerp(net_position, lt)
	rotation.y = lerp_angle(rotation.y, net_yaw, lt)
	if _avatar_root != null:
		_avatar_root.visible = net_is_alive and (not net_in_locker)
		var target_sy: float = 0.62 if net_crouching else 1.0
		_avatar_root.scale.y = DeviceParityManager.damp(_avatar_root.scale.y, target_sy, 10.0, delta)
	if _remote_fl != null:
		_remote_fl.visible = net_is_alive and (not net_in_locker) and net_flashlight_on
		_remote_fl.rotation.x = net_pitch
		_remote_fl.light_color = Color("#9d4dff") if net_uv_mode else Color("#f5f0e1")
	var dist_moved: float = Vector2(global_position.x - _remote_last_pos.x, global_position.z - _remote_last_pos.z).length()
	_remote_last_pos = global_position
	if net_is_alive and not net_in_locker and dist_moved > 0.02:
		_remote_step_timer -= delta
		if _remote_step_timer <= 0.0:
			_remote_step_timer = 0.55 if net_crouching else 0.38
			var sfx: String = "footstep_%d" % _rng.randi_range(1, 3)
			AudioManager.play_sfx_3d(sfx, global_position, 14.0, -10.0 if net_crouching else -6.0, _rng.randf_range(0.92, 1.08))


func _physics_process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if not is_local_player() or not net_is_alive:
		return
	if _jumpscare_active or GameManager.current_state != GameManager.GameState.PLAYING:
		_is_moving_now = false
		_is_sprinting_now = false
		_strafe_input = 0.0
		_horiz_speed = 0.0
		return

	if _current_locker != null:
		velocity = Vector3.ZERO
		_is_moving_now = false
		_is_sprinting_now = false
		_strafe_input = 0.0
		_horiz_speed = 0.0
		_update_crouch_shape(delta, false)
		return

	var want_crouch: bool = _crouch_toggled or Input.is_action_pressed("crouch_hold")
	is_in_crawlway = _is_ceiling_low()
	if not want_crouch and is_in_crawlway:
		want_crouch = true
	is_crouching = want_crouch
	_update_crouch_shape(delta, is_crouching)

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if mobile_move_vector.length_squared() > 0.0001:
		input_vec = (input_vec + mobile_move_vector).limit_length(1.0)
	_strafe_input = input_vec.x
	var move_dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	var is_moving: bool = move_dir.length_squared() > 0.01
	_is_moving_now = is_moving

	var wants_sprint: bool = (
		(Input.is_action_pressed("sprint") or mobile_sprint)
		and is_moving
		and not is_crouching
		and _carried_crate == null
		and _carried_beacon == null
		and not _exhausted
	)
	_is_sprinting_now = wants_sprint

	var target_speed: float = SPEED_WALK
	if is_crouching:
		target_speed = SPEED_CROUCH
	elif wants_sprint:
		target_speed = SPEED_SPRINT
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		_stamina_delay_timer = STAMINA_REGEN_DELAY
		if stamina < STAMINA_EXHAUST_LOW:
			_exhausted = true
			_breath_noise_timer = 0.0
	if _carried_crate != null:
		target_speed *= CARRY_SPEED_MULT
	elif _carried_beacon != null:
		target_speed *= BEACON_CARRY_SPEED_MULT
		_beacon_hum_timer -= delta
		if _beacon_hum_timer <= 0.0:
			_beacon_hum_timer = 2.0
			NoiseBus.emit_noise(global_position, 4.0, 18.0, "beacon")
	elif _carried_canister != null:
		target_speed *= BEACON_CARRY_SPEED_MULT
		if wants_sprint and _carried_canister.has_method("on_carrier_sprinting"):
			_carried_canister.call("on_carrier_sprinting", delta)
	if _chill_timer > 0.0:
		target_speed *= 0.75

	_tick_temperature(delta, wants_sprint)
	_tick_pant_audio()

	if not wants_sprint:
		if _stamina_delay_timer > 0.0:
			_stamina_delay_timer -= delta
		else:
			var regen_mult: float = 0.60 if player_temp_c >= 39.5 else 1.0
			stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * regen_mult * delta)
		if _exhausted and stamina >= STAMINA_EXHAUST_RECOVER:
			_exhausted = false

	if _exhausted:
		_breath_noise_timer -= delta
		if _breath_noise_timer <= 0.0:
			_breath_noise_timer = 1.6
			NoiseBus.emit_noise(global_position, 6.0, 25.0, "player_breath")

	# Weighted body inertia curves (no arcade snap or ice-sliding)
	var cur_hvel: Vector2 = Vector2(velocity.x, velocity.z)
	var target_hvel: Vector2 = Vector2(move_dir.x, move_dir.z) * target_speed
	var rate: float = 14.0
	if is_moving:
		rate = 7.0 if _carried_crate != null else (8.5 if is_crouching else 11.5)
		if cur_hvel.length_squared() > 0.25 and cur_hvel.normalized().dot(target_hvel.normalized()) < -0.25:
			rate = 16.0
	var blend: float = minf(1.0, rate * delta)
	var new_hvel: Vector2 = cur_hvel.lerp(target_hvel, blend)
	if not is_moving and new_hvel.length_squared() < 0.0025:
		new_hvel = Vector2.ZERO
	velocity.x = new_hvel.x
	velocity.z = new_hvel.y
	_horiz_speed = new_hvel.length()

	var on_floor_before: bool = is_on_floor()
	if not on_floor_before:
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	var on_floor_after: bool = is_on_floor()
	if not _was_on_floor and on_floor_after:
		_landing_dip = -0.085
	_was_on_floor = on_floor_after


func _setup_remote_voice_player() -> void:
	if _voice_player_3d != null:
		return
	_voice_player_3d = AudioStreamPlayer3D.new()
	_voice_player_3d.name = "RemoteVoice3D"
	_voice_player_3d.bus = "WarehouseSFX"
	_voice_player_3d.unit_size = 5.0
	_voice_player_3d.max_distance = 24.0
	_voice_player_3d.position = Vector3(0.0, 1.55, 0.0)
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = 11025.0
	gen.buffer_length = 0.35
	_voice_player_3d.stream = gen
	add_child(_voice_player_3d)
	if DisplayServer.get_name() != "headless":
		_voice_player_3d.play()
		var pb: AudioStreamPlayback = _voice_player_3d.get_stream_playback()
		if pb is AudioStreamGeneratorPlayback:
			_voice_playback = pb as AudioStreamGeneratorPlayback


func push_remote_voice_pcm(pcm_u8: PackedByteArray, use_radio: bool) -> void:
	if _voice_player_3d == null or pcm_u8.is_empty():
		return
	_voice_player_3d.bus = "RadioVoice" if use_radio else "WarehouseSFX"
	if _voice_playback == null:
		if not _voice_player_3d.playing and DisplayServer.get_name() != "headless":
			_voice_player_3d.play()
		var pb: AudioStreamPlayback = _voice_player_3d.get_stream_playback()
		if pb is AudioStreamGeneratorPlayback:
			_voice_playback = pb as AudioStreamGeneratorPlayback
	if _voice_playback == null:
		return
	var can_push: int = _voice_playback.get_frames_available()
	var count: int = mini(can_push, pcm_u8.size())
	if count <= 0:
		return
	var frames: PackedVector2Array = PackedVector2Array()
	frames.resize(count)
	for i: int in range(count):
		var s: float = (float(pcm_u8[i]) / 255.0) * 2.0 - 1.0
		frames[i] = Vector2(s, s)
	_voice_playback.push_buffer(frames)


func _is_ceiling_low() -> bool:
	if get_world_3d() == null or get_world_3d().direct_space_state == null:
		return false
	_ceiling_ray_query.from = global_position + Vector3(0.0, 0.90, 0.0)
	_ceiling_ray_query.to = global_position + Vector3(0.0, 1.85, 0.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ceiling_ray_query)
	return not hit.is_empty()


func _update_crouch_shape(delta: float, crouch: bool) -> void:
	var prev_blend: float = _crouch_blend
	var target_b: float = 1.0 if crouch else 0.0
	_crouch_blend = move_toward(_crouch_blend, target_b, delta * 5.2)
	var s: float = _crouch_blend * _crouch_blend * (3.0 - 2.0 * _crouch_blend)
	var cap: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
	var target_h: float = lerpf(STAND_HEIGHT, CROUCH_HEIGHT, s)
	var target_cam_y: float = lerpf(STAND_CAM_Y, CROUCH_CAM_Y, s)
	if cap != null:
		cap.height = target_h
		collision_shape.position.y = cap.height * 0.5
	head.position.y = target_cam_y
	if absf(_crouch_blend - prev_blend) > 0.001:
		var nod_dir: float = -1.0 if _crouch_blend > prev_blend else 1.0
		_crouch_nod = DeviceParityManager.damp(_crouch_nod, nod_dir * deg_to_rad(1.2), 12.0, delta)


func _update_locomotion_camera(delta: float) -> void:
	if _current_locker != null or GameManager.current_state != GameManager.GameState.PLAYING:
		_stop_continuous_footsteps()
		camera.position = DeviceParityManager.damp_vec3(camera.position, Vector3.ZERO, 14.0, delta)
		_cam_roll = DeviceParityManager.damp(_cam_roll, 0.0, 14.0, delta)
		_crouch_nod = DeviceParityManager.damp(_crouch_nod, 0.0, 14.0, delta)
		_landing_dip = DeviceParityManager.damp(_landing_dip, 0.0, 14.0, delta)
		camera.rotation.z = _cam_roll
		camera.rotation.x = 0.0
		_fl_bob_offset = DeviceParityManager.damp_vec3(_fl_bob_offset, Vector3.ZERO, 12.0, delta)
		return

	_idle_breath_time += delta
	_bob_step_cooldown = maxf(0.0, _bob_step_cooldown - delta)
	_crouch_nod = DeviceParityManager.damp(_crouch_nod, 0.0, 9.0, delta)
	_landing_dip = DeviceParityManager.damp(_landing_dip, 0.0, 10.5, delta)

	var target_bob_x: float = 0.0
	var target_bob_y: float = 0.0
	var forward_lean: float = 0.0
	if _is_moving_now and _horiz_speed > 0.25 and is_on_floor():
		_update_continuous_footsteps(_is_sprinting_now)
		var freq: float = 6.2 if _is_sprinting_now else (3.6 if is_crouching else (4.1 if _carried_crate != null else 4.9))
		var amp: float = 0.068 if _is_sprinting_now else (0.018 if is_crouching else (0.046 if _carried_crate != null else 0.036))
		_bob_phase += delta * freq * clampf(_horiz_speed / (SPEED_WALK if not _is_sprinting_now else SPEED_SPRINT), 0.45, 1.25)
		var v_wave: float = sin(_bob_phase * 2.0)
		# Asymmetric heel-strike curve (sharper drop, smoother lift)
		var shaped_v: float = v_wave - 0.18 * sin(_bob_phase * 4.0)
		target_bob_y = shaped_v * amp
		target_bob_x = cos(_bob_phase) * amp * 0.48
		if _is_sprinting_now:
			forward_lean = deg_to_rad(-1.6)
		# Sync footstep noise strictly at downward heel-strike trough
		if _bob_prev_sin >= -0.78 and v_wave < -0.78 and _bob_step_cooldown <= 0.0:
			var surf_cd: String = _get_surface_footstep_slot(StealthVisibility.get_floor_surface(global_position))
			if AudioManager.is_sfx_continuous(surf_cd):
				_bob_step_cooldown = 0.24 if _is_sprinting_now else (0.48 if is_crouching else 0.36)
			else:
				var d_step: float = AudioManager.get_sfx_duration(surf_cd, 0.24)
				_bob_step_cooldown = maxf(0.18, d_step * (0.72 if _is_sprinting_now else 1.0))
			_emit_footstep(_is_sprinting_now)
		_bob_prev_sin = v_wave
		_fl_bob_offset = Vector3(cos(_bob_phase - 0.35) * amp * 0.55, sin((_bob_phase - 0.35) * 2.0) * amp * 0.60, 0.0)
	else:
		_stop_continuous_footsteps()
		# Subtle idle breathing (0.28 Hz) + fatigued heavy sway when stamina < 30
		var fatigued: float = clampf((30.0 - stamina) / 30.0, 0.0, 1.0)
		var breath_hz: float = lerpf(0.28, 0.92, fatigued)
		var breath_amp: float = lerpf(0.006, 0.022, fatigued)
		target_bob_y = sin(_idle_breath_time * TAU * breath_hz) * breath_amp
		target_bob_x = cos(_idle_breath_time * PI * breath_hz) * breath_amp * 0.35
		_bob_prev_sin = 0.0
		_fl_bob_offset = DeviceParityManager.damp_vec3(_fl_bob_offset, Vector3(0.0, target_bob_y * 0.6, 0.0), 8.0, delta)

	var peek_raw: float = 0.0
	if _current_locker == null and GameManager.current_state == GameManager.GameState.PLAYING:
		if Input.is_action_pressed("peek_right"):
			peek_raw += 1.0
		if Input.is_action_pressed("peek_left"):
			peek_raw -= 1.0
		peek_raw = clampf(peek_raw + mobile_peek_dir, -1.0, 1.0)
	var max_peek_shift: float = 0.42
	if absf(peek_raw) > 0.05 and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var side_dir: Vector3 = (global_transform.basis.x * signf(peek_raw)).normalized()
		_peek_ray_query.from = head.global_position
		_peek_ray_query.to = head.global_position + side_dir * 0.58
		var phit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_peek_ray_query)
		if not phit.is_empty():
			var hp: Vector3 = phit["position"] as Vector3
			max_peek_shift = clampf(head.global_position.distance_to(hp) - 0.18, 0.0, 0.42)
	var target_peek: float = peek_raw * (max_peek_shift / 0.42)
	peek_amount = DeviceParityManager.damp(peek_amount, target_peek, 10.0, delta)

	camera.position.x = DeviceParityManager.damp(camera.position.x, target_bob_x + peek_amount * 0.42, 12.0, delta)
	camera.position.y = DeviceParityManager.damp(camera.position.y, target_bob_y + _landing_dip, 14.0, delta)

	var target_roll: float = -_strafe_input * deg_to_rad(1.35) - peek_amount * deg_to_rad(8.5)
	_cam_roll = DeviceParityManager.damp(_cam_roll, target_roll, 8.0, delta)
	camera.rotation.z = _cam_roll
	camera.rotation.x = DeviceParityManager.damp(camera.rotation.x, _crouch_nod + forward_lean, 10.0, delta)


func _update_carry_spring(delta: float) -> void:
	if carry_point == null:
		return
	var yaw_vel: float = wrapf(rotation.y - _prev_yaw, -PI, PI) / maxf(0.001, delta)
	var pitch_vel: float = (_pitch - _prev_pitch) / maxf(0.001, delta)
	_prev_yaw = rotation.y
	_prev_pitch = _pitch
	if (_carried_crate == null and _carried_beacon == null and _carried_canister == null) or _current_locker != null or GameManager.current_state != GameManager.GameState.PLAYING:
		_carry_lag_pos = DeviceParityManager.damp_vec3(_carry_lag_pos, Vector3.ZERO, 12.0, delta)
		carry_point.position = _carry_base_pos
		return
	var sway: Vector3 = Vector3(
		clampf(yaw_vel * 0.022, -0.09, 0.09) + _fl_bob_offset.x * 0.85,
		clampf(-pitch_vel * 0.018, -0.06, 0.06) + _fl_bob_offset.y * 1.15,
		0.0
	)
	_carry_lag_pos = DeviceParityManager.damp_vec3(_carry_lag_pos, sway, 7.5, delta)
	carry_point.position = _carry_base_pos + _carry_lag_pos


func _update_stealth_visibility(delta: float) -> void:
	_stealth_timer -= delta
	if _stealth_timer > 0.0:
		return
	_stealth_timer = 0.10
	var tree: SceneTree = get_tree()
	if tree != null:
		if _cached_zone_culler == null or not is_instance_valid(_cached_zone_culler):
			var cullers: Array[Node] = tree.get_nodes_in_group("zone_light_culler")
			if not cullers.is_empty():
				_cached_zone_culler = cullers[0]
		if _cached_lighting_ctrl == null or not is_instance_valid(_cached_lighting_ctrl):
			var cs: Node = tree.current_scene
			if cs != null:
				_cached_lighting_ctrl = cs.get_node_or_null("LightingController")
	var brownout: bool = GameManager.has_mutator("mut_eternal_blackout")
	if not brownout and _cached_lighting_ctrl != null:
		var bo_v: Variant = _cached_lighting_ctrl.get("_brownout_active")
		if bo_v != null and bool(bo_v):
			brownout = true
	current_light_exposure = StealthVisibility.compute_exposure(
		global_position,
		is_flashlight_on(),
		is_uv_mode,
		is_crouching,
		_current_locker != null,
		_cached_zone_culler,
		brownout
	)
	current_concealment_state = StealthVisibility.classify_state(current_light_exposure)
	current_floor_surface = StealthVisibility.get_floor_surface(global_position)
	if current_concealment_state != _last_emitted_stealth_state or current_floor_surface != _last_emitted_floor_surface:
		_last_emitted_stealth_state = current_concealment_state
		_last_emitted_floor_surface = current_floor_surface
		stealth_state_changed.emit(current_concealment_state, current_light_exposure, current_floor_surface)


func _tick_temperature(delta: float, sprinting: bool) -> void:
	if _cool_buff_timer > 0.0:
		_cool_buff_timer = maxf(0.0, _cool_buff_timer - delta)
		player_temp_c = move_toward(player_temp_c, 36.6, delta * 0.85)
	else:
		var in_cold: bool = global_position.z > 34.0 and global_position.x > 14.0
		var in_sec: bool = global_position.x < 10.5 and global_position.z < 10.5
		var s_lvl: int = GameManager.shift_level if GameManager != null else 1
		var rate: float = 0.045 + float(maxi(0, s_lvl - 1)) * 0.008
		if sprinting:
			rate *= 1.80
		if _carried_crate != null or _carried_beacon != null or _carried_canister != null:
			rate *= 1.30
		if in_cold:
			rate -= 0.065
		elif in_sec:
			rate *= 0.35
		player_temp_c = clampf(player_temp_c + rate * delta, 36.0, 43.0)

	var warn_lvl: int = 0
	if player_temp_c >= 43.0:
		warn_lvl = 3
	elif player_temp_c >= 41.2:
		warn_lvl = 2
	elif player_temp_c >= 39.5:
		warn_lvl = 1

	if warn_lvl >= 1:
		_heat_hb_timer -= delta
		if _heat_hb_timer <= 0.0:
			_heat_hb_timer = 0.95 if warn_lvl >= 2 else 1.55
			AudioManager.play_sfx_2d("overheat_heartbeat", -8.0 if warn_lvl == 1 else -4.0, 1.0 + float(warn_lvl) * 0.06)
	if warn_lvl >= 2:
		_heat_beep_timer -= delta
		if _heat_beep_timer <= 0.0:
			_heat_beep_timer = 3.5 if warn_lvl == 2 else 1.9
			AudioManager.play_sfx_2d("overheat_warning_beep", -4.0, 1.0)
			NoiseBus.emit_noise(global_position, 20.0 if warn_lvl >= 3 else 12.0, 85.0 if warn_lvl >= 3 else 55.0, "overheat")

	if warn_lvl != _last_temp_warn or absf(player_temp_c - _last_temp_emit) >= 0.10:
		_last_temp_warn = warn_lvl
		_last_temp_emit = player_temp_c
		temperature_updated.emit(player_temp_c, warn_lvl)


func apply_cryo_cooling(duration: float = 25.0) -> void:
	player_temp_c = 36.6
	_cool_buff_timer = maxf(_cool_buff_timer, duration)
	_last_temp_warn = 0
	_last_temp_emit = 36.6
	temperature_updated.emit(player_temp_c, 0)


func _get_surface_footstep_slot(surf: String) -> String:
	if surf == "metal_grate":
		return "player_run_grate"
	if surf == "rubber_mat":
		return "player_run_rubber"
	return "player_run_concrete"


func _stop_continuous_footsteps() -> void:
	if _footstep_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_footstep_sfx_handle, 0.06)
		_footstep_sfx_handle = -1
		_footstep_sfx_slot = ""


func _update_continuous_footsteps(sprinting: bool) -> void:
	var surf: String = StealthVisibility.get_floor_surface(global_position)
	var slot: String = _get_surface_footstep_slot(surf)
	if not AudioManager.is_sfx_continuous(slot):
		_stop_continuous_footsteps()
		return
	var surf_db: float = 1.5 if surf == "metal_grate" else (-3.0 if surf == "rubber_mat" else 0.0)
	var target_db: float = (-9.5 if is_crouching else (0.0 if sprinting else -4.5)) + surf_db
	if _footstep_sfx_slot != slot or _footstep_sfx_handle == -1 or not AudioManager.is_managed_sfx_playing(_footstep_sfx_handle):
		if _footstep_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_footstep_sfx_handle, 0.0)
		_footstep_sfx_slot = slot
		_footstep_sfx_handle = AudioManager.play_managed_sfx(slot, Vector3.ZERO, true, true, target_db)
	else:
		AudioManager.set_managed_sfx_volume(_footstep_sfx_handle, target_db)


func _tick_pant_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var should_pant: bool = (stamina < 35.0 or player_temp_c >= 39.8) and GameManager.current_state == GameManager.GameState.PLAYING and _current_locker == null
	if should_pant:
		var target_db: float = -1.5 if player_temp_c >= 41.2 else -5.0
		if _pant_sfx_handle == -1 or not AudioManager.is_managed_sfx_playing(_pant_sfx_handle):
			_pant_sfx_handle = AudioManager.play_managed_sfx("player_sprint_pant", Vector3.ZERO, true, true, target_db)
		else:
			AudioManager.set_managed_sfx_volume(_pant_sfx_handle, target_db)
	elif _pant_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_pant_sfx_handle, 0.15)
		_pant_sfx_handle = -1


func _emit_footstep(sprinting: bool) -> void:
	var surf: String = StealthVisibility.get_floor_surface(global_position)
	var slot: String = _get_surface_footstep_slot(surf)
	var surf_mult: float = 1.35 if surf == "metal_grate" else (0.70 if surf == "rubber_mat" else 1.00)
	var surf_db: float = 1.5 if surf == "metal_grate" else (-3.0 if surf == "rubber_mat" else 0.0)
	var play_discrete: bool = not AudioManager.is_sfx_continuous(slot)
	var vcount: int = 2 if (surf == "metal_grate" or surf == "rubber_mat") else 3
	if is_crouching:
		if play_discrete:
			AudioManager.play_sfx_variant_2d(slot, vcount, 0.07, -15.0 + surf_db)
		NoiseBus.emit_noise(global_position, 1.5 * surf_mult, 12.0 * surf_mult, "player_crouch")
	elif sprinting:
		if play_discrete:
			AudioManager.play_sfx_variant_2d(slot, vcount, 0.09, -1.5 + surf_db)
		NoiseBus.emit_noise(global_position, 16.0 * surf_mult, 75.0 * surf_mult, "player_sprint")
	else:
		var walk_mult: float = 0.80 if GameManager.has_upgrade("soft_insoles") else 1.0
		if play_discrete:
			AudioManager.play_sfx_variant_2d(slot, vcount, 0.08, -7.5 + surf_db)
		NoiseBus.emit_noise(global_position, 7.0 * walk_mult * surf_mult, 35.0 * surf_mult, "player_walk")


func _toggle_flashlight() -> void:
	if _fl_toggle_cd > 0.0:
		return
	_fl_toggle_cd = clampf(AudioManager.get_sfx_duration("flashlight_toggle", 0.2), 0.12, 0.40)
	flashlight_on = not flashlight_on
	if battery <= 0.01:
		flashlight_on = false
	# Single shared sound for BOTH ON and OFF at original pitch (1.0) on SFXClean
	AudioManager.play_sfx_2d("flashlight_toggle", -2.0, 1.0)
	NoiseBus.emit_noise(global_position, 5.0, 25.0, "flashlight")


func toggle_uv_mode() -> void:
	is_uv_mode = not is_uv_mode
	if _uv_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_uv_sfx_handle, 0.0)
	_uv_sfx_handle = AudioManager.play_managed_sfx("flashlight_uv_toggle", Vector3.ZERO, true, false, -2.0)


func try_flashlight_overload() -> bool:
	if _current_locker != null or GameManager.current_state != GameManager.GameState.PLAYING:
		return false
	if battery < FLASH_OVERLOAD_COST or overload_cooldown > 0.0:
		return false
	battery = maxf(0.0, battery - FLASH_OVERLOAD_COST)
	overload_cooldown = FLASH_OVERLOAD_COOLDOWN
	var strobe_dur: float = AudioManager.get_sfx_duration("flashlight_strobe_burst", 1.8)
	_strobe_duration = maxf(0.22, strobe_dur)
	_overload_strobe_timer = _strobe_duration
	flashlight_on = true
	if _strobe_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_strobe_sfx_handle, 0.0)
	_strobe_sfx_handle = AudioManager.play_managed_sfx("flashlight_strobe_burst", Vector3.ZERO, true, false, 0.5)
	add_camera_trauma(0.35)
	NoiseBus.emit_noise(global_position, 16.0, 75.0, "flash_overload")

	var orig: Vector3 = head.global_position if head != null else (global_position + Vector3(0.0, 1.6, 0.0))
	var fwd: Vector3 = (-camera.global_transform.basis.z).normalized() if camera != null else (-transform.basis.z).normalized()
	if NetworkManager.is_online() and not NetworkManager.is_authority():
		for ent_n: Node in get_tree().get_nodes_in_group("entity"):
			if ent_n.has_method("request_flash_stun_from_client"):
				ent_n.call("request_flash_stun_from_client", orig, fwd)
		for dr_n: Node in get_tree().get_nodes_in_group("sentinel_drone"):
			if dr_n is Node3D and (dr_n as Node3D).global_position.distance_to(orig) <= FLASH_OVERLOAD_RANGE:
				if dr_n.has_method("request_disable_from_client"):
					dr_n.call("request_disable_from_client", false)
		return true
	var cos_cone: float = cos(deg_to_rad(32.0))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	for ent: Node in get_tree().get_nodes_in_group("entity"):
		if not (ent is Node3D):
			continue
		var e3: Node3D = ent as Node3D
		var target_pt: Vector3 = e3.global_position + Vector3(0.0, 1.9, 0.0)
		var to_e: Vector3 = target_pt - orig
		var dist: float = to_e.length()
		if dist > FLASH_OVERLOAD_RANGE or dist < 0.05:
			continue
		if fwd.dot(to_e / dist) < cos_cone:
			continue
		var clear: bool = true
		if space != null:
			_beam_ray_query.from = orig
			_beam_ray_query.to = target_pt
			clear = space.intersect_ray(_beam_ray_query).is_empty()
		if clear and e3.has_method("apply_flash_stun"):
			e3.call("apply_flash_stun", _strobe_duration)
	for dr: Node in get_tree().get_nodes_in_group("sentinel_drone"):
		if not (dr is Node3D):
			continue
		var d3: Node3D = dr as Node3D
		var to_d: Vector3 = d3.global_position - orig
		var dist_d: float = to_d.length()
		if dist_d > FLASH_OVERLOAD_RANGE or dist_d < 0.05:
			continue
		if fwd.dot(to_d / dist_d) < cos_cone:
			continue
		var clear_d: bool = true
		if space != null:
			_beam_ray_query.from = orig
			_beam_ray_query.to = d3.global_position
			clear_d = space.intersect_ray(_beam_ray_query).is_empty()
		if clear_d and d3.has_method("disable_drone"):
			d3.call("disable_drone", false)
	return true


func _update_breath_hold(delta: float) -> void:
	var inspecting: bool = _current_locker != null and bool(_current_locker.get("is_being_inspected"))
	if not inspecting:
		breath_air = minf(100.0, breath_air + BREATH_RECOVER_RATE * delta)
		_was_holding_breath = false
		return

	var holding: bool = (Input.is_action_pressed("breath_hold") or mobile_hold_breath) and GameManager.current_state == GameManager.GameState.PLAYING
	if holding and not _was_holding_breath and breath_air > 5.0:
		AudioManager.play_sfx_2d("breath_hold_in", -3.0, 1.0)
	_was_holding_breath = holding

	if holding and breath_air > 0.0:
		breath_air = maxf(0.0, breath_air - BREATH_DRAIN_RATE * delta)
		if _current_locker.has_method("update_breath_inspection"):
			_current_locker.call("update_breath_inspection", true, delta)
		if breath_air <= 0.0:
			AudioManager.play_sfx_2d("breath_gasp", 0.5, 1.0)
			NoiseBus.emit_noise(global_position, 7.0, 35.0, "breath_gasp")
			if _current_locker.has_method("mark_compromised"):
				_current_locker.call("mark_compromised")
	else:
		if _current_locker.has_method("update_breath_inspection"):
			_current_locker.call("update_breath_inspection", false, delta)


func _update_flashlight(delta: float) -> void:
	if overload_cooldown > 0.0:
		overload_cooldown = maxf(0.0, overload_cooldown - delta)
	if _overload_strobe_timer > 0.0:
		_overload_strobe_timer = maxf(0.0, _overload_strobe_timer - delta)

	if GameManager.current_state == GameManager.GameState.PLAYING:
		var cranking_now: bool = (Input.is_action_pressed("flashlight_crank") or mobile_hold_dynamo) and battery < max_battery
		if cranking_now:
			_crank_active = true
			_crank_phase += delta * 24.0
			var crank_dur: float = maxf(1.0, AudioManager.get_sfx_duration("flashlight_dynamo_crank", 3.5))
			var eff_crank_rate: float = maxf(15.0, max_battery / crank_dur)
			battery = minf(max_battery, battery + eff_crank_rate * delta)
			if _crank_sfx_handle == -1 or not AudioManager.is_managed_sfx_playing(_crank_sfx_handle):
				_crank_sfx_handle = AudioManager.play_managed_sfx("flashlight_dynamo_crank", Vector3.ZERO, true, true, -2.0)
			_crank_noise_timer += delta
			if _crank_noise_timer >= CRANK_NOISE_INTERVAL:
				_crank_noise_timer -= CRANK_NOISE_INTERVAL
				var dynamo_r: float = 9.0 if GameManager.has_upgrade("quiet_dynamo") else 14.0
				NoiseBus.emit_noise(global_position, dynamo_r, 60.0, "crank")
		else:
			_crank_active = false
			if _crank_sfx_handle != -1:
				AudioManager.stop_managed_sfx(_crank_sfx_handle, 0.06)
				_crank_sfx_handle = -1
			_crank_noise_timer = CRANK_NOISE_INTERVAL * 0.8

		if flashlight_on and battery > 0.0:
			battery = maxf(0.0, battery - battery_drain_rate * delta)
			if battery <= 0.0:
				flashlight_on = false
	else:
		_crank_active = false
		if _crank_sfx_handle != -1:
			AudioManager.stop_managed_sfx(_crank_sfx_handle, 0.06)
			_crank_sfx_handle = -1

	# Smoothly follow head look with phase-delayed bob, strafe tilt & dynamo crank recoil
	if flashlight_pivot != null:
		var crank_recoil: Vector3 = Vector3(sin(_crank_phase) * 0.025, cos(_crank_phase * 2.0) * 0.022, 0.0) if _crank_active else Vector3.ZERO
		var crank_roll: float = sin(_crank_phase) * deg_to_rad(5.0) if _crank_active else 0.0
		flashlight_pivot.global_position = head.global_position + camera.global_transform.basis * (Vector3(0.18, -0.14, -0.12) + _fl_bob_offset + crank_recoil)
		_fl_yaw = DeviceParityManager.damp_angle(_fl_yaw, rotation.y, 12.0, delta)
		_fl_pitch = DeviceParityManager.damp_angle(_fl_pitch, _pitch, 12.0, delta)
		flashlight_pivot.rotation = Vector3(_fl_pitch, _fl_yaw, _cam_roll * 1.4 + crank_roll)

	var uv_switch_dur: float = clampf(AudioManager.get_sfx_duration("flashlight_uv_toggle", 0.5), 0.18, 1.25)
	_uv_color_blend = move_toward(_uv_color_blend, 1.0 if is_uv_mode else 0.0, delta / uv_switch_dur)

	var uv_beam_on: bool = false
	var fair_fl_range: float = float(DeviceParityManager.FAIR_PLAY_LOCKS["flashlight_range"])
	if flashlight != null:
		if _overload_strobe_timer > 0.0:
			var strobe_t: float = clampf(_overload_strobe_timer / maxf(0.1, _strobe_duration), 0.0, 1.0)
			var pulse_e: float = lerpf(FLASHLIGHT_BASE_ENERGY, 16.0, strobe_t * strobe_t)
			flashlight.visible = true
			flashlight.light_color = Color("#dceeff")
			flashlight.light_energy = pulse_e
			flashlight.spot_range = fair_fl_range
			if flashlight_spill != null:
				flashlight_spill.visible = true
				flashlight_spill.light_color = Color("#dceeff")
				flashlight_spill.light_energy = lerpf(FLASHLIGHT_SPILL_ENERGY, 1.6, strobe_t)
		elif not flashlight_on or battery <= 0.0:
			flashlight.visible = false
			if flashlight_spill != null:
				flashlight_spill.visible = false
		else:
			flashlight.visible = true
			if flashlight_spill != null:
				flashlight_spill.visible = true
			uv_beam_on = is_uv_mode
			flashlight.light_color = Color("#fff2dc").lerp(Color("#7b38ff"), _uv_color_blend)
			flashlight.spot_range = lerpf(fair_fl_range, FLASHLIGHT_UV_RANGE, _uv_color_blend)
			if flashlight_spill != null:
				flashlight_spill.light_color = Color("#ffe8c2").lerp(Color("#4b1d9e"), _uv_color_blend)
			var base_e: float = lerpf(FLASHLIGHT_BASE_ENERGY, FLASHLIGHT_UV_ENERGY, _uv_color_blend)
			var spill_e: float = lerpf(FLASHLIGHT_SPILL_ENERGY, FLASHLIGHT_UV_SPILL_ENERGY, _uv_color_blend)
			if battery < 15.0:
				_flicker_timer -= delta
				if _flicker_timer <= 0.0:
					_flicker_timer = _rng.randf_range(0.04, 0.16)
					var mult: float = _rng.randf_range(0.12, 0.95) if _rng.randf() < 0.45 else 1.0
					flashlight.light_energy = base_e * mult
					if flashlight_spill != null:
						flashlight_spill.light_energy = spill_e * mult
				_flicker_sfx_timer -= delta
				if _flicker_sfx_timer <= 0.0 and GameManager.current_state == GameManager.GameState.PLAYING:
					_flicker_sfx_timer = AudioManager.get_sfx_duration("flashlight_low_flicker", 1.5) + 1.0
					AudioManager.play_sfx_2d("flashlight_low_flicker", -10.0, 1.0)
			else:
				_flicker_sfx_timer = 0.0
				flashlight.light_energy = base_e
				if flashlight_spill != null:
					flashlight_spill.light_energy = spill_e

	# Sync UVRevealSystem strictly to existing MainBeam (0 new lights, cached group!)
	if flashlight_pivot != null:
		_uv_cache_timer -= delta
		if _uv_cache_timer <= 0.0:
			_uv_cache_timer = 1.0
			if get_tree() != null:
				_cached_uv_nodes = get_tree().get_nodes_in_group("uv_reveal")
		var uv_orig: Vector3 = flashlight_pivot.global_position
		var uv_dir: Vector3 = (-flashlight_pivot.global_transform.basis.z).normalized()
		for uvn: Node in _cached_uv_nodes:
			if is_instance_valid(uvn) and uvn.has_method("update_uv_beam"):
				uvn.call("update_uv_beam", uv_beam_on, uv_orig, uv_dir)

	# Throttled 20 Hz indirect floor/wall bounce light (disabled on mobile LOW/MEDIUM to save fill-rate & raycast)
	if _floor_bounce_light != null and _floor_bounce_light.visible:
		_floor_bounce_light.light_color = Color("#5e24c4") if is_uv_mode else Color("#e8dac4")
		if not flashlight_on or battery <= 0.0 or flashlight_pivot == null:
			_floor_bounce_light.light_energy = 0.0
		else:
			_bounce_timer -= delta
			if _bounce_timer <= 0.0:
				_bounce_timer = 0.066 if GameManager.is_mobile_ui() else 0.05
				var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
				if space != null:
					var orig: Vector3 = flashlight_pivot.global_position
					var fwd: Vector3 = -flashlight_pivot.global_transform.basis.z.normalized()
					_bounce_ray_query.from = orig
					_bounce_ray_query.to = orig + fwd * 12.0
					var hit: Dictionary = space.intersect_ray(_bounce_ray_query)
					if not hit.is_empty():
						var hp: Vector3 = hit["position"] as Vector3
						var hn: Vector3 = hit["normal"] as Vector3
						var dist: float = orig.distance_to(hp)
						var target_bp: Vector3 = hp + hn * 0.55
						_floor_bounce_light.global_position = _floor_bounce_light.global_position.lerp(target_bp, 0.45)
						var dist_t: float = clampf((dist - 1.5) / 10.5, 0.0, 1.0)
						var base_e: float = lerpf(0.68, 0.18, dist_t)
						var incidence: float = clampf(absf(fwd.dot(hn)), 0.35, 1.0)
						_floor_bounce_light.light_energy = base_e * incidence
					else:
						_floor_bounce_light.light_energy = lerpf(_floor_bounce_light.light_energy, 0.0, 0.35)


func _get_looked_interactable() -> Node:
	if interact_ray != null and interact_ray.is_colliding():
		var col: Object = interact_ray.get_collider()
		if col is Node:
			var resolved: Node = _resolve_interactable_node(col as Node)
			if resolved != null:
				return resolved
	# Magnetic aim assist on mobile (single reusable sphere query, picks closest valid interactable)
	if (PlatformRouter.is_mobile() or GameManager.is_mobile_ui()) and camera != null and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var orig: Vector3 = camera.global_position
		var fwd: Vector3 = -camera.global_transform.basis.z.normalized()
		var best_node: Node = null
		var best_score: float = INF
		var best_can_act: bool = false
		for dist_t: float in [1.4, 2.3]:
			var q_pos: Vector3 = orig + fwd * dist_t
			_magnet_shape_query.transform = Transform3D(Basis.IDENTITY, q_pos)
			var hits: Array[Dictionary] = space.intersect_shape(_magnet_shape_query, 4)
			for hit: Dictionary in hits:
				var hcol: Object = hit.get("collider")
				if not (hcol is Node):
					continue
				var resolved_m: Node = _resolve_interactable_node(hcol as Node)
				if resolved_m == null or not is_instance_valid(resolved_m):
					continue
				var can_m: bool = resolved_m.has_method("can_interact") and bool(resolved_m.call("can_interact", self))
				var d2: float = orig.distance_squared_to((resolved_m as Node3D).global_position) if resolved_m is Node3D else dist_t * dist_t
				if (can_m and not best_can_act) or (can_m == best_can_act and d2 < best_score):
					best_can_act = can_m
					best_score = d2
					best_node = resolved_m
			if best_node != null and best_can_act:
				return best_node
		if best_node != null:
			return best_node
	return null


func _resolve_interactable_node(node: Node) -> Node:
	if node == null:
		return null
	if node.has_meta("interactable"):
		return node.get_meta("interactable") as Node
	if node.has_method("get_prompt_text"):
		return node
	if node.get_parent() != null and node.get_parent().has_method("get_prompt_text"):
		return node.get_parent()
	return null


func set_mobile_move_vector(vec: Vector2, sprinting: bool) -> void:
	mobile_move_vector = vec.limit_length(1.0)
	mobile_sprint = sprinting


func apply_mobile_look_delta(delta_px: Vector2) -> void:
	if not is_local_player() or not net_is_alive or GameManager.current_state != GameManager.GameState.PLAYING or _jumpscare_active:
		return
	var sens: float = float(GameManager.settings.get("sensitivity", 0.0022)) * 2.1
	if _current_locker != null:
		var yaw_delta: float = -delta_px.x * sens
		var rel_yaw: float = wrapf(rotation.y + yaw_delta - _locker_base_yaw, -PI, PI)
		rotation.y = _locker_base_yaw + clampf(rel_yaw, deg_to_rad(-35.0), deg_to_rad(35.0))
	else:
		rotate_y(-delta_px.x * sens)
	_pitch = clampf(_pitch - delta_px.y * sens, deg_to_rad(-72.0), deg_to_rad(72.0))
	head.rotation.x = _pitch


func try_interact() -> bool:
	return try_interact_now()


func try_interact_now() -> bool:
	if GameManager.current_state != GameManager.GameState.PLAYING or not net_is_alive:
		return false
	if _interact_cooldown > 0.0:
		return false
	_interact_cooldown = INTERACT_COOLDOWN
	if _current_locker != null and is_instance_valid(_current_locker):
		_current_locker.call("interact", self)
		return true
	var target: Node = _get_looked_interactable()
	if target != null and is_instance_valid(target) and target.has_method("can_interact") and bool(target.call("can_interact", self)):
		target.call("interact", self)
		return true
	return false


func trigger_mobile_interact_press() -> void:
	try_interact_now()


func set_mobile_hold_interact(holding: bool) -> void:
	mobile_hold_interact = holding
	if not holding and _active_hold_target != null:
		if _active_hold_target.has_method("interact_release"):
			_active_hold_target.call("interact_release", self)
		_active_hold_target = null
		_emit_hold_progress(-1.0)


func trigger_mobile_crouch_toggle() -> void:
	if _current_locker == null:
		_crouch_toggled = not _crouch_toggled


func trigger_mobile_flashlight_toggle() -> void:
	_toggle_flashlight()


func trigger_mobile_drop() -> void:
	if _carried_crate != null:
		_drop_crate_gentle()
	elif _carried_beacon != null:
		_drop_beacon_gentle()
	elif _carried_canister != null:
		_drop_canister_gentle()


func trigger_mobile_throw() -> void:
	if _carried_crate != null:
		_throw_crate()
	elif _carried_beacon != null:
		_drop_beacon_gentle()
	elif _carried_canister != null:
		_throw_canister()


func set_mobile_peek_dir(dir: float) -> void:
	mobile_peek_dir = clampf(dir, -1.0, 1.0)


func set_mobile_hold_breath(holding: bool) -> void:
	mobile_hold_breath = holding


func set_mobile_hold_dynamo(holding: bool) -> void:
	mobile_hold_dynamo = holding


func reset_mobile_inputs() -> void:
	mobile_move_vector = Vector2.ZERO
	mobile_sprint = false
	mobile_hold_interact = false
	mobile_hold_breath = false
	mobile_hold_dynamo = false
	mobile_peek_dir = 0.0
	if _active_hold_target != null and _active_hold_target.has_method("interact_release"):
		_active_hold_target.call("interact_release", self)
		_active_hold_target = null
		_emit_hold_progress(-1.0)


func _resolve_interact_verb(target: Node, can_act: bool, prompt_text: String = "") -> String:
	if target == null or not is_instance_valid(target):
		return ""
	if target is ScanningDesk:
		var ds: int = int(target.get("desk_state"))
		match ds:
			0:
				if _carried_canister != null:
					return "mob_act_deliver"
				if _carried_crate != null and _carried_crate.task_id != "" and not _carried_crate.is_scanned:
					return "mob_act_place_scan"
				return ""
			1:
				return "mob_act_cancel_scan" if can_act else ""
			2:
				return "mob_act_verify" if can_act else ""
			3:
				return "mob_act_pickup" if can_act else ""
		return ""
	if target is CargoCrate:
		var cc: CargoCrate = target as CargoCrate
		if cc.state == CargoCrate.CrateState.MOUNTED_ON_SCANNER and cc.mounted_desk != null and is_instance_valid(cc.mounted_desk):
			return _resolve_interact_verb(cc.mounted_desk, can_act, prompt_text)
		if not can_act:
			return ""
		return "mob_act_pickup" if cc.is_scanned else "mob_act_take"
	if target is CargoReceiver:
		return "mob_act_deliver" if can_act else ""
	if not can_act:
		return ""
	var low: String = prompt_text.to_lower()
	if "шкаф" in low or "locker" in low or "hide" in low or "спрят" in low:
		return "mob_act_hide"
	if "руковод" in low or "manual" in low or "read" in low or "log" in low or "журнал" in low:
		return "mob_act_read"
	if "держ" in low or "hold" in low or "вентил" in low or "valve" in low or "clamp" in low or "генератор" in low:
		return "mob_act_hold"
	if "откр" in low or "open" in low or "закры" in low or "close" in low:
		return "mob_act_open"
	if "подня" in low or "взя" in low or "take" in low or "pick" in low:
		return "mob_act_take"
	if "сдать" in low or "deliver" in low:
		return "mob_act_deliver"
	return "mob_act_use"


func _update_interaction_prompt(delta: float) -> void:
	if _current_locker != null:
		_emit_prompt(LocalizationManager.t("prompt_locker_exit"))
		_emit_interact_button_state(true, "mob_act_open")
		_emit_hold_progress(-1.0)
		return

	var target: Node = _get_looked_interactable()
	var hold_pressed: bool = Input.is_action_pressed("interact") or Input.is_action_pressed("scan_action") or mobile_hold_interact

	if target != null and is_instance_valid(target):
		var text: String = str(target.call("get_prompt_text", self))
		_emit_prompt(text)
		var can_hold: bool = target.has_method("can_interact") and bool(target.call("can_interact", self))
		var can_act_btn: bool = can_hold
		if target is ScanningDesk and int(target.get("desk_state")) == 0 and _carried_crate != null and _carried_crate.is_scanned:
			can_act_btn = false
		var verb_key: String = _resolve_interact_verb(target, can_act_btn, text)
		if verb_key == "":
			can_act_btn = false
		_emit_interact_button_state(can_act_btn, verb_key)
		# Scanning desk accepts LMB, E, or mobile hold button; other holdables accept E or mobile hold button
		var wants_hold: bool = Input.is_action_pressed("interact") or mobile_hold_interact or (target is ScanningDesk and Input.is_action_pressed("scan_action"))
		if can_hold and wants_hold:
			var prog: float = float(target.call("interact_hold", self, delta))
			_active_hold_target = target
			_emit_hold_progress(prog)
		else:
			if _active_hold_target != null:
				if is_instance_valid(_active_hold_target) and _active_hold_target.has_method("interact_release"):
					_active_hold_target.call("interact_release", self)
				_active_hold_target = null
			_emit_hold_progress(-1.0)
	else:
		_emit_prompt("")
		_emit_interact_button_state(false, "")
		if _active_hold_target != null:
			if is_instance_valid(_active_hold_target) and _active_hold_target.has_method("interact_release"):
				_active_hold_target.call("interact_release", self)
			_active_hold_target = null
		_emit_hold_progress(-1.0)

	_was_hold_pressed = hold_pressed


func _emit_prompt(text: String) -> void:
	if text != _last_prompt:
		_last_prompt = text
		prompt_updated.emit(text)


func _emit_interact_button_state(can_act: bool, verb_key: String) -> void:
	if not _has_emitted_btn_state or can_act != _last_can_act or verb_key != _last_verb_key:
		_has_emitted_btn_state = true
		_last_can_act = can_act
		_last_verb_key = verb_key
		interact_button_state_updated.emit(can_act, verb_key)


func _emit_hold_progress(prog: float) -> void:
	if absf(prog - _last_hold_progress) > 0.004 or (prog < 0.0 and _last_hold_progress >= 0.0):
		_last_hold_progress = prog
		hold_progress_updated.emit(prog)


func is_carrying_crate() -> bool:
	return _carried_crate != null


func get_carried_crate() -> CargoCrate:
	return _carried_crate


func is_carrying_beacon() -> bool:
	return _carried_beacon != null


func get_carried_beacon() -> BeaconModule:
	return _carried_beacon


func pick_up_crate(crate: CargoCrate) -> void:
	if _carried_crate != null or _carried_beacon != null or _carried_canister != null or _current_locker != null:
		return
	_carried_crate = crate
	crate.set_crate_state(CargoCrate.CrateState.CARRIED, carry_point, null)


func pick_up_beacon(beacon: BeaconModule) -> void:
	if _carried_crate != null or _carried_beacon != null or _carried_canister != null or _current_locker != null:
		return
	_carried_beacon = beacon
	_beacon_hum_timer = 2.0
	beacon.set_carried_state(true)
	if beacon.get_parent() != carry_point:
		if beacon.get_parent() != null:
			beacon.get_parent().remove_child(beacon)
		carry_point.add_child(beacon)
	beacon.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.18, 0.0))


func add_keycard(card_id: String) -> void:
	if card_id == "" or (card_id in keycards):
		return
	keycards.append(card_id)
	keycards_changed.emit(keycards.size())


func has_keycard(card_id: String) -> bool:
	return card_id in keycards


func consume_keycard(card_id: String) -> void:
	var idx: int = keycards.find(card_id)
	if idx >= 0:
		keycards.remove_at(idx)
		keycards_changed.emit(keycards.size())


func get_keycard_count() -> int:
	return keycards.size()


func pickup_bio_canister(canister: Node3D) -> bool:
	if _carried_crate != null or _carried_beacon != null or _carried_canister != null or _current_locker != null:
		return false
	_carried_canister = canister
	if canister.has_method("set_carried_state"):
		canister.call("set_carried_state", true)
	if canister.get_parent() != carry_point:
		if canister.get_parent() != null:
			canister.get_parent().remove_child(canister)
		carry_point.add_child(canister)
	canister.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.16, 0.0))
	return true


func is_carrying_bio_canister() -> bool:
	return _carried_canister != null


func get_carried_bio_canister() -> Node3D:
	return _carried_canister


func clear_carried_bio_canister() -> void:
	_carried_canister = null


func _drop_canister_gentle() -> void:
	if _carried_canister == null:
		return
	var c: Node3D = _carried_canister
	_carried_canister = null
	var world_root: Node = _get_world_root()
	if c.get_parent() != world_root and world_root != null:
		c.get_parent().remove_child(c)
		world_root.add_child(c)
	var drop_pos: Vector3 = global_position + (-transform.basis.z * 0.90)
	drop_pos.y = global_position.y
	if c.has_method("place_at"):
		c.call("place_at", Transform3D(Basis.IDENTITY, drop_pos))


func _throw_canister() -> void:
	if _carried_canister == null:
		return
	var c: Node3D = _carried_canister
	_drop_canister_gentle()
	if c.has_method("trigger_impact_alert"):
		c.call("trigger_impact_alert")


func consume_carried_beacon() -> void:
	if _carried_beacon == null:
		return
	var b: BeaconModule = _carried_beacon
	_carried_beacon = null
	b.is_mounted = true
	b.queue_free()


func _get_world_root() -> Node:
	var p: Node = get_parent()
	if p != null and p.name == "PlayersRoot" and p.get_parent() != null:
		return p.get_parent()
	return p


func force_drop_carried_item_for_network() -> void:
	var world_root: Node = _get_world_root()
	if world_root == null:
		return
	var drop_pos: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
	if get_world_3d() != null and get_world_3d().navigation_map.is_valid() and NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0:
		var snapped: Vector3 = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position)
		drop_pos = Vector3(snapped.x, maxf(0.35, snapped.y + 0.35), snapped.z)
	if _carried_crate != null:
		var crate: CargoCrate = _carried_crate
		_carried_crate = null
		crate.drop_gentle(drop_pos)
	if _carried_beacon != null:
		var b: BeaconModule = _carried_beacon
		_carried_beacon = null
		if b.get_parent() != world_root:
			if b.get_parent() != null:
				b.get_parent().remove_child(b)
			world_root.add_child(b)
		b.place_at(Transform3D(Basis.IDENTITY, Vector3(drop_pos.x, 0.08, drop_pos.z)))
	if _carried_canister != null:
		var cn: Node3D = _carried_canister
		_carried_canister = null
		if cn.get_parent() != world_root:
			if cn.get_parent() != null:
				cn.get_parent().remove_child(cn)
			world_root.add_child(cn)
		if cn.has_method("place_at"):
			cn.call("place_at", Transform3D(Basis.IDENTITY, Vector3(drop_pos.x, 0.08, drop_pos.z)))
	net_carry_kind = 0


func _drop_beacon_gentle() -> void:
	if _carried_beacon == null:
		return
	var b: BeaconModule = _carried_beacon
	_carried_beacon = null
	var world_root: Node = _get_world_root()
	if b.get_parent() != world_root and world_root != null:
		b.get_parent().remove_child(b)
		world_root.add_child(b)
	var drop_pos: Vector3 = global_position + (-transform.basis.z * 0.90)
	drop_pos.y = global_position.y
	b.place_at(Transform3D(Basis.IDENTITY, drop_pos))


func release_carried_crate_for_desk() -> void:
	_carried_crate = null


func clear_all_carried_items_for_reset() -> void:
	_carried_crate = null
	_carried_beacon = null
	_carried_canister = null
	_current_locker = null
	_active_hold_target = null
	_interact_cooldown = 0.0


func _drop_crate_gentle() -> void:
	if _carried_crate == null:
		return
	var crate: CargoCrate = _carried_crate
	_carried_crate = null
	var drop_pos: Vector3 = global_position + (-transform.basis.z * 0.95) + Vector3(0.0, 0.35, 0.0)
	drop_pos.y = maxf(drop_pos.y, 0.35)
	if NetworkManager != null and NetworkManager.is_online() and NetworkManager.is_authority():
		crate._rpc_sync_drop.rpc(drop_pos)
	else:
		crate.drop_gentle(drop_pos)


func _throw_crate() -> void:
	if _carried_crate == null:
		return
	var crate: CargoCrate = _carried_crate
	_carried_crate = null
	var origin: Vector3 = camera.global_position + (-camera.global_transform.basis.z * 0.85)
	var dir: Vector3 = (-camera.global_transform.basis.z + Vector3(0.0, 0.14, 0.0)).normalized()
	crate.throw_crate(origin, dir)


func charge_flashlight_silent(amount: float) -> float:
	battery = minf(max_battery, battery + amount)
	return battery


func is_flashlight_on() -> bool:
	return flashlight_on and battery > 0.0


func is_in_locker() -> bool:
	return _current_locker != null


func get_current_locker() -> Node:
	return _current_locker


func enter_locker(locker: Node, inside_pos: Vector3, forward_dir: Vector3) -> void:
	if _carried_crate != null:
		_drop_crate_gentle()
	if _carried_beacon != null:
		_drop_beacon_gentle()
	if _carried_canister != null:
		_drop_canister_gentle()
	_current_locker = locker
	global_position = inside_pos
	var yaw: float = atan2(-forward_dir.x, -forward_dir.z)
	rotation.y = yaw
	_locker_base_yaw = yaw
	_pitch = 0.0
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func exit_locker(exit_pos: Vector3) -> void:
	_current_locker = null
	global_position = exit_pos
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func _emit_dread_vfx() -> void:
	if absf(_dread_aberration - _last_emitted_aberration) > 0.005 or absf(_signal_lost - _last_emitted_signal_lost) > 0.005:
		_last_emitted_aberration = _dread_aberration
		_last_emitted_signal_lost = _signal_lost
		dread_vfx_updated.emit(_dread_aberration, _signal_lost)


func get_flashlight_beam_hit_point() -> Dictionary:
	if not is_flashlight_on() or flashlight_pivot == null:
		return {"active": false}
	var origin: Vector3 = flashlight_pivot.global_position
	var fwd: Vector3 = -flashlight_pivot.global_transform.basis.z.normalized()
	var end_pos: Vector3 = origin + fwd * 20.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return {"active": true, "origin": origin, "direction": fwd, "hit_point": end_pos, "distance": 20.0}
	_beam_ray_query.from = origin
	_beam_ray_query.to = end_pos
	var hit: Dictionary = space.intersect_ray(_beam_ray_query)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"] as Vector3
		return {"active": true, "origin": origin, "direction": fwd, "hit_point": hp, "distance": origin.distance_to(hp)}
	return {"active": true, "origin": origin, "direction": fwd, "hit_point": end_pos, "distance": 20.0}


func on_eye_contact_horror(monster_head_pos: Vector3) -> void:
	if _eye_contact_cooldown > 0.0 or _capture_active or _jumpscare_active:
		return
	_eye_contact_cooldown = 6.0
	_second_beat_timer = 0.28
	_chill_timer = 0.35
	_fov_punch = -7.0
	_dread_aberration = maxf(_dread_aberration, 0.85)
	add_camera_trauma(0.48)
	AudioManager.play_sfx_2d("eye_contact_sting", -2.0)
	AudioManager.play_sfx_2d("heartbeat", -1.0, 1.15)
	nudge_look_toward(monster_head_pos, 0.16)
	_emit_dread_vfx()


func get_capture_sequence_duration() -> float:
	return maxf(1.35, AudioManager.get_sfx_duration("robot_kill_impact", 1.35))


func start_capture_sequence(entity_node: Node3D) -> void:
	if _capture_active:
		return
	_stop_all_player_sfx(true)
	_capture_active = true
	_jumpscare_active = true
	_capture_timer = 0.0
	_capture_phase = 1
	_capture_crunch_played = false
	_capture_duration = get_capture_sequence_duration()
	_capture_entity = entity_node
	_capture_base_head_y = head.position.y
	_jumpscare_base_cam_pos = camera.position
	if get_tree() != null:
		if not get_tree().get_nodes_in_group("game_controller").is_empty():
			get_tree().call_group("game_controller", "close_scan_minigame", null)
		get_tree().call_group("scan_math_minigame_ui", "force_close_on_death")
	if _current_locker != null:
		_current_locker = null
	if _carried_crate != null:
		_drop_crate_gentle()
	if _carried_beacon != null:
		_drop_beacon_gentle()
	if _carried_canister != null:
		_drop_canister_gentle()

	GameManager.set_state(GameManager.GameState.JUMPSCARE)
	_kill_sfx_handle = AudioManager.play_managed_sfx("robot_kill_impact", Vector3.ZERO, true, false, 0.5)

	var fwd: Vector3 = -transform.basis.z.normalized()
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var desired_pos: Vector3 = global_position + fwd * 0.82
	desired_pos.y = global_position.y
	if get_world_3d() != null and get_world_3d().direct_space_state != null:
		_capture_ray_query.from = global_position + Vector3(0.0, 1.2, 0.0)
		_capture_ray_query.to = desired_pos + Vector3(0.0, 1.2, 0.0)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_capture_ray_query)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"] as Vector3
			desired_pos = Vector3(hp.x, global_position.y, hp.z) - fwd * 0.25
	_capture_target_pos = desired_pos
	reset_physics_interpolation()
	if _capture_entity != null:
		_capture_entity_start_pos = _capture_entity.global_position
		_capture_entity.reset_physics_interpolation()
		var vis: Node = _capture_entity.get_node_or_null("Visuals")
		if vis != null and vis.has_method("play_capture_animation"):
			vis.call("play_capture_animation", 1)

	_fov_punch = -12.0
	_dread_aberration = 0.92
	_trauma = 0.72
	_emit_dread_vfx()


func _update_capture_sequence(delta: float) -> void:
	_capture_timer += delta
	var eye_target: Vector3 = _capture_target_pos + Vector3(0.0, 2.15, 0.0)
	if _capture_entity != null:
		var vis: Node = _capture_entity.get_node_or_null("Visuals")
		if vis != null and vis.has_method("get_eye_world_position"):
			eye_target = vis.call("get_eye_world_position")

	var phase2_end: float = _capture_duration * 0.55
	# Phase 1: 0.00..0.18 s — lunge snap to 0.82 m ahead
	if _capture_timer < 0.18:
		var t: float = clampf(_capture_timer / 0.18, 0.0, 1.0)
		if _capture_entity != null:
			_capture_entity.global_position = _capture_entity_start_pos.lerp(_capture_target_pos, t)
			var look_p: Vector3 = Vector3(global_position.x, _capture_entity.global_position.y, global_position.z)
			_capture_entity.look_at(look_p, Vector3.UP)
	# Phase 2: 0.18..phase2_end — violent grab, claws, jaw 42 deg
	elif _capture_timer < phase2_end:
		if _capture_phase < 2:
			_capture_phase = 2
			if _capture_entity != null:
				var vis: Node = _capture_entity.get_node_or_null("Visuals")
				if vis != null and vis.has_method("play_capture_animation"):
					vis.call("play_capture_animation", 2)
		if not _capture_crunch_played and _capture_timer >= 0.28:
			_capture_crunch_played = true
		_trauma = 1.0
		_dread_aberration = 1.0
		_signal_lost = clampf((_capture_timer - phase2_end * 0.6) * 0.35, 0.0, 0.22)
	# Phase 3: phase2_end.._capture_duration — camera fall/tilt + VHS signal loss blackout -> GAME_OVER
	else:
		if _capture_phase < 3:
			_capture_phase = 3
			if _capture_entity != null:
				var vis: Node = _capture_entity.get_node_or_null("Visuals")
				if vis != null and vis.has_method("play_capture_animation"):
					vis.call("play_capture_animation", 3)
		var fall_span: float = maxf(0.45, _capture_duration - phase2_end)
		var fall_t: float = clampf((_capture_timer - phase2_end) / fall_span, 0.0, 1.0)
		camera.rotation.z = DeviceParityManager.damp(camera.rotation.z, 0.58, 9.0, delta)
		head.position.y = lerpf(_capture_base_head_y, 0.65, fall_t)
		_dread_aberration = 1.0
		_signal_lost = fall_t
		if _capture_timer >= _capture_duration:
			_capture_active = false
			_jumpscare_active = false
			if NetworkManager.is_online() and not NetworkManager.get_alive_peer_ids().is_empty():
				net_is_alive = false
				flashlight_on = false
				if flashlight != null:
					flashlight.visible = false
				if flashlight_spill != null:
					flashlight_spill.visible = false
				if _floor_bounce_light != null:
					_floor_bounce_light.light_energy = 0.0
				_dread_aberration = 0.0
				_signal_lost = 0.0
				_emit_dread_vfx()
				local_player_captured.emit()
				return
			_dread_aberration = 1.0
			_signal_lost = 1.0
			_emit_dread_vfx()
			GameManager.trigger_game_over()
			return

	# Snap camera look toward monster eye + violent trauma shake
	var dir: Vector3 = eye_target - head.global_position
	if dir.length_squared() > 0.001:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		var horiz: float = Vector2(dir.x, dir.z).length()
		var target_pitch: float = clampf(atan2(dir.y, maxf(0.01, horiz)), deg_to_rad(-72.0), deg_to_rad(72.0))
		var lt: float = clampf(delta / 0.05, 0.0, 1.0)
		rotation.y = lerp_angle(rotation.y, target_yaw, lt)
		_pitch = lerp_angle(_pitch, target_pitch, lt)
		head.rotation.x = _pitch
	var shake: float = 0.13 * _trauma
	camera.position = _jumpscare_base_cam_pos + Vector3(
		_rng.randf_range(-shake, shake),
		_rng.randf_range(-shake, shake),
		_rng.randf_range(-shake * 0.4, shake * 0.4)
	)


func trigger_jumpscare_camera(target_world_pos: Vector3) -> void:
	_jumpscare_active = true
	_jumpscare_target = target_world_pos
	_jumpscare_timer = 0.0
	_jumpscare_base_cam_pos = camera.position
	if _current_locker != null:
		_current_locker = null


@rpc("any_peer", "call_local", "reliable")
func _rpc_play_local_capture_and_spectate(entity_eye_pos: Vector3) -> void:
	if NetworkManager.is_online() and multiplayer.get_remote_sender_id() != 1 and multiplayer.get_remote_sender_id() != 0:
		return
	if not is_local_player():
		return
	var ents: Array[Node] = get_tree().get_nodes_in_group("entity")
	if not ents.is_empty() and ents[0] is Node3D:
		start_capture_sequence(ents[0] as Node3D)
	else:
		trigger_jumpscare_camera(entity_eye_pos)


func add_camera_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func nudge_look_toward(world_pos: Vector3, duration: float = 0.22) -> void:
	var dir: Vector3 = world_pos - head.global_position
	if dir.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(-dir.x, -dir.z)
	var horiz: float = Vector2(dir.x, dir.z).length()
	var target_pitch: float = clampf(atan2(dir.y, maxf(0.01, horiz)), deg_to_rad(-72.0), deg_to_rad(72.0))
	var yaw_delta: float = wrapf(target_yaw - rotation.y, -PI, PI)
	if _nudge_tween != null and _nudge_tween.is_running():
		_nudge_tween.kill()
	_nudge_tween = create_tween()
	_nudge_tween.set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_nudge_tween.tween_property(self, "rotation:y", rotation.y + yaw_delta, duration)
	_nudge_tween.tween_property(self, "_pitch", target_pitch, duration)
	_nudge_tween.tween_property(head, "rotation:x", target_pitch, duration)


func _update_trauma_shake(delta: float) -> void:
	if _trauma <= 0.0:
		return
	_trauma = maxf(0.0, _trauma - 1.35 * delta)
	_trauma_time += delta * 26.0
	var shake: float = _trauma * _trauma
	camera.position.x += sin(_trauma_time * 1.7) * 0.075 * shake
	camera.position.y += cos(_trauma_time * 2.1) * 0.055 * shake
	camera.rotation.z += sin(_trauma_time * 1.3) * 0.06 * shake


func _update_jumpscare(delta: float) -> void:
	_jumpscare_timer += delta
	# Turn quickly toward UNIT-00 over first 0.25 s
	var dir: Vector3 = (_jumpscare_target - head.global_position)
	if dir.length_squared() > 0.001:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		var horiz: float = Vector2(dir.x, dir.z).length()
		var target_pitch: float = atan2(dir.y, maxf(0.01, horiz))
		var t: float = clampf(delta / 0.06, 0.0, 1.0)
		rotation.y = lerp_angle(rotation.y, target_yaw, t)
		_pitch = lerp_angle(_pitch, target_pitch, t)
		head.rotation.x = _pitch
	# Violent shake for 1.1 s
	var shake: float = maxf(0.0, 1.0 - _jumpscare_timer / 1.1) * 0.14
	camera.position = _jumpscare_base_cam_pos + Vector3(
		_rng.randf_range(-shake, shake),
		_rng.randf_range(-shake, shake),
		_rng.randf_range(-shake * 0.5, shake * 0.5)
	)
