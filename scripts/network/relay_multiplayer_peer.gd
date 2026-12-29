class_name RelayMultiplayerPeer
extends MultiplayerPeerExtension

signal room_created(code: String, peer_id: int)
signal room_joined(code: String, peer_id: int, peers: Array)
signal peer_info_updated(peer_id: int, platform: String, player_name: String)
signal relay_status_changed(status_code: String)
signal relay_error(error_code: String)
signal host_left()

const PROTO_VERSION: int = 1
const MAX_PACKET_SIZE: int = 65536
const WS_BUFFER_SIZE: int = 262144
const WS_MAX_QUEUED_PACKETS: int = 2048
const KEEPALIVE_INTERVAL: float = 5.0
const COLD_START_HINT_SEC: float = 4.0
const CONNECT_TIMEOUT_SEC: float = 45.0

var peer_platforms: Dictionary = {}
var peer_names: Dictionary = {}
var room_code: String = ""
var relay_status: String = "IDLE"

var _ws: WebSocketPeer = null
var _status: MultiplayerPeer.ConnectionStatus = MultiplayerPeer.CONNECTION_DISCONNECTED
var _unique_id: int = 0
var _is_host: bool = false
var _refuse_new_connections: bool = false
var _target_peer: int = 0
var _transfer_channel: int = 0
var _transfer_mode: MultiplayerPeer.TransferMode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _pending_handshake: Dictionary = {}
var _handshake_sent: bool = false
var _incoming_packets: Array[Dictionary] = []
var _last_packet_peer: int = 1
var _last_poll_msec: int = 0
var _connect_elapsed: float = 0.0
var _ping_accum: float = 0.0
var _waking_emitted: bool = false
var _connected_peers: Dictionary = {}


func create_room(relay_url: String, platform: String, player_name: String, max_players: int = 4) -> Error:
	_pending_handshake = {
		"type": "create",
		"max_players": clampi(max_players, 2, 4),
		"platform": _sanitize_platform(platform),
		"proto_version": PROTO_VERSION,
		"player_name": player_name.strip_edges().left(16),
	}
	_is_host = true
	return _begin_connect(relay_url)


func join_room(relay_url: String, code: String, platform: String, player_name: String) -> Error:
	var clean_code: String = code.strip_edges().to_upper()
	if clean_code.length() < 4 or clean_code.length() > 6:
		_set_status("INVALID_CODE")
		relay_error.emit("INVALID_CODE")
		return ERR_INVALID_PARAMETER
	_pending_handshake = {
		"type": "join",
		"code": clean_code,
		"platform": _sanitize_platform(platform),
		"proto_version": PROTO_VERSION,
		"player_name": player_name.strip_edges().left(16),
	}
	_is_host = false
	return _begin_connect(relay_url)


func get_peer_platform(pid: int) -> String:
	return str(peer_platforms.get(pid, "pc"))


func get_room_code() -> String:
	return room_code


func poll_manual() -> void:
	_poll()


func _sanitize_platform(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	if s == "android" or s == "ios":
		return s
	return "pc"


func _set_status(code: String) -> void:
	if relay_status == code:
		return
	relay_status = code
	relay_status_changed.emit(code)


func _begin_connect(raw_url: String) -> Error:
	_close()
	var url: String = raw_url.strip_edges()
	if url == "":
		_set_status("INVALID_URL")
		relay_error.emit("INVALID_URL")
		return ERR_INVALID_PARAMETER
	if not url.begins_with("ws://") and not url.begins_with("wss://"):
		if url.begins_with("https://"):
			url = "wss://" + url.substr(8)
		elif url.begins_with("http://"):
			url = "ws://" + url.substr(7)
		else:
			url = "wss://" + url
	if not url.ends_with("/ws"):
		if url.ends_with("/"):
			url += "ws"
		else:
			url += "/ws"

	_ws = WebSocketPeer.new()
	_ws.outbound_buffer_size = WS_BUFFER_SIZE
	_ws.inbound_buffer_size = WS_BUFFER_SIZE
	_ws.max_queued_packets = WS_MAX_QUEUED_PACKETS

	var err: Error = _ws.connect_to_url(url)
	if err != OK:
		_ws = null
		_status = MultiplayerPeer.CONNECTION_DISCONNECTED
		_set_status("CONNECT_FAILED")
		relay_error.emit("CONNECT_FAILED")
		return err

	_status = MultiplayerPeer.CONNECTION_CONNECTING
	_unique_id = 0
	_handshake_sent = false
	_incoming_packets.clear()
	_connected_peers.clear()
	peer_platforms.clear()
	peer_names.clear()
	room_code = ""
	_connect_elapsed = 0.0
	_ping_accum = 0.0
	_waking_emitted = false
	_last_poll_msec = Time.get_ticks_msec()
	_set_status("CONNECTING")
	return OK


func _send_json(dict: Dictionary) -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var txt: String = JSON.stringify(dict)
	_ws.send_text(txt)


func _handle_text_message(txt: String) -> void:
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	var mtype: String = str(d.get("type", ""))
	match mtype:
		"created":
			room_code = str(d.get("code", ""))
			_unique_id = int(d.get("peer_id", 1))
			_is_host = true
			var my_plat: String = _sanitize_platform(str(d.get("platform", _pending_handshake.get("platform", "pc"))))
			var my_name: String = str(_pending_handshake.get("player_name", "HOST"))
			peer_platforms[_unique_id] = my_plat
			peer_names[_unique_id] = my_name
			_status = MultiplayerPeer.CONNECTION_CONNECTED
			_set_status("CONNECTED")
			room_created.emit(room_code, _unique_id)
		"joined":
			room_code = str(d.get("code", ""))
			_unique_id = int(d.get("peer_id", 2))
			_is_host = false
			peer_platforms[_unique_id] = _sanitize_platform(str(_pending_handshake.get("platform", "pc")))
			peer_names[_unique_id] = str(_pending_handshake.get("player_name", "CLIENT"))
			var peers_arr: Array = d.get("peers", []) as Array
			_status = MultiplayerPeer.CONNECTION_CONNECTED
			_set_status("CONNECTED")
			for pv: Variant in peers_arr:
				if pv is Dictionary:
					var pd: Dictionary = pv as Dictionary
					var opid: int = int(pd.get("peer_id", 0))
					var oplat: String = _sanitize_platform(str(pd.get("platform", "pc")))
					var oname: String = str(pd.get("player_name", "P%d" % opid))
					if opid > 0:
						peer_platforms[opid] = oplat
						peer_names[opid] = oname
						_connected_peers[opid] = true
						peer_connected.emit(opid)
						peer_info_updated.emit(opid, oplat, oname)
			room_joined.emit(room_code, _unique_id, peers_arr)
		"peer_connected":
			var npid: int = int(d.get("peer_id", 0))
			if npid <= 0 or npid == _unique_id:
				return
			if _refuse_new_connections:
				return
			var nplat: String = _sanitize_platform(str(d.get("platform", "pc")))
			var nname: String = str(d.get("player_name", "P%d" % npid))
			peer_platforms[npid] = nplat
			peer_names[npid] = nname
			if not _connected_peers.has(npid):
				_connected_peers[npid] = true
				peer_connected.emit(npid)
			peer_info_updated.emit(npid, nplat, nname)
		"peer_disconnected":
			var dpid: int = int(d.get("peer_id", 0))
			if dpid > 0 and _connected_peers.has(dpid):
				_connected_peers.erase(dpid)
				peer_platforms.erase(dpid)
				peer_names.erase(dpid)
				peer_disconnected.emit(dpid)
		"host_disconnected":
			_set_status("HOST_DISCONNECTED")
			host_left.emit()
			_close()
		"error":
			var ecode: String = str(d.get("code", "RELAY_ERROR"))
			_set_status(ecode)
			relay_error.emit(ecode)
			if _status != MultiplayerPeer.CONNECTION_CONNECTED:
				_close()
		"pong":
			pass


func _poll() -> void:
	if _ws == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	var raw_dt: float = maxf(0.0, float(now_ms - _last_poll_msec) / 1000.0)
	_last_poll_msec = now_ms

	_ws.poll()
	var rs: WebSocketPeer.State = _ws.get_ready_state()

	if rs == WebSocketPeer.STATE_CONNECTING:
		_connect_elapsed += raw_dt
		if not _waking_emitted and _connect_elapsed >= COLD_START_HINT_SEC:
			_waking_emitted = true
			_set_status("WAKING_SERVER")
		if _connect_elapsed >= CONNECT_TIMEOUT_SEC:
			_set_status("CONNECT_TIMEOUT")
			relay_error.emit("CONNECT_TIMEOUT")
			_close()
		return

	if rs == WebSocketPeer.STATE_OPEN:
		if not _handshake_sent and not _pending_handshake.is_empty():
			_handshake_sent = true
			_send_json(_pending_handshake)
		if _status == MultiplayerPeer.CONNECTION_CONNECTING:
			_connect_elapsed += raw_dt
			if not _waking_emitted and _connect_elapsed >= COLD_START_HINT_SEC:
				_waking_emitted = true
				_set_status("WAKING_SERVER")
			if _connect_elapsed >= CONNECT_TIMEOUT_SEC:
				_set_status("CONNECT_TIMEOUT")
				relay_error.emit("CONNECT_TIMEOUT")
				_close()
				return
		_ping_accum += raw_dt
		if _ping_accum >= KEEPALIVE_INTERVAL:
			_ping_accum = 0.0
			_send_json({"type": "ping"})

		while _ws != null and _ws.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _ws.get_packet()
			if _ws.was_string_packet():
				_handle_text_message(pkt.get_string_from_utf8())
			elif pkt.size() >= 4:
				var from_pid: int = pkt.decode_s32(0)
				var payload: PackedByteArray = pkt.slice(4)
				_incoming_packets.append({"peer": from_pid, "data": payload})
		return

	if rs == WebSocketPeer.STATE_CLOSED:
		var was_connected: bool = (_status == MultiplayerPeer.CONNECTION_CONNECTED)
		_ws = null
		_status = MultiplayerPeer.CONNECTION_DISCONNECTED
		for pid_v: Variant in _connected_peers.keys().duplicate():
			peer_disconnected.emit(int(pid_v))
		_connected_peers.clear()
		if was_connected and relay_status != "HOST_DISCONNECTED":
			_set_status("CLOSED")
			host_left.emit()
		elif relay_status == "CONNECTING" or relay_status == "WAKING_SERVER":
			_set_status("CONNECT_FAILED")
			relay_error.emit("CONNECT_FAILED")


func _get_packet_script() -> PackedByteArray:
	if _incoming_packets.is_empty():
		return PackedByteArray()
	var item: Dictionary = _incoming_packets.pop_front() as Dictionary
	_last_packet_peer = int(item.get("peer", 1))
	return item.get("data", PackedByteArray()) as PackedByteArray


func _put_packet_script(p_buffer: PackedByteArray) -> Error:
	if _ws == null or _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNAVAILABLE
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ERR_UNAVAILABLE
	if p_buffer.size() + 4 > MAX_PACKET_SIZE:
		return ERR_OUT_OF_MEMORY
	var framed: PackedByteArray = PackedByteArray()
	framed.resize(4 + p_buffer.size())
	framed.encode_s32(0, _target_peer)
	if not p_buffer.is_empty():
		for i: int in range(p_buffer.size()):
			framed[4 + i] = p_buffer[i]
	return _ws.send(framed, WebSocketPeer.WRITE_MODE_BINARY)


func _get_available_packet_count() -> int:
	return _incoming_packets.size()


func _get_max_packet_size() -> int:
	return MAX_PACKET_SIZE - 4


func _get_packet_peer() -> int:
	if not _incoming_packets.is_empty():
		return int((_incoming_packets[0] as Dictionary).get("peer", _last_packet_peer))
	return _last_packet_peer


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _set_target_peer(p_peer: int) -> void:
	_target_peer = p_peer


func _set_transfer_channel(p_channel: int) -> void:
	_transfer_channel = p_channel


func _get_transfer_channel() -> int:
	return _transfer_channel


func _set_transfer_mode(p_mode: MultiplayerPeer.TransferMode) -> void:
	_transfer_mode = p_mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _transfer_mode


func _get_unique_id() -> int:
	return _unique_id


func _is_server() -> bool:
	return _is_host


func _is_server_relay_supported() -> bool:
	return true


func _is_refusing_new_connections() -> bool:
	return _refuse_new_connections


func _set_refuse_new_connections(p_enable: bool) -> void:
	_refuse_new_connections = p_enable


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status


func _close() -> void:
	if _ws != null:
		var rs: WebSocketPeer.State = _ws.get_ready_state()
		if rs == WebSocketPeer.STATE_OPEN:
			_ws.send_text('{"type":"leave"}')
			_ws.poll()
			_ws.close(1000, "closed")
			_ws.poll()
		elif rs == WebSocketPeer.STATE_CONNECTING:
			_ws.close(1000, "closed")
			_ws.poll()
		_ws = null
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_incoming_packets.clear()
	_connected_peers.clear()
	_handshake_sent = false


func _disconnect_peer(p_peer: int, _p_force: bool) -> void:
	if _connected_peers.has(p_peer):
		_connected_peers.erase(p_peer)
		peer_platforms.erase(p_peer)
		peer_names.erase(p_peer)
		peer_disconnected.emit(p_peer)
