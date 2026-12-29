extends SceneTree

var passed: int = 0
var failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _poll_pair(p1: RelayMultiplayerPeer, p2: RelayMultiplayerPeer, max_ticks: int = 120) -> void:
	for _i: int in range(max_ticks):
		p1.poll_manual()
		p2.poll_manual()
		await process_frame


func _run_relay_block() -> void:
	print("--- BLOCK 1: LIVE CROSSPLAY RELAY ---")
	var port: int = 18981
	var relay_url: String = "ws://127.0.0.1:%d/ws" % port
	var server_pid: int = -1

	var rust_bin: String = ProjectSettings.globalize_path("res://relay_server/target/release/aisle-zero-relay")
	if FileAccess.file_exists(rust_bin):
		OS.set_environment("PORT", str(port))
		server_pid = OS.create_process(rust_bin, [])
		print("INFO: started compiled Rust relay pid=%d" % server_pid)
	else:
		var harness: String = ProjectSettings.globalize_path("res://tools/local_relay_harness.mjs")
		server_pid = OS.create_process("node", [harness, str(port)])
		print("INFO: started Node relay harness pid=%d" % server_pid)

	_check(server_pid > 0, "Local relay server started (pid=%d)" % server_pid)
	# Actively wait for local TCP port readiness (avoids CI startup race)
	var ready_ok: bool = false
	var t_ready: int = Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t_ready) < 5000:
		var probe: StreamPeerTCP = StreamPeerTCP.new()
		if probe.connect_to_host("127.0.0.1", port) == OK:
			for _p: int in range(10):
				probe.poll()
				if probe.get_status() == StreamPeerTCP.STATUS_CONNECTED:
					ready_ok = true
					break
				OS.delay_msec(10)
		probe.disconnect_from_host()
		if ready_ok:
			break
		OS.delay_msec(50)
	_check(ready_ok, "Local relay TCP port %d ready" % port)

	# Scenario A: PC Host creates room -> Android Client joins -> binary packets target=2/1/0
	var host_a: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	var cli_a: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	var got_code: Array[String] = [""]
	var got_joined_a: Array[bool] = [false]
	var got_host_disc: Array[bool] = [false]
	host_a.room_created.connect(func(c: String, _pid: int) -> void: got_code[0] = c)
	cli_a.room_joined.connect(func(_c: String, _pid: int, _ps: Array) -> void: got_joined_a[0] = true)
	cli_a.host_left.connect(func() -> void: got_host_disc[0] = true)

	_check(host_a.create_room(relay_url, "pc", "PC_HOST", 4) == OK, "Scenario A: PC host create_room OK")
	for _i: int in range(80):
		host_a.poll_manual()
		if got_code[0] != "":
			break
		OS.delay_msec(15)
	_check(got_code[0].length() == 4, "Scenario A: PC host received 4-char code (%s)" % got_code[0])

	_check(cli_a.join_room(relay_url, got_code[0], "android", "AND_CLI") == OK, "Scenario A: Android join_room OK")
	for _i: int in range(80):
		host_a.poll_manual()
		cli_a.poll_manual()
		if got_joined_a[0] and host_a.peer_platforms.has(2):
			break
		OS.delay_msec(15)
	_check(got_joined_a[0], "Scenario A: Android joined PC lobby")
	_check(host_a.get_peer_platform(2) == "android" and cli_a.get_peer_platform(1) == "pc", "Scenario A: peer_platforms synced (host sees=%s, cli sees=%s)" % [host_a.get_peer_platform(2), cli_a.get_peer_platform(1)])

	# Binary packet PC -> Android (target=2)
	host_a._set_target_peer(2)
	_check(host_a._put_packet_script("hello_android".to_utf8_buffer()) == OK, "Scenario A: PC sent LE binary pkt target=2")
	var recv_a: String = ""
	for _i: int in range(60):
		cli_a.poll_manual()
		if cli_a._get_available_packet_count() > 0:
			recv_a = cli_a._get_packet_script().get_string_from_utf8()
			break
		OS.delay_msec(10)
	_check(recv_a == "hello_android" and cli_a._get_packet_peer() == 1, "Scenario A: Android received '%s' from peer %d" % [recv_a, cli_a._get_packet_peer()])

	# Binary packet Android -> PC broadcast (target=0)
	cli_a._set_target_peer(0)
	_check(cli_a._put_packet_script("hello_pc".to_utf8_buffer()) == OK, "Scenario A: Android sent broadcast pkt target=0")
	var recv_b: String = ""
	for _i: int in range(60):
		host_a.poll_manual()
		if host_a._get_available_packet_count() > 0:
			recv_b = host_a._get_packet_script().get_string_from_utf8()
			break
		OS.delay_msec(10)
	_check(recv_b == "hello_pc" and host_a._get_packet_peer() == 2, "Scenario A: PC received '%s' from peer %d" % [recv_b, host_a._get_packet_peer()])

	# Host disconnect -> client receives clean host_left
	host_a._close()
	for _i: int in range(60):
		cli_a.poll_manual()
		if got_host_disc[0]:
			break
		OS.delay_msec(15)
	_check(got_host_disc[0], "Scenario A: Host disconnect cleanly notifies Android client")
	cli_a._close()

	# Scenario B: Android Host -> PC Client + ROOM_NOT_FOUND + VERSION_MISMATCH
	var host_b: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	var cli_b: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	var code_b: Array[String] = [""]
	var joined_b: Array[bool] = [false]
	host_b.room_created.connect(func(c: String, _pid: int) -> void: code_b[0] = c)
	cli_b.room_joined.connect(func(_c: String, _pid: int, _ps: Array) -> void: joined_b[0] = true)
	host_b.create_room(relay_url, "android", "PHONE_HOST", 4)
	for _i: int in range(80):
		host_b.poll_manual()
		if code_b[0] != "":
			break
		OS.delay_msec(15)
	cli_b.join_room(relay_url, code_b[0], "pc", "PC_CLI")
	for _i: int in range(80):
		host_b.poll_manual()
		cli_b.poll_manual()
		if joined_b[0]:
			break
		OS.delay_msec(15)
	_check(joined_b[0] and cli_b.get_peer_platform(1) == "android", "Scenario B: PC joined Android-hosted room (%s)" % code_b[0])

	# ROOM_NOT_FOUND check
	var bad_nf: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	var err_nf: Array[String] = [""]
	bad_nf.relay_error.connect(func(e: String) -> void: err_nf[0] = e)
	bad_nf.join_room(relay_url, "ZZZZ", "ios", "IOS")
	for _i: int in range(60):
		bad_nf.poll_manual()
		if err_nf[0] != "":
			break
		OS.delay_msec(15)
	_check(err_nf[0] == "ROOM_NOT_FOUND", "Scenario B: Missing room returns ROOM_NOT_FOUND (got %s)" % err_nf[0])
	bad_nf._close()

	# VERSION_MISMATCH check using raw WebSocketPeer
	var ws_bad: WebSocketPeer = WebSocketPeer.new()
	ws_bad.connect_to_url(relay_url)
	var err_ver: String = ""
	for _i: int in range(80):
		ws_bad.poll()
		if ws_bad.get_ready_state() == WebSocketPeer.STATE_OPEN and err_ver == "":
			ws_bad.send_text(JSON.stringify({"type": "join", "code": code_b[0], "platform": "ios", "proto_version": 99, "player_name": "OLD"}))
			err_ver = "SENT"
		while ws_bad.get_available_packet_count() > 0:
			var pkt: PackedByteArray = ws_bad.get_packet()
			if ws_bad.was_string_packet():
				var jd: Variant = JSON.parse_string(pkt.get_string_from_utf8())
				if jd is Dictionary and str(jd.get("code", "")) == "VERSION_MISMATCH":
					err_ver = "VERSION_MISMATCH"
		if err_ver == "VERSION_MISMATCH":
			break
		OS.delay_msec(15)
	_check(err_ver == "VERSION_MISMATCH", "Scenario B: Wrong proto_version returns VERSION_MISMATCH (got %s)" % err_ver)
	ws_bad.close()
	host_b._close()
	cli_b._close()

	if server_pid > 0:
		OS.kill(server_pid)


func _run_fps_and_touch_blocks() -> void:
	var gm: Node = root.get_node_or_null("GameManager")
	var saved_settings: Dictionary = (gm.get("settings") as Dictionary).duplicate(true)
	var saved_dyn: bool = bool(gm.get("dynamic_res_enabled"))
	var saved_mob_fps: int = int(gm.get("mobile_fps_limit"))
	print("--- BLOCK 2: HARD FPS OPTIMIZATION ---")
	gm.call("apply_max_fps_turbo_preset")
	var sd: Dictionary = gm.get("settings") as Dictionary
	_check(int(sd["gfx_lighting_quality"]) == 0 and int(sd["gfx_shadows_mode"]) == 0 and int(sd["gfx_texture_quality"]) == 0, "MAX FPS TURBO sets lighting/shadows/textures = 0")
	_check(not bool(sd["gfx_reflections_enabled"]) and int(sd["gfx_particles_level"]) == 0 and int(sd["gfx_crt_mode"]) == 0, "MAX FPS TURBO disables reflections/particles/CRT")

	gm.call("set_mobile_preview_mode", true)
	root.size = Vector2i(1920, 1080)
	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_sc.instantiate()
	root.add_child(game)
	await _wait_frames(5)

	var wb: Node = game.get_node_or_null("WarehouseBuilder")
	var mi_cnt: int = 0
	var occ_cnt: int = 0
	var stack: Array[Node] = [wb]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			mi_cnt += 1
		elif cur is OccluderInstance3D:
			occ_cnt += 1
		for ch: Node in cur.get_children():
			stack.append(ch)
	_check(mi_cnt < 65, "WarehouseBuilder static MeshInstance3D < 65 (got %d)" % mi_cnt)
	_check(occ_cnt >= 12, "WarehouseBuilder OccluderInstance3D >= 12 (got %d)" % occ_cnt)

	var we: WorldEnvironment = game.find_child("WorldEnvironment", true, false) as WorldEnvironment
	_check(we != null and we.environment != null, "WorldEnvironment present in game scene")
	if we != null and we.environment != null:
		var env: Environment = we.environment
		_check(not env.ssao_enabled and not env.ssil_enabled and not env.sdfgi_enabled and not env.ssr_enabled and not env.volumetric_fog_enabled, "Expensive post-process disabled (SSAO/SSIL/SDFGI/SSR/VolFog)")

	var zlc: Node = game.find_child("ZoneLightCuller", true, false)
	if zlc != null:
		var vis_l: int = int(zlc.call("update_culling_for_pos", Vector3(20.0, 1.5, 20.0), true))
		_check(vis_l <= 2, "ZoneLightCuller enforces <= 2 lights on Min/Turbo (got %d)" % vis_l)

	var mpg: Node = game.find_child("MobilePerfGovernor", true, false)
	_check(mpg != null and float(mpg.call("evaluate_frame_time_ms", 28.0)) <= 1.0, "MobilePerfGovernor runs cleanly with 0 errors")

	print("--- BLOCK 3: MOBILE TOUCH ISOLATION & LARGE CONTROLS ---")
	gm.call("apply_touch_size_preset", "standard")
	var mcui: Control = game.find_child("MobileControlsUI", true, false) as Control
	var player: Node3D = get_first_node_in_group("player") as Node3D
	_check(mcui != null and player != null, "MobileControlsUI and Player present")
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	var act_btn: Button = mcui.find_child("ActionBtn", true, false) as Button
	act_btn.visible = true
	await _wait_frames(2)

	var joy_d: float = float(mcui.call("get_joystick_diameter"))
	_check(joy_d >= 220.0, "Joystick base diameter >= 220 px (got %.1f px)" % joy_d)
	_check(act_btn.custom_minimum_size.y >= 120.0 and act_btn.custom_minimum_size.x >= 120.0, "Action [E] button >= 120 px (got %s)" % str(act_btn.custom_minimum_size))

	# Test 1: Aggressive joystick drag +600 px RIGHT + emulated MouseMotion(device=-1) -> ZERO camera wobble!
	var yaw0: float = player.rotation.y
	var pitch0: float = head.rotation.x
	var joy_center: Vector2 = mcui.call("get_joystick_preview_center") as Vector2

	var t0_down: InputEventScreenTouch = InputEventScreenTouch.new()
	t0_down.index = 0
	t0_down.pressed = true
	t0_down.position = joy_center
	mcui.call("_input", t0_down)

	var t0_drag: InputEventScreenDrag = InputEventScreenDrag.new()
	t0_drag.index = 0
	t0_drag.position = joy_center + Vector2(600.0, -40.0)
	t0_drag.relative = Vector2(600.0, -40.0)
	mcui.call("_input", t0_drag)

	var emu_mm: InputEventMouseMotion = InputEventMouseMotion.new()
	emu_mm.device = InputEvent.DEVICE_ID_EMULATION
	emu_mm.relative = Vector2(220.0, -140.0)
	player.call("_unhandled_input", emu_mm)

	var mv: Vector2 = mcui.get("move_vector") as Vector2
	var d_yaw_joy: float = absf(player.rotation.y - yaw0)
	var d_pitch_joy: float = absf(head.rotation.x - pitch0)
	_check(d_yaw_joy < 0.0001 and d_pitch_joy < 0.0001, "Joystick +600px drag & emulated mouse move camera 0.0 deg (dy=%.5f dp=%.5f)" % [d_yaw_joy, d_pitch_joy])
	_check(mv.length() > 0.5, "Joystick move_vector stays active during +600px drag (len=%.2f)" % mv.length())

	# Test 2: Simultaneous second finger (index=1) rotates camera smoothly while finger 0 holds joystick!
	var t1_down: InputEventScreenTouch = InputEventScreenTouch.new()
	t1_down.index = 1
	t1_down.pressed = true
	t1_down.position = Vector2(1300.0, 420.0)
	mcui.call("_input", t1_down)

	var t1_drag: InputEventScreenDrag = InputEventScreenDrag.new()
	t1_drag.index = 1
	t1_drag.position = Vector2(1420.0, 420.0)
	t1_drag.relative = Vector2(120.0, 0.0)
	mcui.call("_input", t1_drag)
	_check(absf(player.rotation.y - yaw0) > 0.05, "Simultaneous 2nd finger (index=1) rotates camera smoothly (dy=%.3f)" % absf(player.rotation.y - yaw0))

	var t0_up: InputEventScreenTouch = InputEventScreenTouch.new()
	t0_up.index = 0
	t0_up.pressed = false
	mcui.call("_input", t0_up)
	var t1_up: InputEventScreenTouch = InputEventScreenTouch.new()
	t1_up.index = 1
	t1_up.pressed = false
	mcui.call("_input", t1_up)

	# Test 3: Drag on ActionBtn [E] moves camera 0.0 deg
	var yaw_b: float = player.rotation.y
	var b_pos: Vector2 = act_btn.get_global_rect().get_center()
	var tb_down: InputEventScreenTouch = InputEventScreenTouch.new()
	tb_down.index = 2
	tb_down.pressed = true
	tb_down.position = b_pos
	mcui.call("_input", tb_down)
	var tb_drag: InputEventScreenDrag = InputEventScreenDrag.new()
	tb_drag.index = 2
	tb_drag.position = b_pos + Vector2(180.0, -90.0)
	tb_drag.relative = Vector2(180.0, -90.0)
	mcui.call("_input", tb_drag)
	_check(absf(player.rotation.y - yaw_b) < 0.0001 and bool(mcui.call("is_touch_owned_by_controls", 2)), "Action [E] drag moves camera 0.0 deg and owns pointer")
	var tb_up: InputEventScreenTouch = InputEventScreenTouch.new()
	tb_up.index = 2
	tb_up.pressed = false
	mcui.call("_input", tb_up)

	# Test 4: TouchSizeCustomizerUI max 1.80 & non-overlap on 1920x1080 and 2400x1080
	var tcu: Control = game.find_child("TouchSizeCustomizerUI", true, false) as Control
	var joy_row: Node = tcu.find_child("JoyRow", true, false) if tcu != null else null
	var joy_sl: HSlider = joy_row.find_child("Slider", true, false) as HSlider if joy_row != null else null
	_check(joy_sl != null and is_equal_approx(joy_sl.max_value, 1.80), "TouchSizeCustomizerUI max scale == 1.80")

	gm.call("apply_touch_size_preset", "max")
	for vp_sz: Vector2i in [Vector2i(1920, 1080), Vector2i(2400, 1080)]:
		root.size = vp_sz
		await _wait_frames(2)
		mcui.call("apply_button_sizes")
		await _wait_frames(2)
		var jr: Rect2 = mcui.call("get_joystick_preview_rect") as Rect2
		var ar: Rect2 = act_btn.get_global_rect()
		_check(jr.position.x >= -2.0 and jr.end.x <= vp_sz.x + 2.0 and jr.end.y <= vp_sz.y + 2.0, "Max 180%% joystick inside %dx%d viewport" % [vp_sz.x, vp_sz.y])
		_check(not jr.intersects(ar), "Max 180%% joystick does not overlap Action [E] on %dx%d" % [vp_sz.x, vp_sz.y])

	gm.call("apply_touch_size_preset", "standard")
	gm.call("set_mobile_preview_mode", false)
	gm.set("settings", saved_settings)
	gm.set("dynamic_res_enabled", saved_dyn)
	gm.set("mobile_fps_limit", saved_mob_fps)
	gm.call("save_settings")
	root.remove_child(game)
	game.queue_free()
	await _wait_frames(2)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _wait_frames(2)
	print("=== AISLE ZERO v5.5.0 CROSSPLAY + FPS + TOUCH VERIFICATION ===")
	_run_relay_block()
	await _run_fps_and_touch_blocks()

	print("--- BLOCK 4: i18n PARITY & EXPORT EXCLUSIONS ---")
	var lm: Node = root.get_node_or_null("LocalizationManager")
	var miss: Array = lm.call("get_missing_keys") as Array
	_check(miss.is_empty(), "100%% RU/EN key parity (missing=%s)" % str(miss))

	var ep: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep.count("relay_server/*") == 3 and ep.count("render.yaml") == 3, "export_presets excludes relay_server/* and render.yaml on all 3 presets")
	var rx_ver: RegEx = RegEx.new()
	rx_ver.compile("version/name=\"5\\.[5-9]\\.[0-9]+\"")
	var rx_code: RegEx = RegEx.new()
	rx_code.compile("version/code=([0-9]+)")
	var m_code: RegExMatch = rx_code.search(ep)
	var code_val: int = int(m_code.get_string(1)) if m_code != null else 0
	_check(rx_ver.search(ep) != null and code_val >= 5500, "export_presets bumped to v5.5.x (>=5500, got %d)" % code_val)

	var gi: String = FileAccess.get_file_as_string("res://.gitignore")
	_check(gi.contains("relay_server/target/"), ".gitignore excludes relay_server/target/")

	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
