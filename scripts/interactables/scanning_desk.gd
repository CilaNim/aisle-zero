class_name ScanningDesk
extends InteractableBase

signal scan_math_requested(desk: ScanningDesk, crate: CargoCrate)
signal scan_minigame_requested(desk: Node)
signal crate_scanned_ready(desk: Node, crate: Node)

enum DeskState { IDLE, SCANNING, AWAITING_CONFIRM, SCANNED_READY }

const SCAN_DURATION: float = 5.0
const MINIGAME_MAX_DIST: float = 4.5
const DESK_ACTION_DEBOUNCE: float = 0.30

@export var desk_id: int = 1

var desk_state: DeskState = DeskState.IDLE
var mounted_crate: CargoCrate = null
var _placed_crate: CargoCrate:
	get:
		return mounted_crate
	set(v):
		mounted_crate = v

var scan_timer: float = 0.0
var scan_duration: float = 5.0
var require_minigame: bool = true

var _scan_progress: float = 0.0
var _green_flash_timer: float = 0.0
var _action_debounce_timer: float = 0.0
var _clamp_next_delta: bool = false
var _scan_sfx_handle: int = -1
var _active_minigame_player: Node = null

var _slot_marker: Marker3D
var _indicator_mesh: MeshInstance3D
var _indicator_light: OmniLight3D
var _scan_beam: MeshInstance3D
var _scan_spot: SpotLight3D
var _is_scanning_now: bool = false
var _beam_phase: float = 0.0


func _ready() -> void:
	scan_duration = get_effective_scan_duration()
	_build_visuals()
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_clamp_next_delta = true


func _request_open_minigame() -> void:
	if mounted_crate == null or not is_instance_valid(mounted_crate):
		return
	scan_math_requested.emit(self, mounted_crate)
	scan_minigame_requested.emit(self)
	if get_tree() == null:
		return
	var any_open: bool = false
	for ui: Node in get_tree().get_nodes_in_group("scan_math_minigame_ui"):
		if ui is CanvasItem and (ui as CanvasItem).visible:
			any_open = true
			break
	if not any_open:
		if not get_tree().get_nodes_in_group("game_controller").is_empty():
			get_tree().call_group("game_controller", "open_scan_minigame", self, mounted_crate)
		else:
			get_tree().call_group("scan_math_minigame_ui", "open_for_desk", self, mounted_crate)


func _request_close_minigame() -> void:
	if get_tree() == null:
		return
	if not get_tree().get_nodes_in_group("game_controller").is_empty():
		get_tree().call_group("game_controller", "close_scan_minigame", self)
	else:
		get_tree().call_group("scan_math_minigame_ui", "close_minigame_for_desk", self)


func on_minigame_cancelled() -> void:
	_active_minigame_player = null


func _exit_tree() -> void:
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.0)
		_scan_sfx_handle = -1


func get_effective_scan_duration() -> float:
	return maxf(5.0, AudioManager.get_sfx_duration("scanner_laser_sweep", 5.0))


func get_is_scanning() -> bool:
	return desk_state == DeskState.SCANNING and _is_scanning_now


func get_scan_progress() -> float:
	return _scan_progress


func get_crate_snap_transform() -> Transform3D:
	if _slot_marker != null:
		return _slot_marker.global_transform
	return global_transform


func _find_crate_by_id(target_id: int) -> CargoCrate:
	if target_id <= 0 or get_tree() == null:
		return null
	for n: Node in get_tree().get_nodes_in_group("cargo_crates"):
		var cc: CargoCrate = n as CargoCrate
		if cc != null and cc.crate_id == target_id:
			return cc
	return null


func _find_player_by_peer(pid: int) -> Node:
	if get_tree() == null:
		return null
	for p: Node in get_tree().get_nodes_in_group("player"):
		if int(p.get("peer_id")) == pid:
			return p
	return null


func _find_nearest_local_player() -> Node3D:
	if get_tree() == null:
		return null
	var best: Node3D = null
	var best_d2: float = 999999.0
	for p: Node in get_tree().get_nodes_in_group("player"):
		if not (p is Node3D):
			continue
		if p.has_method("is_local_player") and not bool(p.call("is_local_player")):
			continue
		var d2: float = global_position.distance_squared_to((p as Node3D).global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = p as Node3D
	return best


func _is_player_hands_empty(player: Node) -> bool:
	if player == null:
		return false
	if player.has_method("is_carrying_crate") and bool(player.call("is_carrying_crate")):
		return false
	if player.has_method("is_carrying_beacon") and bool(player.call("is_carrying_beacon")):
		return false
	if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
		return false
	return true


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_scanning_desk()
	add_child(visual)
	_indicator_mesh = visual.find_child("IndicatorMesh", true, false) as MeshInstance3D
	_indicator_light = visual.find_child("IndicatorLight", true, false) as OmniLight3D
	_scan_beam = visual.find_child("ScanBeam", true, false) as MeshInstance3D
	_scan_spot = visual.find_child("ScanSpotLight", true, false) as SpotLight3D
	if _scan_beam != null:
		_scan_beam.visible = false
	if _scan_spot != null:
		_scan_spot.light_energy = 0.0

	var table_body: StaticBody3D = StaticBody3D.new()
	table_body.name = "DeskBody"
	table_body.collision_layer = 1
	table_body.collision_mask = 0
	var tcol: CollisionShape3D = CollisionShape3D.new()
	var tshape: BoxShape3D = BoxShape3D.new()
	tshape.size = Vector3(2.2, 0.9, 1.1)
	tcol.shape = tshape
	tcol.position = Vector3(0.0, 0.45, 0.0)
	table_body.add_child(tcol)
	add_child(table_body)

	_slot_marker = Marker3D.new()
	_slot_marker.name = "CrateSlot"
	_slot_marker.position = Vector3(0.0, 1.13, 0.0)
	add_child(_slot_marker)

	# Generous Layer 4 interaction collider
	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(2.6, 2.2, 1.6)
	acol.shape = ashape
	acol.position = Vector3(0.0, 1.05, 0.0)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05) if _clamp_next_delta else delta
	_clamp_next_delta = false
	if _action_debounce_timer > 0.0:
		_action_debounce_timer = maxf(0.0, _action_debounce_timer - dt)

	if _green_flash_timer > 0.0:
		_green_flash_timer = maxf(0.0, _green_flash_timer - dt)
		if _green_flash_timer <= 0.0 and desk_state == DeskState.IDLE:
			_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)
			if _action_debounce_timer <= 0.0:
				set_process(false)
			return

	if desk_state == DeskState.SCANNING:
		if mounted_crate == null or not is_instance_valid(mounted_crate):
			reset_desk_hard()
			return
		scan_timer += dt
		_scan_progress = clampf(scan_timer / maxf(0.1, scan_duration), 0.0, 1.0)
		_is_scanning_now = true
		if _scan_beam != null:
			_scan_beam.visible = true
			var sweep_speed: float = TAU / maxf(1.0, scan_duration * 0.5)
			_beam_phase += dt * sweep_speed
			_scan_beam.position.z = sin(_beam_phase) * 0.24
		if _scan_spot != null:
			_scan_spot.light_energy = 1.65
		if scan_timer >= scan_duration:
			_on_laser_scan_finished()
		return

	if desk_state == DeskState.AWAITING_CONFIRM:
		if mounted_crate == null or not is_instance_valid(mounted_crate):
			reset_desk_hard()
			return
		if _active_minigame_player != null and is_instance_valid(_active_minigame_player):
			var alive_v: Variant = _active_minigame_player.get("net_is_alive")
			var is_alive: bool = true if alive_v == null else bool(alive_v)
			var too_far: bool = false
			if _active_minigame_player is Node3D:
				too_far = global_position.distance_to((_active_minigame_player as Node3D).global_position) > MINIGAME_MAX_DIST
			if not is_alive or too_far:
				_request_close_minigame()
				_active_minigame_player = null
		return

	if desk_state == DeskState.IDLE and _green_flash_timer <= 0.0 and _action_debounce_timer <= 0.0:
		set_process(false)


func _on_laser_scan_finished() -> void:
	_is_scanning_now = false
	_scan_progress = 1.0
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.05)
		_scan_sfx_handle = -1
	if _scan_beam != null:
		_scan_beam.visible = false
	if _scan_spot != null:
		_scan_spot.light_energy = 0.0

	if require_minigame:
		desk_state = DeskState.AWAITING_CONFIRM
		_set_indicator(Color("#ffba44"), "emissive_amber", 1.45)
		var local_p: Node3D = _find_nearest_local_player()
		if local_p != null and global_position.distance_to(local_p.global_position) <= MINIGAME_MAX_DIST:
			var alive_v: Variant = local_p.get("net_is_alive")
			if alive_v == null or bool(alive_v):
				_active_minigame_player = local_p
				_request_open_minigame()
	else:
		_confirm_scanned()


func _set_indicator(col: Color, mat_name: String, energy: float) -> void:
	if _indicator_mesh != null:
		_indicator_mesh.material_override = ProceduralMaterials.get_material(mat_name)
	if _indicator_light != null:
		_indicator_light.light_color = col
		_indicator_light.light_energy = energy


func has_unscanned_crate() -> bool:
	return mounted_crate != null and not mounted_crate.is_scanned


func get_prompt_text(player: Node) -> String:
	match desk_state:
		DeskState.IDLE:
			if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
				return LocalizationManager.t("prompt_bio_canister_deliver")
			if player.has_method("get_carried_crate"):
				var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
				if carried != null:
					if carried.task_id == "":
						return LocalizationManager.t("prompt_desk_need_target")
					if carried.is_scanned:
						return LocalizationManager.t("prompt_desk_already_scanned")
					return LocalizationManager.t("prompt_desk_place", [carried.crate_code])
			return LocalizationManager.t("prompt_desk_empty")
		DeskState.SCANNING:
			if mounted_crate != null and _is_player_hands_empty(player):
				var pct: int = int(round(_scan_progress * 100.0))
				var rem: float = maxf(0.0, scan_duration - scan_timer)
				return LocalizationManager.t("prompt_desk_scanning_cancel", [mounted_crate.crate_code, pct, rem])
			return ""
		DeskState.AWAITING_CONFIRM:
			if mounted_crate != null:
				return LocalizationManager.t("prompt_desk_verify", [mounted_crate.crate_code])
			return ""
		DeskState.SCANNED_READY:
			if mounted_crate != null and _is_player_hands_empty(player):
				return LocalizationManager.t("prompt_crate_scanned_pickup", [mounted_crate.crate_code])
			return ""
	return ""


func can_interact(player: Node) -> bool:
	match desk_state:
		DeskState.IDLE:
			if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
				return true
			if player.has_method("get_carried_crate"):
				var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
				return carried != null and carried.task_id != ""
			return false
		DeskState.SCANNING:
			return mounted_crate != null and _is_player_hands_empty(player)
		DeskState.AWAITING_CONFIRM:
			return mounted_crate != null
		DeskState.SCANNED_READY:
			return mounted_crate != null and _is_player_hands_empty(player)
	return false


func interact(player: Node) -> void:
	match desk_state:
		DeskState.IDLE:
			if player.has_method("get_carried_bio_canister"):
				var cn: Node3D = player.call("get_carried_bio_canister") as Node3D
				if cn != null:
					if player.has_method("clear_carried_bio_canister"):
						player.call("clear_carried_bio_canister")
					if cn.has_method("mark_delivered"):
						cn.call("mark_delivered")
					_green_flash_timer = 1.6
					_set_indicator(Color("#26e06a"), "emissive_green", 1.45)
					set_process(true)
					return
			if not player.has_method("get_carried_crate"):
				return
			var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
			if carried == null or carried.task_id == "":
				return
			if carried.is_scanned:
				if get_tree() != null:
					get_tree().call_group("hud_ui", "show_mechanic_alert", LocalizationManager.t("prompt_desk_already_scanned"), false, 2.5)
				return
			var placer_pid: int = int(player.get("peer_id")) if player != null else 1
			if NetworkManager.is_online():
				if NetworkManager.is_authority():
					_rpc_sync_mount_and_scan.rpc(carried.crate_id, desk_id, placer_pid)
				else:
					_rpc_req_mount_and_scan.rpc_id(1, carried.crate_id, desk_id)
				return
			_apply_mount_and_start_scan(carried, placer_pid)

		DeskState.SCANNING:
			if _action_debounce_timer > 0.0:
				return
			if mounted_crate == null or not is_instance_valid(mounted_crate):
				reset_desk_hard()
				return
			if not _is_player_hands_empty(player):
				return
			cancel_scan_and_return_crate(player)

		DeskState.AWAITING_CONFIRM:
			if mounted_crate == null or not is_instance_valid(mounted_crate):
				reset_desk_hard()
				return
			_active_minigame_player = player
			_request_open_minigame()

		DeskState.SCANNED_READY:
			if mounted_crate == null or not is_instance_valid(mounted_crate):
				reset_desk_hard()
				return
			if not _is_player_hands_empty(player):
				return
			pickup_scanned_crate(player)


func interact_hold(_player: Node, _delta: float) -> float:
	if desk_state == DeskState.SCANNING:
		return _scan_progress
	return -1.0


func interact_release(_player: Node) -> void:
	return


func _apply_mount_and_start_scan(crate: CargoCrate, placer_pid: int) -> void:
	if crate == null or crate.task_id == "" or crate.is_scanned or desk_state != DeskState.IDLE:
		return
	var placer: Node = _find_player_by_peer(placer_pid)
	if placer != null and placer.has_method("release_carried_crate_for_desk"):
		placer.call("release_carried_crate_for_desk")
	crate.set_crate_state(CargoCrate.CrateState.MOUNTED_ON_SCANNER, null, self, get_crate_snap_transform())
	mounted_crate = crate
	desk_state = DeskState.SCANNING
	scan_duration = get_effective_scan_duration()
	scan_timer = 0.0
	_scan_progress = 0.0
	_is_scanning_now = true
	_beam_phase = 0.0
	_action_debounce_timer = DESK_ACTION_DEBOUNCE
	_set_indicator(Color("#24d8f2"), "emissive_cyan", 1.55)
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.0)
	_scan_sfx_handle = AudioManager.play_managed_sfx("scanner_laser_sweep", global_position + Vector3(0.0, 1.3, 0.0), false, false, -1.0, 36.0)
	set_process(true)


func start_laser_scan() -> void:
	if mounted_crate == null or mounted_crate.is_scanned:
		return
	if desk_state == DeskState.SCANNING:
		return
	desk_state = DeskState.SCANNING
	scan_duration = get_effective_scan_duration()
	scan_timer = 0.0
	_scan_progress = 0.0
	_is_scanning_now = true
	_set_indicator(Color("#24d8f2"), "emissive_cyan", 1.55)
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.0)
	_scan_sfx_handle = AudioManager.play_managed_sfx("scanner_laser_sweep", global_position + Vector3(0.0, 1.3, 0.0), false, false, -1.0, 36.0)
	set_process(true)


func cancel_scan_and_return_crate(player: Node) -> void:
	var pid: int = int(player.get("peer_id")) if player != null else 1
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_cancel_scan_return.rpc(desk_id, pid)
		else:
			_rpc_req_cancel_scan_return.rpc_id(1, desk_id)
		return
	_apply_cancel_scan_return_local(pid)


func _apply_cancel_scan_return_local(receiver_pid: int) -> void:
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.06)
		_scan_sfx_handle = -1
	if _scan_beam != null:
		_scan_beam.visible = false
	if _scan_spot != null:
		_scan_spot.light_energy = 0.0
	scan_timer = 0.0
	_scan_progress = 0.0
	_is_scanning_now = false
	_active_minigame_player = null

	var c: CargoCrate = mounted_crate
	mounted_crate = null
	desk_state = DeskState.IDLE
	_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)
	set_process(false)

	if c != null and is_instance_valid(c):
		var target_p: Node = _find_player_by_peer(receiver_pid)
		if target_p != null and _is_player_hands_empty(target_p) and target_p.has_method("pick_up_crate"):
			c.holder_peer_id = receiver_pid
			target_p.call("pick_up_crate", c)
		else:
			c.drop_gentle(global_position + Vector3(0.0, 1.15, 0.85))


func pickup_scanned_crate(player: Node) -> void:
	var pid: int = int(player.get("peer_id")) if player != null else 1
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_pickup_scanned.rpc(desk_id, pid)
		else:
			_rpc_req_pickup_scanned.rpc_id(1, desk_id)
		return
	_apply_pickup_scanned_local(pid)


func _apply_pickup_scanned_local(receiver_pid: int) -> void:
	if mounted_crate == null or not is_instance_valid(mounted_crate):
		reset_desk_hard()
		return
	var c: CargoCrate = mounted_crate
	mounted_crate = null
	desk_state = DeskState.IDLE
	_active_minigame_player = null
	_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)
	set_process(false)
	var target_p: Node = _find_player_by_peer(receiver_pid)
	if target_p != null and _is_player_hands_empty(target_p) and target_p.has_method("pick_up_crate"):
		c.holder_peer_id = receiver_pid
		target_p.call("pick_up_crate", c)
	else:
		c.drop_gentle(global_position + Vector3(0.0, 1.15, 0.85))


func cancel_scan() -> void:
	reset_desk_hard()


func remove_placed_crate(canceller_pid: int = 0) -> void:
	if mounted_crate == null:
		return
	if canceller_pid > 0:
		_apply_cancel_scan_return_local(canceller_pid)
	else:
		_apply_cancel_scan_return_local(1)


func on_crate_taken_externally(crate: CargoCrate) -> void:
	if mounted_crate == crate:
		reset_desk_hard()


func reset_desk_hard() -> void:
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.0)
		_scan_sfx_handle = -1
	if _scan_beam != null:
		_scan_beam.visible = false
	if _scan_spot != null:
		_scan_spot.light_energy = 0.0
	_request_close_minigame()
	mounted_crate = null
	_active_minigame_player = null
	scan_timer = 0.0
	_scan_progress = 0.0
	_green_flash_timer = 0.0
	_action_debounce_timer = 0.0
	_clamp_next_delta = false
	_is_scanning_now = false
	desk_state = DeskState.IDLE
	_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)
	set_process(false)


func complete_math_scan() -> void:
	_confirm_scanned()


func on_math_solved() -> void:
	_confirm_scanned()


func _confirm_scanned() -> void:
	if mounted_crate == null:
		return
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_confirm_scanned.rpc(desk_id)
		else:
			_rpc_req_confirm_scanned.rpc_id(1, desk_id)
		return
	_apply_confirm_scanned_local()


func _apply_confirm_scanned_local() -> void:
	if mounted_crate == null or not is_instance_valid(mounted_crate):
		reset_desk_hard()
		return
	var crate: CargoCrate = mounted_crate
	scan_timer = 0.0
	_scan_progress = 0.0
	_is_scanning_now = false
	_active_minigame_player = null
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.0)
		_scan_sfx_handle = -1
	if _scan_beam != null:
		_scan_beam.visible = false
	if _scan_spot != null:
		_scan_spot.light_energy = 0.0
	crate.is_scanned = true
	crate.set_crate_state(CargoCrate.CrateState.MOUNTED_ON_SCANNER, null, self, get_crate_snap_transform())
	desk_state = DeskState.SCANNED_READY
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 18.0 * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("scanner_conveyor_roll", global_position + Vector3(0.0, 1.1, 0.0), 18.0, -3.0, 1.0)
	AudioManager.play_sfx_3d("math_accept_chime", global_position + Vector3(0.0, 1.5, 0.0), 22.0, 0.0, 1.0)
	NoiseBus.emit_noise(global_position, n_rad, 80.0, "scanner")
	_set_indicator(Color("#26e06a"), "emissive_green", 2.1)
	set_process(false)
	crate_scanned_ready.emit(self, crate)


@rpc("any_peer", "reliable")
func _rpc_req_mount_and_scan(req_crate_id: int, req_desk_id: int) -> void:
	if not multiplayer.is_server() or req_desk_id != desk_id or desk_state != DeskState.IDLE:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_mount_and_scan.rpc(req_crate_id, desk_id, sender_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_mount_and_scan(sync_crate_id: int, sync_desk_id: int, placer_pid: int) -> void:
	if sync_desk_id != desk_id:
		return
	var crate: CargoCrate = _find_crate_by_id(sync_crate_id)
	if crate != null:
		_apply_mount_and_start_scan(crate, placer_pid)


@rpc("any_peer", "reliable")
func _rpc_req_cancel_scan_return(req_desk_id: int) -> void:
	if not multiplayer.is_server() or req_desk_id != desk_id or desk_state != DeskState.SCANNING:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_cancel_scan_return.rpc(desk_id, sender_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_cancel_scan_return(sync_desk_id: int, receiver_pid: int) -> void:
	if sync_desk_id != desk_id:
		return
	_apply_cancel_scan_return_local(receiver_pid)


@rpc("any_peer", "reliable")
func _rpc_req_confirm_scanned(req_desk_id: int) -> void:
	if not multiplayer.is_server() or req_desk_id != desk_id or mounted_crate == null:
		return
	_rpc_sync_confirm_scanned.rpc(desk_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_confirm_scanned(sync_desk_id: int) -> void:
	if sync_desk_id != desk_id:
		return
	_apply_confirm_scanned_local()


@rpc("any_peer", "reliable")
func _rpc_req_pickup_scanned(req_desk_id: int) -> void:
	if not multiplayer.is_server() or req_desk_id != desk_id or desk_state != DeskState.SCANNED_READY:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_pickup_scanned.rpc(desk_id, sender_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_pickup_scanned(sync_desk_id: int, receiver_pid: int) -> void:
	if sync_desk_id != desk_id:
		return
	_apply_pickup_scanned_local(receiver_pid)
