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


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _get_ctrl_center(ctrl: Control) -> Vector2:
	return ctrl.get_global_transform_with_canvas() * (ctrl.size * 0.5)


func _click_control(ctrl: Control) -> void:
	var pt: Vector2 = _get_ctrl_center(ctrl)
	var d: InputEventMouseButton = InputEventMouseButton.new()
	d.button_index = MOUSE_BUTTON_LEFT
	d.pressed = true
	d.position = pt
	d.global_position = pt
	root.push_input(d, true)
	await _wait_frames(1)
	var u: InputEventMouseButton = InputEventMouseButton.new()
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	u.position = pt
	u.global_position = pt
	root.push_input(u, true)
	await _wait_frames(2)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO MOBILE SETTINGS & TOUCH CUSTOMIZER VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	_check(gm != null, "GameManager autoload present")
	gm.call("set_mobile_preview_mode", true)
	root.size = Vector2i(1280, 720)
	var vp_rect: Rect2 = root.get_visible_rect()

	# PART 1: MainMenu Settings + TouchSizeCustomizerUI on mobile
	var menu_sc: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var menu: Node = menu_sc.instantiate()
	root.add_child(menu)
	await _wait_frames(4)

	var mm_set_btn: Button = menu.find_child("SettingsButton", true, false) as Button
	var mm_set_panel: PanelContainer = menu.find_child("SettingsPanel", true, false) as PanelContainer
	var mm_tcu: Control = menu.find_child("TouchSizeCustomizerUI", true, false) as Control
	var mm_scroll: ScrollContainer = menu.find_child("MenuScrollContainer", true, false) as ScrollContainer
	_check(mm_set_btn != null and mm_set_panel != null and mm_tcu != null, "MainMenu has SettingsButton, SettingsPanel, TouchSizeCustomizerUI")

	# Click SettingsButton cleanly
	mm_scroll.ensure_control_visible(mm_set_btn)
	await _wait_frames(2)
	await _click_control(mm_set_btn)
	_check(mm_set_panel.visible, "MainMenu SettingsButton click opens SettingsPanel")

	# SettingsPanel fits strictly inside viewport (no top/bottom clipping!)
	var sp_rect: Rect2 = mm_set_panel.get_global_rect()
	print("INFO [MainMenu SettingsPanel]: rect=%s vp=%s" % [str(sp_rect), str(vp_rect.size)])
	_check(sp_rect.position.y >= -2.0 and sp_rect.end.y <= vp_rect.size.y + 2.0, "MainMenu SettingsPanel fits inside viewport height (%.1f..%.1f in 0..%.1f)" % [sp_rect.position.y, sp_rect.end.y, vp_rect.size.y])

	# Both tabs wrapped in ScrollContainer
	var mm_tabs: TabContainer = mm_set_panel.find_child("Tabs", true, false) as TabContainer
	_check(mm_tabs != null and mm_tabs.get_tab_count() == 2 and mm_tabs.get_tab_control(0) is ScrollContainer and mm_tabs.get_tab_control(1) is ScrollContainer, "MainMenu Settings Tabs both wrapped in ScrollContainer")

	# TouchCustomizerBtn directly visible and clickable inside SettingsPanel
	var mm_tc_btn: Button = mm_set_panel.find_child("TouchCustomizerBtn", true, false) as Button
	var mm_close_btn: Button = mm_set_panel.find_child("CloseSettingsBtn", true, false) as Button
	_check(mm_tc_btn != null and mm_tc_btn.visible and mm_close_btn != null and mm_close_btn.visible, "MainMenu TouchCustomizerBtn & CloseSettingsBtn visible")
	if mm_tc_btn != null:
		var tc_rect: Rect2 = mm_tc_btn.get_global_rect()
		_check(tc_rect.position.y >= 0.0 and tc_rect.end.y <= vp_rect.size.y + 2.0, "MainMenu TouchCustomizerBtn inside viewport bounds (%.1f..%.1f)" % [tc_rect.position.y, tc_rect.end.y])
		await _click_control(mm_tc_btn)
		_check(mm_tcu.visible and not mm_set_panel.visible, "MainMenu TouchCustomizerBtn click opens TouchSizeCustomizerUI")

		# Test presets visibly resize live preview buttons (Compact < Max!)
		var compact_btn: Button = mm_tcu.find_child("CompactBtn", true, false) as Button
		var max_btn: Button = mm_tcu.find_child("MaxBtn", true, false) as Button
		var done_btn: Button = mm_tcu.find_child("DoneBtn", true, false) as Button
		var preview_mc: Node = mm_tcu.find_child("LocalPreviewMobileControls", true, false)
		_check(preview_mc != null, "MainMenu TouchSizeCustomizerUI spawned LocalPreviewMobileControls")

		await _click_control(compact_btn)
		await _wait_frames(2)
		var c_crouch: float = (preview_mc.find_child("CrouchBtn", true, false) as Button).custom_minimum_size.y
		var c_act: float = (preview_mc.find_child("ActionBtn", true, false) as Button).custom_minimum_size.y

		await _click_control(max_btn)
		await _wait_frames(2)
		var m_crouch: float = (preview_mc.find_child("CrouchBtn", true, false) as Button).custom_minimum_size.y
		var m_act: float = (preview_mc.find_child("ActionBtn", true, false) as Button).custom_minimum_size.y
		print("INFO [MainMenu Customizer Resize]: crouch %.1f -> %.1f | action %.1f -> %.1f" % [c_crouch, m_crouch, c_act, m_act])
		_check(m_crouch > c_crouch + 15.0 and m_act > c_act + 15.0, "MainMenu Customizer presets visibly shrink & grow buttons")

		# Reset back to standard so default settings remain clean
		var reset_btn: Button = mm_tcu.find_child("ResetBtn", true, false) as Button
		await _click_control(reset_btn)
		await _click_control(done_btn)
		_check(not mm_tcu.visible and mm_set_panel.visible, "MainMenu TouchSizeCustomizerUI DoneBtn restores SettingsPanel")

	root.remove_child(menu)
	menu.queue_free()
	await _wait_frames(2)

	# PART 2: In-Game PauseMenu Settings + TouchSizeCustomizerUI on mobile
	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_sc.instantiate()
	root.add_child(game)
	await _wait_frames(5)

	var mcui: Control = game.find_child("MobileControlsUI", true, false) as Control
	var pause_menu: Control = game.find_child("PauseMenu", true, false) as Control
	var game_tcu: Control = game.find_child("TouchSizeCustomizerUI", true, false) as Control
	_check(mcui != null and pause_menu != null and game_tcu != null, "Game has MobileControlsUI, PauseMenu, TouchSizeCustomizerUI")

	# Tap PauseBtn -> PauseMenu opens
	mcui.emit_signal("pause_requested")
	await _wait_frames(3)
	_check(pause_menu.visible, "In-game PauseBtn opens PauseMenu")

	# Click SettingsButton inside PauseMenu
	var pm_set_btn: Button = pause_menu.find_child("SettingsButton", true, false) as Button
	var pm_set_panel: PanelContainer = pause_menu.find_child("SettingsPanel", true, false) as PanelContainer
	await _click_control(pm_set_btn)
	_check(pm_set_panel.visible, "PauseMenu SettingsButton click opens SettingsPanel")

	# Check PauseMenu SettingsPanel bounds & scrollable tabs
	var psp_rect: Rect2 = pm_set_panel.get_global_rect()
	print("INFO [PauseMenu SettingsPanel]: rect=%s vp=%s" % [str(psp_rect), str(vp_rect.size)])
	_check(psp_rect.position.y >= -2.0 and psp_rect.end.y <= vp_rect.size.y + 2.0, "PauseMenu SettingsPanel fits inside viewport height (%.1f..%.1f in 0..%.1f)" % [psp_rect.position.y, psp_rect.end.y, vp_rect.size.y])

	var pm_tabs: TabContainer = pm_set_panel.find_child("Tabs", true, false) as TabContainer
	_check(pm_tabs != null and pm_tabs.get_tab_count() == 2 and pm_tabs.get_tab_control(0) is ScrollContainer and pm_tabs.get_tab_control(1) is ScrollContainer, "PauseMenu Settings Tabs both wrapped in ScrollContainer")

	# TouchCustomizerBtn exists & opens TouchSizeCustomizerUI WITHOUT Dimmer/soft-lock
	var pm_tc_btn: Button = pm_set_panel.find_child("TouchCustomizerBtn", true, false) as Button
	_check(pm_tc_btn != null and pm_tc_btn.visible, "PauseMenu TouchCustomizerBtn created & visible (SafeAreaMargin path fix)")
	if pm_tc_btn != null:
		var ptc_rect: Rect2 = pm_tc_btn.get_global_rect()
		_check(ptc_rect.position.y >= 0.0 and ptc_rect.end.y <= vp_rect.size.y + 2.0, "PauseMenu TouchCustomizerBtn inside viewport bounds (%.1f..%.1f)" % [ptc_rect.position.y, ptc_rect.end.y])
		await _click_control(pm_tc_btn)
		_check(game_tcu.visible and not pause_menu.visible, "PauseMenu hides itself (no Dimmer occlusion) when TouchSizeCustomizerUI opens")
		_check(mcui.visible and bool(mcui.get("_preview_showcase")), "Live MobileControlsUI preview active during in-game customizer")

		# Verify MobileControlsUI._input ignores touches during preview showcase
		var st_ev: InputEventScreenTouch = InputEventScreenTouch.new()
		st_ev.index = 0
		st_ev.pressed = true
		st_ev.position = Vector2(180.0, 520.0)
		root.push_input(st_ev, true)
		await _wait_frames(1)
		_check(int(mcui.get("_joystick_touch_idx")) == -1, "MobileControlsUI ignores joystick touches during customizer preview")

		# Test presets visibly resize in-game MobileControlsUI buttons
		var g_compact: Button = game_tcu.find_child("CompactBtn", true, false) as Button
		var g_max: Button = game_tcu.find_child("MaxBtn", true, false) as Button
		var g_reset: Button = game_tcu.find_child("ResetBtn", true, false) as Button
		var g_done: Button = game_tcu.find_child("DoneBtn", true, false) as Button

		await _click_control(g_compact)
		await _wait_frames(2)
		var gc_crouch: float = (mcui.find_child("CrouchBtn", true, false) as Button).custom_minimum_size.y
		await _click_control(g_max)
		await _wait_frames(2)
		var gm_crouch: float = (mcui.find_child("CrouchBtn", true, false) as Button).custom_minimum_size.y
		print("INFO [In-Game Customizer Resize]: crouch %.1f -> %.1f" % [gc_crouch, gm_crouch])
		_check(gm_crouch > gc_crouch + 15.0, "In-game Customizer presets visibly resize MobileControlsUI")

		# DoneBtn closes customizer and restores PauseMenu SettingsPanel (zero soft-lock!)
		await _click_control(g_reset)
		await _click_control(g_done)
		_check(not game_tcu.visible and pause_menu.visible and pm_set_panel.visible, "In-game Customizer DoneBtn restores PauseMenu SettingsPanel (no soft-lock)")

	paused = false
	root.remove_child(game)
	game.queue_free()
	gm.call("set_mobile_preview_mode", false)
	await _wait_frames(2)

	print("=== VERIFY_MOBILE_SETTINGS_CUSTOMIZER %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
