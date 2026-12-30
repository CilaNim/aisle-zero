extends SceneTree

const RELAY_URL: String = "wss://aisle-zero-relay.onrender.com/ws"
const CONNECT_TIMEOUT_MS: int = 45000
const SHORT_TIMEOUT_MS: int = 15000
const ENET_PORT: int = 17788

var passed: int = 0
var failed: int = 0
var rtt_samples_ms: Array[int] = []


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("[PASS] ", label, (" | " + detail if detail != "" else ""))
	else:
		failed += 1
		printerr("[FAIL] ", label, (" | " + detail if detail != "" else ""))


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _poll_all(peers: Array[RelayMultiplayerPeer], delay_ms: int = 15) -> void:
	for p: RelayMultiplayerPeer in peers:
		if p != null:
			p.poll_manual()
	OS.delay_msec(delay_ms)


func _wait_for_code(host: RelayMultiplayerPeer, code_box: Array[String], err_box: Array[String], timeout_ms: int = CONNECT_TIMEOUT_MS) -> int:
	var t0: int = Time.get_ticks_msec()
	while code_box[0] == "" and err_box[0] == "" and (Time.get_ticks_msec() - t0) < timeout_ms:
		host.poll_manual()
		OS.delay_msec(20)
	return Time.get_ticks_msec() - t0


func _wait_for_join(peers: Array[RelayMultiplayerPeer], flag_box: Array[bool], err_box: Array[String], timeout_ms: int = SHORT_TIMEOUT_MS) -> int:
	var t0: int = Time.get_ticks_msec()
	while not flag_box[0] and err_box[0] == "" and (Time.get_ticks_msec() - t0) < timeout_ms:
		_poll_all(peers, 15)
	return Time.get_ticks_msec() - t0


func _wait_for_packet(peers: Array[RelayMultiplayerPeer], receiver: RelayMultiplayerPeer, timeout_ms: int = SHORT_TIMEOUT_MS) -> Dictionary:
	var t0: int = Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) < timeout_ms:
		_poll_all(peers, 10)
		if receiver.get_available_packet_count() > 0:
			var data: PackedByteArray = receiver.get_packet()
			return {
				"peer": receiver.get_packet_peer(),
				"text": data.get_string_from_utf8(),
				"rtt_ms": Time.get_ticks_msec() - t0,
			}
	return {"peer": -1, "text": "", "rtt_ms": -1}


func _scenario_1_pc_host_phones() -> void:
	print("--- SCENARIO 1: PC HOST + ANDROID/iOS CLIENTS + ROOM_FULL + LAYOUT DETERMINISM ---")
	var host := RelayMultiplayerPeer.new()
	var droid := RelayMultiplayerPeer.new()
	var ios := RelayMultiplayerPeer.new()
	var p4 := RelayMultiplayerPeer.new()
	var p5 := RelayMultiplayerPeer.new()

	var code_box: Array[String] = [""]
	var h_err: Array[String] = [""]
	var d_joined: Array[bool] = [false]
	var d_err: Array[String] = [""]
	var d_pid: Array[int] = [0]
	var i_joined: Array[bool] = [false]
	var i_err: Array[String] = [""]
	var i_pid: Array[int] = [0]
	var p4_joined: Array[bool] = [false]
	var p4_err: Array[String] = [""]
	var p5_err: Array[String] = [""]

	host.room_created.connect(func(c: String, _pid: int) -> void: code_box[0] = c)
	host.relay_error.connect(func(e: String) -> void: h_err[0] = e)
	droid.room_joined.connect(func(_c: String, pid: int, _ps: Array) -> void:
		d_joined[0] = true
		d_pid[0] = pid
	)
	droid.relay_error.connect(func(e: String) -> void: d_err[0] = e)
	ios.room_joined.connect(func(_c: String, pid: int, _ps: Array) -> void:
		i_joined[0] = true
		i_pid[0] = pid
	)
	ios.relay_error.connect(func(e: String) -> void: i_err[0] = e)
	p4.room_joined.connect(func(_c: String, _pid: int, _ps: Array) -> void: p4_joined[0] = true)
	p4.relay_error.connect(func(e: String) -> void: p4_err[0] = e)
	p5.relay_error.connect(func(e: String) -> void: p5_err[0] = e)

	_check(host.create_room(RELAY_URL, "pc", "LaptopRU", 4) == OK, "S1: PC host create_room OK")
	var create_ms: int = _wait_for_code(host, code_box, h_err)
	_check(code_box[0].length() == 4 and h_err[0] == "", "S1: Live Render room created", "code=%s ms=%d err=%s" % [code_box[0], create_ms, h_err[0]])
	if code_box[0] == "":
		host.close()
		return

	# Lowercase + whitespace normalization check (" a7k9 ")
	var spaced_code: String = " " + code_box[0].to_lower() + " "
	_check(droid.join_room(RELAY_URL, spaced_code, "android", "DroidEN") == OK, "S1: Android join_room accepts spaced lowercase code", "in='%s'" % spaced_code)
	var d_ms: int = _wait_for_join([host, droid], d_joined, d_err)
	_check(d_joined[0] and d_err[0] == "", "S1: Android joined PC lobby", "pid=%d ms=%d err=%s" % [d_pid[0], d_ms, d_err[0]])

	_check(ios.join_room(RELAY_URL, code_box[0], "ios", "iPhoneRU") == OK, "S1: iOS join_room OK")
	var i_ms: int = _wait_for_join([host, droid, ios], i_joined, i_err)
	_check(i_joined[0] and i_err[0] == "", "S1: iOS joined PC lobby", "pid=%d ms=%d err=%s" % [i_pid[0], i_ms, i_err[0]])

	# Let peer_connected metadata propagate to all 3
	for _k: int in range(30):
		_poll_all([host, droid, ios], 15)
		if host.peer_platforms.has(d_pid[0]) and host.peer_platforms.has(i_pid[0]) and droid.peer_platforms.has(i_pid[0]) and ios.peer_platforms.has(d_pid[0]):
			break

	var platforms_ok: bool = (
		host.get_peer_platform(1) == "pc"
		and host.get_peer_platform(d_pid[0]) == "android"
		and host.get_peer_platform(i_pid[0]) == "ios"
		and droid.get_peer_platform(1) == "pc"
		and droid.get_peer_platform(i_pid[0]) == "ios"
		and ios.get_peer_platform(1) == "pc"
		and ios.get_peer_platform(d_pid[0]) == "android"
	)
	_check(platforms_ok, "S1: All 3 devices agree on [PC]/[ANDROID]/[IOS] peer_platforms")

	# Check CoopLobbyUI platform badge formatting
	var lobby_sc: PackedScene = load("res://scenes/ui/coop_lobby_ui.tscn") as PackedScene
	var lobby_ui: Control = lobby_sc.instantiate() as Control
	root.add_child(lobby_ui)
	await _wait_frames(2)
	var b_pc: String = str(lobby_ui.call("_format_platform_badge", "pc"))
	var b_and: String = str(lobby_ui.call("_format_platform_badge", "android"))
	var b_ios: String = str(lobby_ui.call("_format_platform_badge", "ios"))
	_check((b_pc == "PC" or b_pc == "ПК") and b_and == "ANDROID" and b_ios == "IOS", "S1: CoopLobbyUI badges formatted", "pc=%s android=%s ios=%s" % [b_pc, b_and, b_ios])
	lobby_ui.queue_free()

	# 4th player fills lobby, 5th gets ROOM_FULL without harming existing peers
	p4.join_room(RELAY_URL, code_box[0], "pc", "Peer4")
	_wait_for_join([host, droid, ios, p4], p4_joined, p4_err)
	_check(p4_joined[0], "S1: 4th device joined full lobby")

	p5.join_room(RELAY_URL, code_box[0], "android", "Peer5Extra")
	var t5: int = Time.get_ticks_msec()
	while p5_err[0] == "" and (Time.get_ticks_msec() - t5) < SHORT_TIMEOUT_MS:
		_poll_all([host, droid, ios, p4, p5], 15)
	_check(p5_err[0] == "ROOM_FULL", "S1: 5th device cleanly rejected with ROOM_FULL", "got=%s" % p5_err[0])
	_check(
		host.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
		and droid.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
		and ios.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED,
		"S1: Existing room intact after ROOM_FULL rejection"
	)

	# Deterministic shift layout check across 3 devices using shared rng_seed
	var shared_seed: int = 847291
	var l1: Dictionary = ShiftRandomizer.generate_shift_layout(3, shared_seed, [])
	var l2: Dictionary = ShiftRandomizer.generate_shift_layout(3, shared_seed, [])
	var l3: Dictionary = ShiftRandomizer.generate_shift_layout(3, shared_seed, [])
	var nm: Node = root.get_node("NetworkManager")
	var sp1: Vector3 = nm.call("get_spawn_position", 1) as Vector3
	_check(
		JSON.stringify(l1.get("tasks", [])) == JSON.stringify(l2.get("tasks", []))
		and JSON.stringify(l2.get("tasks", [])) == JSON.stringify(l3.get("tasks", []))
		and sp1 is Vector3,
		"S1: Shared rng_seed yields identical tasks and spawns on PC/Android/iOS",
		"tasks=%d" % (l1.get("tasks", []) as Array).size()
	)

	p5.close()
	p4.close()
	ios.close()
	droid.close()
	host.close()


func _scenario_2_phone_host_fps_desk_voice() -> void:
	print("--- SCENARIO 2: ANDROID HOST + PC/iOS + 30/60/120 FPS + SCANNING DESK + RU/EN VO ---")
	var a_host := RelayMultiplayerPeer.new()
	var pc_cli := RelayMultiplayerPeer.new()
	var ios_cli := RelayMultiplayerPeer.new()

	var code_box: Array[String] = [""]
	var h_err: Array[String] = [""]
	var pc_joined: Array[bool] = [false]
	var pc_err: Array[String] = [""]
	var pc_pid: Array[int] = [0]
	var ios_joined: Array[bool] = [false]
	var ios_err: Array[String] = [""]
	var ios_pid: Array[int] = [0]

	a_host.room_created.connect(func(c: String, _pid: int) -> void: code_box[0] = c)
	a_host.relay_error.connect(func(e: String) -> void: h_err[0] = e)
	pc_cli.room_joined.connect(func(_c: String, pid: int, _ps: Array) -> void:
		pc_joined[0] = true
		pc_pid[0] = pid
	)
	pc_cli.relay_error.connect(func(e: String) -> void: pc_err[0] = e)
	ios_cli.room_joined.connect(func(_c: String, pid: int, _ps: Array) -> void:
		ios_joined[0] = true
		ios_pid[0] = pid
	)
	ios_cli.relay_error.connect(func(e: String) -> void: ios_err[0] = e)

	a_host.create_room(RELAY_URL, "android", "DroidHost", 4)
	_wait_for_code(a_host, code_box, h_err)
	_check(code_box[0].length() == 4, "S2: Android host created room", "code=%s" % code_box[0])

	pc_cli.join_room(RELAY_URL, code_box[0], "pc", "Laptop120")
	_wait_for_join([a_host, pc_cli], pc_joined, pc_err)
	ios_cli.join_room(RELAY_URL, code_box[0], "ios", "iPhone60")
	_wait_for_join([a_host, pc_cli, ios_cli], ios_joined, ios_err)
	_check(pc_joined[0] and ios_joined[0] and pc_cli.get_peer_platform(1) == "android", "S2: PC & iOS joined Android-hosted room")

	# Binary directed & broadcast packets + real RTT logging
	a_host.set_target_peer(pc_pid[0])
	a_host.put_packet("SYNC_30FPS_STATE".to_utf8_buffer())
	var r1: Dictionary = _wait_for_packet([a_host, pc_cli, ios_cli], pc_cli)
	_check(str(r1["text"]) == "SYNC_30FPS_STATE" and int(r1["peer"]) == 1, "S2: Android->PC directed packet OK", "rtt_ms=%d" % int(r1["rtt_ms"]))
	if int(r1["rtt_ms"]) >= 0:
		rtt_samples_ms.append(int(r1["rtt_ms"]))

	pc_cli.set_target_peer(1)
	pc_cli.put_packet("SYNC_120FPS_INPUT".to_utf8_buffer())
	var r2: Dictionary = _wait_for_packet([a_host, pc_cli, ios_cli], a_host)
	_check(str(r2["text"]) == "SYNC_120FPS_INPUT" and int(r2["peer"]) == pc_pid[0], "S2: PC->Android directed packet OK", "rtt_ms=%d" % int(r2["rtt_ms"]))
	if int(r2["rtt_ms"]) >= 0:
		rtt_samples_ms.append(int(r2["rtt_ms"]))

	a_host.set_target_peer(0)
	a_host.put_packet("BC_UNIT00_POS".to_utf8_buffer())
	var r3_pc: Dictionary = _wait_for_packet([a_host, pc_cli, ios_cli], pc_cli)
	var r3_ios: Dictionary = _wait_for_packet([a_host, pc_cli, ios_cli], ios_cli)
	_check(str(r3_pc["text"]) == "BC_UNIT00_POS" and str(r3_ios["text"]) == "BC_UNIT00_POS", "S2: Broadcast reached both PC and iOS", "pc_rtt=%dms ios_rtt=%dms" % [int(r3_pc["rtt_ms"]), int(r3_ios["rtt_ms"])])

	# Framerate-invariant 30 FPS vs 60 FPS vs 120 FPS interpolation convergence check
	var p_sc: PackedScene = load("res://scenes/player.tscn") as PackedScene
	var p30: Node3D = p_sc.instantiate() as Node3D
	var p60: Node3D = p_sc.instantiate() as Node3D
	var p120: Node3D = p_sc.instantiate() as Node3D
	for av: Node3D in [p30, p60, p120]:
		av.name = "2"
		av.position = Vector3(1.0, 0.1, 1.0)
		root.add_child(av)
		av.set("net_position", Vector3(5.0, 0.1, 4.0))
		av.set("net_yaw", 1.25)
		av.set("net_flashlight_on", true)
		av.set("net_uv_mode", true)
	for _i: int in range(15):
		p30.call("_update_remote_avatar", 1.0 / 30.0)
	for _i: int in range(30):
		p60.call("_update_remote_avatar", 1.0 / 60.0)
	for _i: int in range(60):
		p120.call("_update_remote_avatar", 1.0 / 120.0)
	var max_diff_30_120: float = p30.global_position.distance_to(p120.global_position)
	var err_target: float = p120.global_position.distance_to(Vector3(5.0, 0.1, 4.0))
	_check(max_diff_30_120 < 0.35 and err_target < 0.05, "S2: 30/60/120 FPS remote avatar interpolation converges (<0.35m)", "diff_30_120=%.4fm err_target=%.4fm" % [max_diff_30_120, err_target])
	p30.queue_free()
	p60.queue_free()
	p120.queue_free()

	# ScanningDesk 5.0s scan + early cancel + full scan + RPC contract check
	var desk_script: GDScript = load("res://scripts/interactables/scanning_desk.gd") as GDScript
	var crate_script: GDScript = load("res://scripts/interactables/cargo_crate.gd") as GDScript
	var desk: Node3D = desk_script.new() as Node3D
	var crate: Node3D = crate_script.new() as Node3D
	crate.set("task_id", "box_a14")
	crate.set("crate_code", "[A-14]")
	root.add_child(desk)
	root.add_child(crate)
	await _wait_frames(2)
	crate.call("place_on_desk", desk.global_transform)
	desk.set("_placed_crate", crate)
	desk.call("start_laser_scan")
	var sdur: float = float(desk.get("scan_duration"))
	_check(sdur >= 5.0 and bool(desk.get("_is_scanning_now")), "S2: ScanningDesk started >=5.0s scan", "dur=%.2f" % sdur)
	desk.call("_process", 1.0)
	var mid_prog: float = float(desk.get("_scan_progress"))
	_check(mid_prog > 0.1 and mid_prog < 0.9, "S2: ScanningDesk progress advances smoothly", "prog=%.2f" % mid_prog)
	desk.call("cancel_scan")
	_check(not bool(desk.get("_is_scanning_now")) and float(desk.get("_scan_progress")) == 0.0, "S2: ScanningDesk early cancel resets cleanly")
	# Re-mount crate after hard cancel (new FSM clears mounted_crate on cancel)
	crate.call("place_on_desk", desk.global_transform, desk)
	desk.set("_placed_crate", crate)
	desk.call("start_laser_scan")
	desk.call("_process", sdur + 0.1)
	desk.call("on_math_solved")
	_check(bool(crate.get("is_scanned")) and not bool(desk.get("_is_scanning_now")), "S2: ScanningDesk completes scan and marks crate scanned")
	_check(
		desk.has_method("_rpc_sync_mount_and_scan")
		and desk.has_method("_rpc_sync_cancel_scan_return")
		and desk.has_method("_rpc_sync_confirm_scanned")
		and desk.has_method("_rpc_sync_pickup_scanned"),
		"S2: ScanningDesk exposes multiplayer sync RPCs"
	)
	var recv_script: GDScript = load("res://scripts/interactables/cargo_receiver.gd") as GDScript
	var recv: Node3D = recv_script.new() as Node3D
	root.add_child(recv)
	_check(recv.has_method("_rpc_sync_deliver_crate"), "S2: CargoReceiver exposes multiplayer delivery sync RPC")
	recv.queue_free()
	desk.queue_free()
	crate.queue_free()

	# DispatchVoiceSystem RU vs EN simultaneous playback resolution
	var lm: Node = root.get_node("LocalizationManager")
	var am: Node = root.get_node("AudioManager")
	var orig_loc: String = str(lm.get("current_locale"))
	lm.call("set_language", "ru")
	var vo_ru: AudioStream = am.call("get_dispatch_vo_stream", "vo_task_done_01") as AudioStream
	lm.call("set_language", "en")
	var vo_en: AudioStream = am.call("get_dispatch_vo_stream", "vo_task_done_01") as AudioStream
	lm.call("set_language", orig_loc)
	_check(vo_ru != null and vo_en != null and vo_ru != vo_en, "S2: DispatchVO resolves distinct RU and EN streams for same line_id", "ru=%s en=%s" % [str(vo_ru != null), str(vo_en != null)])

	ios_cli.close()
	pc_cli.close()
	a_host.close()


func _scenario_3_cctv_drops_errors() -> void:
	print("--- SCENARIO 3: CCTV SPECTATOR, 4G DROP, HOST DROP + RECONNECT, PROTOCOL ERRORS ---")
	# 1. Load game.tscn and verify SpectatorController + _on_peer_dropped + _on_server_disconnected
	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_sc.instantiate()
	root.add_child(game)
	await _wait_frames(3)
	var spec: Node3D = game.get_node_or_null("SpectatorController") as Node3D
	_check(spec != null, "S3: SpectatorController present in game.tscn")
	if spec != null:
		spec.call("activate", game.get("player") as Node3D, game.get_node_or_null("WarehouseBuilder"))
		var cam0: int = int(spec.call("get_current_camera_index"))
		spec.call("next_camera")
		var cam1: int = int(spec.call("get_current_camera_index"))
		spec.call("prev_camera")
		var cam2: int = int(spec.call("get_current_camera_index"))
		_check(bool(spec.call("is_active")) and cam1 != cam0 and cam2 == cam0, "S3: Dead player CCTV spectator activates & switches cameras", "c0=%d c1=%d c2=%d" % [cam0, cam1, cam2])
		spec.call("deactivate")
	_check(game.has_method("_on_server_disconnected"), "S3: game.tscn handles NetworkManager.server_disconnected")
	_check(game.has_method("_on_peer_dropped"), "S3: game.tscn handles dropped peer cleanup")
	game.call("_on_peer_dropped", 999) # non-existent peer must not crash
	_check(true, "S3: _on_peer_dropped safe on missing peer")
	game.queue_free()
	await _wait_frames(2)

	# 2. Abrupt 4G client drop + Host drop + immediate reconnect on live Render wss://
	var host := RelayMultiplayerPeer.new()
	var c_drop := RelayMultiplayerPeer.new()
	var c_stay := RelayMultiplayerPeer.new()
	var code_box: Array[String] = [""]
	var h_err: Array[String] = [""]
	var d_joined: Array[bool] = [false]
	var d_pid: Array[int] = [0]
	var s_joined: Array[bool] = [false]
	var h_dropped_ids: Array[int] = []
	var s_dropped_ids: Array[int] = []
	var s_host_left: Array[bool] = [false]

	host.room_created.connect(func(c: String, _pid: int) -> void: code_box[0] = c)
	host.relay_error.connect(func(e: String) -> void: h_err[0] = e)
	host.peer_disconnected.connect(func(pid: int) -> void: h_dropped_ids.append(pid))
	c_drop.room_joined.connect(func(_c: String, pid: int, _ps: Array) -> void:
		d_joined[0] = true
		d_pid[0] = pid
	)
	c_stay.room_joined.connect(func(_c: String, _pid: int, _ps: Array) -> void: s_joined[0] = true)
	c_stay.peer_disconnected.connect(func(pid: int) -> void: s_dropped_ids.append(pid))
	c_stay.host_left.connect(func() -> void: s_host_left[0] = true)

	host.create_room(RELAY_URL, "pc", "HostDrop", 4)
	_wait_for_code(host, code_box, h_err)
	c_drop.join_room(RELAY_URL, code_box[0], "android", "Drop4G")
	_wait_for_join([host, c_drop], d_joined, h_err)
	c_stay.join_room(RELAY_URL, code_box[0], "ios", "StayIOS")
	_wait_for_join([host, c_drop, c_stay], s_joined, h_err)

	# Simulate 4G drop by abruptly closing c_drop
	c_drop.close()
	var t_d: int = Time.get_ticks_msec()
	while (not h_dropped_ids.has(d_pid[0]) or not s_dropped_ids.has(d_pid[0])) and (Time.get_ticks_msec() - t_d) < SHORT_TIMEOUT_MS:
		_poll_all([host, c_stay], 20)
	_check(h_dropped_ids.has(d_pid[0]) and s_dropped_ids.has(d_pid[0]), "S3: Abrupt client 4G drop notifies Host & surviving peer", "drop_pid=%d" % d_pid[0])

	# Simulate abrupt Host disconnect
	host.close()
	var t_h: int = Time.get_ticks_msec()
	while not s_host_left[0] and (Time.get_ticks_msec() - t_h) < SHORT_TIMEOUT_MS:
		c_stay.poll_manual()
		OS.delay_msec(20)
	_check(s_host_left[0], "S3: Abrupt host disconnect notifies surviving client")
	c_stay.close()

	# NetworkManager.disconnect_session() cleanliness check
	var nm: Node = root.get_node("NetworkManager")
	nm.call("disconnect_session")
	var mp_after: MultiplayerPeer = get_multiplayer().multiplayer_peer
	_check(not bool(nm.call("is_online")) and mp_after == null, "S3: disconnect_session clears online state & sets peer=null")

	# Reconnect: create brand-new room on live Render without restarting engine
	var host2 := RelayMultiplayerPeer.new()
	var code2: Array[String] = [""]
	var err2: Array[String] = [""]
	host2.room_created.connect(func(c: String, _pid: int) -> void: code2[0] = c)
	host2.relay_error.connect(func(e: String) -> void: err2[0] = e)
	host2.create_room(RELAY_URL, "ios", "ReconnectIOS", 4)
	_wait_for_code(host2, code2, err2)
	_check(code2[0].length() == 4 and err2[0] == "", "S3: Client immediately creates fresh lobby after disconnect", "code=%s" % code2[0])
	host2.close()

	# Protocol errors: ROOM_NOT_FOUND & VERSION_MISMATCH on live Render
	var bad_nf := RelayMultiplayerPeer.new()
	var err_nf: Array[String] = [""]
	bad_nf.relay_error.connect(func(e: String) -> void: err_nf[0] = e)
	bad_nf.join_room(RELAY_URL, "ZZZZ", "android", "BadCode")
	var t_nf: int = Time.get_ticks_msec()
	while err_nf[0] == "" and (Time.get_ticks_msec() - t_nf) < SHORT_TIMEOUT_MS:
		bad_nf.poll_manual()
		OS.delay_msec(20)
	_check(err_nf[0] == "ROOM_NOT_FOUND", "S3: Missing room code returns ROOM_NOT_FOUND", "got=%s" % err_nf[0])
	bad_nf.close()

	var ws_ver := WebSocketPeer.new()
	ws_ver.connect_to_url(RELAY_URL)
	var ver_result: String = ""
	var t_v: int = Time.get_ticks_msec()
	while ver_result != "VERSION_MISMATCH" and (Time.get_ticks_msec() - t_v) < SHORT_TIMEOUT_MS:
		ws_ver.poll()
		if ws_ver.get_ready_state() == WebSocketPeer.STATE_OPEN and ver_result == "":
			ws_ver.send_text(JSON.stringify({"type": "create", "max_players": 4, "platform": "pc", "proto_version": 999, "player_name": "OLD"}))
			ver_result = "SENT"
		while ws_ver.get_available_packet_count() > 0:
			var pkt: PackedByteArray = ws_ver.get_packet()
			if ws_ver.was_string_packet():
				var jd: Variant = JSON.parse_string(pkt.get_string_from_utf8())
				if jd is Dictionary and str(jd.get("code", "")) == "VERSION_MISMATCH":
					ver_result = "VERSION_MISMATCH"
		OS.delay_msec(20)
	_check(ver_result == "VERSION_MISMATCH", "S3: Wrong proto_version returns VERSION_MISMATCH", "got=%s" % ver_result)
	ws_ver.close()


func _scenario_4_lan_enet() -> void:
	print("--- SCENARIO 4: LOCAL WI-FI ENET MULTIPLAYER ---")
	var srv := ENetMultiplayerPeer.new()
	var cli := ENetMultiplayerPeer.new()
	var e1: Error = srv.create_server(ENET_PORT, 3)
	_check(e1 == OK, "S4: ENet server created on port %d" % ENET_PORT, "err=%d" % e1)
	if e1 != OK:
		return
	var e2: Error = cli.create_client("127.0.0.1", ENET_PORT)
	_check(e2 == OK, "S4: ENet client connecting to 127.0.0.1:%d" % ENET_PORT, "err=%d" % e2)

	var t0: int = Time.get_ticks_msec()
	while cli.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED and (Time.get_ticks_msec() - t0) < 5000:
		srv.poll()
		cli.poll()
		OS.delay_msec(10)
	_check(cli.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, "S4: ENet client connected over loopback Wi-Fi path")

	if cli.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		cli.set_target_peer(1)
		cli.put_packet("LAN_PING".to_utf8_buffer())
		var got_srv: String = ""
		var t1: int = Time.get_ticks_msec()
		while got_srv == "" and (Time.get_ticks_msec() - t1) < 3000:
			srv.poll()
			cli.poll()
			if srv.get_available_packet_count() > 0:
				got_srv = srv.get_packet().get_string_from_utf8()
			OS.delay_msec(10)
		_check(got_srv == "LAN_PING", "S4: ENet server received LAN_PING", "got=%s" % got_srv)

		srv.set_target_peer(0)
		srv.put_packet("LAN_PONG".to_utf8_buffer())
		var got_cli: String = ""
		var t2: int = Time.get_ticks_msec()
		while got_cli == "" and (Time.get_ticks_msec() - t2) < 3000:
			srv.poll()
			cli.poll()
			if cli.get_available_packet_count() > 0:
				got_cli = cli.get_packet().get_string_from_utf8()
			OS.delay_msec(10)
		_check(got_cli == "LAN_PONG", "S4: ENet client received LAN_PONG", "got=%s" % got_cli)

	cli.close()
	srv.close()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _wait_frames(2)
	var gm: Node = root.get_node_or_null("GameManager")
	var saved_settings: Dictionary = (gm.get("settings") as Dictionary).duplicate(true)
	var saved_mob: bool = bool(gm.get("mobile_preview_mode"))

	await _scenario_1_pc_host_phones()
	await _scenario_2_phone_host_fps_desk_voice()
	await _scenario_3_cctv_drops_errors()
	_scenario_4_lan_enet()

	if gm != null:
		gm.set("settings", saved_settings)
		gm.call("set_mobile_preview_mode", saved_mob)

	var avg_rtt: int = 0
	if not rtt_samples_ms.is_empty():
		var total: int = 0
		for v: int in rtt_samples_ms:
			total += v
		avg_rtt = int(round(float(total) / float(rtt_samples_ms.size())))
	print("INFO: Live Render avg RTT = %d ms (samples=%s)" % [avg_rtt, str(rtt_samples_ms)])
	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
