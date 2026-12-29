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


func _get_max_scroll(sc: ScrollContainer, list_node: Control) -> int:
	var vb: VScrollBar = sc.get_v_scroll_bar()
	var m: int = 0
	if vb != null:
		m = maxi(0, int(ceil(vb.max_value - vb.page)))
	if m <= 0 and list_node != null:
		m = maxi(0, int(ceil(list_node.size.y - sc.size.y)))
	return m


func _get_ctrl_center_in_viewport(ctrl: Control) -> Vector2:
	return ctrl.get_global_transform_with_canvas() * (ctrl.size * 0.5)


func _check_overlay_ignore(node: Node, label: String, bad: Array) -> void:
	if node == null:
		return
	if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		bad.append("%s/%s(mf=%d)" % [label, node.name, (node as Control).mouse_filter])
	for ch: Node in node.get_children():
		_check_overlay_ignore(ch, label, bad)


func _check_list_mouse_filters(node: Node, bad: Array) -> int:
	var hmb_cnt: int = 0
	if node is Button:
		var b: Button = node as Button
		if b.mouse_filter != Control.MOUSE_FILTER_PASS:
			bad.append("BTN:%s(mf=%d)" % [b.name, b.mouse_filter])
		var scr: Script = b.get_script() as Script
		if scr != null and scr.resource_path.ends_with("horror_menu_button.gd"):
			hmb_cnt += 1
			for ch: Node in b.find_children("*", "Control", true, false):
				var cc: Control = ch as Control
				if cc.mouse_filter != Control.MOUSE_FILTER_IGNORE:
					bad.append("HMB_CHILD:%s/%s(mf=%d)" % [b.name, cc.name, cc.mouse_filter])
			return hmb_cnt
	elif node is Control:
		var c: Control = node as Control
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			bad.append("DECOR:%s(mf=%d)" % [c.name, c.mouse_filter])
	for ch: Node in node.get_children():
		hmb_cnt += _check_list_mouse_filters(ch, bad)
	return hmb_cnt


func _push_mouse_btn(pos: Vector2, btn_idx: MouseButton, pressed: bool) -> void:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = btn_idx
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev, true)


func _push_touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = pressed
	ev.position = pos
	root.push_input(ev, true)


func _push_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev: InputEventScreenDrag = InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	root.push_input(ev, true)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== AISLE ZERO MAIN MENU SCROLL & CLICK VERIFICATION ===")

	var gm: Node = root.get_node_or_null("GameManager")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	_check(gm != null and lm != null, "Autoloads GameManager & LocalizationManager present")

	var menu_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	_check(menu_scene != null, "Loaded res://scenes/main_menu.tscn")

	# CHECK 1: Geometry & overflow across Mobile 1280x720, PC 1280x720, PC 1920x1080
	var configs: Array[Dictionary] = [
		{"label": "MOBILE_1280x720", "mobile": true, "size": Vector2i(1280, 720)},
		{"label": "PC_1280x720", "mobile": false, "size": Vector2i(1280, 720)},
		{"label": "PC_1920x1080", "mobile": false, "size": Vector2i(1920, 1080)},
	]
	for cfg: Dictionary in configs:
		var lbl: String = str(cfg["label"])
		var mob: bool = bool(cfg["mobile"])
		var sz: Vector2i = cfg["size"] as Vector2i
		gm.call("set_mobile_preview_mode", mob)
		root.size = sz
		var menu: Node = menu_scene.instantiate()
		root.add_child(menu)
		await _wait_frames(4)

		var sc: ScrollContainer = menu.find_child("MenuScrollContainer", true, false) as ScrollContainer
		var list_n: VBoxContainer = menu.find_child("MenuButtonsList", true, false) as VBoxContainer
		var hint_btn: Button = menu.find_child("ScrollDownHintButton", true, false) as Button
		var vp_sz: Vector2 = root.get_visible_rect().size
		var max_s: int = _get_max_scroll(sc, list_n) if (sc != null and list_n != null) else 0
		print("INFO [%s]: vp=%.0fx%.0f scroll_h=%.1f list_h=%.1f max_scroll=%d hint_vis=%s" % [
			lbl, vp_sz.x, vp_sz.y,
			sc.size.y if sc != null else -1.0,
			list_n.size.y if list_n != null else -1.0,
			max_s,
			str(hint_btn.visible if hint_btn != null else false)
		])
		_check(sc != null and list_n != null and hint_btn != null, "%s has MenuScrollContainer + MenuButtonsList + ScrollDownHintButton" % lbl)
		if sc != null and list_n != null:
			_check(sc.size.y < vp_sz.y and sc.size.y > 150.0, "%s scroll height bounded (%.1f < %.1f)" % [lbl, sc.size.y, vp_sz.y])
			_check(list_n.size.y > sc.size.y and max_s > 0, "%s overflows & scrollable (list=%.1f > scroll=%.1f, max=%d)" % [lbl, list_n.size.y, sc.size.y, max_s])
			_check(sc.size_flags_vertical == Control.SIZE_EXPAND_FILL and sc.clip_contents, "%s MenuScrollContainer EXPAND_FILL + clip_contents" % lbl)
			_check(list_n.size_flags_vertical == Control.SIZE_SHRINK_BEGIN, "%s MenuButtonsList SIZE_SHRINK_BEGIN" % lbl)

			var bad_ov: Array = []
			for op: String in ["CrtLayer/CrtRect", "CrtLayer/MobileCrtTextureRect", "CctvOverlay/OverlayRoot", "ScreenAtmosphereLayer/AtmosphereRoot", "UI/Root/AchievementToast"]:
				_check_overlay_ignore(menu.get_node_or_null(op), op, bad_ov)
			_check(bad_ov.is_empty(), "%s overlays all MOUSE_FILTER_IGNORE (bad=%s)" % [lbl, str(bad_ov)])

			var bad_mf: Array = []
			var hmb_cnt: int = _check_list_mouse_filters(list_n, bad_mf)
			_check(hmb_cnt >= 8 and bad_mf.is_empty(), "%s list buttons PASS & HMB children IGNORE (hmb=%d bad=%s)" % [lbl, hmb_cnt, str(bad_mf)])

		root.remove_child(menu)
		menu.queue_free()
		await _wait_frames(2)

	# CHECK 2: PC Mouse Wheel over button inside MenuScrollContainer
	gm.call("set_mobile_preview_mode", false)
	root.size = Vector2i(1280, 720)
	var pc_menu: Node = menu_scene.instantiate()
	root.add_child(pc_menu)
	await _wait_frames(4)
	var pc_sc: ScrollContainer = pc_menu.find_child("MenuScrollContainer", true, false) as ScrollContainer
	var pc_list: VBoxContainer = pc_menu.find_child("MenuButtonsList", true, false) as VBoxContainer
	var pc_hint: Button = pc_menu.find_child("ScrollDownHintButton", true, false) as Button
	var pc_start: Button = pc_menu.find_child("StartButton", true, false) as Button
	var start_center: Vector2 = _get_ctrl_center_in_viewport(pc_start)
	pc_sc.scroll_vertical = 0
	await _wait_frames(2)

	_push_mouse_btn(start_center, MOUSE_BUTTON_WHEEL_DOWN, true)
	await _wait_frames(2)
	var wheel_down_val: int = pc_sc.scroll_vertical
	_check(wheel_down_val > 0, "PC wheel down over StartButton increases scroll_vertical (%d)" % wheel_down_val)

	_push_mouse_btn(start_center, MOUSE_BUTTON_WHEEL_UP, true)
	await _wait_frames(2)
	var wheel_up_val: int = pc_sc.scroll_vertical
	_check(wheel_up_val < wheel_down_val, "PC wheel up over StartButton decreases scroll_vertical (%d -> %d)" % [wheel_down_val, wheel_up_val])

	# CHECK 4a: Clicking ScrollDownHintButton advances scroll
	pc_sc.scroll_vertical = 0
	await _wait_frames(2)
	_check(pc_hint.visible, "ScrollDownHintButton visible at top when scrollable")
	pc_hint.emit_signal("pressed")
	await create_timer(0.35).timeout
	await _wait_frames(2)
	var hint_after: int = pc_sc.scroll_vertical
	_check(hint_after >= 100, "ScrollDownHintButton click scrolls down (%d)" % hint_after)

	# CHECK 4b: Scroll to max -> QuitButton fully inside visible rect & hint hidden
	var pc_max: int = _get_max_scroll(pc_sc, pc_list)
	pc_sc.scroll_vertical = pc_max
	await _wait_frames(3)
	var pc_quit: Button = pc_menu.find_child("QuitButton", true, false) as Button
	var sc_rect: Rect2 = pc_sc.get_global_rect()
	var quit_rect: Rect2 = pc_quit.get_global_rect()
	var inside_ok: bool = quit_rect.position.y >= sc_rect.position.y - 2.0 and quit_rect.end.y <= sc_rect.end.y + 2.0
	_check(inside_ok, "QuitButton fully visible at max scroll (quit=[%.1f..%.1f] in sc=[%.1f..%.1f])" % [quit_rect.position.y, quit_rect.end.y, sc_rect.position.y, sc_rect.end.y])
	_check(not pc_hint.visible, "ScrollDownHintButton hidden at bottom (scroll=%d max=%d)" % [pc_sc.scroll_vertical, pc_max])

	# CHECK 5: Clean mouse click on SettingsButton opens SettingsPanel
	var hmb_script: Script = load("res://scripts/ui/horror_menu_button.gd") as Script
	hmb_script.set("suppress_press_until_msec", 0)
	var pc_settings_btn: Button = pc_menu.find_child("SettingsButton", true, false) as Button
	var pc_settings_panel: PanelContainer = pc_menu.find_child("SettingsPanel", true, false) as PanelContainer
	pc_sc.ensure_control_visible(pc_settings_btn)
	await _wait_frames(3)
	var set_center: Vector2 = _get_ctrl_center_in_viewport(pc_settings_btn)
	_check(not pc_settings_panel.visible, "SettingsPanel initially hidden")
	_push_mouse_btn(set_center, MOUSE_BUTTON_LEFT, true)
	await _wait_frames(1)
	_push_mouse_btn(set_center, MOUSE_BUTTON_LEFT, false)
	await _wait_frames(2)
	_check(pc_settings_panel.visible, "Clean click on SettingsButton opens SettingsPanel (pos=%s)" % str(set_center))

	root.remove_child(pc_menu)
	pc_menu.queue_free()
	await _wait_frames(2)

	# CHECK 3: Mobile Touch Swipe over HorrorMenuButton -> scrolls >= 100px, ZERO false clicks
	gm.call("set_mobile_preview_mode", true)
	root.size = Vector2i(1280, 720)
	var mob_menu: Node = menu_scene.instantiate()
	root.add_child(mob_menu)
	await _wait_frames(4)
	var mob_sc: ScrollContainer = mob_menu.find_child("MenuScrollContainer", true, false) as ScrollContainer
	var mob_start: Button = mob_menu.find_child("StartButton", true, false) as Button
	var mob_settings_btn: Button = mob_menu.find_child("SettingsButton", true, false) as Button
	var mob_settings_panel: PanelContainer = mob_menu.find_child("SettingsPanel", true, false) as PanelContainer
	mob_sc.ensure_control_visible(mob_settings_btn)
	mob_sc.scroll_vertical = 0
	await _wait_frames(2)

	var spy: Dictionary = {"clicked": false}
	mob_start.pressed.connect(func() -> void: spy["clicked"] = true)
	mob_settings_btn.pressed.connect(func() -> void: spy["clicked"] = true)

	var touch_pos: Vector2 = _get_ctrl_center_in_viewport(mob_start)
	_push_touch(0, touch_pos, true)
	await _wait_frames(1)
	for i: int in range(5):
		var step_pos: Vector2 = touch_pos + Vector2(0.0, -36.0 * float(i + 1))
		_push_drag(0, step_pos, Vector2(0.0, -36.0))
		await _wait_frames(1)
	var end_pos: Vector2 = touch_pos + Vector2(0.0, -180.0)
	_push_touch(0, end_pos, false)
	# Also simulate emulated mouse release from touch
	_push_mouse_btn(end_pos, MOUSE_BUTTON_LEFT, false)
	await _wait_frames(2)

	var swipe_val: int = mob_sc.scroll_vertical
	_check(swipe_val >= 100, "Mobile touch swipe up 180px over button scrolls >=100px (got %d)" % swipe_val)
	_check(not bool(spy["clicked"]) and not mob_settings_panel.visible, "Mobile swipe produces ZERO accidental button presses (clicked=%s)" % str(spy["clicked"]))

	print("INFO [METRICS]: wheel_down=%d wheel_up=%d hint_after=%d max_scroll=%d swipe_val=%d" % [
		wheel_down_val, wheel_up_val, hint_after, pc_max, swipe_val
	])

	root.remove_child(mob_menu)
	mob_menu.queue_free()
	gm.call("set_mobile_preview_mode", false)
	await _wait_frames(2)

	print("=== VERIFY_MAIN_MENU_SCROLL %s (checks=%d, failures=%d) ===" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
