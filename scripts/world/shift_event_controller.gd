class_name ShiftEventController
extends Node

signal brownout_changed(active: bool)
signal sensor_glitch_changed(active: bool)
signal countdown_updated(remaining: float, active: bool)
signal shift_event_banner(text_key: String, urgent: bool)

var _lighting: Node = null
var _world_env: WorldEnvironment = null
var _sensor: Node = null

var _active: bool = false
var _mods: Dictionary = {}

var _brownout_enabled: bool = false
var _brownout_timer: float = 0.0
var _brownout_active_timer: float = 0.0
var _brownout_active: bool = false

var _glitch_enabled: bool = false
var _glitch_timer: float = 0.0
var _glitch_active_timer: float = 0.0
var _glitch_active: bool = false

var _countdown_enabled: bool = false
var _countdown_remaining: float = 0.0
var _countdown_beep_timer: float = 0.0
var _countdown_expired: bool = false

var _base_fog_density: float = 0.038
var _base_fog_color: Color = Color(0.027451, 0.0392157, 0.0627451, 1.0)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


var _intro_ref: Node = null


func reset_for_new_shift(intro_scare: Node = null) -> void:
	if _intro_ref != null and is_instance_valid(_intro_ref) and _intro_ref.has_signal("intro_finished"):
		if _intro_ref.is_connected("intro_finished", _activate):
			_intro_ref.disconnect("intro_finished", _activate)
	_active = false
	_brownout_active = false
	_brownout_active_timer = 0.0
	_glitch_active = false
	_glitch_active_timer = 0.0
	_countdown_expired = false
	_countdown_beep_timer = 0.0
	if _world_env != null and is_instance_valid(_world_env) and _world_env.environment != null:
		_world_env.environment.fog_density = _base_fog_density
		_world_env.environment.fog_light_color = _base_fog_color
	if _lighting != null and is_instance_valid(_lighting) and _lighting.has_method("set_emergency_red_mode"):
		_lighting.call("set_emergency_red_mode", false)
	setup(_lighting, _world_env, _sensor, intro_scare if intro_scare != null else _intro_ref)


func _exit_tree() -> void:
	if _intro_ref != null and is_instance_valid(_intro_ref) and _intro_ref.has_signal("intro_finished"):
		if _intro_ref.is_connected("intro_finished", _activate):
			_intro_ref.disconnect("intro_finished", _activate)
	_intro_ref = null


func setup(lighting_node: Node, world_env: WorldEnvironment, sensor_node: Node, intro_scare: Node) -> void:
	_lighting = lighting_node
	_world_env = world_env
	_sensor = sensor_node
	if _intro_ref != null and is_instance_valid(_intro_ref) and _intro_ref != intro_scare and _intro_ref.has_signal("intro_finished"):
		if _intro_ref.is_connected("intro_finished", _activate):
			_intro_ref.disconnect("intro_finished", _activate)
	_intro_ref = intro_scare
	_mods = GameManager.get_effective_modifiers()

	if _world_env != null and _world_env.environment != null:
		_base_fog_density = _world_env.environment.fog_density
		_base_fog_color = _world_env.environment.fog_light_color

	# Apply immediate static shift atmosphere tweaks (0 new lights, 0 new meshes)
	if _lighting != null:
		if _lighting.has_method("set_flicker_intensity"):
			_lighting.call("set_flicker_intensity", float(_mods.get("flicker_intensity", 1.0)))
		if bool(_mods.get("emergency_red", false)) and _lighting.has_method("set_emergency_red_mode"):
			_lighting.call("set_emergency_red_mode", true)

	var fog_boost: float = float(_mods.get("cold_fog_boost", 0.0))
	if fog_boost > 0.001 and _world_env != null and _world_env.environment != null:
		_world_env.environment.fog_density = _base_fog_density + fog_boost
		_world_env.environment.fog_light_color = Color("#06111c")

	_brownout_enabled = bool(_mods.get("brownout", false))
	_glitch_enabled = bool(_mods.get("sensor_glitch", false))
	var tl: float = float(_mods.get("time_limit", 0.0))
	_countdown_enabled = tl > 0.0
	_countdown_remaining = tl
	_countdown_expired = false

	if _brownout_enabled:
		_brownout_timer = _rng.randf_range(float(_mods.get("brownout_min", 55.0)), float(_mods.get("brownout_max", 75.0)))
	if _glitch_enabled:
		_glitch_timer = _rng.randf_range(float(_mods.get("glitch_min", 60.0)), float(_mods.get("glitch_max", 85.0)))

	# Wait strictly until IntroScareController completes so intro scare is untouched
	if intro_scare != null and intro_scare.has_signal("intro_finished"):
		if intro_scare.has_method("is_done") and bool(intro_scare.call("is_done")):
			_activate()
		elif not intro_scare.is_connected("intro_finished", _activate):
			intro_scare.connect("intro_finished", _activate, CONNECT_ONE_SHOT)
	else:
		_activate()


func _activate() -> void:
	if _active:
		return
	_active = true
	if float(_mods.get("cold_fog_boost", 0.0)) > 0.001:
		shift_event_banner.emit("event_cryo_leak", false)
	elif bool(_mods.get("emergency_red", false)):
		var key: String = "event_final_audit" if GameManager.shift_level == 10 else "event_purge_protocol"
		shift_event_banner.emit(key, true)
	if _countdown_enabled:
		countdown_updated.emit(_countdown_remaining, true)
		shift_event_banner.emit("event_countdown_start", true)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if not _active:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING and GameManager.current_state != GameManager.GameState.MINIGAME:
		return
	if NetworkManager.is_online() and not NetworkManager.is_authority():
		return

	_tick_brownout(dt)
	_tick_glitch(dt)
	_tick_countdown(dt)


func _tick_brownout(delta: float) -> void:
	if not _brownout_enabled:
		return
	if _brownout_active:
		_brownout_active_timer -= delta
		if _brownout_active_timer <= 0.0:
			_brownout_active = false
			if NetworkManager.is_online():
				_rpc_sync_brownout.rpc(false, 0.0)
			else:
				_apply_brownout_local(false, 0.0)
			_brownout_timer = _rng.randf_range(float(_mods.get("brownout_min", 55.0)), float(_mods.get("brownout_max", 75.0)))
	else:
		_brownout_timer -= delta
		if _brownout_timer <= 0.0:
			var dur: float = float(_mods.get("brownout_dur", 8.0))
			_brownout_active = true
			_brownout_active_timer = dur
			if NetworkManager.is_online():
				_rpc_sync_brownout.rpc(true, dur)
			else:
				_apply_brownout_local(true, dur)


func _apply_brownout_local(active: bool, dur: float) -> void:
	if active:
		AudioManager.play_sfx_2d("brownout_powerdown", -4.0, _rng.randf_range(0.95, 1.05))
		if _lighting != null and _lighting.has_method("trigger_brownout"):
			_lighting.call("trigger_brownout", dur)
		brownout_changed.emit(true)
		shift_event_banner.emit("event_brownout", true)
	else:
		brownout_changed.emit(false)
		shift_event_banner.emit("event_brownout_restored", false)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_brownout(active: bool, dur: float) -> void:
	_apply_brownout_local(active, dur)


func _tick_glitch(delta: float) -> void:
	if not _glitch_enabled:
		return
	if _glitch_active:
		_glitch_active_timer -= delta
		if _glitch_active_timer <= 0.0:
			_glitch_active = false
			if NetworkManager.is_online():
				_rpc_sync_glitch.rpc(false)
			else:
				_apply_glitch_local(false)
			_glitch_timer = _rng.randf_range(float(_mods.get("glitch_min", 60.0)), float(_mods.get("glitch_max", 85.0)))
	else:
		_glitch_timer -= delta
		if _glitch_timer <= 0.0:
			var dur: float = float(_mods.get("glitch_dur", 4.5))
			_glitch_active = true
			_glitch_active_timer = dur
			if NetworkManager.is_online():
				_rpc_sync_glitch.rpc(true)
			else:
				_apply_glitch_local(true)


func _apply_glitch_local(active: bool) -> void:
	if _sensor != null and _sensor.has_method("set_glitch_active"):
		_sensor.call("set_glitch_active", active)
	sensor_glitch_changed.emit(active)
	if active:
		shift_event_banner.emit("event_sensor_glitch", true)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_glitch(active: bool) -> void:
	_apply_glitch_local(active)


func _tick_countdown(delta: float) -> void:
	if not _countdown_enabled or _countdown_expired:
		return
	_countdown_remaining = maxf(0.0, _countdown_remaining - delta)
	countdown_updated.emit(_countdown_remaining, true)
	if _countdown_remaining < 60.0 and _countdown_remaining > 0.0:
		_countdown_beep_timer -= delta
		if _countdown_beep_timer <= 0.0:
			_countdown_beep_timer = 10.0
			AudioManager.play_sfx_2d("upload_ping", -10.0, 0.72)
	if _countdown_remaining <= 0.0:
		_countdown_expired = true
		countdown_updated.emit(0.0, true)
		GameManager.trigger_game_over("purge_timeout")


func is_active() -> bool:
	return _active
