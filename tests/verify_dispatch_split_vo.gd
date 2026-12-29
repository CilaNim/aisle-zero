extends SceneTree

const BASE_IDS: Array[String] = [
	"vo_task_done_01", "vo_task_done_02", "vo_task_done_03",
	"vo_task_done_04", "vo_task_done_05", "vo_task_done_06",
	"vo_airlock_open_01", "vo_airlock_open_02", "vo_airlock_open_03",
	"vo_taunt_01", "vo_taunt_02", "vo_taunt_03", "vo_taunt_04",
	"vo_taunt_05", "vo_taunt_06", "vo_taunt_07", "vo_taunt_08",
	"vo_shift_end_01", "vo_shift_end_02", "vo_shift_end_03",
	"vo_shift_end_04", "vo_shift_end_05", "vo_shift_end_06",
	"vo_shift_end_07", "vo_shift_end_08", "vo_shift_end_09",
	"vo_shift_end_10_escape", "vo_shift_end_10_true",
]

var _passed: int = 0
var _failed: int = 0
var _noise_events: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("PASS: " + msg)
	else:
		_failed += 1
		printerr("FAIL: " + msg)


func _all_controls_ignore_mouse(node: Node) -> bool:
	if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		printerr("Non-IGNORE mouse_filter on: ", node.get_path(), " = ", (node as Control).mouse_filter)
		return false
	for ch: Node in node.get_children():
		if not _all_controls_ignore_mouse(ch):
			return false
	return true


func _on_noise(_pos: Variant, _radius: Variant, _db: Variant, _src: Variant = "") -> void:
	_noise_events += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== VERIFY DISPATCH SPLIT VO (56 CLIPS + 1-LANG RAM CACHE + SYSTEM) ===")
	await process_frame
	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var am: Node = root.get_node_or_null("AudioManager")
	var nb: Node = root.get_node_or_null("NoiseBus")
	_check(gm != null and lm != null and am != null and nb != null, "Autoloads present (GM/LM/AM/NB)")

	# 1. All 56 pure 44100Hz PCM WAV dispatch files exist, >15KB, load as AudioStreamWAV (44100Hz, LOOP_DISABLED), duration 1.4..16.0s + 1-lang RAM cache
	am.call("clear_dispatch_vo_cache")
	lm.call("set_language", "ru")
	var bad_ru: int = 0
	var bad_dur: int = 0
	var min_dur: float = 999.0
	var max_dur: float = 0.0
	for bid: String in BASE_IDS:
		var rp: String = "res://assets/audio/dispatch/%s_ru.wav" % bid
		var fa: FileAccess = FileAccess.open(rp, FileAccess.READ)
		var sz: int = fa.get_length() if fa != null else 0
		if fa != null:
			fa.close()
		var st: AudioStream = am.call("get_dispatch_vo_stream", bid) as AudioStream
		if sz <= 15000 or not (st is AudioStreamWAV) or (st as AudioStreamWAV).mix_rate != 44100 or (st as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
			bad_ru += 1
			printerr("Bad RU clip: ", bid, " sz=", sz, " st=", st)
		else:
			var d: float = st.get_length()
			min_dur = minf(min_dur, d)
			max_dur = maxf(max_dur, d)
			if d < 1.4 or d > 16.0:
				bad_dur += 1
				printerr("Bad RU dur: ", bid, " dur=", d)
	_check(bad_ru == 0, "All 28 RU dispatch WAVs exist, >15KB, 44100Hz AudioStreamWAV, LOOP_DISABLED")
	var ru_cache_sz: int = int(am.call("get_dispatch_cache_size"))
	var ru_cache_lang: String = str(am.call("get_dispatch_cached_lang"))
	_check(ru_cache_sz == 28 and ru_cache_lang == "ru", "RAM cache holds strictly 28 RU streams (sz=%d, lang=%s)" % [ru_cache_sz, ru_cache_lang])

	# Switch RU -> EN -> cache MUST clear immediately!
	lm.call("set_language", "en")
	var after_switch_sz: int = int(am.call("get_dispatch_cache_size"))
	var after_switch_lang: String = str(am.call("get_dispatch_cached_lang"))
	_check(after_switch_sz == 0 and after_switch_lang == "en", "Switching RU->EN clears RAM cache immediately (sz=%d, lang=%s)" % [after_switch_sz, after_switch_lang])

	var bad_en: int = 0
	for bid: String in BASE_IDS:
		var ep: String = "res://assets/audio/dispatch/%s_en.wav" % bid
		var fa: FileAccess = FileAccess.open(ep, FileAccess.READ)
		var sz: int = fa.get_length() if fa != null else 0
		if fa != null:
			fa.close()
		var st: AudioStream = am.call("get_dispatch_vo_stream", bid) as AudioStream
		if sz <= 15000 or not (st is AudioStreamWAV) or (st as AudioStreamWAV).mix_rate != 44100 or (st as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
			bad_en += 1
			printerr("Bad EN clip: ", bid, " sz=", sz, " st=", st)
		else:
			var d: float = st.get_length()
			min_dur = minf(min_dur, d)
			max_dur = maxf(max_dur, d)
			if d < 1.4 or d > 16.0:
				bad_dur += 1
				printerr("Bad EN dur: ", bid, " dur=", d)
	_check(bad_en == 0, "All 28 EN dispatch WAVs exist, >15KB, 44100Hz AudioStreamWAV, LOOP_DISABLED")
	var en_cache_sz: int = int(am.call("get_dispatch_cache_size"))
	_check(en_cache_sz == 28 and str(am.call("get_dispatch_cached_lang")) == "en", "RAM cache holds strictly 28 EN streams after switch (sz=%d)" % en_cache_sz)
	_check(bad_dur == 0, "All 56 durations within 1.4..16.0s (min=%.2fs, max=%.2fs)" % [min_dur, max_dur])

	# 1b. Zero stale MP3s in dispatch/ & zero vo_intro_*.wav, plus clean 0-effect VoiceClean bus + 48kHz/45ms WASAPI
	var stale_files: int = 0
	var da_disp: DirAccess = DirAccess.open("res://assets/audio/dispatch")
	if da_disp != null:
		da_disp.list_dir_begin()
		var dfn: String = da_disp.get_next()
		while dfn != "":
			if not da_disp.current_is_dir() and dfn.ends_with(".mp3"):
				stale_files += 1
			dfn = da_disp.get_next()
		da_disp.list_dir_end()
	var da_aud: DirAccess = DirAccess.open("res://assets/audio")
	if da_aud != null:
		da_aud.list_dir_begin()
		var afn: String = da_aud.get_next()
		while afn != "":
			if not da_aud.current_is_dir() and afn.begins_with("vo_intro_") and afn.ends_with(".wav"):
				stale_files += 1
			afn = da_aud.get_next()
		da_aud.list_dir_end()
	_check(stale_files == 0, "Zero stale .mp3 in dispatch/ and zero vo_intro_*.wav")

	_check(bool(ProjectSettings.get_setting("audio/driver/enable_input")) and int(ProjectSettings.get_setting("audio/driver/mix_rate")) == 48000 and int(ProjectSettings.get_setting("audio/driver/output_latency")) >= 40, "WASAPI audio configured: enable_input=true, mix_rate=48000, output_latency>=40ms")

	var vc_idx: int = AudioServer.get_bus_index("VoiceClean")
	_check(vc_idx >= 0 and AudioServer.get_bus_effect_count(vc_idx) == 0 and AudioServer.get_bus_effect_count(0) == 0, "VoiceClean & Master buses have strictly 0 audio effects")

	var bad_intro: int = 0
	for iid: String in ["vo_intro_01_ru", "vo_intro_02_ru", "vo_intro_03_ru", "vo_intro_01_en", "vo_intro_02_en", "vo_intro_03_en"]:
		var ist: AudioStream = am.call("get_stream", iid) as AudioStream
		if not (ist is AudioStreamMP3) or (ist as AudioStreamMP3).loop or ist.get_length() <= 1.0:
			bad_intro += 1
	_check(bad_intro == 0, "All 6 intro streams load as AudioStreamMP3 with loop==false and len>1.0s")

	# 2. Check all 28 RU/EN subtitle keys + header + parity
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "RU/EN 100%% parity (missing=%s)" % str(missing))
	var bad_sub: int = 0
	for bid: String in BASE_IDS:
		var sk: String = "vo_sub_" + bid
		if not TranslationsData.RU.has(sk) or not TranslationsData.EN.has(sk):
			bad_sub += 1
			printerr("Missing subtitle key: ", sk)
	_check(bad_sub == 0 and TranslationsData.RU.has("dispatch_pa_header") and TranslationsData.EN.has("dispatch_pa_header"), "All 28 vo_sub_* keys + dispatch_pa_header present in RU & EN")

	# 3. Check export_presets.cfg excludes assets/audio/raw_dispatch/* in all 3 presets
	var ep_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var excl_hits: int = ep_txt.count("assets/audio/raw_dispatch/*")
	var raw_disp_excl_ok: bool = (excl_hits >= 3) and not ep_txt.contains("assets/audio/dispatch/*") and not ep_txt.contains("assets/audio/dispatch,")
	_check(raw_disp_excl_ok, "export_presets.cfg excludes assets/audio/raw_dispatch/* in all 3 presets (hits=%d)" % excl_hits)

	# 4. Instantiate Game scene and verify DispatchVoiceSystem + HUD/EndScreen subtitle panels
	var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	var dvs: Node = game.get_node_or_null("DispatchVoiceSystem")
	_check(dvs != null and dvs.is_in_group("dispatch_voice_system"), "DispatchVoiceSystem mounted in game.tscn")
	if dvs != null:
		var vp: AudioStreamPlayer = dvs.call("get_vo_player") as AudioStreamPlayer
		_check(vp != null and vp.bus == &"VoiceClean" and is_equal_approx(vp.pitch_scale, 1.0), "DispatchVoiceSystem player on VoiceClean bus with pitch_scale==1.0")
		var child_cnt_before: int = dvs.get_child_count()

		# Zero NoiseBus emission check
		if nb.has_signal("noise_emitted"):
			nb.connect("noise_emitted", _on_noise)
		_noise_events = 0

		# Priority preemption: LOW -> HIGH
		dvs.call("request_line", "vo_taunt_01", 1)
		_check(str(dvs.call("get_current_line_id")) == "vo_taunt_01", "PRIORITY_LOW taunt starts playback")
		dvs.call("request_line", "vo_shift_end_01", 3)
		_check(str(dvs.call("get_current_line_id")) == "vo_shift_end_01" and int(dvs.call("get_current_priority")) == 3, "PRIORITY_HIGH preempts PRIORITY_LOW immediately")
		_check(bool(dvs.call("is_ducking_active")), "Ambient-only ducking active during dispatch speech")
		_check(dvs.get_child_count() == child_cnt_before, "Dispatch VO playback allocates 0 new child nodes")
		_check(_noise_events == 0, "Dispatch VO emits 0 events to NoiseBus")

		# Focus loss pauses stream
		gm.emit_signal("app_focus_lost")
		_check(vp != null and vp.stream_paused, "app_focus_lost sets DispatchVOPlayer.stream_paused = true")

		# Anti-repeat check (20 picks)
		var prev_id: String = ""
		var repeats: int = 0
		for _i: int in range(20):
			var cur_id: String = str(dvs.call("pick_next_task_done_id"))
			if cur_id == prev_id:
				repeats += 1
			prev_id = cur_id
		_check(repeats == 0, "20 picks of pick_next_task_done_id() produce 0 consecutive repeats")

		# Shift end mapping (1..9, 10 escape, 10 true)
		var map_ok: bool = true
		for s: int in range(1, 10):
			if str(dvs.call("get_shift_end_line_id", s, 0)) != ("vo_shift_end_%02d" % s):
				map_ok = false
		if str(dvs.call("get_shift_end_line_id", 10, 5)) != "vo_shift_end_10_escape":
			map_ok = false
		if str(dvs.call("get_shift_end_line_id", 10, 8)) != "vo_shift_end_10_true":
			map_ok = false
		_check(map_ok, "Shift end mapping accurate (01..09, 10_escape, 10_true)")

	var hud_panel: Control = game.find_child("HUD", true, false).find_child("DispatchSubtitlePanel", true, false) as Control
	var end_panel: Control = game.find_child("EndScreen", true, false).find_child("DispatchSubtitlePanel", true, false) as Control
	_check(hud_panel != null and _all_controls_ignore_mouse(hud_panel), "HUD DispatchSubtitlePanel + children all MOUSE_FILTER_IGNORE")
	_check(end_panel != null and _all_controls_ignore_mouse(end_panel), "EndScreen DispatchSubtitlePanel + children all MOUSE_FILTER_IGNORE")

	root.remove_child(game)
	game.queue_free()
	await process_frame
	lm.call("set_language", "ru")

	print("=== VERIFY_DISPATCH_SPLIT_VO %s (passed=%d, failed=%d) ===" % ["PASS" if _failed == 0 else "FAIL", _passed, _failed])
	quit(0 if _failed == 0 else 1)
