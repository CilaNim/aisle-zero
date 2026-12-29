extends Node

signal mic_level_updated(level: float, transmitting: bool)

const MODE_OFF: int = 0
const MODE_PTT: int = 1
const MODE_ALWAYS_MONSTER: int = 2
const VOICE_SAMPLE_RATE: int = 11025
const MAX_CHUNK_BYTES: int = 580

var mic_available: bool = false
var permission_denied: bool = false
var mobile_ptt_held: bool = false
var current_mic_level: float = 0.0
var is_transmitting: bool = false

var _mic_player: AudioStreamPlayer = null
var _capture_effect: AudioEffectCapture = null
var _poll_timer: float = 0.0
var _voice_noise_cd: float = 0.0
var _accum_bytes: PackedByteArray = PackedByteArray()
var _resample_acc: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if GameManager != null and GameManager.has_signal("app_focus_lost"):
		GameManager.connect("app_focus_lost", _on_app_focus_lost)
	_init_microphone_safe()


func _on_app_focus_lost() -> void:
	mobile_ptt_held = false
	is_transmitting = false
	current_mic_level = 0.0
	_accum_bytes.clear()
	mic_level_updated.emit(0.0, false)


func request_mic_permission_if_needed() -> bool:
	if not OS.has_feature("android"):
		return true
	var granted: PackedStringArray = OS.get_granted_permissions()
	if "android.permission.RECORD_AUDIO" in granted:
		permission_denied = false
		return true
	OS.request_permissions()
	granted = OS.get_granted_permissions()
	if "android.permission.RECORD_AUDIO" in granted:
		permission_denied = false
		return true
	permission_denied = true
	mic_available = false
	return false


func _init_microphone_safe() -> void:
	if DisplayServer.get_name() == "headless":
		mic_available = false
		return
	if OS.has_feature("android"):
		if get_mic_mode() <= 0 or not request_mic_permission_if_needed():
			mic_available = false
			return
	var devices: PackedStringArray = AudioServer.get_input_device_list()
	if devices.is_empty():
		mic_available = false
		return
	var cap_idx: int = AudioServer.get_bus_index("VoiceCapture")
	if cap_idx < 0:
		mic_available = false
		return
	if AudioServer.get_bus_effect_count(cap_idx) > 0:
		var eff: AudioEffect = AudioServer.get_bus_effect(cap_idx, 0)
		if eff is AudioEffectCapture:
			_capture_effect = eff as AudioEffectCapture
	if _capture_effect == null:
		mic_available = false
		return

	_mic_player = AudioStreamPlayer.new()
	_mic_player.name = "MicCapturePlayer"
	_mic_player.bus = "VoiceCapture"
	_mic_player.stream = AudioStreamMicrophone.new()
	add_child(_mic_player)
	_mic_player.play()
	mic_available = true


func get_mic_mode() -> int:
	if GameManager != null and GameManager.has_method("get_effective_mic_mode"):
		return int(GameManager.call("get_effective_mic_mode"))
	var v: Variant = GameManager.get("mic_mode") if GameManager != null else MODE_PTT
	return int(v) if v != null else MODE_PTT


func get_mic_threshold() -> float:
	if GameManager != null:
		var v: Variant = GameManager.get("mic_threshold")
		if v != null:
			return clampf(float(v), 0.02, 0.60)
	return 0.09


func _process(delta: float) -> void:
	if _voice_noise_cd > 0.0:
		_voice_noise_cd = maxf(0.0, _voice_noise_cd - delta)
	if get_mic_mode() == MODE_OFF:
		if _mic_player != null and not _mic_player.stream_paused:
			_mic_player.stream_paused = true
		if current_mic_level > 0.0 or is_transmitting:
			current_mic_level = 0.0
			is_transmitting = false
			mic_level_updated.emit(0.0, false)
		return
	elif _mic_player != null and _mic_player.stream_paused:
		_mic_player.stream_paused = false
	_poll_timer -= delta
	if _poll_timer > 0.0:
		return
	_poll_timer = 0.05

	if not mic_available or _capture_effect == null:
		if current_mic_level > 0.0 or is_transmitting:
			current_mic_level = 0.0
			is_transmitting = false
			mic_level_updated.emit(0.0, false)
		return

	var avail: int = _capture_effect.get_frames_available()
	if avail <= 0:
		return
	var buf: PackedVector2Array = _capture_effect.get_buffer(avail)
	var sum_sq: float = 0.0
	for frame: Vector2 in buf:
		var m: float = (frame.x + frame.y) * 0.5
		sum_sq += m * m
	var rms: float = sqrt(sum_sq / maxf(1.0, float(buf.size())))
	current_mic_level = clampf(rms * 3.8, 0.0, 1.0)

	var mode: int = get_mic_mode()
	var threshold: float = get_mic_threshold()
	var ptt_held: bool = mobile_ptt_held or (InputMap.has_action("voice_ptt") and Input.is_action_pressed("voice_ptt"))
	var live_active: bool = (mode == MODE_ALWAYS_MONSTER) or (mode == MODE_PTT and ptt_held)
	var above_thr: bool = current_mic_level >= threshold
	is_transmitting = live_active and above_thr and GameManager.current_state == GameManager.GameState.PLAYING

	mic_level_updated.emit(current_mic_level, is_transmitting)

	if not is_transmitting:
		_accum_bytes.clear()
		return

	# Emit physical noise so UNIT-00 hears the player in both Solo and Co-op
	if _voice_noise_cd <= 0.0:
		_voice_noise_cd = 0.35
		var local_p: Node3D = _get_local_player_node()
		if local_p != null:
			var loud_t: float = clampf((current_mic_level - threshold) / maxf(0.1, 1.0 - threshold), 0.0, 1.0)
			var n_radius: float = lerpf(8.5, 19.0, loud_t)
			var n_db: float = lerpf(42.0, 82.0, loud_t)
			NoiseBus.emit_noise(local_p.global_position, n_radius, n_db, "player_voice")

	# Transmit downsampled 8-bit 11025 Hz mono PCM packets over ENet channel 1 in Co-op
	if NetworkManager != null and NetworkManager.is_online():
		var mix_rate: float = maxf(11025.0, float(AudioServer.get_mix_rate()))
		var step_ratio: float = mix_rate / float(VOICE_SAMPLE_RATE)
		for frame: Vector2 in buf:
			_resample_acc += 1.0
			if _resample_acc >= step_ratio:
				_resample_acc -= step_ratio
				var sample: float = clampf((frame.x + frame.y) * 0.5, -1.0, 1.0)
				var u8: int = clampi(int(round((sample * 0.5 + 0.5) * 255.0)), 0, 255)
				_accum_bytes.append(u8)
				if _accum_bytes.size() >= MAX_CHUNK_BYTES:
					_rpc_voice_packet.rpc(_accum_bytes.duplicate())
					_accum_bytes.clear()
		if _accum_bytes.size() >= 180:
			_rpc_voice_packet.rpc(_accum_bytes.duplicate())
			_accum_bytes.clear()


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _rpc_voice_packet(pcm_u8: PackedByteArray) -> void:
	if pcm_u8.is_empty() or pcm_u8.size() > MAX_CHUNK_BYTES + 16:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	var local_p: Node3D = _get_local_player_node()
	for node: Node in get_tree().get_nodes_in_group("player"):
		if int(node.get("peer_id")) == sender_id and node.has_method("push_remote_voice_pcm"):
			var use_radio: bool = false
			if local_p != null and node is Node3D:
				use_radio = local_p.global_position.distance_to((node as Node3D).global_position) > 16.0
			node.call("push_remote_voice_pcm", pcm_u8, use_radio)
			break


func _get_local_player_node() -> Node3D:
	for node: Node in get_tree().get_nodes_in_group("player"):
		if node is Node3D and node.has_method("is_local_player") and bool(node.call("is_local_player")):
			return node as Node3D
	return null


func inject_synthetic_mic_pulse(level: float) -> void:
	current_mic_level = clampf(level, 0.0, 1.0)
	is_transmitting = current_mic_level >= get_mic_threshold()
	mic_level_updated.emit(current_mic_level, is_transmitting)
	if is_transmitting:
		var local_p: Node3D = _get_local_player_node()
		if local_p != null:
			NoiseBus.emit_noise(local_p.global_position, 14.0, 68.0, "player_voice")
