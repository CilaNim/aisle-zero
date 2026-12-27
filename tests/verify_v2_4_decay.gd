extends SceneTree

var _frame: int = 0
var _phase: String = "checks"
var _failures: int = 0
var _shift: int = 1
var _game_node: Node = null
var _wait: int = 0
var _layout_sigs: Dictionary = {}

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

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		print("OK   | ", label, (" :: " + detail if detail != "" else ""))
	else:
		_failures += 1
		printerr("FAIL | ", label, (" :: " + detail if detail != "" else ""))

func _count_budget(node: Node) -> Dictionary:
	var out: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni_sh": 0, "spot_sh": 0, "bad_part": 0}
	if node is MeshInstance3D:
		out["mi"] = int(out["mi"]) + 1
	elif node is MultiMeshInstance3D:
		out["mmi"] = int(out["mmi"]) + 1
	elif node is OccluderInstance3D:
		out["occ"] = int(out["occ"]) + 1
	elif node is OmniLight3D and (node as OmniLight3D).shadow_enabled:
		out["omni_sh"] = int(out["omni_sh"]) + 1
	elif node is SpotLight3D and (node as SpotLight3D).shadow_enabled:
		out["spot_sh"] = int(out["spot_sh"]) + 1
	elif node is GPUParticles3D:
		var gp: GPUParticles3D = node as GPUParticles3D
		if gp.amount > 36:
			out["bad_part"] = int(out["bad_part"]) + 1
		var qm: QuadMesh = gp.draw_pass_1 as QuadMesh
		if qm == null or not (qm.material is StandardMaterial3D):
			out["bad_part"] = int(out["bad_part"]) + 1
		else:
			var sm: StandardMaterial3D = qm.material as StandardMaterial3D
			if sm.albedo_texture == null or sm.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
				out["bad_part"] = int(out["bad_part"]) + 1
	for ch: Node in node.get_children():
		var sub: Dictionary = _count_budget(ch)
		for k: Variant in out.keys():
			out[k] = int(out[k]) + int(sub[k])
	return out

func _count_mi(node: Node) -> int:
	var c: int = 1 if node is MeshInstance3D else 0
	for ch: Node in node.get_children():
		c += _count_mi(ch)
	return c

func _count_sh_lights(node: Node) -> int:
	var c: int = 1 if (node is Light3D and (node as Light3D).shadow_enabled) else 0
	for ch: Node in node.get_children():
		c += _count_sh_lights(ch)
	return c

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var am: Node = root.get_node_or_null("AudioManager")

	if _phase == "checks":
		# 1. Core v1.0-v2.3 invariants
		var ver: Dictionary = Engine.get_version_info()
		_check(int(ver["major"]) == 4 and int(ver["minor"]) == 8, "Godot 4.8.x", str(ver["string"]))
		_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "mobile", "Renderer == mobile")
		_check(str(ProjectSettings.get_setting("physics/3d/physics_engine", "")).to_lower().find("jolt") >= 0, "Jolt Physics active")
		_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), "physics_interpolation == true")
		var streams: Dictionary = am.get("_streams") as Dictionary
		_check(streams.size() >= 28, "AudioManager streams >= 28", "count=%d" % streams.size())
		var missing: Array = loc.call("get_missing_keys")
		_check(missing.is_empty(), "RU/EN parity (0 missing)", "missing=%s" % str(missing))

		var lore_cls: Script = load("res://scripts/lore/lore_database.gd")
		_check((lore_cls.call("get_all_entries") as Array).size() == 10, "LoreDatabase 10 entries")
		_check((gm.get("DIFFICULTY_DATA") as Dictionary).size() == 4, "4 difficulty presets intact")

		# 2. UNIT-00 anatomical face & Draw Call budget
		var esc: PackedScene = load("res://scenes/entity.tscn")
		var ent: Node = esc.instantiate()
		root.add_child(ent)
		var vis: Node = ent.get_node_or_null("Visuals")
		for pn: String in ["HeadPivot", "EyeArrayPivot", "LeftEyelidPivot", "RightEyelidPivot", "JawPivot", "LeftMandiblePivot", "RightMandiblePivot"]:
			_check(ent.find_child(pn, true, false) != null, "UNIT-00 pivot: %s" % pn)
		var ent_mi: int = _count_mi(ent)
		_check(ent_mi <= 16, "UNIT-00 MeshInstance3D <= 16", "count=%d" % ent_mi)
		_check(_count_sh_lights(ent) == 0, "UNIT-00 0 shadow lights")
		vis.call("trigger_eye_contact_react", Vector3(0.0, 1.6, -2.0))
		vis.call("play_capture_animation", 1)
		vis.call("update_animation_state", 0.05, 0.0, "CHASE", 0.0)
		vis.call("play_capture_animation", 2)
		vis.call("update_animation_state", 0.05, 0.0, "CHASE", 0.0)
		ent.queue_free()

		# 3. ShiftDecayData monotonicity & layout uniqueness
		var sdd: Script = load("res://scripts/lore/shift_decay_data.gd")
		var c1: Dictionary = sdd.call("get_decay_config", 1)
		_check(absf(float(c1["decay_level"])) < 0.001, "S01 decay_level == 0.0")
		_check((c1["obstacle_ids"] as Array).is_empty(), "S01 obstacle_ids empty")
		_check(int(c1["debris_count"]) == 0, "S01 debris_count == 0")
		_check(absf(float(c1["flicker_mult"])) < 0.001, "S01 flicker_mult == 0.0")

		var prev_d: float = -1.0
		var mono_ok: bool = true
		for s: int in range(1, 11):
			var cs: Dictionary = sdd.call("get_decay_config", s)
			var d: float = float(cs["decay_level"])
			if d <= prev_d:
				mono_ok = false
			prev_d = d
			var oids: Array = (cs["obstacle_ids"] as Array).duplicate()
			oids.sort()
			_layout_sigs[str(oids)] = true
		_check(mono_ok and absf(prev_d - 1.0) < 0.001, "Decay level strictly monotonic 0.0 -> 1.0", "end=%.2f" % prev_d)
		_check(_layout_sigs.size() >= 8, "At least 8 unique obstacle layouts across S01..S10", "unique=%d" % _layout_sigs.size())

		# 4. New MeshFactory generators non-empty check
		var mf: Script = load("res://scripts/world/mesh_factory.gd")
		for mfn: String in ["get_bollard_mesh", "get_floor_grate_mesh", "get_wall_conduit_box_mesh", "get_extinguisher_cabinet_mesh", "get_pallet_jack_mesh", "get_debris_chunk_mesh", "get_hanging_cable_mesh", "get_claw_mark_mesh", "get_bio_vein_mesh"]:
			var am_res: ArrayMesh = mf.call(mfn) as ArrayMesh
			_check(am_res != null and am_res.get_surface_count() > 0, "MeshFactory.%s valid" % mfn)

		_phase = "spawn_shift"
		return false

	if _phase == "spawn_shift":
		if _shift > 10:
			if _failures == 0:
				print("VERIFY_V2_4_DECAY PASS (failures=0)")
				quit(0)
			else:
				printerr("VERIFY_V2_4_DECAY FAIL (failures=%d)" % _failures)
				quit(1)
			return true
		gm.set("shift_level", _shift)
		gm.set("max_unlocked_shift", _shift)
		gm.set("current_difficulty", 1)
		var sdict: Dictionary = gm.get("settings") as Dictionary
		sdict["graphics_quality"] = 1 # MEDIUM in-memory
		tm.call("configure_for_shift", _shift)
		var g_scene: PackedScene = load("res://scenes/game.tscn")
		_game_node = g_scene.instantiate()
		root.add_child(_game_node)
		_wait = 0
		_phase = "check_shift"
		return false

	if _phase == "check_shift":
		_wait += 1
		var wb: Node3D = _game_node.get_node_or_null("WarehouseBuilder") as Node3D
		var nav_map: RID = wb.get_world_3d().navigation_map
		if _wait < 6 or NavigationServer3D.map_get_iteration_id(nav_map) == 0:
			if _wait < 24:
				return false
		_check(NavigationServer3D.map_get_iteration_id(nav_map) > 0, "S%02d NavMesh baked" % _shift)

		var obs_list: Array = wb.call("get_active_obstacles")
		var spawn: Vector3 = Vector3(4.0, 0.1, 4.0)
		var reach_fail: int = 0
		var worst_dist: float = 0.0

		# Check all 6 active tasks
		for tid_v: Variant in tm.call("get_active_task_ids"):
			var tid: String = str(tid_v)
			var tnode: Node3D = wb.get_node_or_null(str(TASK_NODES.get(tid, ""))) as Node3D
			if tnode == null:
				reach_fail += 1
				printerr("FAIL | S%02d missing task node: %s" % [_shift, tid])
				continue
			var goal: Vector3 = Vector3(tnode.global_position.x, 0.0, tnode.global_position.z)
			var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(spawn.x, 0.0, spawn.z), goal, true)
			if path.size() < 2:
				reach_fail += 1
				printerr("FAIL | S%02d empty path to task %s" % [_shift, tid])
			else:
				var end_d: float = Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length()
				worst_dist = maxf(worst_dist, end_d)
				if end_d > 2.4:
					reach_fail += 1
					printerr("FAIL | S%02d task %s endpoint too far: %.2f m" % [_shift, tid, end_d])

		# Check all 4 lockers + ExitAirlock
		for target_name: String in ["Locker_1", "Locker_2", "Locker_3", "Locker_4", "ExitAirlock"]:
			var n3: Node3D = wb.get_node_or_null(target_name) as Node3D
			if n3 == null:
				reach_fail += 1
				printerr("FAIL | S%02d missing %s" % [_shift, target_name])
				continue
			var goal: Vector3 = Vector3(n3.global_position.x, 0.0, n3.global_position.z)
			var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, Vector3(spawn.x, 0.0, spawn.z), goal, true)
			if path.size() < 2:
				reach_fail += 1
				printerr("FAIL | S%02d empty path to %s" % [_shift, target_name])
			else:
				var end_d: float = Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length()
				worst_dist = maxf(worst_dist, end_d)
				if end_d > 2.4:
					reach_fail += 1
					printerr("FAIL | S%02d %s endpoint too far: %.2f m" % [_shift, target_name, end_d])

		_check(reach_fail == 0, "S%02d NavMesh reachability (6 tasks + 4 lockers + airlock)" % _shift, "obs=%d worst_end=%.2f m" % [obs_list.size(), worst_dist])

		if _shift == 1 or _shift == 10:
			var we: WorldEnvironment = _game_node.get_node_or_null("WorldEnvironment") as WorldEnvironment
			_check(we != null and we.environment != null and we.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "S%02d AgX active" % _shift)
			var wb_b: Dictionary = _count_budget(wb)
			var full_b: Dictionary = _count_budget(_game_node)
			_check(int(wb_b["mi"]) < 155, "S%02d WarehouseBuilder static MI < 155" % _shift, "mi=%d" % int(wb_b["mi"]))
			_check(int(wb_b["mmi"]) >= 8, "S%02d MMI >= 8" % _shift, "mmi=%d" % int(wb_b["mmi"]))
			_check(int(wb_b["occ"]) >= 10, "S%02d Occluders >= 10" % _shift, "occ=%d" % int(wb_b["occ"]))
			_check(int(full_b["omni_sh"]) == 0, "S%02d 0 shadow OmniLight3D" % _shift)
			_check(int(full_b["spot_sh"]) <= 1, "S%02d <= 1 shadow SpotLight3D (MEDIUM)" % _shift, "spot_sh=%d" % int(full_b["spot_sh"]))
			_check(int(full_b["bad_part"]) == 0, "S%02d GPUParticles3D soft/fade/<=36" % _shift, "bad=%d" % int(full_b["bad_part"]))

		_game_node.queue_free()
		_game_node = null
		_shift += 1
		_phase = "spawn_shift"
		return false

	return false
