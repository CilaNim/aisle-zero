extends Node

const SOUND_NAMES: Array[String] = [
	"ambient_hum",
	"footstep_1",
	"footstep_2",
	"footstep_3",
	"flashlight_click",
	"crank_charge",
	"scanner_beep",
	"fuse_spark",
	"breaker_switch",
	"vent_hiss",
	"crate_drop",
	"locker_door",
	"entity_step",
	"entity_sonar",
	"entity_alert",
	"jumpscare",
	"heartbeat",
	"airlock_unlock",
	"glass_slam",
	"shutter_open",
	"ui_hover",
	"ui_click",
	"eye_contact_sting",
	"capture_crunch",
	"brownout_powerdown",
	"override_siren",
	"upload_ping",
	"generator_crank",
	"beacon_lock",
	"pipe_rattle",
	"breath_hold_in",
	"breath_gasp",
	"flash_overload",
	"entity_stun",
	"glass_crunch",
	"intercom_horn",
	"fire_shutter_slam",
	"book_open",
	"page_flip",
	"cctv_switch",
	"cctv_ping",
	"drone_hum",
	"sentinel_alarm",
	"drone_disable",
	"vent_crawl_grate",
	"ui_horror_hover",
	"ui_horror_press",
	"elevator_shaft_rumble",
	"elevator_cable_creak",
	"elevator_brake_hiss",
	"elevator_floor_chime",
	"vo_intro_01_ru",
	"vo_intro_02_ru",
	"vo_intro_03_ru",
	"vo_intro_01_en",
	"vo_intro_02_en",
	"vo_intro_03_en",
	"monster_rasp_breath",
	"monster_jaw_click",
	"monster_apex_screech",
	"light_switch_clack",
	"bio_vial_alert",
	"player_run_concrete_01",
	"player_run_concrete_02",
	"player_run_concrete_03",
	"player_run_grate_01",
	"player_run_grate_02",
	"player_run_rubber_01",
	"player_run_rubber_02",
	"player_sprint_pant_loop",
	"robot_move_step_01",
	"robot_move_step_02",
	"robot_move_step_03",
	"robot_servo_whir_01",
	"robot_servo_whir_02",
	"robot_claw_drag",
	"robot_attack_lunge",
	"robot_kill_impact",
	"scanner_laser_sweep",
	"scanner_conveyor_roll",
	"receiver_chute_deposit",
	"wire_snip_cut",
	"wire_connect_click",
	"wire_short_zap",
	"cryo_air_blast_loop",
	"cryo_valve_turn",
	"overheat_warning_beep",
	"overheat_heartbeat",
	"math_key_click",
	"math_accept_chime",
	"math_cheat_alarm",
]

const OCCLUDED_SFX_NAMES: Array[String] = [
	"entity_step",
	"entity_alert",
	"entity_sonar",
	"monster_rasp_breath",
	"monster_jaw_click",
	"monster_apex_screech",
	"robot_move_step_01",
	"robot_move_step_02",
	"robot_move_step_03",
	"robot_servo_whir_01",
	"robot_servo_whir_02",
	"robot_claw_drag",
	"robot_attack_lunge",
	"robot_kill_impact",
]

const DISPATCH_VO_IDS: Array[String] = [
	"vo_task_done_01",
	"vo_task_done_02",
	"vo_task_done_03",
	"vo_task_done_04",
	"vo_task_done_05",
	"vo_task_done_06",
	"vo_airlock_open_01",
	"vo_airlock_open_02",
	"vo_airlock_open_03",
	"vo_taunt_01",
	"vo_taunt_02",
	"vo_taunt_03",
	"vo_taunt_04",
	"vo_taunt_05",
	"vo_taunt_06",
	"vo_taunt_07",
	"vo_taunt_08",
	"vo_shift_end_01",
	"vo_shift_end_02",
	"vo_shift_end_03",
	"vo_shift_end_04",
	"vo_shift_end_05",
	"vo_shift_end_06",
	"vo_shift_end_07",
	"vo_shift_end_08",
	"vo_shift_end_09",
	"vo_shift_end_10_escape",
	"vo_shift_end_10_true",
]

const POOL_SIZE_2D: int = 12
const POOL_SIZE_3D: int = 16

var _streams: Dictionary = {}
var _dispatch_vo_cache: Dictionary = {}
var _dispatch_cached_lang: String = ""
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _ambient_player: AudioStreamPlayer
var _ambient_base_db: float = -12.0
var _ambient_duck_db: float = 0.0
var _next_2d: int = 0
var _next_3d: int = 0
var _last_variant_idx: Dictionary = {}
var _occlusion_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()
	_build_pools()
	_load_all_streams()
	_occlusion_query.collision_mask = 1
	_dispatch_cached_lang = LocalizationManager.current_locale if LocalizationManager != null else "ru"
	if LocalizationManager != null and not LocalizationManager.language_changed.is_connected(_on_localization_language_changed):
		LocalizationManager.language_changed.connect(_on_localization_language_changed)
	set_master_volume(0.85)


func _on_localization_language_changed(new_locale: String) -> void:
	_dispatch_vo_cache.clear()
	_dispatch_cached_lang = new_locale.to_lower()


func get_dispatch_vo_stream(base_id: String, lang: String = "") -> AudioStream:
	var target_lang: String = lang.to_lower() if lang != "" else (LocalizationManager.current_locale.to_lower() if LocalizationManager != null else "ru")
	if target_lang != "ru" and target_lang != "en":
		target_lang = "ru"
	if target_lang != _dispatch_cached_lang:
		_dispatch_vo_cache.clear()
		_dispatch_cached_lang = target_lang
	if _dispatch_vo_cache.has(base_id):
		return _dispatch_vo_cache[base_id] as AudioStream
	var res_path: String = "res://assets/audio/dispatch/%s_%s.wav" % [base_id, target_lang]
	if not ResourceLoader.exists(res_path):
		res_path = "res://assets/audio/dispatch/%s_%s.mp3" % [base_id, target_lang]
	var stream: AudioStream = _load_wav_stream(res_path, false)
	if stream != null:
		_dispatch_vo_cache[base_id] = stream
		return stream
	play_sfx_2d("flashlight_click", -14.0, 1.35)
	return null


func clear_dispatch_vo_cache() -> void:
	_dispatch_vo_cache.clear()


func get_dispatch_cache_size() -> int:
	return _dispatch_vo_cache.size()


func get_dispatch_cached_lang() -> String:
	return _dispatch_cached_lang


func set_ambient_duck_db(duck_db: float) -> void:
	_ambient_duck_db = clampf(duck_db, -18.0, 0.0)
	if _ambient_player != null:
		_ambient_player.volume_db = _ambient_base_db + _ambient_duck_db


func _ensure_bus(bus_name: String, send_to: String = "Master") -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send_to)
	return idx


func _setup_audio_buses() -> void:
	var wh_idx: int = _ensure_bus("WarehouseSFX", "Master")
	if AudioServer.get_bus_effect_count(wh_idx) == 0:
		var wh_rev: AudioEffectReverb = AudioEffectReverb.new()
		wh_rev.room_size = 0.68
		wh_rev.damping = 0.42
		wh_rev.wet = 0.24
		wh_rev.dry = 0.88
		AudioServer.add_bus_effect(wh_idx, wh_rev)

	var occ_idx: int = _ensure_bus("OccludedSFX", "Master")
	if AudioServer.get_bus_effect_count(occ_idx) == 0:
		var lp: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 1150.0
		AudioServer.add_bus_effect(occ_idx, lp)
		var occ_rev: AudioEffectReverb = AudioEffectReverb.new()
		occ_rev.room_size = 0.72
		occ_rev.damping = 0.55
		occ_rev.wet = 0.30
		occ_rev.dry = 0.82
		AudioServer.add_bus_effect(occ_idx, occ_rev)

	var radio_idx: int = _ensure_bus("RadioVoice", "Master")
	if AudioServer.get_bus_effect_count(radio_idx) == 0:
		var bp: AudioEffectBandPassFilter = AudioEffectBandPassFilter.new()
		bp.cutoff_hz = 1450.0
		bp.resonance = 0.62
		AudioServer.add_bus_effect(radio_idx, bp)

	var cap_idx: int = _ensure_bus("VoiceCapture", "Master")
	AudioServer.set_bus_mute(cap_idx, true)
	if AudioServer.get_bus_effect_count(cap_idx) == 0:
		var cap: AudioEffectCapture = AudioEffectCapture.new()
		cap.buffer_length = 0.25
		AudioServer.add_bus_effect(cap_idx, cap)

	var vo_idx: int = _ensure_bus("VoiceOver", "Master")
	AudioServer.set_bus_volume_db(vo_idx, 0.0)
	while AudioServer.get_bus_effect_count(vo_idx) > 0:
		AudioServer.remove_bus_effect(vo_idx, 0)

	var vc_idx: int = _ensure_bus("VoiceClean", "Master")
	AudioServer.set_bus_volume_db(vc_idx, 0.0)
	while AudioServer.get_bus_effect_count(vc_idx) > 0:
		AudioServer.remove_bus_effect(vc_idx, 0)


func _build_pools() -> void:
	for i: int in range(POOL_SIZE_2D):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Sfx2D_%d" % i
		p.bus = "Master"
		add_child(p)
		_pool_2d.append(p)

	for i: int in range(POOL_SIZE_3D):
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.name = "Sfx3D_%d" % i
		p3.bus = "WarehouseSFX"
		p3.unit_size = 4.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_pool_3d.append(p3)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	_ambient_player.bus = "Master"
	_ambient_player.volume_db = -12.0
	add_child(_ambient_player)


func _load_all_streams() -> void:
	for sound_name: String in SOUND_NAMES:
		var path: String = "res://assets/audio/%s.mp3" % sound_name
		if not ResourceLoader.exists(path):
			path = "res://assets/audio/%s.wav" % sound_name
		var should_loop: bool = (sound_name == "ambient_hum" or sound_name == "drone_hum" or sound_name == "elevator_shaft_rumble" or sound_name == "player_sprint_pant_loop" or sound_name == "cryo_air_blast_loop")
		var stream: AudioStream = _load_wav_stream(path, should_loop)
		if stream != null:
			_streams[sound_name] = stream
		else:
			push_warning("AudioManager: failed to load %s" % path)


func get_stream(sound_name: String) -> AudioStream:
	if _streams.has(sound_name):
		return _streams[sound_name] as AudioStream
	return null


func _load_wav_stream(res_path: String, loop_enabled: bool) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is AudioStreamWAV:
			var wav: AudioStreamWAV = loaded as AudioStreamWAV
			if loop_enabled:
				var dup: AudioStreamWAV = wav.duplicate() as AudioStreamWAV
				dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
				dup.loop_begin = 0
				var sample_bytes: int = 2
				if dup.format == AudioStreamWAV.FORMAT_8_BITS:
					sample_bytes = 1
				var channels: int = 2 if dup.stereo else 1
				dup.loop_end = int(dup.data.size() / (sample_bytes * channels))
				return dup
			return wav
		elif loaded is AudioStreamMP3:
			var mp3: AudioStreamMP3 = loaded as AudioStreamMP3
			mp3.loop = loop_enabled
			return mp3
		elif loaded is AudioStream:
			return loaded as AudioStream

	return _parse_wav_raw(res_path, loop_enabled)


func _parse_wav_raw(res_path: String, loop_enabled: bool) -> AudioStreamWAV:
	if not FileAccess.file_exists(res_path):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	if bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null

	var channels: int = 1
	var sample_rate: int = 22050
	var bits_per_sample: int = 16
	var pcm_data: PackedByteArray = PackedByteArray()

	var offset: int = 12
	while offset + 8 <= bytes.size():
		var chunk_id: String = bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size: int = bytes.decode_u32(offset + 4)
		var data_start: int = offset + 8
		var data_end: int = min(data_start + chunk_size, bytes.size())
		if chunk_id == "fmt " and chunk_size >= 16 and data_end >= data_start + 16:
			channels = bytes.decode_u16(data_start + 2)
			sample_rate = bytes.decode_u32(data_start + 4)
			bits_per_sample = bytes.decode_u16(data_start + 14)
		elif chunk_id == "data":
			pcm_data = bytes.slice(data_start, data_end)
		offset = data_start + chunk_size + (chunk_size % 2)

	if pcm_data.is_empty():
		return null

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.mix_rate = sample_rate
	wav.stereo = channels == 2
	wav.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
	wav.data = pcm_data
	if loop_enabled:
		var bytes_per_sample: int = 2 if bits_per_sample == 16 else 1
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(pcm_data.size() / (bytes_per_sample * max(1, channels)))
	return wav


func has_sound(sound_name: String) -> bool:
	return _streams.has(sound_name)


func get_loaded_count() -> int:
	return _streams.size()


func get_pool_3d_count() -> int:
	return _pool_3d.size()


func get_pool_2d_count() -> int:
	return _pool_2d.size()


func _pick_variant_name(prefix: String, count: int) -> String:
	var n: int = maxi(1, count)
	var prev: int = int(_last_variant_idx.get(prefix, -1))
	var idx: int = randi_range(1, n)
	if n > 1 and idx == prev:
		idx = (idx % n) + 1
	_last_variant_idx[prefix] = idx
	return "%s_%02d" % [prefix, idx]


func play_sfx_variant_2d(prefix: String, count: int, pitch_jitter: float = 0.08, vol_db: float = 0.0) -> void:
	var sname: String = _pick_variant_name(prefix, count)
	var p: float = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	var v: float = vol_db + randf_range(-1.2, 0.8)
	play_sfx_2d(sname, v, p)


func play_sfx_variant_3d(prefix: String, count: int, pos: Vector3, pitch_jitter: float = 0.08, vol_db: float = 0.0, check_occlusion: bool = true, max_distance: float = 28.0) -> void:
	var sname: String = _pick_variant_name(prefix, count)
	var p: float = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	var v: float = vol_db + randf_range(-1.2, 0.8)
	if check_occlusion:
		play_sfx_3d(sname, pos, max_distance, v, p)
	else:
		if not _streams.has(sname) or _pool_3d.is_empty():
			return
		var pl: AudioStreamPlayer3D = _pool_3d[_next_3d]
		_next_3d = (_next_3d + 1) % _pool_3d.size()
		pl.stream = _streams[sname] as AudioStream
		pl.bus = "WarehouseSFX"
		pl.global_position = pos
		pl.max_distance = max_distance
		pl.unit_size = 4.0
		pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		pl.volume_db = v
		pl.pitch_scale = p
		pl.play()


func play_sfx_2d(sound_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not _streams.has(sound_name) or _pool_2d.is_empty():
		return
	var player: AudioStreamPlayer = _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	player.stream = _streams[sound_name] as AudioStream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


func play_sfx_3d(sound_name: String, pos: Vector3, max_distance: float = 25.0, volume_db: float = 0.0, pitch_scale: float = 1.0, bus_name: String = "WarehouseSFX") -> void:
	if not _streams.has(sound_name) or _pool_3d.is_empty():
		return
	var target_bus: String = bus_name
	var target_vol: float = volume_db
	if sound_name in OCCLUDED_SFX_NAMES and get_viewport() != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and cam.get_world_3d() != null and cam.get_world_3d().direct_space_state != null:
			var cam_pos: Vector3 = cam.global_position
			var src_pos: Vector3 = pos + Vector3(0.0, 1.2, 0.0)
			if cam_pos.distance_squared_to(src_pos) > 2.25:
				_occlusion_query.from = cam_pos
				_occlusion_query.to = src_pos
				if not cam.get_world_3d().direct_space_state.intersect_ray(_occlusion_query).is_empty():
					target_bus = "OccludedSFX"
					target_vol -= 3.5
	var player: AudioStreamPlayer3D = _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	player.stream = _streams[sound_name] as AudioStream
	player.bus = target_bus
	player.global_position = pos
	player.max_distance = max_distance
	player.unit_size = 4.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.volume_db = target_vol
	player.pitch_scale = pitch_scale
	player.play()


func play_sfx_3d_synced(sound_name: String, pos: Vector3, max_distance: float = 25.0, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not NetworkManager.is_online():
		play_sfx_3d(sound_name, pos, max_distance, volume_db, pitch_scale)
		return
	_rpc_play_sfx_3d.rpc(sound_name, pos, max_distance, volume_db, pitch_scale)


@rpc("any_peer", "call_local", "unreliable")
func _rpc_play_sfx_3d(sound_name: String, pos: Vector3, max_distance: float, volume_db: float, pitch_scale: float) -> void:
	play_sfx_3d(sound_name, pos, max_distance, volume_db, pitch_scale)


func start_ambient() -> void:
	if not _streams.has("ambient_hum") or _ambient_player == null:
		return
	if _ambient_player.playing:
		return
	_ambient_player.stream = _streams["ambient_hum"] as AudioStream
	_ambient_player.volume_db = _ambient_base_db + _ambient_duck_db
	_ambient_player.play()


func stop_ambient() -> void:
	if _ambient_player != null and _ambient_player.playing:
		_ambient_player.stop()


func set_master_volume(linear_val: float) -> void:
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx < 0:
		return
	if clamped <= 0.001:
		AudioServer.set_bus_mute(bus_idx, true)
		AudioServer.set_bus_volume_db(bus_idx, -80.0)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))


func set_mobile_reverb_enabled(enabled: bool) -> void:
	var wh_idx: int = AudioServer.get_bus_index("WarehouseSFX")
	if wh_idx >= 0 and AudioServer.get_bus_effect_count(wh_idx) > 0:
		AudioServer.set_bus_effect_enabled(wh_idx, 0, enabled)
	var occ_idx: int = AudioServer.get_bus_index("OccludedSFX")
	if occ_idx >= 0 and AudioServer.get_bus_effect_count(occ_idx) > 1:
		AudioServer.set_bus_effect_enabled(occ_idx, 1, enabled)
