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

func _cat_of(tid: String) -> String:
	return tid.split("_")[0]

func _count_scene_budget(node: Node) -> Dictionary:
	var out: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni": 0, "omni_sh": 0, "spot": 0, "spot_sh": 0}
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
	for ch: Node in node.get_children():
		var sub: Dictionary = _count_scene_budget(ch)
		for k: Variant in out.keys():
			out[k] = int(out[k]) + int(sub[k])
	return out

const TASK_NODES: Dictionary = {
	"box_a14": "Crate_A14",
	"box_b07": "Crate_B07",
	"box_c03": "Crate_C03",
	"box_d11": "Crate_D11",
	"fuse_1": "FuseBox_1",
	"fuse_2": "FuseBox_2",
	"fuse_3": "FuseBox_3",
	"vent_1": "CoolingValve_1",
	"vent_2": "CoolingValve_2",
	"vent_3": "CoolingValve_3",
	"upload_sec": "UploadTerminal_Sec",
	"upload_pack": "UploadTerminal_Pack",
	"upload_cold": "UploadTerminal_Cold",
	"gen_breaker": "BackupGen_Breaker",
	"gen_packing": "BackupGen_Packing",
	"beacon_a": "BeaconSocket_A",
	"beacon_b": "BeaconSocket_B",
	"beacon_c": "BeaconSocket_C",
	"clamp_1": "CryoClamp_1",
	"clamp_2": "CryoClamp_2",
}

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var nb: Node = root.get_node_or_null("NoiseBus")
	var am: Node = root.get_node_or_null("AudioManager")

	if _phase == "checks":
		# 1. Engine & project settings
		var ver: Dictionary = Engine.get_version_info()
		_check(int(ver["major"]) == 4 and int(ver["minor"]) == 8, "Engine Godot 4.8.x", str(ver["string"]))
		var renderer: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
		_check(renderer == "mobile", "Renderer is mobile Vulkan", renderer)
		var phys_3d: String = str(ProjectSettings.get_setting("physics/3d/physics_engine", ""))
		_check(phys_3d.to_lower().find("jolt") >= 0, "3D physics engine is Jolt", phys_3d)
		var interp: bool = bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false))
		_check(interp, "Physics interpolation enabled")

		# 2. Audio: 30 WAV streams
		var streams: Dictionary = am.get("_streams") as Dictionary
		_check(streams.size() == 30, "AudioManager loaded 30 WAV streams", "count=%d" % streams.size())
		for sname: String in ["brownout_powerdown", "override_siren", "upload_ping", "generator_crank", "beacon_lock", "pipe_rattle"]:
			_check(streams.has(sname), "Audio stream present: %s" % sname)

		# 3. RU/EN Localization parity & coverage
		var missing: Array = loc.call("get_missing_keys")
		_check(missing.is_empty(), "TranslationsData 100% RU/EN parity", "missing=%s" % str(missing))
		var all_ids: Array = tm.get("ALL_TASK_IDS") as Array
		_check(all_ids.size() == 20, "TaskManager ALL_TASK_IDS == 20", "count=%d" % all_ids.size())
		for lcode: String in ["ru", "en"]:
			loc.call("set_language", lcode)
			for tid_v: Variant in all_ids:
				var k: String = "task_" + str(tid_v)
				_check(str(loc.call("t", k)) != k, "%s task label: %s" % [lcode.to_upper(), k])
		loc.call("set_language", "ru")

		# 4. LoreDatabase: 10 logs, 10 unique briefings, 9+2+1 reports
		var lore_cls: Script = load("res://scripts/lore/lore_database.gd")
		_check((lore_cls.call("get_all_entries") as Array).size() == 10, "LoreDatabase 10 entries (LOG-01..LOG-10)")
		var bset: Dictionary = {}
		for s: int in range(1, 11):
			var br: Dictionary = lore_cls.call("get_shift_briefing", s)
			bset[str(br.get("headline", "")) + "|" + str(br.get("text", ""))] = true
		_check(bset.size() == 10, "10 unique shift briefings", "unique=%d" % bset.size())
		var rset: Dictionary = {}
		for s: int in range(1, 10):
			var rp: Dictionary = lore_cls.call("get_ending_report", true, s, 0, "captured")
			rset[str(rp.get("title", ""))] = true
		_check(rset.size() == 9, "9 unique S01-S09 victory reports", "unique=%d" % rset.size())
		_check(str(lore_cls.call("get_ending_report", true, 10, 7, "captured").get("ending_kind", "")) == "normal", "S10 Normal ending (<8/10)")
		_check(str(lore_cls.call("get_ending_report", true, 10, 8, "captured").get("ending_kind", "")) == "true", "S10 True ending (>=8/10)")
		_check(str(lore_cls.call("get_ending_report", false, 9, 4, "purge_timeout").get("ending_kind", "")) == "timeout", "S09 purge_timeout ending")

		# 5. Balance curve across Shifts 1..10 & 4 difficulties
		var max_spd: float = 0.0
		var min_bat: float = 999.0
		var min_grace: float = 999.0
		for d: int in range(4):
			gm.set("current_difficulty", d)
			for s: int in range(1, 11):
				gm.set("shift_level", s)
				var mods: Dictionary = gm.call("get_effective_modifiers")
				max_spd = maxf(max_spd, float(mods["chase_speed"]))
				min_bat = minf(min_bat, float(mods["max_battery"]))
				min_grace = minf(min_grace, float(mods["grace_period"]))
		gm.set("current_difficulty", 1)
		_check(max_spd <= 6.201, "Balance chase_speed <= 6.20", "max=%.3f" % max_spd)
		_check(min_bat >= 49.999, "Balance max_battery >= 50.0", "min=%.1f" % min_bat)
		_check(min_grace >= 3.999, "Balance grace_period >= 4.0", "min=%.2f" % min_grace)

		# 6. Unique 10-shift task matrix & deterministic Endless 11+
		var scd: Script = load("res://scripts/lore/shift_campaign_data.gd")
		var prev_sig: String = ""
		for s: int in range(1, 11):
			var ids: Array = scd.call("get_task_ids_for_shift", s)
			var uniq: Dictionary = {}
			for id_v: Variant in ids:
				uniq[str(id_v)] = true
			_check(ids.size() == 6 and uniq.size() == 6, "S%02d task set has 6 unique IDs" % s)
			var sorted_ids: Array = ids.duplicate()
			sorted_ids.sort()
			var sig: String = str(sorted_ids)
			if prev_sig != "":
				_check(sig != prev_sig, "S%02d != S%02d" % [s, s - 1])
			prev_sig = sig
			if s == 10:
				var cats10: Dictionary = {}
				for id_v: Variant in ids:
					cats10[_cat_of(str(id_v))] = true
				_check(cats10.size() == 6, "S10 has all 6 distinct mechanic types")
		var e11a: Array = scd.call("get_task_ids_for_shift", 11)
		var e11b: Array = scd.call("get_task_ids_for_shift", 11)
		var cats11: Dictionary = {}
		for id_v: Variant in e11a:
			cats11[_cat_of(str(id_v))] = true
		_check(e11a == e11b and e11a.size() == 6 and cats11.size() >= 4, "Endless S11 deterministic & >=4 cats")

		# 7. Export files existence
		_check(FileAccess.file_exists("res://export_presets.cfg"), "export_presets.cfg present")
		_check(FileAccess.file_exists("res://tools/build_release.ps1"), "tools/build_release.ps1 present")
		_check(FileAccess.file_exists("res://tools/create_shortcut.ps1"), "tools/create_shortcut.ps1 present")
		_check(FileAccess.file_exists("res://docs/LORE_BIBLE.md"), "docs/LORE_BIBLE.md present")
		var lnk_abs: String = ProjectSettings.globalize_path("res://AISLE ZERO.lnk")
		_check(FileAccess.file_exists(lnk_abs), "AISLE ZERO.lnk present")

		# 8. Runtime mechanic sanity (noise sources + state transitions)
		var seen_noises: Array[String] = []
		var ncb := func(_p: Vector3, _r: float, _i: float, src: String) -> void:
			seen_noises.append(src)
		nb.connect("noise_emitted", ncb)

		var dut: Node3D = (load("res://scripts/interactables/data_upload_terminal.gd") as Script).new()
		root.add_child(dut)
		dut.call("interact", null)
		dut.call("_process", 12.5)
		_check(bool(dut.call("is_ready_to_collect")) and "terminal_upload" in seen_noises, "DataUploadTerminal runtime READY + noise")
		dut.queue_free()

		var gen: Node3D = (load("res://scripts/interactables/backup_generator.gd") as Script).new()
		root.add_child(gen)
		gen.call("interact_hold", null, 2.0)
		_check(int(gen.get("stages_done")) == 1 and "generator" in seen_noises, "BackupGenerator runtime stage 1 + noise")
		gen.queue_free()

		var clmp: Node3D = (load("res://scripts/interactables/cryo_pipe_clamp.gd") as Script).new()
		root.add_child(clmp)
		clmp.call("_advance_phase")
		clmp.call("_advance_phase")
		clmp.call("interact_hold", null, 0.1)
		_check("pipe_burst" in seen_noises, "CryoPipeClamp runtime burst penalty noise")
		clmp.queue_free()

		nb.disconnect("noise_emitted", ncb)

		_phase = "spawn_game"
		return false

	if _phase == "spawn_game":
		if _shift_idx >= _test_shifts.size():
			if _failures == 0:
				print("VERIFY_V2_3_RELEASE PASS (failures=0)")
				quit(0)
			else:
				printerr("VERIFY_V2_3_RELEASE FAIL (failures=%d)" % _failures)
				quit(1)
			return true
		var s: int = _test_shifts[_shift_idx]
		gm.set("shift_level", s)
		gm.set("max_unlocked_shift", s)
		gm.set("current_difficulty", 1) # STANDARD
		var sdict: Dictionary = gm.get("settings") as Dictionary
		sdict["graphics_quality"] = 1 # MEDIUM (do not overwrite user://settings.cfg)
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
		var wb: Node3D = _game_node.get_node_or_null("WarehouseBuilder") as Node3D
		var wb_b: Dictionary = _count_scene_budget(wb)
		var full_b: Dictionary = _count_scene_budget(_game_node)
		_check(int(wb_b["mi"]) < 150, "S%02d WarehouseBuilder MI < 150" % s, "mi=%d" % int(wb_b["mi"]))
		_check(int(wb_b["mmi"]) >= 6, "S%02d MMI >= 6" % s, "mmi=%d" % int(wb_b["mmi"]))
		_check(int(wb_b["occ"]) >= 10, "S%02d Occluders >= 10" % s, "occ=%d" % int(wb_b["occ"]))
		_check(int(full_b["omni_sh"]) == 0, "S%02d 0 shadow OmniLight3D" % s, "omni_sh=%d" % int(full_b["omni_sh"]))
		_check(int(full_b["spot_sh"]) <= 1, "S%02d <= 1 shadow SpotLight3D (MEDIUM)" % s, "spot_sh=%d" % int(full_b["spot_sh"]))

		var nav_map: RID = wb.get_world_3d().navigation_map
		for tid_v: Variant in tm.call("get_active_task_ids"):
			var tid: String = str(tid_v)
			var n: Node3D = wb.get_node_or_null(str(TASK_NODES.get(tid, ""))) as Node3D
			_check(n != null, "S%02d game.tscn task node %s" % [s, tid])
			if n != null and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
				var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(5.0, 0.0, 5.0), Vector3(n.global_position.x, 0.0, n.global_position.z), true)
				_check(path.size() >= 2, "S%02d NavMesh path valid: %s" % [s, tid], "pts=%d" % path.size())

		if s == 10:
			var airlock: Node3D = wb.get_node_or_null("ExitAirlock") as Node3D
			_check(airlock != null, "S10 ExitAirlock present")
			if airlock != null:
				for tid_v: Variant in tm.call("get_active_task_ids"):
					tm.call("complete_task", str(tid_v))
				var p1: float = float(airlock.call("interact_hold", null, 1.0))
				_check(p1 > 0.15 and p1 < 0.25, "S10 ExitAirlock 5.0s hold @1s", "%.3f" % p1)

		_game_node.queue_free()
		_game_node = null
		_shift_idx += 1
		_phase = "spawn_game"
		return false

	return false
