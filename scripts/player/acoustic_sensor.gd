class_name AcousticSensor
extends Node

signal sensor_updated(current_db: float, status_text: String, danger_pulse: float)

const PLAYER_NOISE_SOURCES: Array[String] = [
	"player_crouch",
	"player_walk",
	"player_sprint",
	"player_breath",
	"flashlight",
	"crank",
	"crate_drop",
	"crate_throw",
	"locker",
	"scanner",
	"fuse",
	"vent",
	"airlock_siren",
	"terminal_upload",
	"generator",
	"beacon",
	"pipe_burst",
	"floor_hazard",
	"intercom",
	"fire_shutter",
	"flash_overload",
	"breath_gasp",
	"player_voice",
	"sentinel_alarm",
	"vent_grate",
]

var current_db: float = 0.0
var status_text: String = "CLEAR"
var danger_pulse: float = 0.0
var _glitch_active: bool = false
var _glitch_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _glitch_jitter_timer: float = 0.0

var _target_pulse: float = 0.0
var _heartbeat_timer: float = 0.0
var _dist_timer: float = 0.0
var _cached_dist: float = 999.0
var _owner_3d: Node3D


func _ready() -> void:
	_owner_3d = get_parent() as Node3D
	_glitch_rng.randomize()
	if GameManager.has_mutator("mut_broken_sensor"):
		_glitch_active = true
		status_text = "GLITCH"
	NoiseBus.noise_emitted.connect(_on_noise_emitted)


func set_glitch_active(active: bool) -> void:
	_glitch_active = active or GameManager.has_mutator("mut_broken_sensor")
	if _glitch_active:
		status_text = "GLITCH"
		_glitch_jitter_timer = 0.0


func _on_noise_emitted(_pos: Vector3, _radius: float, intensity: float, source_type: String) -> void:
	if source_type in PLAYER_NOISE_SOURCES:
		current_db = maxf(current_db, clampf(intensity, 0.0, 100.0))


func _process(delta: float) -> void:
	if GameManager.current_state == GameManager.GameState.PAUSED:
		return

	if _glitch_active:
		status_text = "GLITCH"
		_glitch_jitter_timer -= delta
		if _glitch_jitter_timer <= 0.0:
			_glitch_jitter_timer = 0.09
			current_db = _glitch_rng.randf_range(15.0, 88.0)
		danger_pulse = lerpf(danger_pulse, 0.28, minf(1.0, delta * 6.0))
		sensor_updated.emit(current_db, status_text, danger_pulse)
		return

	# Smoothly decay dB readout
	current_db = maxf(0.0, current_db - 28.0 * delta)

	_dist_timer -= delta
	if _dist_timer <= 0.0:
		_dist_timer = 0.10
		_cached_dist = _get_distance_to_entity()
	var dist: float = _cached_dist
	var heartbeat_interval: float = 0.0
	if dist > 24.0:
		status_text = "CLEAR"
		_target_pulse = 0.0
	elif dist > 15.0:
		status_text = "SIGNAL"
		_target_pulse = 0.15
	elif dist > 8.0:
		status_text = "NEAR"
		_target_pulse = 0.45
		heartbeat_interval = 1.1
	else:
		status_text = "CRITICAL"
		_target_pulse = 0.85
		heartbeat_interval = 0.55

	danger_pulse = lerpf(danger_pulse, _target_pulse, minf(1.0, delta * 5.0))

	if GameManager.current_state == GameManager.GameState.PLAYING or GameManager.current_state == GameManager.GameState.MINIGAME:
		if heartbeat_interval > 0.0:
			_heartbeat_timer -= delta
			if _heartbeat_timer <= 0.0:
				_heartbeat_timer = heartbeat_interval
				var vol: float = -6.0 if status_text == "NEAR" else -1.0
				AudioManager.play_sfx_2d("heartbeat", vol, 1.0 if status_text == "NEAR" else 1.12)
		else:
			_heartbeat_timer = 0.15

	sensor_updated.emit(current_db, status_text, danger_pulse)


func _get_distance_to_entity() -> float:
	if _owner_3d == null:
		return 999.0
	var entities: Array[Node] = get_tree().get_nodes_in_group("entity")
	if entities.is_empty():
		return 999.0
	var best_sq: float = 998001.0
	var p: Vector3 = _owner_3d.global_position
	for ent: Node in entities:
		if ent is Node3D:
			var d_sq: float = p.distance_squared_to((ent as Node3D).global_position)
			if d_sq < best_sq:
				best_sq = d_sq
	return sqrt(best_sq)


func get_current_db() -> float:
	return current_db


func get_status() -> String:
	return status_text


func get_danger_pulse() -> float:
	return danger_pulse
