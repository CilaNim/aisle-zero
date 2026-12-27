extends SceneTree

const TEST_PORT: int = 17778
const EXPECTED_WAV_COUNT: int = 45

var _failures: int = 0
var _mode: String = "solo"
var _step: int = 0
var _timer: float = 0.0
var _frames: int = 0
var _host_loaded: bool = false
var _client_joined: bool = false
var _client_loaded: bool = false
var _active_game: Node = null
var _voice_event_seen: bool = false


func _fail(msg: String) -> void:
	_failures += 1
	printerr("FAIL: " + msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)
	else:
		print("PASS: " + msg)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--test-host" in args:
		_mode = "host"
	elif "--test-client" in args:
		_mode = "client"
	else:
		_mode = "solo"
	print("=== VERIFY_V4_0_GLOBAL mode=%s ===" % _mode)
	call_deferred("_start_mode")


func _start_mode() -> void:
	if _mode == "solo":
		_run_solo_and_systems()
	elif _mode == "host":
		_start_host()
	elif _mode == "client":
		_start_client()


func _count_nodes_by_type(root: Node) -> Dictionary:
	var counts: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni_sh": 0, "spot_sh": 0}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			counts["mmi"] = int(counts["mmi"]) + 1
		elif n is MeshInstance3D:
			counts["mi"] = int(counts["mi"]) + 1
		elif n is OccluderInstance3D:
			counts["occ"] = int(counts["occ"]) + 1
		elif n is OmniLight3D and (n as OmniLight3D).shadow_enabled:
			counts["omni_sh"] = int(counts["omni_sh"]) + 1
		elif n is SpotLight3D and (n as SpotLight3D).shadow_enabled:
			counts["spot_sh"] = int(counts["spot_sh"]) + 1
		for c: Node in n.get_children():
			stack.append(c)
	return counts


func _run_solo_and_systems() -> void:
	var am: Node = root.get_node_or_null("AudioManager")
	var vm: Node = root.get_node_or_null("VoiceManager")
	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var nb: Node = root.get_node_or_null("NoiseBus")
	var tm: Node = root.get_node_or_null("TaskManager")

	_check(am != null, "AudioManager autoload present")
	_check(vm != null, "VoiceManager autoload present")
	_check(gm != null, "GameManager autoload present")
	_check(lm != null, "LocalizationManager autoload present")

	# 1. WAV count & AudioManager loaded count
	var da: DirAccess = DirAccess.open("res://assets/audio")
	var wav_cnt: int = 0
	if da != null:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while fn != "":
			if not da.current_is_dir() and fn.ends_with(".wav"):
				wav_cnt += 1
			fn = da.get_next()
		da.list_dir_end()
	_check(wav_cnt == EXPECTED_WAV_COUNT, "WAV files on disk == %d (got %d)" % [EXPECTED_WAV_COUNT, wav_cnt])
	_check(am != null and int(am.call("get_loaded_count")) == EXPECTED_WAV_COUNT, "AudioManager loaded == %d" % EXPECTED_WAV_COUNT)

	# 2. InputMap (19 custom actions) & audio/driver/enable_input
	var custom_actions: Array[String] = []
	for act: StringName in InputMap.get_actions():
		var s: String = str(act)
		if not s.begins_with("ui_"):
			custom_actions.append(s)
	_check(custom_actions.size() == 19, "Custom InputMap actions == 19 (got %d)" % custom_actions.size())
	_check(InputMap.has_action("voice_ptt"), "voice_ptt action exists")
	_check(bool(ProjectSettings.get_setting("audio/driver/enable_input", false)), "audio/driver/enable_input == true")

	# 3. Audio buses & headless VoiceManager safety
	var wh_idx: int = AudioServer.get_bus_index("WarehouseSFX")
	var occ_idx: int = AudioServer.get_bus_index("OccludedSFX")
	var rad_idx: int = AudioServer.get_bus_index("RadioVoice")
	var cap_idx: int = AudioServer.get_bus_index("VoiceCapture")
	_check(wh_idx >= 0 and AudioServer.get_bus_effect_count(wh_idx) >= 1, "WarehouseSFX bus with Reverb")
	_check(occ_idx >= 0 and AudioServer.get_bus_effect_count(occ_idx) >= 2, "OccludedSFX bus with LowPass+Reverb")
	_check(rad_idx >= 0 and AudioServer.get_bus_effect_count(rad_idx) >= 1, "RadioVoice bus with BandPass")
	_check(cap_idx >= 0 and AudioServer.is_bus_mute(cap_idx) and AudioServer.get_bus_effect_count(cap_idx) >= 1, "VoiceCapture bus muted with AudioEffectCapture")
	_check(vm != null and not bool(vm.get("mic_available")), "VoiceManager safely disables mic in headless")

	# 4. RU/EN Translation parity & 8-page Manual Book zero-abbreviation audit
	var ru_dict: Dictionary = TranslationsData.RU
	var en_dict: Dictionary = TranslationsData.EN
	var missing_in_en: Array[String] = []
	var missing_in_ru: Array[String] = []
	for k: Variant in ru_dict.keys():
		if not en_dict.has(k):
			missing_in_en.append(str(k))
	for k2: Variant in en_dict.keys():
		if not ru_dict.has(k2):
			missing_in_ru.append(str(k2))
	_check(missing_in_en.is_empty() and missing_in_ru.is_empty(), "RU/EN parity missing_en=%s missing_ru=%s" % [str(missing_in_en), str(missing_in_ru)])

	_check(ManualBookData.get_page_count() == 8, "ManualBookData has 8 pages")
	var ru_abbr: RegEx = RegEx.new()
	ru_abbr.compile("(?<![A-Za-zА-Яа-яЁё])(КД|ЛКМ|ПКМ|УФ|CR|dB|т\\.д\\.|т\\.п\\.|ПТТ|м/с|Ч\\. 1|Ч\\. 2|ИИ|ХП|сек\\.|мин\\.)(?![A-Za-zА-Яа-яЁё])")
	var en_abbr: RegEx = RegEx.new()
	en_abbr.compile("\\b(LMB|RMB|etc\\.|PTT|CD|dB|CR|UV|Pt\\.|AI|sec|min)\\b")
	var abbr_violations: int = 0
	for p: Dictionary in ManualBookData.get_pages():
		for field_k: String in ["tab_key", "title_key", "left_heading_key", "left_body_key", "right_heading_key", "right_body_key", "margin_note_author_key", "margin_note_key"]:
			var tk: String = str(p[field_k])
			var ru_txt: String = str(ru_dict.get(tk, ""))
			var en_txt: String = str(en_dict.get(tk, ""))
			var mr: RegExMatch = ru_abbr.search(ru_txt)
			if mr != null:
				abbr_violations += 1
				_fail("RU manual abbr violation in %s: '%s'" % [tk, mr.get_string()])
			var me: RegExMatch = en_abbr.search(en_txt)
			if me != null:
				abbr_violations += 1
				_fail("EN manual abbr violation in %s: '%s'" % [tk, me.get_string()])
	_check(abbr_violations == 0, "8-page Manual Book zero-abbreviation audit (RU & EN violations=%d)" % abbr_violations)

	# 5. Force MEDIUM graphics in-memory ONLY (never save_settings)
	gm.get("settings")["graphics_quality"] = 1
	gm.set("shift_level", 1)
	gm.call("set_active_mutators_list", [])
	tm.call("configure_for_shift", 1)

	# 6. Load game.tscn on Shift 01 -> budget, crawlways, NavMesh, 0 drones
	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	_active_game = game_sc.instantiate()
	root.add_child(_active_game)
	_step = 1
	_frames = 0
	set_process_check()


func set_process_check() -> void:
	# Driven from _process
	pass


func _process(delta: float) -> bool:
	_frames += 1
	_timer += delta
	if _mode == "solo":
		return _tick_solo(delta)
	elif _mode == "host":
		return _tick_host(delta)
	elif _mode == "client":
		return _tick_client(delta)
	return true


func _tick_solo(_delta: float) -> bool:
	var gm: Node = root.get_node("GameManager")
	var tm: Node = root.get_node("TaskManager")
	var nb: Node = root.get_node("NoiseBus")
	var vm: Node = root.get_node("VoiceManager")

	if _step == 1 and _frames >= 8:
		var wb: Node = _active_game.get_node("WarehouseBuilder")
		var counts: Dictionary = _count_nodes_by_type(wb)
		var total_counts: Dictionary = _count_nodes_by_type(_active_game)
		print("BUDGET_S01_WB: MI=%d MMI=%d OCC=%d" % [int(counts["mi"]), int(counts["mmi"]), int(counts["occ"])])
		print("BUDGET_S01_ALL: omni_sh=%d spot_sh=%d" % [int(total_counts["omni_sh"]), int(total_counts["spot_sh"])])
		_check(int(counts["mi"]) < 175, "WarehouseBuilder MI < 175 (got %d)" % int(counts["mi"]))
		_check(int(counts["mmi"]) >= 10, "WarehouseBuilder MMI >= 10 (got %d)" % int(counts["mmi"]))
		_check(int(counts["occ"]) >= 10, "WarehouseBuilder OCC >= 10 (got %d)" % int(counts["occ"]))
		_check(int(total_counts["omni_sh"]) == 0, "omni_sh == 0 (got %d)" % int(total_counts["omni_sh"]))
		_check(int(total_counts["spot_sh"]) <= 1, "spot_sh <= 1 on MEDIUM (got %d)" % int(total_counts["spot_sh"]))

		var drones_s01: Array[Node] = get_nodes_in_group("sentinel_drone")
		_check(drones_s01.size() == 0, "Shift 01 spawns 0 drones (got %d)" % drones_s01.size())

		var grates: int = 0
		for ch: Node in wb.get_children():
			if ch.name.begins_with("CrawlwayGrate_"):
				grates += 1
		_check(grates == 3, "3 CrawlwayGrate triggers present (got %d)" % grates)

		# Verify NavMesh blocks UNIT-00 path through Crawlway 1 (3.7, 0, 10.0)
		var nav_map: RID = root.get_world_3d().navigation_map
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(4.0, 0.0, 4.0), Vector3(4.0, 0.0, 15.0), true)
		var passed_crawl1: bool = false
		for pt: Vector3 in path:
			if absf(pt.z - 10.0) < 0.7 and pt.x >= 2.7 and pt.x <= 4.7:
				passed_crawl1 = true
		_check(not path.is_empty() and not passed_crawl1, "UNIT-00 NavMesh blocks Crawlway 1 (path_pts=%d, through=%s)" % [path.size(), str(passed_crawl1)])

		# Synthetic mic pulse emits player_voice noise
		nb.connect("noise_emitted", func(_p: Vector3, _r: float, _i: float, src: String) -> void:
			if src == "player_voice":
				_voice_event_seen = true
		)
		vm.call("inject_synthetic_mic_pulse", 0.55)
		_check(_voice_event_seen, "VoiceManager synthetic pulse emits player_voice noise")

		# Verify 8-page ManualBookUI
		var mbui: Node = _active_game.get_node("UILayer/ManualBookUI")
		mbui.call("open_manual", 0)
		_check(bool(mbui.call("is_open")), "ManualBookUI opens")
		mbui.call("set_page", 7, false)
		_check(int(mbui.call("get_current_page")) == 7, "ManualBookUI switches to page 8 (index 7)")
		mbui.call("close_manual")

		# Verify AchievementsUI & AchievementToast
		var toast: Node = _active_game.get_node_or_null("UILayer/AchievementToast")
		_check(toast != null, "AchievementToast exists in game.tscn")
		_check(MutatorAchievementData.get_all_achievements().size() == 12, "12 achievements defined")
		_check(MutatorAchievementData.get_all_mutators().size() == 6, "6 mutators defined")

		var aui_sc: PackedScene = load("res://scenes/ui/achievements_ui.tscn") as PackedScene
		var aui: Node = aui_sc.instantiate()
		root.add_child(aui)
		_check(aui.get_node("Margin/VBox/Scroll/Grid").get_child_count() == 12, "AchievementsUI renders 12 cards")
		aui.queue_free()

		# Verify MainMenu instantiates cleanly with v4.0 buttons
		var mm_sc: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
		var mm: Node = mm_sc.instantiate()
		root.add_child(mm)
		_check(mm.find_child("MutatorsButton", true, false) != null, "MainMenu has MutatorsButton")
		_check(mm.find_child("AchievementsButton", true, false) != null, "MainMenu has AchievementsButton")
		_check(mm.find_child("AchievementToast", true, false) != null, "MainMenu has AchievementToast")
		mm.queue_free()

		_active_game.queue_free()
		_active_game = null
		_step = 2
		_frames = 0
		return false

	# Shift 04 -> 1 drone, shadow_enabled==false, disable_drone(true) -> ach_sky_down
	if _step == 2 and _frames >= 3:
		gm.set("shift_level", 4)
		gm.call("set_active_mutators_list", [])
		tm.call("configure_for_shift", 4)
		_active_game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
		root.add_child(_active_game)
		_step = 3
		_frames = 0
		return false

	if _step == 3 and _frames >= 6:
		var drones_s04: Array[Node] = get_nodes_in_group("sentinel_drone")
		_check(drones_s04.size() == 1, "Shift 04 spawns 1 drone (got %d)" % drones_s04.size())
		if drones_s04.size() >= 1:
			var dr: Node = drones_s04[0]
			var sp: SpotLight3D = dr.find_child("ScannerSpot", true, false) as SpotLight3D
			_check(sp != null and not sp.shadow_enabled, "SENTINEL-02 ScannerSpot.shadow_enabled == false")
			dr.call("disable_drone", true)
			_check(int(dr.get("current_state")) == 3, "disable_drone sets DISABLED state")
			_check(bool(gm.call("is_achievement_unlocked", "ach_sky_down")), "disable_drone(true) unlocks ach_sky_down")
		_active_game.queue_free()
		_active_game = null
		_step = 4
		_frames = 0
		return false

	# Shift 01 + ALL 6 mutators -> 2 drones, 8 hazards, blackout, broken sensor, relentless, live mic, +180% bonus
	if _step == 4 and _frames >= 3:
		gm.set("shift_level", 1)
		gm.call("set_active_mutators_list", [
			"mut_total_blackout", "mut_double_drones", "mut_live_mic",
			"mut_broken_sensor", "mut_relentless", "mut_glass_floor",
		])
		_check(int(gm.call("get_mutator_bonus_pct")) == 180, "All 6 mutators bonus == 180%% (got %d)" % int(gm.call("get_mutator_bonus_pct")))
		_check(int(gm.call("get_effective_mic_mode")) == 2, "mut_live_mic forces ALWAYS_MONSTER mode (2)")
		var mods: Dictionary = gm.call("get_effective_modifiers") as Dictionary
		_check(float(mods["start_aggression"]) >= 55.0, "mut_relentless sets start_aggression >= 55")
		tm.call("configure_for_shift", 1)
		_active_game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
		root.add_child(_active_game)
		_step = 5
		_frames = 0
		return false

	if _step == 5 and _frames >= 6:
		var drones_mut: Array[Node] = get_nodes_in_group("sentinel_drone")
		_check(drones_mut.size() == 2, "mut_double_drones spawns 2 drones on Shift 01 (got %d)" % drones_mut.size())
		var wb2: Node = _active_game.get_node("WarehouseBuilder")
		var hz_cnt: int = 0
		for ch: Node in wb2.get_children():
			if ch.name.begins_with("FloorHazard_"):
				hz_cnt += 1
		_check(hz_cnt == 8, "mut_glass_floor spawns 8 hazards on Shift 01 (got %d)" % hz_cnt)
		var acs: Node = _active_game.find_child("AcousticSensor", true, false)
		_check(acs != null and str(acs.get("status_text")) == "GLITCH", "mut_broken_sensor locks sensor to GLITCH")

		# Restore clean mutators before exit
		gm.call("set_active_mutators_list", [])
		_active_game.queue_free()
		_active_game = null
		print("VERIFY_V4_0_SOLO PASS (failures=%d)" % _failures)
		quit(_failures)
		return true

	return false


func _start_host() -> void:
	var gm: Node = root.get_node("GameManager")
	var nm: Node = root.get_node("NetworkManager")
	gm.call("set_active_mutators_list", ["mut_double_drones", "mut_glass_floor"])
	var err: Error = nm.call("host_game", TEST_PORT, "HOST-V40")
	_check(err == OK, "Host bound port %d" % TEST_PORT)
	_timer = 0.0


func _tick_host(_delta: float) -> bool:
	var nm: Node = root.get_node("NetworkManager")
	var players_d: Dictionary = nm.get("players") as Dictionary
	if not _host_loaded and players_d.size() >= 2:
		_host_loaded = true
		print("HOST: client joined, starting Shift 01 with mut_double_drones + mut_glass_floor")
		nm.call("start_coop_shift", 1, 1)
		_timer = 0.0
	if _host_loaded and _timer > 2.8:
		var drones_h: int = get_nodes_in_group("sentinel_drone").size()
		_check(drones_h == 2, "Host sees 2 drones from mut_double_drones (got %d)" % drones_h)
		nm.call("disconnect_session")
		print("VERIFY_V4_0_HOST PASS (failures=%d)" % _failures)
		quit(_failures)
		return true
	if _timer > 14.0:
		_fail("Host timed out waiting for client")
		nm.call("disconnect_session")
		quit(1)
		return true
	return false


func _start_client() -> void:
	var nm: Node = root.get_node("NetworkManager")
	var err: Error = nm.call("join_game", "127.0.0.1", TEST_PORT, "CLIENT-V40")
	_check(err == OK, "Client initiated connection to 127.0.0.1:%d" % TEST_PORT)
	_timer = 0.0


func _tick_client(_delta: float) -> bool:
	var nm: Node = root.get_node("NetworkManager")
	var gm: Node = root.get_node("GameManager")
	if not _client_joined and nm.call("is_online") and (nm.get("players") as Dictionary).size() >= 2:
		_client_joined = true
		print("CLIENT: joined lobby, synced mutators=%s" % str(gm.get("active_mutators")))
	if _client_joined and not _client_loaded and bool(nm.call("is_in_game")):
		_client_loaded = true
		_timer = 0.0
	if _client_loaded and _timer > 2.2:
		var muts: Array = gm.get("active_mutators") as Array
		_check("mut_double_drones" in muts and "mut_glass_floor" in muts, "Client received synced mutators: %s" % str(muts))
		var drones_c: int = get_nodes_in_group("sentinel_drone").size()
		_check(drones_c == 2, "Client sees 2 drones (got %d)" % drones_c)
		# Verify ManualBookUI shows live online badge
		var mb: Node = current_scene.get_node_or_null("UILayer/ManualBookUI")
		if mb != null:
			mb.call("refresh_texts")
			var b_lbl: Label = mb.find_child("PauseBadgeLabel", true, false) as Label
			var lm_c: Node = root.get_node("LocalizationManager")
			_check(b_lbl != null and b_lbl.text == str(lm_c.call("t", "manual_live_coop_badge")), "ManualBookUI shows online live-world badge")
		# Trigger CCTV ping to unlock ach_coop_eyes
		var spec: Node = current_scene.get_node_or_null("SpectatorController")
		if spec != null:
			spec.call("trigger_ping")
			_check(bool(gm.call("is_achievement_unlocked", "ach_coop_eyes")), "Spectator ping unlocks ach_coop_eyes")
		nm.call("disconnect_session")
		print("VERIFY_V4_0_CLIENT PASS (failures=%d)" % _failures)
		quit(_failures)
		return true
	if _timer > 14.0:
		_fail("Client timed out")
		nm.call("disconnect_session")
		quit(1)
		return true
	return false
