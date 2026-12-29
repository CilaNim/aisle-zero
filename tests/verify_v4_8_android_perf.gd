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


func _count_shadows(node: Node, counts: Dictionary) -> void:
	if node is OmniLight3D and (node as OmniLight3D).shadow_enabled:
		counts["omni_sh"] = int(counts.get("omni_sh", 0)) + 1
	elif node is SpotLight3D and (node as SpotLight3D).shadow_enabled:
		counts["spot_sh"] = int(counts.get("spot_sh", 0)) + 1
	for ch: Node in node.get_children():
		_count_shadows(ch, counts)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO v4.8 ANDROID 40-FPS CEILING FIX VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	_check(gm != null and lm != null, "Autoloads available (GM/LM)")

	# 1. Zero-copy mobile CRT shader has NO hint_screen_texture
	var mob_sh: Resource = load("res://shaders/aisle_zero_crt_mobile.gdshader")
	_check(mob_sh is Shader, "aisle_zero_crt_mobile.gdshader loads cleanly")
	var mob_src: String = FileAccess.get_file_as_string("res://shaders/aisle_zero_crt_mobile.gdshader")
	_check(not mob_src.contains("hint_screen_texture"), "aisle_zero_crt_mobile.gdshader has ZERO hint_screen_texture")

	# 2. project.godot settings for 120Hz mobile & zero MSAA/HDR2D
	_check(int(ProjectSettings.get_setting("rendering/rendering_device/vsync/swapchain_image_count", 0)) == 3, "swapchain_image_count == 3")
	_check(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1)) == 0, "msaa_3d == 0")
	_check(not bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true)), "viewport/hdr_2d == false")
	_check(not bool(ProjectSettings.get_setting("application/boot_splash/show_image", true)), "boot_splash/show_image == false")

	# 3. Release-only Android export checks
	var ps1_src: String = FileAccess.get_file_as_string("res://tools/build_android.ps1")
	_check(ps1_src.contains("--export-release") and not ps1_src.contains('"--export-debug"'), "tools/build_android.ps1 strictly uses --export-release")
	var yml_src: String = FileAccess.get_file_as_string("res://.github/workflows/build_release.yml")
	_check(yml_src.contains('--export-release "Android"') and not yml_src.contains("--export-debug"), "build_release.yml strictly uses --export-release Android")
	var ep_src: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep_src.contains('version/name="4.8.0"') and ep_src.contains("version/code=480"), "export_presets.cfg bumped to 4.8.0 / 480")
	_check(ep_src.contains("graphics/opengl_debug=false") and ep_src.contains("apk_expansion/enable=false"), "Android export preset clean (opengl_debug=false, expansion=false)")

	# 4. GameManager 30 / 60 / 120 FPS mobile limit support
	for cap: int in [30, 60, 120]:
		gm.call("set_mobile_settings", 0.45, 1.0, false, cap)
		_check(int(gm.get("mobile_fps_limit")) == cap, "GameManager accepts mobile_fps_limit=%d" % cap)
	gm.call("set_mobile_settings", 0.45, 1.0, false, 60)

	# 5. Mobile LOW preset in game.tscn (0 shadows, ReflectionProbe off, MSAA/HDR2D off, far<=28, zero-copy CRT, <=4 lights)
	gm.set("shift_level", 1)
	gm.call("set_mobile_preview_mode", true)
	var s_dict: Dictionary = gm.get("settings") as Dictionary
	s_dict["graphics_quality"] = 0
	gm.set("settings", s_dict)

	var game_scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_scene.instantiate()
	root.add_child(game)
	await _wait_frames(4)

	var low_sh: Dictionary = {"omni_sh": 0, "spot_sh": 0}
	_count_shadows(game, low_sh)
	_check(int(low_sh["omni_sh"]) == 0 and int(low_sh["spot_sh"]) == 0, "Mobile LOW has 0 shadow lights (omni=%d spot=%d)" % [int(low_sh["omni_sh"]), int(low_sh["spot_sh"])])

	var rp: ReflectionProbe = game.find_child("WarehouseReflectionProbe", true, false) as ReflectionProbe
	_check(rp != null and not rp.visible, "Mobile LOW hides ReflectionProbe")

	var player: Node = game.get_node_or_null("PlayersRoot/1")
	var p_cam: Camera3D = player.find_child("Camera3D", true, false) as Camera3D if player != null else null
	_check(p_cam != null and p_cam.far <= 28.0, "Mobile LOW Camera3D.far <= 28.0 (got %.1f)" % (p_cam.far if p_cam != null else -1.0))

	var vp: Viewport = root
	_check(vp.msaa_3d == Viewport.MSAA_DISABLED and not vp.use_hdr_2d, "Mobile LOW forces msaa_3d=DISABLED & use_hdr_2d=false")

	var crt_rect: ColorRect = game.get_node_or_null("CrtLayer/CrtRect") as ColorRect
	var crt_sm: ShaderMaterial = crt_rect.material as ShaderMaterial if crt_rect != null else null
	_check(crt_sm != null and crt_sm.shader != null and crt_sm.shader.resource_path.ends_with("aisle_zero_crt_mobile.gdshader"), "Mobile LOW uses zero-copy aisle_zero_crt_mobile.gdshader")

	var culler: Node = game.find_child("ZoneLightCuller", true, false)
	if culler != null:
		var vis_low: int = int(culler.call("update_culling_for_pos", Vector3(20.0, 1.5, 20.0), true))
		_check(vis_low <= 4, "Mobile LOW ZoneLightCuller caps visible lights <= 4 (got %d)" % vis_low)
	else:
		_check(false, "ZoneLightCuller missing")

	# 6. Mobile MEDIUM preset (<=1 shadow SpotLight3D, 0 Omni shadow, zero-copy CRT, <=5 lights, SecurityConsole gate)
	s_dict["graphics_quality"] = 1
	gm.set("settings", s_dict)
	gm.call("apply_graphics_settings", game.get_node_or_null("WorldEnvironment"), game.get_node_or_null("LightingController"), crt_sm)
	await _wait_frames(2)

	var med_sh: Dictionary = {"omni_sh": 0, "spot_sh": 0}
	_count_shadows(game, med_sh)
	_check(int(med_sh["omni_sh"]) == 0 and int(med_sh["spot_sh"]) <= 1, "Mobile MEDIUM has 0 shadow Omni & <=1 shadow Spot (omni=%d spot=%d)" % [int(med_sh["omni_sh"]), int(med_sh["spot_sh"])])
	_check(crt_sm != null and crt_sm.shader != null and crt_sm.shader.resource_path.ends_with("aisle_zero_crt_mobile.gdshader"), "Mobile MEDIUM uses zero-copy aisle_zero_crt_mobile.gdshader")

	if culler != null:
		var vis_med: int = int(culler.call("update_culling_for_pos", Vector3(20.0, 1.5, 20.0), true))
		_check(vis_med <= 5, "Mobile MEDIUM ZoneLightCuller caps visible lights <= 5 (got %d)" % vis_med)

	var sc: Node = game.find_child("SecurityConsole", true, false)
	if sc == null:
		for n: Node in game.find_children("*", "", true, false):
			if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("security_console.gd"):
				sc = n
				break
	_check(sc != null, "SecurityConsole found in game.tscn")
	if sc != null:
		_check(bool(sc.call("is_player_in_security_post", Vector3(4.0, 0.0, 4.0))) == true, "SecurityConsole detects player INSIDE SECURITY POST")
		_check(bool(sc.call("is_player_in_security_post", Vector3(32.0, 0.0, 42.0))) == false, "SecurityConsole detects player OUTSIDE SECURITY POST")

	gm.call("set_mobile_preview_mode", false)
	root.remove_child(game)
	game.queue_free()
	await _wait_frames(2)

	# 7. RU/EN parity & 8-page Manual Book
	var missing: Array = lm.call("get_missing_keys") as Array
	_check(missing.is_empty(), "RU/EN 100%% parity (missing=%s)" % str(missing))
	var mb_script: Script = load("res://scripts/lore/manual_book_data.gd") as Script
	if mb_script != null:
		var pages: Array = mb_script.call("get_pages") as Array
		_check(pages.size() == 8, "Manual Book has 8 pages (got %d)" % pages.size())

	print("=== VERIFY_V4_8_ANDROID_PERF %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
