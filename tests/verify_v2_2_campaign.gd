extends SceneTree

var _frame: int = 0
var _phase: String = "checks"
var _failures: int = 0
var _game_node: Node = null
var _wait: int = 0
var _test_shifts: Array[int] = [1, 10]
var _shift_idx: int = 0

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		print("OK   | ", label, (" :: " + detail if detail != "" else ""))
	else:
		_failures += 1
		printerr("FAIL | ", label, (" :: " + detail if detail != "" else ""))

func _count_budget(node: Node) -> Dictionary:
	var out: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni": 0, "omni_sh": 0, "spot": 0, "spot_sh": 0, "lore": 0}
	if node is MeshInstance3D:
		out["mi"] = int(out["mi"]) + 1
	elif node is MultiMeshInstance3D:
		out["mmi"] = int(out["mmi"]) + 1
	elif node is OccluderInstance3D:
		out["occ"] = int(out["occ"]) + 1
	elif node is OmniLight3D:
		out["omni"] = int(out["omni"]) + 1
		if (node as OmniLight3D).shadow_enabled:
			out["omni_sh"] = int(out["omni_sh"]) + 1
	elif node is SpotLight3D:
		out["spot"] = int(out["spot"]) + 1
		if (node as SpotLight3D).shadow_enabled:
			out["spot_sh"] = int(out["spot_sh"]) + 1
	if node.name.begins_with("LoreTerminal_"):
		out["lore"] = int(out["lore"]) + 1
	for ch: Node in node.get_children():
		var sub: Dictionary = _count_budget(ch)
		for k: Variant in out.keys():
			out[k] = int(out[k]) + int(sub[k])
	return out

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var am: Node = root.get_node_or_null("AudioManager")
	var nb: Node = root.get_node_or_null("NoiseBus")

	if _phase == "checks":
		# 1. Engine & performance settings (Godot 4.8+)
		var ver: Dictionary = Engine.get_version_info()
		var ver_ok: bool = int(ver["major"]) > 4 or (int(ver["major"]) == 4 and int(ver["minor"]) >= 8)
		_check(ver_ok, "Godot version >= 4.8", str(ver["string"]))
		_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "mobile", "Renderer == mobile")
		_check(bool(ProjectSettings.get_setting("rendering/rendering_device/pipeline_cache/enable", false)), "pipeline_cache/enable == true")
		_check(int(ProjectSettings.get_setting("rendering/rendering_device/vsync/swapchain_image_count", 0)) == 2, "swapchain_image_count == 2")
		_check(bool(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling", false)), "use_occlusion_culling == true")
		_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), "physics_interpolation == true")
		var phys: String = str(ProjectSettings.get_setting("physics/3d/physics_engine", ""))
		_check(phys.to_lower().find("jolt") >= 0, "3D physics == Jolt Physics", phys)

		# 2. Audio: >= 24 .wav files (> 1000 bytes), incl. brownout_powerdown & override_siren
		var streams: Dictionary = am.get("_streams") as Dictionary
		_check(streams.size() >= 24, "AudioManager streams >= 24", "count=%d" % streams.size())
		var dir: DirAccess = DirAccess.open("res://assets/audio")
		var wav_count: int = 0
		var small_wavs: Array[String] = []
		if dir != null:
			dir.list_dir_begin()
			var fn: String = dir.get_next()
			while fn != "":
				if not dir.current_is_dir() and fn.ends_with(".wav"):
					wav_count += 1
					var f: FileAccess = FileAccess.open("res://assets/audio/" + fn, FileAccess.READ)
					var sz: int = int(f.get_length()) if f != null else 0
					if f != null:
						f.close()
					if sz <= 1000:
						small_wavs.append("%s(%d)" % [fn, sz])
				fn = dir.get_next()
			dir.list_dir_end()
		_check(wav_count >= 24 and small_wavs.is_empty(), "WAV files >= 24 and all > 1000 bytes", "wavs=%d small=%s" % [wav_count, str(small_wavs)])
		_check(streams.has("brownout_powerdown") and streams.has("override_siren"), "brownout_powerdown & override_siren loaded")

		# 3. 100% RU/EN parity & all 11 shifts (1..10 + 11) in both locales
		var tr_cls: Script = load("res://scripts/localization/translations_data.gd")
		var ru_dict: Dictionary = tr_cls.get("RU") as Dictionary
		var en_dict: Dictionary = tr_cls.get("EN") as Dictionary
		var missing: Array = loc.call("get_missing_keys")
		_check(missing.is_empty(), "RU/EN parity (0 missing)", "RU=%d EN=%d missing=%s" % [ru_dict.size(), en_dict.size(), str(missing)])

		var lore_cls: Script = load("res://scripts/lore/lore_database.gd")
		var scd_cls: Script = load("res://scripts/lore/shift_campaign_data.gd")
		for locale: String in ["ru", "en"]:
			loc.call("set_language", locale)
			var name_set: Dictionary = {}
			var brief_set: Dictionary = {}
			var rep_set: Dictionary = {}
			for s: int in range(1, 12):
				var cfg: Dictionary = scd_cls.call("get_shift_config", s)
				var sname: String = str(loc.call("t", str(cfg["name_key"])))
				_check(sname.length() > 3 and sname != str(cfg["name_key"]), "%s S%02d shift name" % [locale.to_upper(), s])
				name_set[sname] = true

				var br: Dictionary = lore_cls.call("get_shift_briefing", s)
				var bsig: String = str(br.get("headline", "")) + "|" + str(br.get("text", ""))
				_check(str(br.get("headline", "")).length() > 3 and str(br.get("text", "")).length() > 10, "%s S%02d briefing" % [locale.to_upper(), s])
				brief_set[bsig] = true

				if s <= 10:
					var rp: Dictionary = lore_cls.call("get_ending_report", true, s, 8 if s == 10 else 0, "captured")
					var rtitle: String = str(rp.get("title", ""))
					_check(rtitle.length() > 3 and str(rp.get("body", "")).length() > 10, "%s S%02d victory report" % [locale.to_upper(), s])
					rep_set[rtitle] = true
			_check(name_set.size() == 11, "%s 11 unique shift names (1..10+Endless)" % locale.to_upper(), "unique=%d" % name_set.size())
			_check(brief_set.size() == 11, "%s 11 unique briefings (1..10+Endless)" % locale.to_upper(), "unique=%d" % brief_set.size())
			_check(rep_set.size() == 10, "%s 10 unique victory reports (1..10)" % locale.to_upper(), "unique=%d" % rep_set.size())
		loc.call("set_language", "ru")

		# 4. LoreDatabase: 10 unique entries log_01..log_10 + 2 endings + S09 timeout
		var entries: Array = lore_cls.call("get_all_entries")
		var lid_set: Dictionary = {}
		for e_v: Variant in entries:
			var e: Dictionary = e_v as Dictionary
			lid_set[str(e["id"])] = true
		_check(entries.size() == 10 and lid_set.size() == 10, "LoreDatabase 10 unique entries", "count=%d" % entries.size())
		for i: int in range(1, 11):
			_check(lid_set.has("log_%02d" % i), "Lore entry present: log_%02d" % i)
		var r10_norm: Dictionary = lore_cls.call("get_ending_report", true, 10, 5, "captured")
		var r10_true: Dictionary = lore_cls.call("get_ending_report", true, 10, 8, "captured")
		var r09_tout: Dictionary = lore_cls.call("get_ending_report", false, 9, 3, "purge_timeout")
		_check(not bool(r10_norm.get("is_true_ending", true)), "S10 lore=5 -> normal ending (is_true_ending=false)")
		_check(bool(r10_true.get("is_true_ending", false)), "S10 lore=8 -> true ending (is_true_ending=true)")
		_check(str(r09_tout.get("ending_kind", "")) == "timeout", "S09 purge_timeout -> timeout report")

		# 5. Balance curve across Shifts 1..10 x 4 difficulty presets + unique shift flags
		var max_chase: float = 0.0
		var min_bat: float = 999.0
		var min_grace: float = 999.0
		for d: int in range(4):
			gm.set("current_difficulty", d)
			for s: int in range(1, 11):
				gm.set("shift_level", s)
				var mods: Dictionary = gm.call("get_effective_modifiers")
				max_chase = maxf(max_chase, float(mods["chase_speed"]))
				min_bat = minf(min_bat, float(mods["max_battery"]))
				min_grace = minf(min_grace, float(mods["grace_period"]))
				if s == 4 or s == 9:
					_check(bool(mods["brownout"]), "D%d S%02d brownout==true" % [d, s])
				if s == 6:
					_check(bool(mods["sensor_glitch"]), "D%d S06 sensor_glitch==true" % d)
				if s == 8 or s == 10:
					_check(bool(mods["emergency_red"]), "D%d S%02d emergency_red==true" % [d, s])
				if s == 9:
					_check(float(mods["time_limit"]) > 0.0, "D%d S09 time_limit > 0" % d, "%.1f" % float(mods["time_limit"]))
				if s == 10:
					_check(absf(float(mods["airlock_hold"]) - 5.0) < 0.001, "D%d S10 airlock_hold==5.0" % d)
		gm.set("current_difficulty", 1)
		_check(max_chase <= 6.201, "Balance chase_speed <= 6.20", "max=%.3f" % max_chase)
		_check(min_bat >= 49.999, "Balance max_battery >= 50.0", "min=%.1f" % min_bat)
		_check(min_grace >= 3.999, "Balance grace_period >= 4.0", "min=%.2f" % min_grace)

		_phase = "spawn_game"
		return false

	if _phase == "spawn_game":
		if _shift_idx >= _test_shifts.size():
			if _failures == 0:
				print("VERIFY_V2_2_CAMPAIGN PASS (failures=0)")
				quit(0)
			else:
				printerr("VERIFY_V2_2_CAMPAIGN FAIL (failures=%d)" % _failures)
				quit(1)
			return true
		var s: int = _test_shifts[_shift_idx]
		gm.set("shift_level", s)
		gm.set("max_unlocked_shift", s)
		gm.set("current_difficulty", 1) # STANDARD
		var sdict: Dictionary = gm.get("settings") as Dictionary
		sdict["graphics_quality"] = 1 # MEDIUM in-memory (leave user://settings.cfg untouched)
		tm.call("configure_for_shift", s)
		var g_scene: PackedScene = load("res://scenes/game.tscn")
		_game_node = g_scene.instantiate()
		root.add_child(_game_node)
		_wait = 0
		_phase = "check_game"
		return false

	if _phase == "check_game":
		_wait += 1
		if _wait < 6:
			return false
		var s: int = _test_shifts[_shift_idx]
		var we: WorldEnvironment = _game_node.get_node_or_null("WorldEnvironment") as WorldEnvironment
		_check(we != null and we.environment != null and we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "S%02d AgX tonemapper active" % s)
		var sec: Node = _game_node.get_node_or_null("ShiftEventController")
		_check(sec != null, "S%02d ShiftEventController present" % s)

		var wb: Node3D = _game_node.get_node_or_null("WarehouseBuilder") as Node3D
		var wb_b: Dictionary = _count_budget(wb)
		var full_b: Dictionary = _count_budget(_game_node)
		_check(int(wb_b["mi"]) < 135, "S%02d WarehouseBuilder static MI < 135" % s, "mi=%d" % int(wb_b["mi"]))
		_check(int(wb_b["mmi"]) >= 6, "S%02d MMI >= 6" % s, "mmi=%d" % int(wb_b["mmi"]))
		_check(int(wb_b["occ"]) >= 10, "S%02d Occluders >= 10" % s, "occ=%d" % int(wb_b["occ"]))
		_check(int(full_b["omni_sh"]) == 0, "S%02d 0 shadow OmniLight3D" % s, "omni_sh=%d" % int(full_b["omni_sh"]))
		_check(int(full_b["spot_sh"]) <= 1, "S%02d <= 1 shadow SpotLight3D (MEDIUM)" % s, "spot_sh=%d" % int(full_b["spot_sh"]))

		if s == 10:
			_check(int(wb_b["lore"]) == 10, "S10 has 10 LoreTerminal nodes", "lore=%d" % int(wb_b["lore"]))

		# Valid NavMesh path from spawn (5,0,5) to Crate_A14
		var nav_map: RID = wb.get_world_3d().navigation_map
		var a14: Node3D = wb.get_node_or_null("Crate_A14") as Node3D
		_check(a14 != null, "S%02d Crate_A14 present" % s)
		if a14 != null and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(5.0, 0.0, 5.0), Vector3(a14.global_position.x, 0.0, a14.global_position.z), true)
			_check(path.size() >= 2, "S%02d NavMesh path spawn -> Crate_A14" % s, "pts=%d" % path.size())

		if s == 10:
			var airlock: Node3D = wb.get_node_or_null("ExitAirlock") as Node3D
			_check(airlock != null, "S10 ExitAirlock present")
			if airlock != null:
				var siren_emitted: Array[bool] = [false]
				var on_n := func(_p: Vector3, rad: float, inten: float, src: String) -> void:
					if src == "airlock_siren" and absf(rad - 26.0) < 0.1 and absf(inten - 95.0) < 0.1:
						siren_emitted[0] = true
				nb.connect("noise_emitted", on_n)
				for tid_v: Variant in tm.call("get_active_task_ids"):
					tm.call("complete_task", str(tid_v))
				var p1: float = float(airlock.call("interact_hold", null, 1.0))
				nb.disconnect("noise_emitted", on_n)
				_check(p1 > 0.15 and p1 < 0.25, "S10 ExitAirlock.interact_hold @1s == ~0.200", "%.3f" % p1)
				_check(siren_emitted[0], "S10 ExitAirlock emits airlock_siren (26m/95dB)")

		_game_node.queue_free()
		_game_node = null
		_shift_idx += 1
		_phase = "spawn_game"
		return false

	return false
