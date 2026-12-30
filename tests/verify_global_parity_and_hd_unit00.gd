extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _orig_settings: Dictionary = {}
var _orig_dyn_res: bool = true
var _orig_mobile_fps: int = 60
var _orig_skip_intro: bool = false


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s %s" % [label, detail])


func _save_gm(gm: Node) -> void:
	var s: Variant = gm.get("settings")
	if s is Dictionary:
		_orig_settings = (s as Dictionary).duplicate(true)
	_orig_dyn_res = bool(gm.get("dynamic_res_enabled"))
	_orig_mobile_fps = int(gm.get("mobile_fps_limit"))
	_orig_skip_intro = bool(gm.get("skip_launch_cutscene"))


func _restore_gm(gm: Node) -> void:
	gm.set("settings", _orig_settings.duplicate(true))
	gm.set("dynamic_res_enabled", _orig_dyn_res)
	gm.set("mobile_fps_limit", _orig_mobile_fps)
	gm.set("skip_launch_cutscene", _orig_skip_intro)
	gm.call("save_settings")


func _sim_damp(dpm: Node, fps: int, speed: float, duration: float) -> float:
	var v: float = 0.0
	var dt: float = 1.0 / float(fps)
	var steps: int = int(round(duration * float(fps)))
	for _i: int in range(steps):
		v = float(dpm.call("damp", v, 1.0, speed, dt))
	return v


func _audit_unit00_hero(rig_root: Node, ctx: String, expected_min_tex: int) -> void:
	var mi_count: int = 0
	var surf_lod0: int = 0
	var any_nearest: bool = false
	var any_no_mipmap: bool = false
	var any_non_per_pixel: bool = false
	var min_tex_w: int = 999999
	var max_tex_w: int = 0
	var checked_tex: int = 0
	var has_lod2: bool = false
	var has_optics_glass: bool = false

	var stack: Array[Node] = [rig_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == "Unit00Lod2Silhouette":
			has_lod2 = true
		if cur.name == "OpticsGlassMesh":
			has_optics_glass = true
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi_count += 1
			var mesh: Mesh = mi.mesh
			if mesh != null:
				var is_lod2: bool = (cur.name == "Unit00Lod2Silhouette")
				var sc: int = mesh.get_surface_count()
				if not is_lod2:
					surf_lod0 += sc
				for si: int in range(sc):
					var mat: Material = mi.material_override if mi.material_override != null else mesh.surface_get_material(si)
					if mat is StandardMaterial3D:
						var sm: StandardMaterial3D = mat as StandardMaterial3D
						if sm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST or sm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS:
							any_nearest = true
						if sm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
							any_non_per_pixel = true
						for tv: Variant in [sm.albedo_texture, sm.normal_texture, sm.roughness_texture, sm.ao_texture]:
							if tv is Texture2D:
								var tex: Texture2D = tv as Texture2D
								var w: int = tex.get_width()
								if w > 0:
									checked_tex += 1
									if w < min_tex_w:
										min_tex_w = w
									if w > max_tex_w:
										max_tex_w = w
								var img: Image = tex.get_image()
								if img != null and not img.has_mipmaps():
									any_no_mipmap = true
		for ch: Node in cur.get_children():
			stack.append(ch)

	if checked_tex == 0:
		min_tex_w = 0

	_check(mi_count <= 16, "%s: UNIT-00 MeshInstance3D <= 16" % ctx, "got %d" % mi_count)
	_check(surf_lod0 <= 12, "%s: UNIT-00 LOD0 Draw Calls <= 12" % ctx, "got %d" % surf_lod0)
	_check(checked_tex > 0 and min_tex_w >= expected_min_tex, "%s: UNIT-00 min tex >= %d" % [ctx, expected_min_tex], "got min=%d max=%d checked=%d" % [min_tex_w, max_tex_w, checked_tex])
	_check(not any_nearest, "%s: UNIT-00 0 NEAREST filters" % ctx)
	_check(not any_no_mipmap, "%s: UNIT-00 all textures have mipmaps" % ctx)
	_check(not any_non_per_pixel, "%s: UNIT-00 all SHADING_MODE_PER_PIXEL" % ctx)
	_check(has_lod2, "%s: UNIT-00 LOD2 silhouette present" % ctx)
	_check(has_optics_glass, "%s: UNIT-00 OpticsGlassMesh present" % ctx)

	var torso: Node3D = rig_root.find_child("TorsoPivot", true, false) as Node3D
	var head: Node3D = rig_root.find_child("HeadPivot", true, false) as Node3D
	if torso != null and head != null:
		var t_fwd: Vector3 = -torso.global_transform.basis.z.normalized()
		var h_fwd: Vector3 = -head.global_transform.basis.z.normalized()
		var d: float = h_fwd.dot(t_fwd)
		_check(d > 0.85, "%s: UNIT-00 face/torso dot > 0.85" % ctx, "dot=%.4f" % d)
	else:
		_check(false, "%s: TorsoPivot and HeadPivot found" % ctx)


func _run_all() -> void:
	print("=== VERIFY GLOBAL PARITY & HD UNIT-00 (v5.7.0) ===")
	var gm: Node = root.get_node_or_null("GameManager")
	var dpm: Node = root.get_node_or_null("DeviceParityManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")

	_check(gm != null, "GameManager autoload exists")
	_check(dpm != null, "DeviceParityManager autoload exists")
	_check(lm != null, "LocalizationManager autoload exists")
	if gm == null or dpm == null or lm == null:
		quit(1)
		return

	_save_gm(gm)
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)

	# 1. Version & Engine Physics Parity
	_check(str(gm.get("APP_VERSION")) == "5.7.0", "GameManager APP_VERSION == 5.7.0", str(gm.get("APP_VERSION")))
	_check(int(gm.get("APP_VERSION_CODE")) == 5700, "GameManager APP_VERSION_CODE == 5700", str(gm.get("APP_VERSION_CODE")))
	_check(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 0)) == 60, "project.godot 60 Hz physics ticks")
	_check(int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame", 0)) == 4, "project.godot max_physics_steps_per_frame == 4")
	_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), "project.godot physics_interpolation == true")

	# 2. FPS-Invariant Damping (30 vs 60 vs 120 FPS converge within < 0.001)
	var d30: float = _sim_damp(dpm, 30, 5.0, 0.5)
	var d60: float = _sim_damp(dpm, 60, 5.0, 0.5)
	var d120: float = _sim_damp(dpm, 120, 5.0, 0.5)
	_check(absf(d30 - d60) < 0.001 and absf(d60 - d120) < 0.001, "damp() FPS-invariant (30/60/120 FPS)", "d30=%.5f d60=%.5f d120=%.5f" % [d30, d60, d120])

	# 3. Screen-Short-Side Normalized Touch Sensitivity
	var s720: float = float(dpm.call("get_normalized_touch_scale", Vector2(1280, 720)))
	var s1080: float = float(dpm.call("get_normalized_touch_scale", Vector2(1920, 1080)))
	var s1220: float = float(dpm.call("get_normalized_touch_scale", Vector2(2712, 1220)))
	var s1290: float = float(dpm.call("get_normalized_touch_scale", Vector2(2796, 1290)))
	# Full swipe across short side (height) should turn identical angle: height * scale == 1080.0
	_check(absf(720.0 * s720 - 1080.0) < 0.01 and absf(1080.0 * s1080 - 1080.0) < 0.01 and absf(1220.0 * s1220 - 1080.0) < 0.01 and absf(1290.0 * s1290 - 1080.0) < 0.01, "Normalized touch full-swipe turn identical across 720p/1080p/1220p/1290p")

	# 4. Smart Mobile DPI 3D-scale cap <= 840px short side
	var sc_poco: float = float(dpm.call("get_capped_3d_scale", 1.0, Vector2(2712, 1220), true))
	var sc_ip: float = float(dpm.call("get_capped_3d_scale", 1.0, Vector2(2796, 1290), true))
	var sc_pc: float = float(dpm.call("get_capped_3d_scale", 1.0, Vector2(1920, 1080), false))
	_check(1220.0 * sc_poco <= 841.0 and 1290.0 * sc_ip <= 841.0 and sc_poco >= 0.55 and sc_ip >= 0.55, "Mobile DPI cap keeps short side <= 840px", "poco=%.3f ip=%.3f" % [sc_poco, sc_ip])
	_check(absf(sc_pc - 1.0) < 0.001, "PC 3D scale uncapped at 1.0")

	# 5. RU/EN Localization for Fair Play button
	var orig_loc: String = str(lm.get("current_locale"))
	lm.call("set_language", "ru")
	var ru_fp: String = str(lm.call("t", "gfx_fair_play_btn"))
	lm.call("set_language", "en")
	var en_fp: String = str(lm.call("t", "gfx_fair_play_btn"))
	lm.call("set_language", orig_loc)
	_check(ru_fp != "gfx_fair_play_btn" and en_fp != "gfx_fair_play_btn" and ru_fp != en_fp, "RU/EN gfx_fair_play_btn present")
	var missing_keys: Array = lm.call("get_missing_keys") as Array
	_check(missing_keys.is_empty(), "RU/EN translation parity 100% (0 missing)", str(missing_keys))

	# 6. Visual Fairness across MAX_FPS, FAIR_PLAY, ULTRA + HD UNIT-00
	var game_ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var fog_vals: Array[float] = []
	var fl_ranges: Array[float] = []
	var fl_angles: Array[float] = []
	var mob_feat: bool = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	var expected_min_tex: int = 512 if mob_feat else 1024

	for p_name: String in ["MAX_FPS", "FAIR_PLAY", "ULTRA"]:
		if p_name == "MAX_FPS":
			gm.call("apply_max_fps_turbo_preset")
		elif p_name == "FAIR_PLAY":
			gm.call("apply_fair_play_preset")
		else:
			gm.call("set_graphics_quality", 2, true)
		var g: Node = game_ps.instantiate()
		root.add_child(g)
		for _f: int in range(6):
			await process_frame

		var we: WorldEnvironment = g.get_node_or_null("WorldEnvironment") as WorldEnvironment
		_check(we != null and we.environment != null and we.environment.fog_enabled, "%s: fog_enabled == true" % p_name)
		if we != null and we.environment != null:
			fog_vals.append(we.environment.fog_density)

		var pls: Array[Node] = get_nodes_in_group("player")
		if not pls.is_empty():
			var cam: Camera3D = pls[0].find_child("Camera3D", true, false) as Camera3D
			var fl: SpotLight3D = pls[0].find_child("SpotLight3D", true, false) as SpotLight3D
			_check(cam != null and cam.far >= 36.0, "%s: camera.far >= 36.0m" % p_name, "far=%.1f" % (cam.far if cam != null else -1.0))
			if fl != null:
				fl_ranges.append(fl.spot_range)
				fl_angles.append(fl.spot_angle)

		# Shadow light budget (<= 2 total, 0 Omni shadows)
		var sh_cnt: int = 0
		var omni_sh: int = 0
		var st: Array[Node] = [g]
		while not st.is_empty():
			var n: Node = st.pop_back()
			if n is Light3D and (n as Light3D).shadow_enabled and (n as Light3D).visible:
				sh_cnt += 1
				if n is OmniLight3D:
					omni_sh += 1
			for ch: Node in n.get_children():
				st.append(ch)
		_check(sh_cnt <= 2 and omni_sh == 0, "%s: shadow lights <= 2 and 0 Omni shadows" % p_name, "sh=%d omni=%d" % [sh_cnt, omni_sh])

		# SubViewport disabled when far (> 9.0m)
		var sc_node: Node3D = g.find_child("SecurityConsole", true, false) as Node3D
		if sc_node != null and not pls.is_empty():
			var sv: SubViewport = sc_node.find_child("CctvRadarViewport", true, false) as SubViewport
			var p3: Node3D = pls[0] as Node3D
			p3.global_position = Vector3(30.0, 0.1, 30.0)
			for _k: int in range(10):
				await process_frame
			_check(sv != null and sv.render_target_update_mode == SubViewport.UPDATE_DISABLED, "%s: CCTV SubViewport UPDATE_DISABLED > 9m" % p_name)

		# UNIT-00 Hero PBR + LOD + draw calls + facing check
		var ent: Node = g.get_node_or_null("Entity")
		_check(ent != null, "%s: Entity present" % p_name)
		if ent != null:
			_audit_unit00_hero(ent, p_name, expected_min_tex)

		# Universal PID governor check on FAIR_PLAY
		if p_name == "FAIR_PLAY":
			var gov: Node = g.get_node_or_null("MobilePerfGovernor")
			_check(gov != null, "MobilePerfGovernor present")
			if gov != null:
				gov.call("configure", 60, 0.90, true)
				var s_down: float = float(gov.call("evaluate_frame_time_ms", 25.0, 28.0, 1.0))
				_check(s_down < 0.90 and s_down >= 0.55, "PID governor scales down under overload", "scale=%.3f" % s_down)
				# Must NOT recover before 5.0s hysteresis
				var s_early: float = float(gov.call("evaluate_frame_time_ms", 12.0, 13.0, 2.0))
				_check(absf(s_early - s_down) < 0.001, "PID governor respects 5.0s recovery hysteresis", "early=%.3f down=%.3f" % [s_early, s_down])
				var s_up: float = float(gov.call("evaluate_frame_time_ms", 12.0, 13.0, 3.5))
				_check(s_up > s_down, "PID governor recovers after >= 5.0s cool", "up=%.3f down=%.3f" % [s_up, s_down])

		g.queue_free()
		for _c: int in range(3):
			await process_frame

	_check(fog_vals.size() == 3 and absf(fog_vals[0] - fog_vals[1]) < 0.0001 and absf(fog_vals[1] - fog_vals[2]) < 0.0001, "Identical fog_density across all 3 presets", str(fog_vals))
	_check(fl_ranges.size() == 3 and absf(fl_ranges[0] - fl_ranges[1]) < 0.01 and absf(fl_ranges[1] - fl_ranges[2]) < 0.01, "Identical flashlight spot_range across all 3 presets", str(fl_ranges))
	_check(fl_angles.size() == 3 and absf(fl_angles[0] - fl_angles[1]) < 0.01 and absf(fl_angles[1] - fl_angles[2]) < 0.01, "Identical flashlight spot_angle across all 3 presets", str(fl_angles))

	# 7. MainMenu FairPlayStandardBtn & UNIT-00 showcase LOD0
	var mm_ps: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var mm: Node = mm_ps.instantiate()
	root.add_child(mm)
	for _i: int in range(5):
		await process_frame
	var app: Node = mm.find_child("ApparitionUnit00", true, false)
	if app != null:
		_audit_unit00_hero(app, "MAIN_MENU", expected_min_tex)
	else:
		_check(false, "MAIN_MENU: ApparitionUnit00 found")
	var fp_btn: Button = mm.find_child("FairPlayStandardBtn", true, false) as Button
	if fp_btn == null:
		var panel_scr: GDScript = load("res://scripts/ui/custom_graphics_panel.gd") as GDScript
		var panel: Node = panel_scr.new()
		root.add_child(panel)
		await process_frame
		fp_btn = panel.find_child("FairPlayStandardBtn", true, false) as Button
		_check(fp_btn != null, "CustomGraphicsPanel has FairPlayStandardBtn")
		panel.queue_free()
	else:
		_check(true, "MainMenu has FairPlayStandardBtn")
	mm.queue_free()
	await process_frame

	_restore_gm(gm)
	print("=== SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
