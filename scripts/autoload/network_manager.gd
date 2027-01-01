extends Node

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4
const SLOT_COLORS: Array[Color] = [
	Color("#e0a820"),
	Color("#24b8d6"),
	Color("#38c976"),
	Color("#e05a47"),
]
const SPAWN_SLOTS: Array[Vector3] = [
	Vector3(3.2, 0.1, 3.2),
	Vector3(5.4, 0.1, 3.2),
	Vector3(3.2, 0.1, 5.8),
	Vector3(5.4, 0.1, 5.8),
]

signal lobby_updated(players: Dictionary)
signal connection_succeeded()
signal connection_failed(reason_key: String)
signal server_disconnected()
signal player_status_changed(peer_id: int, alive: bool)
signal team_cctv_ping(cam_name: String, zone_key: String, sender_name: String)
signal peer_dropped_in_game(peer_id: int)
signal coop_shift_starting(shift_level: int, difficulty_preset: int, rng_seed: int)
signal room_code_ready(code: String)
signal relay_status_changed(status_key: String)

var players: Dictionary = {}
var local_nickname: String = ""
var room_code: String = ""
var transport_mode: String = "none"  # "relay" | "enet" | "none"
var active_rng_seed: int = 0
var lobby_shift_level: int = 1
var lobby_difficulty: int = 1
var lobby_mutators: Array[String] = []
var is_coop: bool = false

var _online: bool = false
var _in_game: bool = false
var _local_registered: bool = false
var _peer: MultiplayerPeer = null
var _relay_peer: RelayMultiplayerPeer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_online() -> bool:
	return (
		_online
		and multiplayer != null
		and multiplayer.multiplayer_peer != null
		and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	)


func is_authority() -> bool:
	return (not is_online()) or multiplayer.is_server()


func get_local_peer_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


func get_local_platform_tag() -> String:
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("ios"):
		return "ios"
	return "pc"


func get_peer_platform(peer_id: int) -> String:
	if players.has(peer_id):
		return str((players[peer_id] as Dictionary).get("platform", "pc"))
	if _relay_peer != null:
		return _relay_peer.get_peer_platform(peer_id)
	return get_local_platform_tag() if peer_id == get_local_peer_id() else "pc"


func _resolve_relay_url(override_url: String) -> String:
	var u: String = override_url.strip_edges()
	if u != "":
		return u
	if GameManager != null and GameManager.relay_server_url.strip_edges() != "":
		return GameManager.relay_server_url.strip_edges()
	return GameManager.DEFAULT_RELAY_URL


func host_relay_lobby(nickname: String = "", relay_url: String = "") -> Error:
	disconnect_session()
	local_nickname = _sanitize_nickname(nickname)
	var url: String = _resolve_relay_url(relay_url)
	var rpeer: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	rpeer.room_created.connect(_on_relay_room_created)
	rpeer.relay_status_changed.connect(_on_relay_status_changed)
	rpeer.relay_error.connect(_on_relay_error)
	rpeer.peer_info_updated.connect(_on_relay_peer_info)
	rpeer.host_left.connect(_on_server_disconnected)
	var err: Error = rpeer.create_room(url, get_local_platform_tag(), local_nickname, MAX_PLAYERS)
	if err != OK:
		connection_failed.emit("net_err_connect")
		return err
	_relay_peer = rpeer
	_peer = rpeer
	transport_mode = "relay"
	multiplayer.multiplayer_peer = rpeer
	_online = true
	is_coop = true
	_in_game = false
	_local_registered = false
	room_code = ""
	lobby_mutators = GameManager.active_mutators.duplicate()
	players.clear()
	players[1] = {
		"name": local_nickname,
		"slot": 0,
		"ready": true,
		"alive": true,
		"platform": get_local_platform_tag(),
	}
	print("NETWORK: creating relay lobby via %s as %s (%s)" % [url, local_nickname, get_local_platform_tag()])
	relay_status_changed.emit("CONNECTING")
	lobby_updated.emit(players.duplicate(true))
	return OK


func join_relay_lobby(code: String, nickname: String = "", relay_url: String = "") -> Error:
	disconnect_session()
	local_nickname = _sanitize_nickname(nickname)
	var clean_code: String = code.strip_edges().to_upper()
	var url: String = _resolve_relay_url(relay_url)
	var rpeer: RelayMultiplayerPeer = RelayMultiplayerPeer.new()
	rpeer.room_joined.connect(_on_relay_room_joined)
	rpeer.relay_status_changed.connect(_on_relay_status_changed)
	rpeer.relay_error.connect(_on_relay_error)
	rpeer.peer_info_updated.connect(_on_relay_peer_info)
	rpeer.host_left.connect(_on_server_disconnected)
	var err: Error = rpeer.join_room(url, clean_code, get_local_platform_tag(), local_nickname)
	if err != OK:
		connection_failed.emit("relay_err_invalid_code")
		return err
	_relay_peer = rpeer
	_peer = rpeer
	transport_mode = "relay"
	room_code = clean_code
	multiplayer.multiplayer_peer = rpeer
	_online = true
	is_coop = true
	_in_game = false
	_local_registered = false
	lobby_mutators.clear()
	players.clear()
	print("NETWORK: joining relay room %s via %s as %s (%s)" % [clean_code, url, local_nickname, get_local_platform_tag()])
	relay_status_changed.emit("CONNECTING")
	return OK


func _on_relay_status_changed(st: String) -> void:
	relay_status_changed.emit(st)


func _on_relay_room_created(code: String, _pid: int) -> void:
	room_code = code
	room_code_ready.emit(code)
	lobby_updated.emit(players.duplicate(true))


func _send_local_registration_once() -> void:
	if _local_registered or not is_online() or multiplayer.is_server():
		return
	_local_registered = true
	_rpc_register_player.rpc_id(1, local_nickname, get_local_platform_tag())
	connection_succeeded.emit()


func _on_relay_room_joined(code: String, my_pid: int, _peers: Array) -> void:
	room_code = code
	room_code_ready.emit(code)
	print("NETWORK: joined relay room %s as peer %d" % [code, my_pid])
	call_deferred("_send_local_registration_once")


func _on_relay_peer_info(pid: int, platform: String, pname: String) -> void:
	if players.has(pid):
		var entry: Dictionary = players[pid] as Dictionary
		entry["platform"] = platform
		if pname != "":
			entry["name"] = pname
		players[pid] = entry
		lobby_updated.emit(players.duplicate(true))


func _on_relay_error(error_code: String) -> void:
	var key: String = "net_err_connect"
	match error_code:
		"ROOM_NOT_FOUND": key = "relay_err_not_found"
		"ROOM_FULL": key = "relay_err_full"
		"INVALID_CODE": key = "relay_err_invalid_code"
		"VERSION_MISMATCH": key = "relay_err_version"
		"RATE_LIMIT": key = "relay_err_rate_limit"
		"HOST_DISCONNECTED": key = "relay_err_host_disc"
		"CONNECT_TIMEOUT": key = "relay_err_timeout"
	disconnect_session()
	connection_failed.emit(key)


func _sanitize_nickname(raw: String) -> String:
	var trimmed: String = raw.strip_edges().left(16)
	if trimmed == "":
		if local_nickname != "":
			return local_nickname
		return "CONTRACTOR-%02d" % randi_range(10, 99)
	return trimmed


func host_game(port: int = DEFAULT_PORT, nickname: String = "") -> Error:
	disconnect_session()
	local_nickname = _sanitize_nickname(nickname)
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		connection_failed.emit("net_err_host")
		return err
	_peer = peer
	_relay_peer = null
	transport_mode = "enet"
	room_code = ""
	multiplayer.multiplayer_peer = peer
	_online = true
	is_coop = true
	_in_game = false
	_local_registered = false
	lobby_mutators = GameManager.active_mutators.duplicate()
	players.clear()
	players[1] = {
		"name": local_nickname,
		"slot": 0,
		"ready": true,
		"alive": true,
		"platform": get_local_platform_tag(),
	}
	print("NETWORK: hosting ENet server on port %d as %s" % [port, local_nickname])
	lobby_updated.emit(players.duplicate(true))
	return OK


func join_game(address: String, port: int = DEFAULT_PORT, nickname: String = "") -> Error:
	disconnect_session()
	local_nickname = _sanitize_nickname(nickname)
	var clean_addr: String = address.strip_edges()
	if clean_addr == "":
		clean_addr = "127.0.0.1"
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(clean_addr, port)
	if err != OK:
		connection_failed.emit("net_err_connect")
		return err
	_peer = peer
	_relay_peer = null
	transport_mode = "enet"
	room_code = ""
	multiplayer.multiplayer_peer = peer
	_online = true
	is_coop = true
	_in_game = false
	_local_registered = false
	lobby_mutators.clear()
	players.clear()
	print("NETWORK: joining %s:%d as %s" % [clean_addr, port, local_nickname])
	return OK


func disconnect_session() -> void:
	var was_online: bool = _online
	_online = false
	is_coop = false
	_in_game = false
	_local_registered = false
	transport_mode = "none"
	room_code = ""
	players.clear()
	if _relay_peer != null:
		if _relay_peer.room_created.is_connected(_on_relay_room_created):
			_relay_peer.room_created.disconnect(_on_relay_room_created)
		if _relay_peer.room_joined.is_connected(_on_relay_room_joined):
			_relay_peer.room_joined.disconnect(_on_relay_room_joined)
		if _relay_peer.relay_status_changed.is_connected(_on_relay_status_changed):
			_relay_peer.relay_status_changed.disconnect(_on_relay_status_changed)
		if _relay_peer.relay_error.is_connected(_on_relay_error):
			_relay_peer.relay_error.disconnect(_on_relay_error)
		if _relay_peer.peer_info_updated.is_connected(_on_relay_peer_info):
			_relay_peer.peer_info_updated.disconnect(_on_relay_peer_info)
		if _relay_peer.host_left.is_connected(_on_server_disconnected):
			_relay_peer.host_left.disconnect(_on_server_disconnected)
	if _peer != null:
		_peer.close()
		_peer = null
	_relay_peer = null
	if multiplayer != null:
		multiplayer.multiplayer_peer = null
	if was_online:
		print("NETWORK: session disconnected")
	lobby_updated.emit({})


func set_local_ready(ready: bool) -> void:
	if not is_online():
		return
	if multiplayer.is_server():
		_apply_peer_ready(1, ready)
	else:
		_rpc_set_ready.rpc_id(1, ready)


func set_lobby_config(shift_lvl: int, diff_preset: int) -> void:
	if not is_authority():
		return
	lobby_shift_level = maxi(1, shift_lvl)
	lobby_difficulty = clampi(diff_preset, 0, 3)
	lobby_mutators = GameManager.active_mutators.duplicate()
	if is_online():
		_rpc_sync_lobby.rpc(players, lobby_shift_level, lobby_difficulty, lobby_mutators)
	lobby_updated.emit(players.duplicate(true))


func set_lobby_mutators(mutators: Array[String]) -> void:
	if not is_authority():
		return
	lobby_mutators = mutators.duplicate()
	GameManager.set_active_mutators_list(lobby_mutators)
	if is_online():
		_rpc_sync_lobby.rpc(players, lobby_shift_level, lobby_difficulty, lobby_mutators)
	lobby_updated.emit(players.duplicate(true))


func start_coop_shift(shift_level: int, difficulty_preset: int) -> void:
	if not is_authority():
		return
	lobby_shift_level = maxi(1, shift_level)
	lobby_difficulty = clampi(difficulty_preset, 0, 3)
	lobby_mutators = GameManager.active_mutators.duplicate()
	for pid: Variant in players.keys():
		var entry: Dictionary = players[pid] as Dictionary
		entry["alive"] = true
		players[pid] = entry
	var seed_val: int = randi()
	if is_online():
		_rpc_sync_lobby.rpc(players, lobby_shift_level, lobby_difficulty, lobby_mutators)
		_rpc_load_shift.rpc(lobby_shift_level, lobby_difficulty, seed_val, lobby_mutators)
	else:
		_rpc_load_shift(lobby_shift_level, lobby_difficulty, seed_val, lobby_mutators)


func get_alive_peer_ids() -> Array[int]:
	var out: Array[int] = []
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var entry: Dictionary = players[pid_v] as Dictionary
		if bool(entry.get("alive", true)):
			out.append(pid)
	out.sort()
	return out


func mark_player_captured(peer_id: int) -> void:
	if not is_authority():
		return
	if not players.has(peer_id):
		return
	if is_online():
		_rpc_mark_captured.rpc(peer_id)
	else:
		_rpc_mark_captured(peer_id)


func send_cctv_ping(cam_name: String, zone_key: String) -> void:
	if not is_online():
		team_cctv_ping.emit(cam_name, zone_key, _sanitize_nickname(local_nickname))
		return
	if multiplayer.is_server():
		_rpc_broadcast_cctv_ping.rpc(cam_name, zone_key, get_player_name(1))
	else:
		_rpc_request_cctv_ping.rpc_id(1, cam_name, zone_key)


func get_slot_for_peer(peer_id: int) -> int:
	if players.has(peer_id):
		return clampi(int((players[peer_id] as Dictionary).get("slot", 0)), 0, MAX_PLAYERS - 1)
	return 0


func get_slot_color(slot: int) -> Color:
	return SLOT_COLORS[clampi(slot, 0, SLOT_COLORS.size() - 1)]


func get_player_name(peer_id: int) -> String:
	if players.has(peer_id):
		return str((players[peer_id] as Dictionary).get("name", "P%d" % peer_id))
	return _sanitize_nickname(local_nickname) if peer_id == get_local_peer_id() else "P%d" % peer_id


func get_spawn_position(peer_id: int) -> Vector3:
	if not is_online():
		return Vector3(4.0, 0.1, 4.0)
	return SPAWN_SLOTS[get_slot_for_peer(peer_id)]


func is_in_game() -> bool:
	return _in_game


func _find_free_slot() -> int:
	var used: Dictionary = {}
	for pid_v: Variant in players.keys():
		used[int((players[pid_v] as Dictionary).get("slot", 0))] = true
	for s: int in range(MAX_PLAYERS):
		if not used.has(s):
			return s
	return 0


func _apply_peer_ready(pid: int, ready: bool) -> void:
	if not players.has(pid):
		return
	var entry: Dictionary = players[pid] as Dictionary
	entry["ready"] = ready
	players[pid] = entry
	_rpc_sync_lobby.rpc(players, lobby_shift_level, lobby_difficulty, lobby_mutators)
	lobby_updated.emit(players.duplicate(true))


func _on_peer_connected(id: int) -> void:
	print("NETWORK: peer_connected %d" % id)


func _on_peer_disconnected(id: int) -> void:
	print("NETWORK: peer_disconnected %d" % id)
	if not is_authority():
		return
	if players.has(id):
		players.erase(id)
	peer_dropped_in_game.emit(id)
	if is_online():
		_rpc_sync_lobby.rpc(players, lobby_shift_level, lobby_difficulty, lobby_mutators)
	lobby_updated.emit(players.duplicate(true))
	if _in_game and get_alive_peer_ids().is_empty():
		GameManager.trigger_game_over("all_captured")


func _on_connected_to_server() -> void:
	print("NETWORK: connected_to_server as peer %d" % multiplayer.get_unique_id())
	call_deferred("_send_local_registration_once")


func _on_connection_failed() -> void:
	print("NETWORK: connection_failed")
	disconnect_session()
	connection_failed.emit("net_err_connect")


func _on_server_disconnected() -> void:
	print("NETWORK: server_disconnected")
	disconnect_session()
	server_disconnected.emit()


@rpc("any_peer", "reliable")
func _rpc_register_player(nickname: String, platform: String = "pc") -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	if players.size() >= MAX_PLAYERS and not players.has(sender_id):
		multiplayer.multiplayer_peer.disconnect_peer(sender_id)
		return
	var clean_name: String = nickname.strip_edges().left(16)
	if clean_name == "":
		clean_name = "CONTRACTOR-%02d" % (sender_id % 100)
	var clean_plat: String = platform.strip_edges().to_lower()
	if clean_plat != "android" and clean_plat != "ios":
		clean_plat = "pc"
	var slot: int = _find_free_slot() if not players.has(sender_id) else int((players[sender_id] as Dictionary).get("slot", 0))
	players[sender_id] = {
		"name": clean_name,
		"slot": slot,
		"ready": false,
		"alive": true,
		"platform": clean_plat,
	}
	print("NETWORK: registered peer %d (%s [%s]) in slot %d" % [sender_id, clean_name, clean_plat, slot])
	_rpc_sync_lobby.rpc(players, lobby_shift_level, lobby_difficulty, lobby_mutators)
	lobby_updated.emit(players.duplicate(true))


@rpc("any_peer", "reliable")
func _rpc_set_ready(ready: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_apply_peer_ready(sender_id, ready)


@rpc("authority", "reliable")
func _rpc_sync_lobby(new_players: Dictionary, shift_lvl: int, diff_preset: int, mutators: Array = []) -> void:
	players = new_players.duplicate(true)
	lobby_shift_level = shift_lvl
	lobby_difficulty = diff_preset
	lobby_mutators.clear()
	for mv: Variant in mutators:
		lobby_mutators.append(str(mv))
	GameManager.set_active_mutators_list(lobby_mutators)
	lobby_updated.emit(players.duplicate(true))


@rpc("authority", "call_local", "reliable")
func _rpc_load_shift(shift_lvl: int, diff_preset: int, rng_seed: int, mutators: Array = []) -> void:
	active_rng_seed = rng_seed
	lobby_shift_level = shift_lvl
	lobby_difficulty = diff_preset
	var incoming_muts: Array[String] = []
	for mv: Variant in mutators:
		incoming_muts.append(str(mv))
	lobby_mutators = incoming_muts
	_in_game = true
	for pid_v: Variant in players.keys():
		var entry: Dictionary = players[pid_v] as Dictionary
		entry["alive"] = true
		players[pid_v] = entry
	coop_shift_starting.emit(shift_lvl, diff_preset, rng_seed)
	GameManager.start_coop_shift_local(shift_lvl, diff_preset, rng_seed, lobby_mutators)


@rpc("authority", "call_local", "reliable")
func _rpc_mark_captured(peer_id: int) -> void:
	if players.has(peer_id):
		var entry: Dictionary = players[peer_id] as Dictionary
		entry["alive"] = false
		players[peer_id] = entry
	player_status_changed.emit(peer_id, false)


@rpc("any_peer", "reliable")
func _rpc_request_cctv_ping(cam_name: String, zone_key: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var sname: String = get_player_name(sender_id)
	_rpc_broadcast_cctv_ping.rpc(cam_name, zone_key, sname)


@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_cctv_ping(cam_name: String, zone_key: String, sender_name: String) -> void:
	team_cctv_ping.emit(cam_name, zone_key, sender_name)
