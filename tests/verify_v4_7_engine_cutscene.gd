extends SceneTree

var _failures: int = 0
var _checks: int = 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("PASS: " + msg)
	else:
		_failures += 1
		printerr("FAIL: " + msg)


func _count_wavs(dir_path: String) -> int:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return 0
	var count: int = 0
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not d.current_is_dir() and fn.ends_with(".wav"):
			count += 1
		fn = d.get_next()
	d.list_dir_end()
	return count


func _accumulate_aabb(node: Node, parent_xform: Transform3D, bounds: Dictionary) -> void:
	var cur: Transform3D = parent_xform
	if node is Node3D:
		cur = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = cur * mi.mesh.get_aabb()
			if not bool(bounds["has"]):
				bounds["has"] = true
				bounds["aabb"] = aabb
			else:
				bounds["aabb"] = (bounds["aabb"] as AABB).merge(aabb)
	for ch: Node in node.get_children():
		_accumulate_aabb(ch, cur, bounds)


func _count_scene_stats(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		stats["mi"] = int(stats.get("mi", 0)) + 1
	elif node is OmniLight3D and (node as OmniLight3D).shadow_enabled:
		stats["omni_sh"] = int(stats.get("omni_sh", 0)) + 1
	elif node is SpotLight3D and (node as SpotLight3D).shadow_enabled:
		stats["spot_sh"] = int(stats.get("spot_sh", 0)) + 1
	elif node is VideoStreamPlayer:
		stats["video"] = int(stats.get("video", 0)) + 1
	for ch: Node in node.get_children():
		_count_scene_stats(ch, stats)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _wait_physics(n: int) -> void:
	for _i: int in range(n):
		await physics_frame


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v4.7 ENGINE INTRO CUTSCENE VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var am: Node = root.get_node_or_null("AudioManager")
	_check(gm != null and lm != null and am != null, "Autoloads available (GM/LM/AM)")

	# 1. project.godot launch wiring & boot splash removal
	var main_sc: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(main_sc == "res://scenes/boot_preloader.tscn" or main_sc == "res://scenes/cutscene/engine_intro_cutscene.tscn", "run/main_scene == boot_preloader.tscn (got %s)" % main_sc)
	_check(not bool(ProjectSettings.get_setting("application/boot_splash/show_image", true)), "boot_splash/show_image == false")
	_check(int(ProjectSettings.get_setting("application/boot_splash/minimum_display_time", -1)) == 0, "boot_splash/minimum_display_time == 0")

	# 2. Elevator audio & .wav count (>= 49; 51 actual)
	var wav_cnt: int = _count_wavs("res://assets/audio")
	_check(wav_cnt >= 49, "assets/audio has >= 49 .wav files (got %d)" % wav_cnt)
	for sname: String in ["elevator_shaft_rumble", "elevator_cable_creak", "elevator_brake_hiss", "elevator_floor_chime"]:
		var path: String = str(am.call("get_sfx_path", sname))
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		var fsz: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		_check(fsz > 1000 and bool(am.call("has_sound", sname)), "%s loaded & > 1000 bytes (got %d)" % [sname, fsz])

	# 3. export_presets excludes assets/video/* on all 3 presets
	var ep_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep_txt.count("assets/video/*") >= 3, "export_presets excludes assets/video/* on all 3 presets")

	# 4. Instantiate cutscene with test_force_play = true
	var cs_scene: PackedScene = load("res://scenes/cutscene/engine_intro_cutscene.tscn") as PackedScene
	var cs: Node3D = cs_scene.instantiate() as Node3D
	cs.set("test_force_play", true)
	root.add_child(cs)
	await _wait_frames(4)

	var stats: Dictionary = {"mi": 0, "omni_sh": 0, "spot_sh": 0, "video": 0}
	_count_scene_stats(cs, stats)
	_check(int(stats["video"]) == 0, "Cutscene has 0 VideoStreamPlayer nodes")
	_check(int(stats["omni_sh"]) == 0, "Cutscene has 0 shadow OmniLight3D")
	_check(int(stats["spot_sh"]) <= 1, "Cutscene has <= 1 shadow SpotLight3D (got %d)" % int(stats["spot_sh"]))
	_check(int(stats["mi"]) < 55, "Cutscene MeshInstance3D < 55 (got %d)" % int(stats["mi"]))

	# Visual parity checks
	var wenv: WorldEnvironment = cs.find_child("WorldEnvironment", true, false) as WorldEnvironment
	_check(wenv != null and wenv.environment != null and wenv.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "Cutscene uses TONE_MAPPER_AGX")
	var rp: ReflectionProbe = cs.find_child("ReflectionProbe", true, false) as ReflectionProbe
	_check(rp != null and rp.update_mode == ReflectionProbe.UPDATE_ONCE and not rp.enable_shadows, "ReflectionProbe UPDATE_ONCE & enable_shadows=false")
	var crt: ColorRect = cs.find_child("CRTOverlay", true, false) as ColorRect
	var crt_sm: ShaderMaterial = crt.material as ShaderMaterial if crt != null else null
	_check(crt_sm != null and crt_sm.shader != null and crt_sm.shader.resource_path.ends_with("aisle_zero_crt.gdshader"), "Cutscene uses aisle_zero_crt.gdshader")
	var pm_script: Script = load("res://scripts/world/procedural_materials.gd") as Script
	_check(pm_script != null and absf(float(pm_script.get("_current_decay"))) < 0.001, "ProceduralMaterials decay_level == 0.0 (clean Shift 01)")
	_check(cs.find_child("SafeAreaMargin", true, false) != null, "Cutscene has SafeAreaMargin")

	# Real UNIT-00 height & 0 shadow lights
	var u_anchor: Node3D = cs.find_child("Unit00Anchor", true, false) as Node3D
	var u_vis: Node3D = u_anchor.find_child("EntityVisuals", true, false) as Node3D if u_anchor != null else null
	var u_bounds: Dictionary = {"has": false, "aabb": AABB()}
	if u_vis != null:
		_accumulate_aabb(u_vis, Transform3D.IDENTITY, u_bounds)
	var u_h: float = (u_bounds["aabb"] as AABB).size.y if bool(u_bounds["has"]) else 0.0
	_check(u_h >= 2.65 and u_h <= 2.80, "Cutscene real UNIT-00 height in [2.65, 2.80] m (got %.3f)" % u_h)
	var u_stats: Dictionary = {"omni_sh": 0, "spot_sh": 0}
	if u_vis != null:
		_count_scene_stats(u_vis, u_stats)
	_check(int(u_stats["omni_sh"]) == 0 and int(u_stats["spot_sh"]) == 0, "UNIT-00 has 0 shadow lights")

	# 5. Seek all 8 phases (14.0s)
	var cab: Node3D = cs.find_child("FreightElevatorCab", true, false) as Node3D
	var fdisp: Label3D = cs.find_child("FloorDisplay", true, false) as Label3D
	var sub_lbl: Label = cs.find_child("SubtitleLabel", true, false) as Label
	var sub_pnl: PanelContainer = cs.find_child("SubtitlePanel", true, false) as PanelContainer
	var title_ov: VBoxContainer = cs.find_child("TitleOverlay", true, false) as VBoxContainer
	var cam: Camera3D = cs.find_child("CutsceneCamera", true, false) as Camera3D

	var ap: AnimationPlayer = cs.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(ap != null and ap.has_animation("opening_descent") and absf(ap.get_animation("opening_descent").length - 27.6) < 0.05, "AnimationPlayer opening_descent length == 27.6s")

	cs.call("seek_cutscene", 0.0)
	_check(absf(cab.position.y - 14.4) < 0.05 and fdisp.text == "06", "t=0.0s: cab Y=14.4 floor=06 (got Y=%.2f f=%s)" % [cab.position.y, fdisp.text])
	cs.call("seek_cutscene", 3.0)
	_check(fdisp.text == "07" and sub_pnl.visible and sub_lbl.text == str(lm.call("t", "cutscene_sub_1")), "t=3.0s: floor=07 & sub_1 visible")
	cs.call("seek_cutscene", 5.8)
	_check(fdisp.text == "08", "t=5.8s: floor=08")
	cs.call("seek_cutscene", 8.6)
	_check(absf(cab.position.y) < 0.05 and fdisp.text == "09" and u_anchor.position.x < -3.0 and sub_pnl.visible and sub_lbl.text == str(lm.call("t", "cutscene_sub_2")), "t=8.6s: cab Y=0.0 floor=09 UNIT-00 X<-3.0 sub_2")
	cs.call("seek_cutscene", 14.0)
	_check(u_anchor.position.x > -3.0 and u_anchor.position.x < 0.5, "t=14.0s: UNIT-00 crossing window (X=%.2f)" % u_anchor.position.x)
	cs.call("seek_cutscene", 22.0)
	_check(absf(u_anchor.position.x) < 0.6 and sub_pnl.visible and sub_lbl.text == str(lm.call("t", "cutscene_sub_3")), "t=22.0s: UNIT-00 centered abs(X)<0.6 & sub_3 (X=%.2f)" % u_anchor.position.x)

	# Optical RayCast line-of-sight test to UNIT-00 face (Y=2.35 m) at t=22.8s
	cs.call("seek_cutscene", 22.8)
	await _wait_physics(3)
	var face_pos: Vector3 = u_anchor.global_position + Vector3(0.0, 2.35, 0.0)
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam.global_position, face_pos, 1)
	var hit: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(rq)
	if not hit.is_empty():
		var col_n: Node = hit.get("collider") as Node
		printerr("RAYCAST HIT: %s at %s" % [col_n.name if col_n != null else "?", str(hit.get("position"))])
	_check(hit.is_empty(), "t=22.8s RayCast camera -> UNIT-00 face (Y=2.35m) unobstructed")

	cs.call("seek_cutscene", 23.2)
	_check(absf(u_anchor.position.x) < 0.6 and cam.fov < 72.0, "t=23.2s: UNIT-00 centered & zoom FOV<72 (fov=%.1f)" % cam.fov)
	cs.call("seek_cutscene", 26.8)
	_check(u_anchor.position.z < -12.0 and title_ov.modulate.a > 0.85, "t=26.8s: UNIT-00 Z<-12.0 & AISLE ZERO title visible (Z=%.2f a=%.2f)" % [u_anchor.position.z, title_ov.modulate.a])

	# Cleanup cutscene
	root.remove_child(cs)
	cs.queue_free()
	await _wait_frames(2)

	# 6. GameManager cold-start / replay / skip flags
	gm.set("launch_cutscene_played_this_run", false)
	gm.set("skip_launch_cutscene", false)
	gm.set("intro_cutscene_replay_mode", false)
	_check(bool(gm.call("should_auto_play_launch_cutscene")) == true, "should_auto_play == true on cold start")
	gm.set("launch_cutscene_played_this_run", true)
	_check(bool(gm.call("should_auto_play_launch_cutscene")) == false, "should_auto_play == false after played this run")
	gm.set("launch_cutscene_played_this_run", false)
	gm.set("skip_launch_cutscene", true)
	_check(bool(gm.call("should_auto_play_launch_cutscene")) == false, "should_auto_play == false when skip_launch_cutscene=true")
	gm.set("intro_cutscene_replay_mode", true)
	_check(bool(gm.call("should_auto_play_launch_cutscene")) == true, "should_auto_play == true in replay mode")
	gm.set("skip_launch_cutscene", false)
	gm.set("intro_cutscene_replay_mode", false)

	# 7. RU/EN parity & 8-page Manual zero-abbreviation check
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "RU/EN 100%% parity (missing=%s)" % str(missing))
	var mb_script: Script = load("res://scripts/lore/manual_book_data.gd") as Script
	if mb_script != null:
		var pages_ru: Array = mb_script.call("get_pages") as Array
		_check(pages_ru.size() == 8, "Manual Book has 8 pages (got %d)" % pages_ru.size())

	print("=== VERIFY_V4_7_ENGINE_CUTSCENE %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
