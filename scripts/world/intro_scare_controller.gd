class_name IntroScareController
extends Node

signal alert_banner_requested(text: String, duration: float)
signal danger_pulse_override(value: float)
signal briefing_finished()
signal intro_finished()

enum Phase { WAIT_SILENCE, BLACKOUT_WAIT_LOOK, WINDOW_SCARE, RETREAT, DONE }

const HIDE_POS: Vector3 = Vector3(11.6, 0.0, 0.9)
const WINDOW_POS: Vector3 = Vector3(10.85, 0.0, 4.0)
const WINDOW_LOOK_TARGET: Vector3 = Vector3(10.85, 2.05, 4.0)
const RETREAT_MID_POS: Vector3 = Vector3(21.0, 0.0, 12.0)
const PATROL_SPAWN_POS: Vector3 = Vector3(42.0, 0.1, 42.0)

var _player: Node3D
var _entity: Node3D
var _lighting: Node
var _warehouse: Node

var _phase: Phase = Phase.DONE
var _phase_timer: float = 0.0
var _pulse_val: float = 0.0
var _strobe_accum: float = 0.0
var _flicker_done_1: bool = false
var _flicker_done_2: bool = false
var _second_heartbeat_done: bool = false
var _retreat_moved: bool = false
var _started: bool = false


func setup(player_node: Node3D, entity_node: Node3D, lighting_node: Node, warehouse_node: Node, auto_start: bool = true) -> void:
	_player = player_node
	_entity = entity_node
	_lighting = lighting_node
	_warehouse = warehouse_node
	if auto_start:
		begin_intro()


func restart_intro() -> void:
	_started = false
	_phase = Phase.DONE
	_phase_timer = 0.0
	_pulse_val = 0.0
	_strobe_accum = 0.0
	_flicker_done_1 = false
	_flicker_done_2 = false
	_second_heartbeat_done = false
	_retreat_moved = false
	begin_intro()


func begin_intro() -> void:
	if _started:
		return
	_started = true
	_start_intro()


func _start_intro() -> void:
	_phase = Phase.WAIT_SILENCE
	_phase_timer = 0.0
	_pulse_val = 0.0
	_flicker_done_1 = false
	_flicker_done_2 = false
	_second_heartbeat_done = false
	_retreat_moved = false

	if _entity != null and _entity.has_method("enter_intro_scare"):
		_entity.call("enter_intro_scare", HIDE_POS)

	alert_banner_requested.emit(LocalizationManager.t("intro_check", [GameManager.shift_level]), 2.1)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if not _started:
		return
	if _phase == Phase.DONE:
		if _pulse_val > 0.0:
			_pulse_val = maxf(0.0, _pulse_val - dt * 1.4)
			danger_pulse_override.emit(_pulse_val)
		return

	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	_phase_timer += dt
	if _pulse_val > 0.0:
		_pulse_val = maxf(0.0, _pulse_val - dt * 0.85)
		danger_pulse_override.emit(_pulse_val)

	match _phase:
		Phase.WAIT_SILENCE:
			if _phase_timer >= 1.4:
				_enter_phase(Phase.BLACKOUT_WAIT_LOOK)
		Phase.BLACKOUT_WAIT_LOOK:
			_tick_blackout()
		Phase.WINDOW_SCARE:
			_tick_window_scare(dt)
		Phase.RETREAT:
			_tick_retreat()


func _enter_phase(next_phase: Phase) -> void:
	_phase = next_phase
	_phase_timer = 0.0
	match next_phase:
		Phase.BLACKOUT_WAIT_LOOK:
			AudioManager.play_sfx_3d("fuse_spark", Vector3(5.0, 5.2, 5.0), 16.0, -3.0, 0.95)
			AudioManager.play_sfx_3d("entity_step", Vector3(10.85, 0.2, 4.0), 18.0, 1.5, 0.88)
			_set_sec_light(0.12)
		Phase.WINDOW_SCARE:
			_trigger_scare_beat()
		Phase.RETREAT:
			_retreat_moved = false
			_set_sec_light(0.45)
			if _entity != null and _entity.has_method("begin_intro_retreat"):
				_entity.call("begin_intro_retreat", RETREAT_MID_POS, 0.9)
		Phase.DONE:
			_set_sec_light(1.0)
			if _warehouse != null and _warehouse.has_method("open_security_shutter"):
				_warehouse.call("open_security_shutter")
			var mods: Dictionary = GameManager.get_effective_modifiers()
			if _entity != null and _entity.has_method("finish_intro_scare"):
				_entity.call("finish_intro_scare", PATROL_SPAWN_POS, float(mods["grace_period"]))
			briefing_finished.emit()
			intro_finished.emit()


func _tick_blackout() -> void:
	if _phase_timer > 0.14 and not _flicker_done_1:
		_flicker_done_1 = true
		_set_sec_light(0.95)
	if _phase_timer > 0.26 and not _flicker_done_2:
		_flicker_done_2 = true
		_set_sec_light(0.05)

	# Trigger scare when player faces the window (< 60 deg) after blackout, OR hard 0.9s timeout
	var ready_time: bool = _phase_timer >= 0.55
	if (ready_time and _is_player_facing_window()) or _phase_timer >= 0.90:
		_enter_phase(Phase.WINDOW_SCARE)


func _is_player_facing_window() -> bool:
	if _player == null:
		return true
	var fwd: Vector3 = -_player.global_transform.basis.z
	fwd.y = 0.0
	var to_win: Vector3 = WINDOW_POS - _player.global_position
	to_win.y = 0.0
	if fwd.length_squared() < 0.001 or to_win.length_squared() < 0.001:
		return true
	return fwd.normalized().angle_to(to_win.normalized()) < deg_to_rad(60.0)


func _trigger_scare_beat() -> void:
	_strobe_accum = 0.0
	_pulse_val = 1.0
	danger_pulse_override.emit(1.0)

	if _entity != null and _entity.has_method("play_window_scare"):
		var look_at_pt: Vector3 = _player.global_position if _player != null else Vector3(4.0, 0.0, 4.0)
		_entity.call("play_window_scare", WINDOW_POS, look_at_pt)

	AudioManager.play_sfx_3d("glass_slam", WINDOW_POS, 24.0, 3.0, 1.0)
	AudioManager.play_sfx_2d("entity_alert", -3.0, 1.0)
	AudioManager.play_sfx_2d("jumpscare", -7.0, 1.08)
	AudioManager.play_sfx_2d("heartbeat", -1.0, 1.05)

	if _player != null:
		if _player.has_method("nudge_look_toward"):
			_player.call("nudge_look_toward", WINDOW_LOOK_TARGET, 0.22)
		if _player.has_method("add_camera_trauma"):
			_player.call("add_camera_trauma", 0.82)

	alert_banner_requested.emit(LocalizationManager.t("intro_alert"), 3.5)


func _tick_window_scare(delta: float) -> void:
	_strobe_accum += delta
	var strobe_on: bool = fmod(_strobe_accum, 0.16) < 0.08
	_set_sec_light(1.4 if strobe_on else 0.08)

	if _phase_timer >= 0.42 and not _second_heartbeat_done:
		_second_heartbeat_done = true
		AudioManager.play_sfx_2d("heartbeat", -1.5, 1.15)

	if _phase_timer >= 1.7:
		_enter_phase(Phase.RETREAT)


func _tick_retreat() -> void:
	if _phase_timer >= 1.3 and not _retreat_moved:
		_retreat_moved = true
		_enter_phase(Phase.DONE)


func _set_sec_light(mult: float) -> void:
	if _lighting != null and _lighting.has_method("set_security_light_override"):
		_lighting.call("set_security_light_override", mult)


func is_done() -> bool:
	return _phase == Phase.DONE
