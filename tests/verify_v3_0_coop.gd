extends SceneTree

var _mode: String = "solo"
var _frame: int = 0
var _phase: String = "init"
var _failures: int = 0
var _wait: float = 0.0
var _game_node: Node = null
var _client_pid: int = 0
var _ping_received: bool = false
var _captured_received: bool = false
var _task_synced: bool = false
var _const_port: int = 17777

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		print("OK   | ", label, (" :: " + detail if detail != "" else ""))
	else:
		_failures += 1
		printerr("FAIL | ", label, (" :: " + detail if detail != "" else ""))

func _count_budget(node: Node) -> Dictionary:
	var out: Dictionary = {"mi": 0, "mmi": 0, "occ": 0, "omni_sh": 0, "spot_sh": 0, "subvp_3d": 0}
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
	elif node is SubViewport and not (node as SubViewport).disable_3d:
		out["subvp_3d"] = int(out["subvp_3d"]) + 1
	for ch: Node in node.get_children():
		var sub: Dictionary = _count_budget(ch)
		for k: Variant in out.keys():
			out[k] = int(out[k]) + int(sub[k])
	return out

func _count_wav_files() -> Dictionary:
	var d: DirAccess = DirAccess.open("res://assets/audio")
	var cnt: int = 0
	var small: int = 0
	var has_sw: bool = false
	var has_pg: bool = false
	if d != null:
		d.list_dir_begin()
		var fn: String = d.get_next()
		while fn != "":
			if not d.current_is_dir() and fn.to_lower().ends_with(".wav"):
				cnt += 1
				if fn == "cctv_switch.wav":
					has_sw = true
				elif fn == "cctv_ping.wav":
					has_pg = true
				var f: FileAccess = FileAccess.open("res://assets/audio/" + fn, FileAccess.READ)
				if f == null or f.get_length() <= 1000:
					small += 1
			fn = d.get_next()
		d.list_dir_end()
	return {"count": cnt, "small": small, "has_sw": has_sw, "has_pg": has_pg}

func _process(delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var nm: Node = root.get_node_or_null("NetworkManager")
	var gm: Node = root.get_node_or_null("GameManager")
	var tm: Node = root.get_node_or_null("TaskManager")
	var am: Node = root.get_node_or_null("AudioManager")

	if _phase == "init":
		var uargs: PackedStringArray = OS.get_cmdline_user_args()
		if "--test-host" in uargs:
			_mode = "host"
		elif "--test-client" in uargs:
			_mode = "client"
		else:
			_mode = "solo"
		var sdict: Dictionary = gm.get("settings") as Dictionary
		sdict["graphics_quality"] = 1
		print("VERIFY_V3_0 mode=", _mode)

		if _mode == "solo":
			_phase = "solo_run"
			var winfo: Dictionary = _count_wav_files()
			_check(int(winfo["count"]) == 41 and int(winfo["small"]) == 0, "Audio WAV == 41 and all > 1000 B", "count=%d small=%d" % [int(winfo["count"]), int(winfo["small"])])
			_check(bool(winfo["has_sw"]) and bool(winfo["has_pg"]), "cctv_switch.wav and cctv_ping.wav exist")
			var streams: Dictionary = am.get("_streams") as Dictionary
			_check(streams.size() == 41, "AudioManager preloaded 41 streams", "size=%d" % streams.size())
			var missing: Array = loc.call("get_missing_keys")
			_check(missing.is_empty(), "RU/EN 100% parity (0 missing)", "missing=%s" % str(missing))
			_check(not bool(nm.call("is_online")), "Solo mode starts offline")
			_check(bool(nm.call("is_authority")), "Solo mode is authority")

			# Avatar budget check
			var mf: Script = load("res://scripts/world/mesh_factory.gd")
			var av: Node3D = mf.call("create_contractor_avatar", Color("#24b8d6")) as Node3D
			var av_b: Dictionary = _count_budget(av)
			_check(int(av_b["mi"]) <= 2 and int(av_b["spot_sh"]) == 0 and int(av_b["omni_sh"]) == 0, "Contractor avatar <= 2 MI, 0 shadow lights", str(av_b))
			av.queue_free()

			gm.set("shift_level", 1)
			tm.call("configure_for_shift", 1)
			var gsc: PackedScene = load("res://scenes/game.tscn")
			_game_node = gsc.instantiate()
			root.add_child(_game_node)
			_wait = 0.0
			return false

		if _mode == "host":
			var err: Error = nm.call("host_game", _const_port, "HOST_TEST")
			_check(err == OK, "Host ENet started on port %d" % _const_port)
			nm.connect("team_cctv_ping", func(cam: String, zone: String, sender: String) -> void:
				print("HOST got CCTV ping: ", cam, " ", zone, " from ", sender)
				_ping_received = true
			)
			_wait = 0.0
			_phase = "host_wait_client"
			return false

		if _mode == "client":
			var err_c: Error = nm.call("join_game", "127.0.0.1", _const_port, "CLIENT_TEST")
			_check(err_c == OK, "Client ENet join initiated")
			tm.connect("task_updated", func(tid: String, done: bool) -> void:
				if tid == "box_a14" and done:
					print("CLIENT received task sync: box_a14=true")
					_task_synced = true
			)
			nm.connect("player_status_changed", func(pid: int, alive: bool) -> void:
				if pid == int(nm.call("get_local_peer_id")) and not alive:
					print("CLIENT notified captured -> activating CCTV")
					_captured_received = true
			)
			_wait = 0.0
			_phase = "client_wait_game"
			return false

	if _mode == "solo" and _phase == "solo_run":
		_wait += delta
		if _wait < 0.35:
			return false
		_phase = "done"
		var pr: Node = _game_node.get_node_or_null("PlayersRoot")
		_check(pr != null and pr.get_child_count() == 1, "Solo spawned 1 player in PlayersRoot")
		var spec: Node = _game_node.get_node_or_null("SpectatorController")
		_check(spec != null and int(spec.call("get_camera_count")) == 6, "SpectatorController has 6 cameras CAM-01..06")
		if spec != null:
			var pl: Node3D = pr.get_child(0) as Node3D
			var wb: Node = _game_node.get_node_or_null("WarehouseBuilder")
			spec.call("activate", pl, wb)
			_check(bool(spec.call("is_active")), "SpectatorController activates cleanly")
			var cam_ok: bool = true
			for i: int in range(6):
				spec.call("select_camera", i)
				if int(spec.call("get_current_camera_index")) != i:
					cam_ok = false
			_check(cam_ok, "SpectatorController switches CAM-01..06")
			var sb: Dictionary = _count_budget(spec)
			_check(int(sb["spot_sh"]) == 0 and int(sb["omni_sh"]) == 0 and int(sb["subvp_3d"]) == 0, "SpectatorController 0 shadow lights & 0 3D SubViewports")
			spec.call("deactivate")
			_check(not bool(spec.call("is_active")), "SpectatorController deactivates cleanly")

		var mbui: Control = _game_node.get_node_or_null("UILayer/ManualBookUI") as Control
		mbui.call("open_manual", 0)
		_check(paused, "Solo ManualBookUI still pauses tree")
		mbui.call("close_manual")
		_check(not paused, "Solo ManualBookUI closes & unpauses")

		var b: Dictionary = _count_budget(_game_node)
		print("BUDGET SOLO v3.0 | omni_sh=%d spot_sh=%d subvp_3d=%d" % [int(b["omni_sh"]), int(b["spot_sh"]), int(b["subvp_3d"])])
		_check(int(b["omni_sh"]) == 0, "Solo 0 shadow OmniLight3D")
		_check(int(b["spot_sh"]) <= 1, "Solo <= 1 shadow SpotLight3D (MEDIUM)", "spot_sh=%d" % int(b["spot_sh"]))
		_check(int(b["subvp_3d"]) == 0, "Solo 0 extra 3D SubViewports")

		_game_node.queue_free()
		_game_node = null
		if _failures == 0:
			print("VERIFY_V3_0_SOLO PASS (failures=0)")
			quit(0)
		else:
			printerr("VERIFY_V3_0_SOLO FAIL (failures=%d)" % _failures)
			quit(1)
		return true

	if _mode == "host":
		_wait += delta
		if _phase == "host_wait_client":
			var pdict: Dictionary = nm.get("players") as Dictionary
			if pdict.size() >= 2:
				for pid_v: Variant in pdict.keys():
					if int(pid_v) != 1:
						_client_pid = int(pid_v)
				print("HOST saw client peer_id=", _client_pid, " -> starting co-op shift")
				nm.call("start_coop_shift", 1, 1)
				_wait = 0.0
				_phase = "host_wait_scene"
			elif _wait > 14.0:
				_check(false, "Host timed out waiting for client")
				quit(1)
				return true
		elif _phase == "host_wait_scene":
			if current_scene != null and current_scene.name == "Game":
				var pr: Node = current_scene.get_node_or_null("PlayersRoot")
				if pr != null and pr.get_child_count() >= 2 and _wait > 0.6:
					var b: Dictionary = _count_budget(current_scene)
					print("BUDGET HOST 2P | players=%d omni_sh=%d spot_sh=%d subvp_3d=%d" % [pr.get_child_count(), int(b["omni_sh"]), int(b["spot_sh"]), int(b["subvp_3d"])])
					_check(pr.get_child_count() == 2, "Host spawned 2 players in PlayersRoot")
					_check(int(b["omni_sh"]) == 0 and int(b["spot_sh"]) <= 1, "Host 2P budget: 0 omni shadow, <=1 spot shadow")
					# Online ManualBook must NOT pause tree
					var mbui: Control = current_scene.get_node_or_null("UILayer/ManualBookUI") as Control
					if mbui != null:
						mbui.call("open_manual", 0)
						_check(not paused, "Online ManualBookUI does NOT pause tree")
						mbui.call("close_manual")
					# Complete a task & sync to client
					tm.call("complete_task", "box_a14")
					_check(bool(tm.call("is_task_completed", "box_a14")), "Host completed box_a14")
					# Mark client captured -> shift must NOT end while host is alive!
					nm.call("mark_player_captured", _client_pid)
					_check((nm.call("get_alive_peer_ids") as Array).size() == 1, "Host remains alive after client capture")
					_check(int(gm.get("current_state")) != 6, "Shift continues after first player captured")
					_wait = 0.0
					_phase = "host_wait_ping"
			if _wait > 12.0:
				_check(false, "Host scene/spawn timeout")
				quit(1)
				return true
		elif _phase == "host_wait_ping":
			if _ping_received:
				_check(true, "Host received CCTV ping from captured client")
				nm.call("disconnect_session")
				if _failures == 0:
					print("VERIFY_V3_0_HOST PASS (failures=0)")
					quit(0)
				else:
					quit(1)
				return true
			if _wait > 10.0:
				_check(false, "Host timed out waiting for client CCTV ping")
				nm.call("disconnect_session")
				quit(1)
				return true

	if _mode == "client":
		_wait += delta
		if _phase == "client_wait_game":
			if current_scene != null and current_scene.name == "Game":
				var pr: Node = current_scene.get_node_or_null("PlayersRoot")
				if pr != null and pr.get_child_count() >= 2:
					print("CLIENT synced game scene with 2 players")
					_check(pr.get_child_count() == 2, "Client sees 2 players via MultiplayerSpawner")
					var b: Dictionary = _count_budget(current_scene)
					_check(int(b["omni_sh"]) == 0 and int(b["spot_sh"]) <= 1, "Client 2P budget: 0 omni shadow, <=1 spot shadow")
					_wait = 0.0
					_phase = "client_wait_events"
			if _wait > 16.0:
				_check(false, "Client timed out waiting for game scene")
				quit(1)
				return true
		elif _phase == "client_wait_events":
			if _task_synced and _captured_received:
				var spec: Node = current_scene.get_node_or_null("SpectatorController")
				_check(spec != null, "Client SpectatorController present")
				if spec != null:
					spec.call("select_camera", 1)
					spec.call("select_camera", 3)
					spec.call("trigger_ping")
				_wait = 0.0
				_phase = "client_flush"
			if _wait > 12.0:
				_check(_task_synced, "Client received box_a14 sync")
				_check(_captured_received, "Client received captured status")
				nm.call("disconnect_session")
				quit(1)
				return true
		elif _phase == "client_flush":
			if _wait > 0.6:
				nm.call("disconnect_session")
				if _failures == 0:
					print("VERIFY_V3_0_CLIENT PASS (failures=0)")
					quit(0)
				else:
					quit(1)
				return true

	return false
