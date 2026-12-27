extends SceneTree

var _failures: int = 0
var _step: int = 0
var _frames: int = 0
var _game: Node = null


func _fail(msg: String) -> void:
	_failures += 1
	printerr("FAIL: " + msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)
	else:
		print("PASS: " + msg)


func _initialize() -> void:
	print("=== VERIFY_V4_1_MOBILE ===")
	call_deferred("_start")


func _start() -> void:
	# 1. project.godot settings & 7 Autoloads & 19 InputMap actions + Joypad events
	_check(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false)), "import_etc2_astc == true")
	_check(int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) == 4, "handheld/orientation == 4 (sensor landscape)")
	_check(not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", true)), "emulate_touch_from_mouse == false")
	_check(bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", false)), "emulate_mouse_from_touch == true")

	var autoloads: Array[String] = [
		"LocalizationManager", "NetworkManager", "NoiseBus",
		"AudioManager", "VoiceManager", "TaskManager", "GameManager",
	]
	for al: String in autoloads:
		_check(root.get_node_or_null(al) != null, "Autoload present: " + al)

	var custom_cnt: int = 0
	for act: StringName in InputMap.get_actions():
		if not str(act).begins_with("ui_"):
			custom_cnt += 1
	_check(custom_cnt == 19, "Custom InputMap actions == 19 (got %d)" % custom_cnt)

	var joy_ok: bool = true
	for act_name: String in ["move_forward", "move_backward", "move_left", "move_right", "sprint", "crouch_toggle", "interact", "flashlight_toggle", "flashlight_uv_toggle", "flashlight_overload", "breath_hold", "pause_game", "toggle_clipboard"]:
		var has_joy: bool = false
		for ev: InputEvent in InputMap.action_get_events(act_name):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_joy = true
				break
		if not has_joy:
			joy_ok = false
			_fail("Missing Joypad binding on " + act_name)
	_check(joy_ok, "All 13 core actions have Joypad bindings")

	# 2. Mobile PNG icons + iOS RGB no-alpha check
	var icon_files: Array[String] = [
		"res://assets/branding/mobile/android_icon_192.png",
		"res://assets/branding/mobile/android_adaptive_fg.png",
		"res://assets/branding/mobile/android_adaptive_bg.png",
		"res://assets/branding/mobile/ios_icon_1024.png",
		"res://assets/branding/mobile/boot_splash_mobile.png",
	]
	for ip: String in icon_files:
		_check(FileAccess.file_exists(ip), "Icon exists: " + ip)
	var ios_bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/branding/mobile/ios_icon_1024.png")
	_check(ios_bytes.size() > 30 and ios_bytes[25] == 2, "ios_icon_1024.png is RGB color_type=2 (NO alpha channel, got %d)" % (ios_bytes[25] if ios_bytes.size() > 30 else -1))

	# 3. export_presets.cfg & GitHub Actions workflow check
	var ep_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep_txt.contains('name="Windows Desktop"'), "export_presets has Windows Desktop")
	_check(ep_txt.contains('name="Android"') and ep_txt.contains("architectures/arm64-v8a=true") and ep_txt.contains("permissions/record_audio=true"), "export_presets has Android arm64-v8a + RECORD_AUDIO")
	_check(ep_txt.contains('name="iOS"') and ep_txt.contains("architectures/arm64=true") and ep_txt.contains("privacy/microphone_usage_description=") and ep_txt.contains("NSLocalNetworkUsageDescription"), "export_presets has iOS arm64 + Mic + LocalNetwork plist")
	_check(ep_txt.contains('file_version="4.1.0.0"'), "Windows preset version bumped to 4.1.0.0")
	_check(FileAccess.file_exists("res://.github/workflows/build_release.yml"), "GitHub Actions build_release.yml exists")
	_check(FileAccess.file_exists("res://tools/build_android.ps1"), "tools/build_android.ps1 exists")

	# 4. RU/EN parity + zero-abbreviation audit on 8-page manual (including new mobile paragraph)
	var ru_d: Dictionary = TranslationsData.RU
	var en_d: Dictionary = TranslationsData.EN
	var miss_en: int = 0
	var miss_ru: int = 0
	for k: Variant in ru_d.keys():
		if not en_d.has(k):
			miss_en += 1
			_fail("Missing EN key: " + str(k))
	for k2: Variant in en_d.keys():
		if not ru_d.has(k2):
			miss_ru += 1
			_fail("Missing RU key: " + str(k2))
	_check(miss_en == 0 and miss_ru == 0, "RU/EN translation parity 100%% (miss_en=%d, miss_ru=%d)" % [miss_en, miss_ru])

	var ru_abbr: RegEx = RegEx.new()
	ru_abbr.compile("(?<![A-Za-zА-Яа-яЁё])(КД|ЛКМ|ПКМ|УФ|CR|dB|т\\.д\\.|т\\.п\\.|ПТТ|м/с|Ч\\. 1|Ч\\. 2|ИИ|ХП|сек\\.|мин\\.)(?![A-Za-zА-Яа-яЁё])")
	var en_abbr: RegEx = RegEx.new()
	en_abbr.compile("\\b(LMB|RMB|etc\\.|PTT|CD|dB|CR|UV|Pt\\.|AI|sec|min)\\b")
	var abbr_v: int = 0
	for p: Dictionary in ManualBookData.get_pages():
		for fk: String in ["tab_key", "title_key", "left_heading_key", "left_body_key", "right_heading_key", "right_body_key", "margin_note_author_key", "margin_note_key"]:
			var tk: String = str(p[fk])
			if ru_abbr.search(str(ru_d.get(tk, ""))) != null:
				abbr_v += 1
				_fail("RU abbr in " + tk)
			if en_abbr.search(str(en_d.get(tk, ""))) != null:
				abbr_v += 1
				_fail("EN abbr in " + tk)
	_check(abbr_v == 0, "8-page Manual Book zero-abbreviation audit (violations=%d)" % abbr_v)

	# 5. Simulated SafeAreaMargin test across MainMenu + UI scenes
	var gm: Node = root.get_node("GameManager")
	gm.call("set_mobile_preview_mode", true)
	gm.get("settings")["graphics_quality"] = 1
	gm.set("shift_level", 1)
	SafeAreaMargin.simulated_insets = Vector4i(120, 0, 0, 40)

	var mm: Node = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(mm)
	var mm_sams: Array[Node] = _find_safe_areas(mm)
	_check(mm_sams.size() >= 1, "MainMenu has SafeAreaMargin (%d)" % mm_sams.size())
	if not mm_sams.is_empty():
		var app_in: Vector4i = mm_sams[0].call("get_applied_insets") as Vector4i
		_check(app_in.x == 120 and app_in.w == 40, "SafeAreaMargin applies simulated notch (120,0,0,40) -> got %s" % str(app_in))
	mm.queue_free()

	# 6. Instantiate game.tscn in mobile preview mode
	root.get_node("TaskManager").call("configure_for_shift", 1)
	_game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_step = 1
	_frames = 0


func _find_safe_areas(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SafeAreaMargin:
			out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	return out


func _process(_delta: float) -> bool:
	_frames += 1
	if _step == 1 and _frames >= 8:
		var gm: Node = root.get_node("GameManager")
		var mc: Node = _game.get_node_or_null("UILayer/MobileControlsUI")
		var player: Node3D = _game.find_child("1", true, false) as Node3D
		var spec: Node = _game.get_node_or_null("SpectatorController")

		_check(mc != null and (mc as CanvasItem).visible, "MobileControlsUI present & visible in mobile preview")
		_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Input.mouse_mode != MOUSE_MODE_CAPTURED in mobile mode")
		_check(_find_safe_areas(_game).size() >= 10, "Game UI scenes contain >= 10 SafeAreaMargin nodes (got %d)" % _find_safe_areas(_game).size())

		# Verify multitouch joystick auto-sprint + look + breath button + focus-lost reset
		if mc != null and player != null:
			var yaw_before: float = player.rotation.y
			mc.call("simulate_joystick_vector", Vector2(0.0, -0.92))
			_check(bool(mc.get("is_touch_sprinting")) and bool(player.get("mobile_sprint")), "Joystick forward > 0.85 activates auto-sprint")
			mc.call("simulate_look_delta", Vector2(40.0, 0.0))
			_check(absf(player.rotation.y - yaw_before) > 0.01, "Touch look delta rotates player camera yaw")

			mc.call("set_prompt_text", "[E] Взять коробку")
			var act_btn: Button = mc.find_child("ActionBtn", true, false) as Button
			_check(act_btn != null and act_btn.visible, "Contextual ActionBtn appears on prompt")

			mc.call("set_context_state", false, false, true, false, 80.0, false, false, 0.0)
			var br_btn: Button = mc.find_child("BreathBtn", true, false) as Button
			_check(br_btn != null and not br_btn.visible, "BreathBtn hidden when NOT inspecting locker")
			mc.call("set_context_state", false, false, true, true, 80.0, false, false, 0.0)
			_check(br_btn != null and br_btn.visible, "BreathBtn visible during CHECK_LOCKER inspection")

			gm.emit_signal("app_focus_lost")
			_check((mc.get("move_vector") as Vector2) == Vector2.ZERO and not bool(mc.get("is_touch_sprinting")) and not bool(player.get("mobile_sprint")), "app_focus_lost resets all stuck touch inputs")

		# Verify SpectatorTouchBar
		if mc != null and spec != null:
			mc.call("set_spectator_mode", {"active": true, "ping_cd": 0.0, "intercom_cd": 0.0, "has_intercom": true})
			var sbar: CanvasItem = mc.find_child("SpectatorTouchBar", true, false) as CanvasItem
			_check(sbar != null and sbar.visible, "SpectatorTouchBar shown when spectator active")
			spec.call("next_camera")
			spec.call("prev_camera")
			spec.call("toggle_teammate_view")
			mc.call("set_spectator_mode", {"active": false})

		# Verify ManualBookUI 8 pages
		var mb: Node = _game.get_node_or_null("UILayer/ManualBookUI")
		if mb != null:
			mb.call("open_manual", 0)
			mb.call("set_page", 7, false)
			_check(int(mb.call("get_current_page")) == 7, "ManualBookUI flips to page 8")
			mb.call("close_manual")

		# Verify mobile anti-throttling budget
		var omni_sh: int = 0
		var spot_sh: int = 0
		var max_particles: int = 0
		var stack: Array[Node] = [_game]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is OmniLight3D and (n as OmniLight3D).shadow_enabled:
				omni_sh += 1
			elif n is SpotLight3D and (n as SpotLight3D).shadow_enabled:
				spot_sh += 1
			elif n is GPUParticles3D and n.is_in_group("decor_particles"):
				max_particles = maxi(max_particles, (n as GPUParticles3D).amount)
			for c: Node in n.get_children():
				stack.append(c)
		_check(omni_sh == 0, "Mobile budget omni_sh == 0 (got %d)" % omni_sh)
		_check(spot_sh <= 1, "Mobile budget spot_sh <= 1 (got %d)" % spot_sh)
		_check(max_particles <= 16, "Mobile budget decor particles <= 16 (got %d)" % max_particles)
		var crt_rect: ColorRect = _game.get_node_or_null("CrtLayer/CrtRect") as ColorRect
		var fast_on: bool = crt_rect != null and crt_rect.material is ShaderMaterial and bool((crt_rect.material as ShaderMaterial).get_shader_parameter("fast_mode"))
		_check(fast_on, "CRT fast_mode enabled on mobile MEDIUM profile")
		_check(root.positional_shadow_atlas_size == 1024, "Mobile shadow atlas == 1024 (got %d)" % root.positional_shadow_atlas_size)

		SafeAreaMargin.simulated_insets = Vector4i.ZERO
		gm.call("set_mobile_preview_mode", false)
		_game.queue_free()
		_game = null
		print("VERIFY_V4_1_MOBILE PASS (failures=%d)" % _failures)
		quit(_failures)
		return true
	return false
