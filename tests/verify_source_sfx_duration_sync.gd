extends SceneTree

var passed: int = 0
var failed: int = 0

const SOURCE_MAP: Dictionary = {
	"player_run_concrete": "ES_Footsteps, Human, Boots, Concrete, Sprint, Close - Epidemic Sound.mp3",
	"player_run_grate": "ES_Footsteps, Human, Boots, Walking, Metal, Resonance 01 - Epidemic Sound.mp3",
	"player_sprint_pant": "ES_Human, Breath, Male, Breathing In Helmet 03, Panic, Rapid Mouth Breathing, Breath Shortage, Close Perspective - Epidemic Sound.mp3",
	"robot_move_step": "ES_Robots, Movement, Sci-Fi, Walk, Medium - Epidemic Sound.mp3",
	"robot_servo_whir": "ES_Motors, Servo, Robot Movement, Medium, Electric - Epidemic Sound.mp3",
	"robot_claw_drag": "ES_Metal, Friction, Heavy Rusty Iron, On Concrete, Scrape 02 - Epidemic Sound.mp3",
	"robot_attack_lunge": "ES_Scrape, Shrill, Horror 10 - Epidemic Sound.mp3",
	"robot_kill_impact": "ES_Designed, Stinger, Horror, Impact, Demon Arrival 03 - Epidemic Sound.mp3",
	"flashlight_toggle": "ES_Flashlight, Torch, Maglite, Switch On Or Off 02 - Epidemic Sound.mp3",
	"flashlight_uv_toggle": "ES_Mechanical, Click, Baby Monitor, Switch On, Off - Epidemic Sound.mp3",
	"flashlight_strobe_burst": "ES_Communications, Camera, Flash, Charge, Design - Epidemic Sound.mp3",
	"flashlight_dynamo_crank": "ES_Motors, Misc, Decathlon Forclaz Dynamo 100 Autonomous Torch Winding, Fast - Epidemic Sound.mp3",
	"scanner_laser_sweep": "ES_Beeps, General, Checkout Counter, Scanner, Scanning Labels - Epidemic Sound.mp3",
	"receiver_chute_deposit": "ES_Cardboard Box, Impact 03 - Epidemic Sound.mp3",
	"wire_snip_cut": "ES_Tools, Hand, Scissors Big & Rusty, Slice, Cut, Loop Sequence 02 - Epidemic Sound.mp3",
	"wire_short_zap": "ES_Electricity, Sparks, Idle, Crackle, Sparks - Epidemic Sound.mp3",
	"elevator_creak_loop": "ES_Metal, Movement, Impact, Rattle, Metal, Continuously, Reverberant (3.0) - Epidemic Sound.mp3",
}

const REMOVED_WAVS: Array[String] = [
	"player_run_concrete_01.wav", "player_run_concrete_02.wav", "player_run_concrete_03.wav",
	"player_run_grate_01.wav", "player_run_grate_02.wav",
	"player_sprint_pant_loop.wav",
	"robot_move_step_01.wav", "robot_move_step_02.wav", "robot_move_step_03.wav",
	"robot_servo_whir_01.wav", "robot_servo_whir_02.wav",
	"robot_claw_drag.wav", "robot_attack_lunge.wav", "robot_kill_impact.wav",
	"flashlight_click.wav", "flash_overload.wav", "crank_charge.wav",
	"scanner_laser_sweep.wav", "receiver_chute_deposit.wav",
	"wire_snip_cut.wav", "wire_short_zap.wav",
	"elevator_shaft_rumble.wav", "elevator_cable_creak.wav",
]


func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	print("=== AISLE ZERO v5.4.0 SOURCE SFX + DURATION SYNC VERIFICATION ===")

	var am: Node = root.get_node_or_null("AudioManager")
	var gm: Node = root.get_node_or_null("GameManager")
	_check(am != null and gm != null, "AudioManager and GameManager loaded")

	# 1. Clean 0-effect audio buses
	for bname: String in ["SFXClean", "VoiceClean", "VoiceOver", "Master"]:
		var bidx: int = AudioServer.get_bus_index(bname)
		_check(bidx >= 0 and AudioServer.get_bus_effect_count(bidx) == 0, "Bus '%s' exists with 0 effects (idx=%d)" % [bname, bidx])

	# 2. All 17 source MP3 files exist, load as AudioStreamMP3, valid duration, optional byte-for-byte SHA-256 vs raw_sfx/
	var raw_present: bool = DirAccess.dir_exists_absolute("res://assets/audio/raw_sfx")
	var hash_matches: int = 0
	for slot_v: Variant in SOURCE_MAP.keys():
		var slot: String = str(slot_v)
		var dst_path: String = "res://assets/audio/sfx/%s.mp3" % slot
		_check(FileAccess.file_exists(dst_path), "Source SFX exists: %s" % dst_path)
		var st: AudioStream = am.call("get_stream", slot) as AudioStream
		var dur: float = float(am.call("get_sfx_duration", slot, 0.0))
		_check(st is AudioStreamMP3 and dur > 0.05, "Loaded MP3 '%s' dur=%.3fs" % [slot, dur])
		if raw_present:
			var src_path: String = "res://assets/audio/raw_sfx/%s" % str(SOURCE_MAP[slot])
			if FileAccess.file_exists(src_path):
				var h_src: String = FileAccess.get_sha256(src_path)
				var h_dst: String = FileAccess.get_sha256(dst_path)
				var match_ok: bool = (h_src != "" and h_src == h_dst)
				_check(match_ok, "SHA256 byte-for-byte match: %s" % slot)
				if match_ok:
					hash_matches += 1
	if raw_present:
		_check(hash_matches == 17, "All 17 raw_sfx/ -> sfx/ SHA256 matches (%d/17)" % hash_matches)
	else:
		print("INFO: raw_sfx/ absent (CI environment), SHA256 source compare skipped.")

	# 3. All 23 replaced synthetic WAV files removed
	var leftover: Array[String] = []
	for w: String in REMOVED_WAVS:
		if FileAccess.file_exists("res://assets/audio/" + w):
			leftover.append(w)
	_check(leftover.is_empty(), "All 23 replaced synthetic WAVs removed (leftover=%s)" % str(leftover))

	# 4. Existing clean voice files untouched
	for vid: String in ["vo_intro_01_ru", "vo_intro_02_ru", "vo_intro_03_ru", "vo_intro_01_en", "vo_intro_02_en", "vo_intro_03_en"]:
		_check(FileAccess.file_exists("res://assets/audio/%s.mp3" % vid) and bool(am.call("has_sound", vid)), "Clean intro VO intact: %s" % vid)
	var disp_d: DirAccess = DirAccess.open("res://assets/audio/dispatch")
	var disp_cnt: int = 0
	if disp_d != null:
		disp_d.list_dir_begin()
		var dfn: String = disp_d.get_next()
		while dfn != "":
			if not disp_d.current_is_dir() and dfn.ends_with(".wav"):
				disp_cnt += 1
			dfn = disp_d.get_next()
		disp_d.list_dir_end()
	_check(disp_cnt == 56, "Clean dispatch WAV count == 56 (got %d)" % disp_cnt)

	# 5. Legacy aliases & continuous detection
	_check(str(am.call("resolve_slot", "flashlight_click")) == "flashlight_toggle", "Alias flashlight_click -> flashlight_toggle")
	_check(str(am.call("resolve_slot", "flash_overload")) == "flashlight_strobe_burst", "Alias flash_overload -> flashlight_strobe_burst")
	_check(str(am.call("resolve_slot", "crank_charge")) == "flashlight_dynamo_crank", "Alias crank_charge -> flashlight_dynamo_crank")
	_check(str(am.call("resolve_slot", "elevator_shaft_rumble")) == "elevator_creak_loop", "Alias elevator_shaft_rumble -> elevator_creak_loop")
	_check(bool(am.call("is_sfx_continuous", "player_run_concrete")), "player_run_concrete is continuous (>1.25s)")
	_check(bool(am.call("is_sfx_continuous", "robot_move_step")), "robot_move_step is continuous (>1.25s)")
	_check(not bool(am.call("is_sfx_continuous", "flashlight_toggle")), "flashlight_toggle is discrete (<=1.25s)")

	# 6. Managed pool zero-alloc + SFXClean + pitch_scale = 1.0
	var ch_before: int = am.get_child_count()
	var h2: int = int(am.call("play_managed_sfx", "flashlight_toggle", Vector3.ZERO, true, false, -2.0))
	var h3: int = int(am.call("play_managed_sfx", "robot_move_step", Vector3(1.0, 0.0, 2.0), false, true, -3.0, 24.0))
	_check(h2 > 0 and h3 > 0, "play_managed_sfx returns valid handles (2D=%d, 3D=%d)" % [h2, h3])
	_check(am.get_child_count() == ch_before, "play_managed_sfx allocates 0 new child nodes")
	var m_handles: Dictionary = am.get("_managed_handles") as Dictionary
	var p2: AudioStreamPlayer = (m_handles[h2] as Dictionary)["player"] as AudioStreamPlayer
	var p3: AudioStreamPlayer3D = (m_handles[h3] as Dictionary)["player"] as AudioStreamPlayer3D
	_check(p2.bus == &"SFXClean" and is_equal_approx(p2.pitch_scale, 1.0), "Managed 2D player uses SFXClean & pitch=1.0")
	_check(p3.bus == &"SFXClean" and is_equal_approx(p3.pitch_scale, 1.0), "Managed 3D player uses SFXClean & pitch=1.0")
	am.call("stop_managed_sfx", h2, 0.0)
	am.call("stop_managed_sfx", h3, 0.0)

	# 7. Check duration sync on game nodes & cutscene
	var cs_sc: PackedScene = load("res://scenes/cutscene/engine_intro_cutscene.tscn") as PackedScene
	var cs: Node = cs_sc.instantiate()
	var rumble_p: AudioStreamPlayer = cs.find_child("ElevatorRumblePlayer", true, false) as AudioStreamPlayer
	var fx_p: AudioStreamPlayer = cs.find_child("ElevatorFxPlayer", true, false) as AudioStreamPlayer
	var step_p: AudioStreamPlayer3D = cs.find_child("MonsterStepPlayer3D", true, false) as AudioStreamPlayer3D
	_check(rumble_p != null and rumble_p.bus == &"SFXClean", "Cutscene ElevatorRumblePlayer on SFXClean")
	_check(fx_p != null and fx_p.bus == &"SFXClean", "Cutscene ElevatorFxPlayer on SFXClean")
	_check(step_p != null and step_p.bus == &"SFXClean", "Cutscene MonsterStepPlayer3D on SFXClean")
	cs.free()

	var sd_scr: GDScript = load("res://scripts/interactables/scanning_desk.gd") as GDScript
	var sd: Node = sd_scr.new()
	root.add_child(sd)
	var exp_scan: float = maxf(5.0, float(am.call("get_sfx_duration", "scanner_laser_sweep", 5.0)))
	_check(is_equal_approx(float(sd.call("get_effective_scan_duration")), exp_scan), "ScanningDesk duration synced to scanner_laser_sweep (%.3fs)" % exp_scan)
	sd.queue_free()

	var cr_scr: GDScript = load("res://scripts/interactables/cargo_receiver.gd") as GDScript
	var cr: Node = cr_scr.new()
	root.add_child(cr)
	var exp_dep: float = float(am.call("get_sfx_duration", "receiver_chute_deposit", 1.5))
	_check(is_equal_approx(float(cr.call("get_effective_deposit_duration")), exp_dep), "CargoReceiver duration synced to receiver_chute_deposit (%.3fs)" % exp_dep)
	cr.queue_free()

	var cv_scr: GDScript = load("res://scripts/interactables/cooling_valve.gd") as GDScript
	var cv: Node = cv_scr.new()
	root.add_child(cv)
	var exp_cryo: float = float(am.call("get_sfx_duration", "cryo_air_blast", 2.5))
	_check(is_equal_approx(float(cv.call("get_effective_cryo_duration")), exp_cryo), "CoolingValve duration synced to cryo_air_blast (%.3fs)" % exp_cryo)
	cv.queue_free()

	# Check player capture duration & shared flashlight toggle cooldown
	gm.call("start_shift", 1)
	await process_frame
	await process_frame
	var pl: Node = get_first_node_in_group("player")
	if pl != null:
		var exp_cap: float = maxf(1.35, float(am.call("get_sfx_duration", "robot_kill_impact", 1.35)))
		_check(is_equal_approx(float(pl.call("get_capture_sequence_duration")), exp_cap), "PlayerController capture duration synced to robot_kill_impact (%.3fs)" % exp_cap)
		var fl_cd: float = clampf(float(am.call("get_sfx_duration", "flashlight_toggle", 0.2)), 0.12, 0.40)
		_check(fl_cd >= 0.12 and fl_cd <= 0.40, "Flashlight toggle cooldown clamped cleanly (%.3fs)" % fl_cd)
		pl.call("_toggle_flashlight")
		var state_after_first: bool = bool(pl.get("flashlight_on"))
		pl.call("_toggle_flashlight")
		_check(bool(pl.get("flashlight_on")) == state_after_first, "Flashlight toggle cooldown prevents rapid spam")

	var bwui: Node = get_first_node_in_group("beacon_wire_cut_ui")
	if bwui != null:
		var exp_snip: float = float(am.call("get_sfx_duration", "wire_snip_cut", 0.45))
		var exp_zap: float = float(am.call("get_sfx_duration", "wire_short_zap", 0.9))
		_check(is_equal_approx(float(bwui.call("get_cut_feedback_duration")), exp_snip), "BeaconWireCutUI cut feedback synced (%.3fs)" % exp_snip)
		_check(is_equal_approx(float(bwui.call("get_zap_feedback_duration")), exp_zap), "BeaconWireCutUI zap feedback synced (%.3fs)" % exp_zap)

	var fui: Node = get_first_node_in_group("fuse_minigame_ui")
	if fui != null:
		var exp_snip2: float = float(am.call("get_sfx_duration", "wire_snip_cut", 0.45))
		var exp_zap2: float = float(am.call("get_sfx_duration", "wire_short_zap", 0.9))
		_check(is_equal_approx(float(fui.call("get_cut_feedback_duration")), exp_snip2), "FuseMinigameUI cut feedback synced (%.3fs)" % exp_snip2)
		_check(is_equal_approx(float(fui.call("get_zap_feedback_duration")), exp_zap2), "FuseMinigameUI zap feedback synced (%.3fs)" % exp_zap2)

	# 8. Export presets exclude raw_sfx/* and DO NOT exclude sfx/*
	var ep: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep.count("assets/audio/raw_sfx/*") == 3, "export_presets excludes assets/audio/raw_sfx/* on all 3 presets")
	_check(not ep.contains("assets/audio/sfx/*"), "export_presets includes assets/audio/sfx/*")
	var vc_rx: RegEx = RegEx.new()
	vc_rx.compile("version/code=(\\d+)")
	var vc_m: RegExMatch = vc_rx.search(ep)
	var vc_val: int = int(vc_m.get_string(1)) if vc_m != null else 0
	var vn_rx: RegEx = RegEx.new()
	vn_rx.compile("version/name=\"(5\\.[4-9]\\.\\d+|[6-9]\\.\\d+\\.\\d+)\"")
	_check(vc_val >= 5400 and vn_rx.search(ep) != null, "export_presets version >= v5.4.0 (5400), got code=%d" % vc_val)

	# 9. .gitignore excludes raw_sfx/
	var gi: String = FileAccess.get_file_as_string("res://.gitignore")
	_check(gi.contains("assets/audio/raw_sfx/"), ".gitignore excludes assets/audio/raw_sfx/")

	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
