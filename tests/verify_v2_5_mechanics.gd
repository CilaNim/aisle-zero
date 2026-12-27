extends SceneTree

var _frame: int = 0
var _phase: String = "checks"
var _failures: int = 0
var _game_node: Node = null
var _shift_idx: int = 0
var _wait: int = 0
const TEST_SHIFTS: Array[int] = [1, 10]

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

func _count_wav_files() -> Dictionary:
	var d: DirAccess = DirAccess.open("res://assets/audio")
	var cnt: int = 0
	var small: int = 0
	if d != null:
		d.list_dir_begin()
		var fn: String = d.get_next()
		while fn != "":
			if not d.current_is_dir() and fn.to_lower().ends_with(".wav"):
				cnt += 1
				var f: FileAccess = FileAccess.open("res://assets/audio/" + fn, FileAccess.READ)
				if f == null or f.get_length() <= 1000:
					small += 1
			fn = d.get_next()
		d.list_dir_end()
	return {"count": cnt, "small": small}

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
		_phase = "spawn_shift"
		# 1. Core engine & v2.5 invariants
		var ver: Dictionary = Engine.get_version_info()
		_check(int(ver["major"]) == 4 and int(ver["minor"]) == 8, "Godot 4.8.x", str(ver["string"]))
		_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "mobile", "Renderer == mobile")
		_check(str(ProjectSettings.get_setting("physics/3d/physics_engine", "")).to_lower().find("jolt") >= 0, "Jolt Physics active")
		_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), "physics_interpolation == true")

		var actions: Array[StringName] = InputMap.get_actions()
		var custom_actions: int = 0
		for a: StringName in actions:
			if not String(a).begins_with("ui_"):
				custom_actions += 1
		_check(custom_actions == 18, "InputMap custom actions == 18", "count=%d" % custom_actions)
		for req: String in ["breath_hold", "flashlight_overload", "flashlight_uv_toggle"]:
			_check(InputMap.has_action(req), "InputMap has %s" % req)

		var wav_info: Dictionary = _count_wav_files()
		_check(int(wav_info["count"]) >= 35 and int(wav_info["small"]) == 0, "Audio WAV >= 35 and all > 1000 B", "count=%d small=%d" % [int(wav_info["count"]), int(wav_info["small"])])
		var streams: Dictionary = am.get("_streams") as Dictionary
		_check(streams.size() >= 37, "AudioManager loaded >= 37 streams", "count=%d" % streams.size())

		var missing: Array = loc.call("get_missing_keys")
		_check(missing.is_empty(), "RU/EN 100% parity (0 missing)", "missing=%s" % str(missing))

		# Check AcousticSensor player sources
		var as_cls: Script = load("res://scripts/player/acoustic_sensor.gd")
		var srcs: Array = as_cls.get("PLAYER_NOISE_SOURCES") as Array
		for sname: String in ["floor_hazard", "intercom", "fire_shutter", "flash_overload", "breath_gasp"]:
			_check(srcs.has(sname), "AcousticSensor tracks %s" % sname)

		# 2. Economy, 5 upgrades, 4 protocols, S/A/B/C rank
		var upd: Script = load("res://scripts/lore/upgrade_protocol_data.gd")
		var upgs: Array = upd.call("get_all_upgrades") as Array
		var protos: Array = upd.call("get_all_protocols") as Array
		_check(upgs.size() == 5, "UpgradeProtocolData has 5 upgrades", "count=%d" % upgs.size())
		_check(protos.size() == 4, "UpgradeProtocolData has 4 protocols", "count=%d" % protos.size())
		var res_s: Dictionary = upd.call("evaluate_shift_result", true, 3, 1, {"detections": 0, "elapsed_time": 180.0, "noise_alerts": 1, "flashlight_on_seconds": 10.0}, "proto_ghost", 6, 1)
		_check(str(res_s["rank"]) == "S" and bool(res_s["protocol_completed"]), "Rank S + protocol x2 check", str(res_s))
		var res_fail: Dictionary = upd.call("evaluate_shift_result", false, 3, 1, {"detections": 2}, "proto_ghost", 4, 0)
		_check(str(res_fail["rank"]) == "—" and int(res_fail["credits_earned"]) == 60, "Defeat rank/credits check", str(res_fail))

		# In-memory upgrade purchase check (do NOT call save_settings)
		var orig_credits: int = int(gm.get("credits"))
		var orig_upgs: Array = (gm.get("purchased_upgrades") as Array).duplicate()
		gm.set("credits", 1000)
		var bought: bool = bool(gm.call("buy_upgrade", "soft_insoles"))
		var bought_dup: bool = bool(gm.call("buy_upgrade", "soft_insoles"))
		_check(bought or orig_upgs.has("soft_insoles"), "buy_upgrade soft_insoles works")
		_check(not bought_dup, "buy_upgrade prevents duplicate purchase")
		var umods: Dictionary = gm.call("get_upgrade_modifiers") as Dictionary
		_check(umods.has("walk_noise_mult") and float(umods["walk_noise_mult"]) <= 0.81, "soft_insoles modifies walk_noise_mult", str(umods.get("walk_noise_mult", -1.0)))
		gm.set("credits", orig_credits)
		gm.set("purchased_upgrades", orig_upgs)
		gm.call("save_settings")

		# 3. UVRevealSystem 24-slot ring buffer check
		var uv_cls: Script = load("res://scripts/world/uv_reveal_system.gd")
		var uv_node: Node3D = uv_cls.new() as Node3D
		root.add_child(uv_node)
		for i: int in range(28):
			uv_node.call("record_monster_step", Vector3(float(i) * 0.5, 0.0, 5.0), Vector3.RIGHT)
		var tracks_mmi: MultiMeshInstance3D = uv_node.get_node_or_null("MultiMesh_UVTracks") as MultiMeshInstance3D
		var marks_mmi: MultiMeshInstance3D = uv_node.get_node_or_null("MultiMesh_UVMarks") as MultiMeshInstance3D
		_check(tracks_mmi != null and tracks_mmi.multimesh.instance_count == 24, "UVRevealSystem 24-slot ring buffer")
		_check(marks_mmi != null and marks_mmi.multimesh.instance_count >= 10, "UVRevealSystem chalk/LOG marks present", "marks=%d" % (marks_mmi.multimesh.instance_count if marks_mmi else 0))
		uv_node.call("update_uv_beam", true, Vector3.ZERO, Vector3.FORWARD)
		_check(uv_node.visible, "UVRevealSystem visible when UV active")
		uv_node.call("update_uv_beam", false, Vector3.ZERO, Vector3.FORWARD)
		_check(not uv_node.visible, "UVRevealSystem hidden when UV off")
		uv_node.queue_free()

		# 4. EntityAI STUNNED + mimicry threshold check
		var esc: PackedScene = load("res://scenes/entity.tscn")
		var ent: Node = esc.instantiate()
		root.add_child(ent)
		gm.set("shift_level", 5)
		_check(not bool(ent.call("is_mimicry_enabled")), "Mimicry OFF on Shift 05")
		gm.set("shift_level", 6)
		_check(bool(ent.call("is_mimicry_enabled")), "Mimicry ON on Shift 06")
		ent.set("current_state", 1) # State.PATROL (INTRO_SCARE intentionally ignores flash stun)
		var mem: Object = ent.get("memory") as Object
		var pre_agg: float = float(mem.get("aggression")) if mem != null else -1.0
		ent.call("apply_flash_stun", 1.8)
		_check(str(ent.call("_get_state_name")) == "STUNNED", "EntityAI enters STUNNED on flash overload")
		ent.call("_tick_stunned", 2.0)
		var post_agg: float = float(mem.get("aggression")) if mem != null else -1.0
		_check(str(ent.call("_get_state_name")) != "STUNNED" and post_agg > pre_agg + 15.0, "EntityAI exits STUNNED with aggro spike", "pre=%.1f post=%.1f" % [pre_agg, post_agg])
		ent.queue_free()

		# 5. Breath Hold locker hook check
		var lkr_cls: Script = load("res://scripts/interactables/hiding_locker.gd")
		var lkr: Node3D = lkr_cls.new() as Node3D
		root.add_child(lkr)
		lkr.call("set_being_inspected", true)
		_check(bool(lkr.get("is_being_inspected")), "HidingLocker inspection flag ON")
		var gasp_count: Array[int] = [0]
		var on_noise := func(_p: Vector3, _r: float, _i: float, src: String) -> void:
			if src == "breath_gasp":
				gasp_count[0] += 1
		nb.connect("noise_emitted", on_noise)
		lkr.set("is_occupied", true)
		lkr.call("update_breath_inspection", false, 0.90)
		_check(bool(lkr.call("is_player_compromised")), "HidingLocker compromises player if breath unheld > 0.85 s")
		nb.disconnect("noise_emitted", on_noise)
		lkr.queue_free()

		# Force MEDIUM quality in-memory (no save_settings!) for FPS budget test
		var sdict: Dictionary = gm.get("settings") as Dictionary
		sdict["graphics_quality"] = 1
		return false

	if _phase == "spawn_shift":
		if _shift_idx >= TEST_SHIFTS.size():
			if _failures == 0:
				print("VERIFY_V2_5_MECHANICS PASS (failures=0)")
				quit(0)
			else:
				printerr("VERIFY_V2_5_MECHANICS FAIL (failures=%d)" % _failures)
				quit(1)
			return true
		var cur_shift: int = TEST_SHIFTS[_shift_idx]
		gm.set("shift_level", cur_shift)
		gm.call("apply_shift_difficulty_base") if gm.has_method("apply_shift_difficulty_base") else null
		tm.call("configure_for_shift", cur_shift)
		var gsc: PackedScene = load("res://scenes/game.tscn")
		_game_node = gsc.instantiate()
		root.add_child(_game_node)
		_wait = 0
		_phase = "verify_shift"
		return false

	if _phase == "verify_shift":
		_wait += 1
		if _wait < 5:
			return false
		var cur_shift: int = TEST_SHIFTS[_shift_idx]
		var wb: Node3D = _game_node.get_node_or_null("WarehouseBuilder") as Node3D
		var nav_reg: NavigationRegion3D = wb.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
		var pl: Node3D = _game_node.get_node_or_null("Player") as Node3D
		var hud: Node = _game_node.get_node_or_null("UILayer/HUD")
		var scui: Node = _game_node.get_node_or_null("UILayer/SecurityConsoleUI")
		var vui: Node = _game_node.get_node_or_null("UILayer/VectraUpgradeUI")
		var uvr: Node = _game_node.get_node_or_null("UVRevealSystem")
		var es: Node = _game_node.get_node_or_null("UILayer/EndScreen")

		# FPS & draw call budget check (MEDIUM)
		var b: Dictionary = _count_budget(wb)
		var bp: Dictionary = _count_budget(pl)
		var total_omni_sh: int = int(b["omni_sh"]) + int(bp["omni_sh"])
		var total_spot_sh: int = int(b["spot_sh"]) + int(bp["spot_sh"])
		print("BUDGET S%02d | MI=%d MMI=%d OCC=%d omni_sh=%d spot_sh=%d bad_part=%d" % [cur_shift, int(b["mi"]), int(b["mmi"]), int(b["occ"]), total_omni_sh, total_spot_sh, int(b["bad_part"])])
		_check(int(b["mi"]) < 165, "S%02d WarehouseBuilder MI < 165" % cur_shift, "mi=%d" % int(b["mi"]))
		_check(int(b["mmi"]) >= 10, "S%02d MultiMeshInstance3D >= 10" % cur_shift, "mmi=%d" % int(b["mmi"]))
		_check(int(b["occ"]) >= 10, "S%02d OccluderInstance3D >= 10" % cur_shift, "occ=%d" % int(b["occ"]))
		_check(total_omni_sh == 0, "S%02d 0 shadow OmniLight3D" % cur_shift)
		_check(total_spot_sh <= 1, "S%02d <= 1 shadow SpotLight3D (MEDIUM)" % cur_shift, "spot_sh=%d" % total_spot_sh)
		_check(int(b["bad_part"]) == 0, "S%02d particle limits/fade valid" % cur_shift)

		# FireShutters MUST be outside NavigationRegion3D
		var fs_w: Node = wb.get_node_or_null("FireShutter_West")
		var fs_e: Node = wb.get_node_or_null("FireShutter_East")
		_check(fs_w != null and fs_e != null, "S%02d both FireShutters present" % cur_shift)
		_check(nav_reg.get_node_or_null("FireShutter_West") == null and nav_reg.get_node_or_null("FireShutter_East") == null, "S%02d FireShutters OUTSIDE nav_region" % cur_shift)

		# SecurityConsole + CCTV SubViewport 256x192 disable_3d
		var con: Node = wb.get_node_or_null("SecurityConsole")
		_check(con != null, "S%02d SecurityConsole present" % cur_shift)
		if con != null:
			var vp: SubViewport = con.get("radar_viewport") as SubViewport
			_check(vp != null and vp.size == Vector2i(256, 192) and vp.disable_3d, "S%02d CCTV SubViewport 256x192 disable_3d" % cur_shift)
			if cur_shift == 1:
				con.set("intercom_cooldown", 0.0)
				_check(bool(con.call("trigger_intercom", "packing_bay")), "S01 intercom trigger works")
				_check(not bool(con.call("trigger_intercom", "sector_a")), "S01 intercom cooldown blocks spam")
				_check(bool(fs_w.call("activate_shutter")), "S01 FireShutter_West activates")
				_check(bool(fs_w.call("is_closed")), "S01 FireShutter_West reports closed")

		# Floor hazards count
		var hz_count: int = 0
		for ch: Node in wb.get_children():
			if ch.name.begins_with("FloorHazard_"):
				hz_count += 1
		var expected_hz: int = 0 if cur_shift == 1 else 8
		_check(hz_count == expected_hz, "S%02d FloorHazard count == %d" % [cur_shift, expected_hz], "got=%d" % hz_count)
		if cur_shift == 10:
			var hz1: Node = wb.get_node_or_null("FloorHazard_1")
			if hz1 != null and pl != null:
				var old_crouch: bool = bool(pl.get("is_crouching"))
				var old_vel: Vector3 = (pl as CharacterBody3D).velocity
				pl.set("is_crouching", true)
				(pl as CharacterBody3D).velocity = Vector3(2.0, 0.0, 0.0)
				hz1.set("_cooldown", 0.0)
				var trig_crouch: bool = bool(hz1.call("check_trigger_for_player", pl))
				pl.set("is_crouching", false)
				(pl as CharacterBody3D).velocity = Vector3(2.0, 0.0, 0.0)
				hz1.set("_cooldown", 0.0)
				var trig_stand: bool = bool(hz1.call("check_trigger_for_player", pl))
				pl.set("is_crouching", old_crouch)
				(pl as CharacterBody3D).velocity = old_vel
				_check((not trig_crouch) and trig_stand, "S10 FloorHazard silent crouching, triggers standing")
			else:
				_check(false, "S10 FloorHazard_1 check skipped (missing node)")

		# v2.5 UI & wiring checks
		_check(wb.get_node_or_null("VectraGearTerminal") != null, "S%02d VectraGearTerminal present" % cur_shift)
		_check(uvr != null and scui != null and vui != null and hud != null and es != null, "S%02d all v2.5 UI/UV nodes wired" % cur_shift)
		_check(hud.get_node_or_null("BreathPanel") != null and hud.get_node_or_null("PelengatorArc") != null, "S%02d HUD BreathPanel & PelengatorArc present" % cur_shift)
		_check(es.get_node_or_null("Center/CenterPanel/Margin/VBox/RankLabel") != null and es.get_node_or_null("Center/CenterPanel/Margin/VBox/GearButton") != null, "S%02d EndScreen Rank & GearButton present" % cur_shift)

		if cur_shift == 1:
			# Breath bar scale sanity check (50% air should read 50.0, NOT 100.0)
			hud.call("update_tactical_hud", true, 12.0, 50.0, true, true)
			var bbar: ProgressBar = hud.get_node_or_null("BreathPanel/Margin/VBox/BreathBar") as ProgressBar
			_check(bbar != null and absf(bbar.value - 50.0) < 0.5, "HUD BreathBar uses 0..100 scale", "val=%.1f" % (bbar.value if bbar else -1.0))

			# UV toggle & flash overload sanity
			pl.call("toggle_uv_mode")
			_check(bool(pl.get("is_uv_mode")), "Player toggles UV mode ON")
			pl.set("battery", 100.0)
			pl.set("overload_cooldown", 0.0)
			pl.set("flashlight_on", true)
			var ov_ok: bool = bool(pl.call("try_flashlight_overload"))
			_check(ov_ok and float(pl.get("battery")) <= 66.0 and float(pl.get("overload_cooldown")) > 20.0, "Player flash overload consumes 35 bat & sets 25s CD", "bat=%.1f cd=%.1f" % [float(pl.get("battery")), float(pl.get("overload_cooldown"))])

		# NavMesh reachability to all 6 active tasks
		var map_rid: RID = nav_reg.get_navigation_map()
		var nav_ok: bool = true
		var worst: float = 0.0
		var active_tasks: Array = (tm.get("tasks") as Dictionary).keys()
		for tid_v: Variant in active_tasks:
			var tid: String = str(tid_v)
			var tnode_name: String = str(TASK_NODES.get(tid, ""))
			var tnode: Node3D = wb.get_node_or_null(tnode_name) as Node3D
			if tnode == null:
				nav_ok = false
				continue
			var goal: Vector3 = tnode.global_position
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, Vector3(4.0, 0.1, 4.0), Vector3(goal.x, 0.1, goal.z), true)
			if path.is_empty():
				nav_ok = false
			else:
				var end_d: float = Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length()
				worst = maxf(worst, end_d)
				if end_d > 2.5:
					nav_ok = false
		_check(nav_ok, "S%02d NavMesh reaches all %d active tasks" % [cur_shift, active_tasks.size()], "worst_end=%.2fm" % worst)

		_game_node.queue_free()
		_game_node = null
		_shift_idx += 1
		_phase = "spawn_shift"
		return false

	return false
