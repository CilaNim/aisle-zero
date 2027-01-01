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

const SOURCE_SFX_SLOTS: Array[String] = [
	"player_run_concrete",
	"player_run_grate",
	"player_sprint_pant",
	"robot_move_step",
	"robot_servo_whir",
	"robot_claw_drag",
	"robot_attack_lunge",
	"robot_kill_impact",
	"flashlight_toggle",
	"flashlight_uv_toggle",
	"flashlight_strobe_burst",
	"flashlight_dynamo_crank",
	"scanner_laser_sweep",
	"receiver_chute_deposit",
	"wire_snip_cut",
	"wire_short_zap",
	"elevator_creak_loop",
]

const REAL_SFX_PATHS: Dictionary = {
	"player_run_concrete": "res://assets/audio/sfx/player_run_concrete.mp3",
	"player_run_grate": "res://assets/audio/sfx/player_run_grate.mp3",
	"player_sprint_pant": "res://assets/audio/sfx/player_sprint_pant.mp3",
	"robot_move_step": "res://assets/audio/sfx/robot_move_step.mp3",
	"robot_servo_whir": "res://assets/audio/sfx/robot_servo_whir.mp3",
	"robot_claw_drag": "res://assets/audio/sfx/robot_claw_drag.mp3",
	"robot_attack_lunge": "res://assets/audio/sfx/robot_attack_lunge.mp3",
	"robot_kill_impact": "res://assets/audio/sfx/robot_kill_impact.mp3",
	"flashlight_toggle": "res://assets/audio/sfx/flashlight_toggle.mp3",
	"flashlight_uv_toggle": "res://assets/audio/sfx/flashlight_uv_toggle.mp3",
	"flashlight_strobe_burst": "res://assets/audio/sfx/flashlight_strobe_burst.mp3",
	"flashlight_dynamo_crank": "res://assets/audio/sfx/flashlight_dynamo_crank.mp3",
	"scanner_laser_sweep": "res://assets/audio/sfx/scanner_laser_sweep.mp3",
	"receiver_chute_deposit": "res://assets/audio/sfx/receiver_chute_deposit.mp3",
	"wire_snip_cut": "res://assets/audio/sfx/wire_snip_cut.mp3",
	"wire_short_zap": "res://assets/audio/sfx/wire_short_zap.mp3",
	"elevator_creak_loop": "res://assets/audio/sfx/elevator_creak_loop.mp3",
}

const SOURCE_SFX_ALIASES: Dictionary = {
	"flashlight_click": "flashlight_toggle",
	"flash_overload": "flashlight_strobe_burst",
	"crank_charge": "flashlight_dynamo_crank",
	"player_sprint_pant_loop": "player_sprint_pant",
	"elevator_shaft_rumble": "elevator_creak_loop",
	"elevator_cable_creak": "elevator_creak_loop",
	"player_run_concrete_01": "player_run_concrete",
	"player_run_concrete_02": "player_run_concrete",
	"player_run_concrete_03": "player_run_concrete",
	"player_run_grate_01": "player_run_grate",
	"player_run_grate_02": "player_run_grate",
	"footstep_1": "player_run_concrete",
	"footstep_2": "player_run_concrete",
	"footstep_3": "player_run_concrete",
	"robot_move_step_01": "robot_move_step",
	"robot_move_step_02": "robot_move_step",
	"robot_move_step_03": "robot_move_step",
	"entity_step": "robot_move_step",
	"robot_servo_whir_01": "robot_servo_whir",
	"robot_servo_whir_02": "robot_servo_whir",
	"fuse_spark": "wire_short_zap",
	"jumpscare": "robot_kill_impact",
	"capture_crunch": "robot_attack_lunge",
	"cryo_air_blast": "cryo_air_blast_loop",
	"flashlight_low_flicker": "wire_short_zap",
	"elevator_brake_stop": "elevator_brake_hiss",
}

const POOL_SIZE_2D: int = 12
const POOL_SIZE_3D: int = 16
const MANAGED_POOL_2D: int = 10
const MANAGED_POOL_3D: int = 12

var _streams: Dictionary = {}
var _source_streams_oneshot: Dictionary = {}
var _source_streams_loop: Dictionary = {}
var _dispatch_vo_cache: Dictionary = {}
var _dispatch_cached_lang: String = ""
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _managed_pool_2d: Array[AudioStreamPlayer] = []
var _managed_pool_3d: Array[AudioStreamPlayer3D] = []
var _managed_handles: Dictionary = {}
var _player_to_handle: Dictionary = {}
var _next_managed_handle: int = 1
var _next_managed_2d: int = 0
var _next_managed_3d: int = 0
var _ambient_player: AudioStreamPlayer
var _ambient_base_db: float = -12.0
var _ambient_duck_db: float = 0.0
var _next_2d: int = 0
var _next_3d: int = 0
var _last_variant_idx: Dictionary = {}
var _last_slot_player: Dictionary = {}
var _paused_players: Array[Node] = []
var _ambient_paused_by_os: bool = false
var _occlusion_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _exit_tree() -> void:
	if LocalizationManager != null and LocalizationManager.language_changed.is_connected(_on_localization_language_changed):
		LocalizationManager.language_changed.disconnect(_on_localization_language_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause_active_audio_for_os()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		on_app_resumed()


func _pause_active_audio_for_os() -> void:
	for p2: AudioStreamPlayer in _managed_pool_2d:
		if is_instance_valid(p2) and p2.playing and not p2.stream_paused:
			p2.stream_paused = true
			if not (p2 in _paused_players):
				_paused_players.append(p2)
	for p3: AudioStreamPlayer3D in _managed_pool_3d:
		if is_instance_valid(p3) and p3.playing and not p3.stream_paused:
			p3.stream_paused = true
			if not (p3 in _paused_players):
				_paused_players.append(p3)
	for s2: AudioStreamPlayer in _pool_2d:
		if is_instance_valid(s2) and s2.playing and not s2.stream_paused:
			s2.stream_paused = true
			if not (s2 in _paused_players):
				_paused_players.append(s2)
	for s3: AudioStreamPlayer3D in _pool_3d:
		if is_instance_valid(s3) and s3.playing and not s3.stream_paused:
			s3.stream_paused = true
			if not (s3 in _paused_players):
				_paused_players.append(s3)
	if _ambient_player != null and is_instance_valid(_ambient_player) and _ambient_player.playing and not _ambient_player.stream_paused:
		_ambient_player.stream_paused = true
		_ambient_paused_by_os = true


func on_app_resumed() -> void:
	for pl: Node in _paused_players:
		if not is_instance_valid(pl):
			continue
		if pl is AudioStreamPlayer:
			(pl as AudioStreamPlayer).stream_paused = false
		elif pl is AudioStreamPlayer3D:
			(pl as AudioStreamPlayer3D).stream_paused = false
	_paused_players.clear()
	if _ambient_paused_by_os and _ambient_player != null and is_instance_valid(_ambient_player):
		_ambient_player.stream_paused = false
	_ambient_paused_by_os = false
	if GameManager != null:
		set_master_volume(float(GameManager.settings.get("volume", 0.85)))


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


func prewarm_dispatch_chunk(start_idx: int, count: int) -> int:
	var loaded: int = 0
	var end_idx: int = mini(DISPATCH_VO_IDS.size(), start_idx + count)
	var lang: String = LocalizationManager.current_locale.to_lower() if LocalizationManager != null else "ru"
	if lang != "ru" and lang != "en":
		lang = "ru"
	for i: int in range(start_idx, end_idx):
		var base_id: String = DISPATCH_VO_IDS[i]
		if _dispatch_vo_cache.has(base_id):
			loaded += 1
			continue
		var res_path: String = "res://assets/audio/dispatch/%s_%s.wav" % [base_id, lang]
		if not ResourceLoader.exists(res_path):
			res_path = "res://assets/audio/dispatch/%s_%s.mp3" % [base_id, lang]
		var stream: AudioStream = _load_wav_stream(res_path, false)
		if stream != null:
			_dispatch_vo_cache[base_id] = stream
			loaded += 1
	return loaded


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

	var sc_idx: int = _ensure_bus("SFXClean", "Master")
	AudioServer.set_bus_volume_db(sc_idx, 0.0)
	while AudioServer.get_bus_effect_count(sc_idx) > 0:
		AudioServer.remove_bus_effect(sc_idx, 0)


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
		p3.unit_size = 8.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_pool_3d.append(p3)

	for i: int in range(MANAGED_POOL_2D):
		var mp: AudioStreamPlayer = AudioStreamPlayer.new()
		mp.name = "ManagedSfx2D_%d" % i
		mp.bus = "SFXClean"
		add_child(mp)
		_managed_pool_2d.append(mp)

	for i: int in range(MANAGED_POOL_3D):
		var mp3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		mp3.name = "ManagedSfx3D_%d" % i
		mp3.bus = "SFXClean"
		mp3.unit_size = 8.0
		mp3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(mp3)
		_managed_pool_3d.append(mp3)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	_ambient_player.bus = "Master"
	_ambient_player.volume_db = -12.0
	add_child(_ambient_player)


func resolve_slot(slot_id: String) -> String:
	var cur: String = slot_id
	if SOURCE_SFX_ALIASES.has(cur):
		return str(SOURCE_SFX_ALIASES[cur])
	return cur


func is_source_sfx(slot_id: String) -> bool:
	var canon: String = resolve_slot(slot_id)
	return canon in SOURCE_SFX_SLOTS


func get_sfx_path(slot_id: String) -> String:
	var canon: String = resolve_slot(slot_id)
	if REAL_SFX_PATHS.has(canon):
		return str(REAL_SFX_PATHS[canon])
	var mp3_path: String = "res://assets/audio/%s.mp3" % canon
	if ResourceLoader.exists(mp3_path):
		return mp3_path
	return "res://assets/audio/%s.wav" % canon


func _clone_mp3_stream(src: AudioStreamMP3, loop_flag: bool) -> AudioStreamMP3:
	var out: AudioStreamMP3 = AudioStreamMP3.new()
	out.data = src.data
	out.bpm = src.bpm
	out.beat_count = src.beat_count
	out.bar_beats = src.bar_beats
	out.loop_offset = src.loop_offset
	out.loop = loop_flag
	return out


func _load_all_streams() -> void:
	# 1. Load all 17 byte-identical user source MP3 SFX from static REAL_SFX_PATHS manifest
	for slot: String in SOURCE_SFX_SLOTS:
		var path: String = str(REAL_SFX_PATHS.get(slot, "res://assets/audio/sfx/%s.mp3" % slot))
		var base_stream: AudioStream = _load_wav_stream(path, false)
		if base_stream != null:
			var oneshot: AudioStream = null
			var looped: AudioStream = null
			if base_stream is AudioStreamMP3:
				oneshot = _clone_mp3_stream(base_stream as AudioStreamMP3, false)
				looped = _clone_mp3_stream(base_stream as AudioStreamMP3, true)
			else:
				oneshot = base_stream.duplicate() as AudioStream
				looped = base_stream.duplicate() as AudioStream
			_source_streams_oneshot[slot] = oneshot
			_source_streams_loop[slot] = looped
			_streams[slot] = oneshot
		else:
			push_warning("AudioManager: failed to load source SFX %s" % path)

	# 2. Load remaining unreplaced audio files from res://assets/audio/
	for sound_name: String in SOUND_NAMES:
		if _streams.has(sound_name):
			continue
		if SOURCE_SFX_ALIASES.has(sound_name):
			var target: String = str(SOURCE_SFX_ALIASES[sound_name])
			if _streams.has(target):
				_streams[sound_name] = _streams[target]
				continue
		var path: String = "res://assets/audio/%s.mp3" % sound_name
		if not ResourceLoader.exists(path):
			path = "res://assets/audio/%s.wav" % sound_name
		var should_loop: bool = (sound_name == "ambient_hum" or sound_name == "drone_hum" or sound_name == "cryo_air_blast_loop")
		var stream: AudioStream = _load_wav_stream(path, should_loop)
		if stream != null:
			_streams[sound_name] = stream
		else:
			push_warning("AudioManager: failed to load %s" % path)

	# 3. Bind any remaining aliases pointing to legacy unreplaced streams
	for alias_k: Variant in SOURCE_SFX_ALIASES.keys():
		var alias_name: String = str(alias_k)
		var canon: String = str(SOURCE_SFX_ALIASES[alias_k])
		if not _streams.has(alias_name) and _streams.has(canon):
			_streams[alias_name] = _streams[canon]


func get_stream(sound_name: String) -> AudioStream:
	var canon: String = resolve_slot(sound_name)
	if _streams.has(sound_name):
		return _streams[sound_name] as AudioStream
	if _streams.has(canon):
		return _streams[canon] as AudioStream
	return null


func get_stream_loop(sound_name: String) -> AudioStream:
	var canon: String = resolve_slot(sound_name)
	if _source_streams_loop.has(canon):
		return _source_streams_loop[canon] as AudioStream
	return get_stream(canon)


func get_sfx_duration(slot_id: String, fallback_sec: float = 1.0) -> float:
	var canon: String = resolve_slot(slot_id)
	var st: AudioStream = null
	if _source_streams_oneshot.has(canon):
		st = _source_streams_oneshot[canon] as AudioStream
	else:
		st = get_stream(canon)
	if st != null:
		var len_s: float = st.get_length()
		if len_s > 0.01:
			return len_s
	return fallback_sec


func is_sfx_continuous(slot_id: String) -> bool:
	return is_source_sfx(slot_id) and get_sfx_duration(slot_id, 0.0) > 1.25


func _release_handle_record(handle: int) -> void:
	if not _managed_handles.has(handle):
		return
	var rec: Dictionary = _managed_handles[handle] as Dictionary
	var tw: Variant = rec.get("tween")
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	var pl: Node = rec.get("player") as Node
	if pl != null and _player_to_handle.get(pl.get_instance_id(), -1) == handle:
		_player_to_handle.erase(pl.get_instance_id())
	_managed_handles.erase(handle)


func _pick_managed_player_2d() -> AudioStreamPlayer:
	if _managed_pool_2d.is_empty():
		return null
	for p: AudioStreamPlayer in _managed_pool_2d:
		if not p.playing:
			return p
	var idx: int = _next_managed_2d % _managed_pool_2d.size()
	_next_managed_2d = (idx + 1) % _managed_pool_2d.size()
	return _managed_pool_2d[idx]


func _pick_managed_player_3d() -> AudioStreamPlayer3D:
	if _managed_pool_3d.is_empty():
		return null
	for p: AudioStreamPlayer3D in _managed_pool_3d:
		if not p.playing:
			return p
	var idx: int = _next_managed_3d % _managed_pool_3d.size()
	_next_managed_3d = (idx + 1) % _managed_pool_3d.size()
	return _managed_pool_3d[idx]


func play_managed_sfx(slot_id: String, pos: Vector3 = Vector3.ZERO, is_2d: bool = false, loop_mode: bool = false, volume_db: float = 0.0, max_distance: float = 28.0) -> int:
	var canon: String = resolve_slot(slot_id)
	var st: AudioStream = null
	if _source_streams_oneshot.has(canon):
		st = (_source_streams_loop[canon] if loop_mode else _source_streams_oneshot[canon]) as AudioStream
	else:
		st = get_stream(canon)
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = loop_mode
	if st == null:
		return -1

	var handle: int = _next_managed_handle
	_next_managed_handle += 1

	if is_2d:
		var p2: AudioStreamPlayer = _pick_managed_player_2d()
		if p2 == null:
			return -1
		var prev_h2: int = int(_player_to_handle.get(p2.get_instance_id(), -1))
		if prev_h2 != -1:
			_release_handle_record(prev_h2)
		if p2.playing:
			p2.stop()
		p2.bus = &"SFXClean"
		p2.pitch_scale = 1.0
		p2.volume_db = volume_db
		p2.stream = st
		p2.play()
		_player_to_handle[p2.get_instance_id()] = handle
		_managed_handles[handle] = {"player": p2, "is_2d": true, "slot": canon, "tween": null}
		_last_slot_player[canon] = p2
	else:
		var p3: AudioStreamPlayer3D = _pick_managed_player_3d()
		if p3 == null:
			return -1
		var prev_h3: int = int(_player_to_handle.get(p3.get_instance_id(), -1))
		if prev_h3 != -1:
			_release_handle_record(prev_h3)
		if p3.playing:
			p3.stop()
		p3.bus = &"SFXClean"
		p3.pitch_scale = 1.0
		p3.volume_db = volume_db
		p3.max_distance = maxf(max_distance, 35.0)
		p3.unit_size = 8.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.global_position = pos
		p3.stream = st
		p3.play()
		_player_to_handle[p3.get_instance_id()] = handle
		_managed_handles[handle] = {"player": p3, "is_2d": false, "slot": canon, "tween": null}
		_last_slot_player[canon] = p3
	return handle


func update_managed_sfx_pos(handle: int, pos: Vector3) -> void:
	if not _managed_handles.has(handle):
		return
	var rec: Dictionary = _managed_handles[handle] as Dictionary
	if bool(rec.get("is_2d", false)):
		return
	var p3: AudioStreamPlayer3D = rec.get("player") as AudioStreamPlayer3D
	if p3 != null and is_instance_valid(p3):
		p3.global_position = pos


func set_managed_sfx_volume(handle: int, volume_db: float) -> void:
	if not _managed_handles.has(handle):
		return
	var rec: Dictionary = _managed_handles[handle] as Dictionary
	var pl: Node = rec.get("player") as Node
	if pl is AudioStreamPlayer:
		(pl as AudioStreamPlayer).volume_db = volume_db
	elif pl is AudioStreamPlayer3D:
		(pl as AudioStreamPlayer3D).volume_db = volume_db


func is_managed_sfx_playing(handle: int) -> bool:
	if not _managed_handles.has(handle):
		return false
	var rec: Dictionary = _managed_handles[handle] as Dictionary
	var pl: Node = rec.get("player") as Node
	if pl is AudioStreamPlayer:
		return (pl as AudioStreamPlayer).playing
	if pl is AudioStreamPlayer3D:
		return (pl as AudioStreamPlayer3D).playing
	return false


func stop_managed_sfx(handle: int, fade_out: float = 0.08) -> void:
	if not _managed_handles.has(handle):
		return
	var rec: Dictionary = _managed_handles[handle] as Dictionary
	var old_tw: Variant = rec.get("tween")
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	var pl: Node = rec.get("player") as Node
	if pl == null or not is_instance_valid(pl):
		_release_handle_record(handle)
		return
	if fade_out <= 0.005 or DisplayServer.get_name() == "headless" or not is_inside_tree():
		if pl is AudioStreamPlayer:
			(pl as AudioStreamPlayer).stop()
		elif pl is AudioStreamPlayer3D:
			(pl as AudioStreamPlayer3D).stop()
		_release_handle_record(handle)
		return
	var tw: Tween = create_tween()
	rec["tween"] = tw
	tw.tween_property(pl, "volume_db", -52.0, fade_out)
	tw.tween_callback(func() -> void:
		if _managed_handles.has(handle):
			var r2: Dictionary = _managed_handles[handle] as Dictionary
			var p2: Node = r2.get("player") as Node
			if p2 is AudioStreamPlayer:
				(p2 as AudioStreamPlayer).stop()
			elif p2 is AudioStreamPlayer3D:
				(p2 as AudioStreamPlayer3D).stop()
			_release_handle_record(handle)
	)


func stop_all_managed_sfx() -> void:
	var keys: Array = _managed_handles.keys().duplicate()
	for k: Variant in keys:
		stop_managed_sfx(int(k), 0.0)
	_paused_players.clear()
	_last_slot_player.clear()


func get_managed_pool_count() -> int:
	return _managed_pool_2d.size() + _managed_pool_3d.size()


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
	return _streams.has(sound_name) or _streams.has(resolve_slot(sound_name))


func get_loaded_count() -> int:
	return _streams.size()


func get_pool_3d_count() -> int:
	return _pool_3d.size()


func get_pool_2d_count() -> int:
	return _pool_2d.size()


func _pick_variant_name(prefix: String, count: int) -> String:
	if is_source_sfx(prefix):
		return resolve_slot(prefix)
	var n: int = maxi(1, count)
	var prev: int = int(_last_variant_idx.get(prefix, -1))
	var idx: int = randi_range(1, n)
	if n > 1 and idx == prev:
		idx = (idx % n) + 1
	_last_variant_idx[prefix] = idx
	return "%s_%02d" % [prefix, idx]


func play_sfx_variant_2d(prefix: String, count: int, pitch_jitter: float = 0.08, vol_db: float = 0.0) -> void:
	if is_source_sfx(prefix):
		play_sfx_2d(resolve_slot(prefix), vol_db, 1.0)
		return
	var sname: String = _pick_variant_name(prefix, count)
	var p: float = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	var v: float = vol_db + randf_range(-1.2, 0.8)
	play_sfx_2d(sname, v, p)


func play_sfx_variant_3d(prefix: String, count: int, pos: Vector3, pitch_jitter: float = 0.08, vol_db: float = 0.0, check_occlusion: bool = true, max_distance: float = 28.0) -> void:
	if is_source_sfx(prefix):
		play_sfx_3d(resolve_slot(prefix), pos, max_distance, vol_db, 1.0, "SFXClean")
		return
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


func _pick_free_2d_player() -> AudioStreamPlayer:
	if _pool_2d.is_empty():
		return null
	for p: AudioStreamPlayer in _pool_2d:
		if not p.playing:
			return p
	var pl: AudioStreamPlayer = _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	return pl


func _pick_free_3d_player() -> AudioStreamPlayer3D:
	if _pool_3d.is_empty():
		return null
	for p: AudioStreamPlayer3D in _pool_3d:
		if not p.playing:
			return p
	var pl: AudioStreamPlayer3D = _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	return pl


func get_last_played_player(slot_id: String) -> Node:
	var canon: String = resolve_slot(slot_id)
	var n: Node = _last_slot_player.get(canon, null) as Node
	if n != null and is_instance_valid(n):
		return n
	return null


func get_active_2d_players() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	for p: AudioStreamPlayer in _pool_2d:
		if p.playing:
			out.append(p)
	for mp: AudioStreamPlayer in _managed_pool_2d:
		if mp.playing:
			out.append(mp)
	return out


func get_active_3d_players() -> Array[AudioStreamPlayer3D]:
	var out: Array[AudioStreamPlayer3D] = []
	for p: AudioStreamPlayer3D in _pool_3d:
		if p.playing:
			out.append(p)
	for mp: AudioStreamPlayer3D in _managed_pool_3d:
		if mp.playing:
			out.append(mp)
	return out


func play_sfx_2d(sound_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	var canon: String = resolve_slot(sound_name)
	var is_src: bool = is_source_sfx(canon)
	var st: AudioStream = (_source_streams_oneshot[canon] as AudioStream) if is_src and _source_streams_oneshot.has(canon) else (_streams.get(sound_name, _streams.get(canon)) as AudioStream)
	if st == null or _pool_2d.is_empty():
		return
	var player: AudioStreamPlayer = _pick_free_2d_player()
	if player == null:
		return
	player.stream = st
	player.bus = &"SFXClean" if is_src else &"Master"
	player.volume_db = volume_db
	player.pitch_scale = 1.0 if is_src else pitch_scale
	player.play()
	_last_slot_player[canon] = player


func play_sfx_3d(sound_name: String, pos: Vector3, max_distance: float = 25.0, volume_db: float = 0.0, pitch_scale: float = 1.0, bus_name: String = "WarehouseSFX") -> void:
	var canon: String = resolve_slot(sound_name)
	var is_src: bool = is_source_sfx(canon)
	var st: AudioStream = (_source_streams_oneshot[canon] as AudioStream) if is_src and _source_streams_oneshot.has(canon) else (_streams.get(sound_name, _streams.get(canon)) as AudioStream)
	if st == null or _pool_3d.is_empty():
		return
	var target_bus: String = "SFXClean" if is_src else bus_name
	var target_vol: float = volume_db
	var target_pitch: float = 1.0 if is_src else pitch_scale
	if not is_src and sound_name in OCCLUDED_SFX_NAMES and get_viewport() != null:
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
	var player: AudioStreamPlayer3D = _pick_free_3d_player()
	if player == null:
		return
	player.stream = st
	player.bus = target_bus
	player.global_position = pos
	player.max_distance = maxf(max_distance, 35.0) if is_src else max_distance
	player.unit_size = 8.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.volume_db = target_vol
	player.pitch_scale = target_pitch
	player.play()
	_last_slot_player[canon] = player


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
