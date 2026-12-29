class_name ScanningDesk
extends InteractableBase

signal scan_math_requested(desk: ScanningDesk, crate: CargoCrate)

const SCAN_DURATION: float = 2.0

var scan_duration: float = 5.0
var _placed_crate: CargoCrate = null
var _scan_progress: float = 0.0
var _green_flash_timer: float = 0.0
var _scan_sfx_handle: int = -1
var _laser_scan_timer: float = 0.0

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


func _exit_tree() -> void:
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.0)
		_scan_sfx_handle = -1


func get_effective_scan_duration() -> float:
	return maxf(5.0, AudioManager.get_sfx_duration("scanner_laser_sweep", 5.0))


func get_is_scanning() -> bool:
	return _is_scanning_now


func get_scan_progress() -> float:
	return _scan_progress


func _find_crate_by_path(crate_path: String) -> CargoCrate:
	if crate_path == "" or get_tree() == null:
		return null
	var node: Node = get_tree().root.get_node_or_null(crate_path)
	return node as CargoCrate


func _find_player_by_peer(pid: int) -> Node:
	if get_tree() == null:
		return null
	for p: Node in get_tree().get_nodes_in_group("player"):
		if int(p.get("peer_id")) == pid:
			return p
	return null


func _apply_place_crate_local(crate: CargoCrate, placer_pid: int) -> void:
	if crate == null or crate.task_id == "":
		return
	var placer: Node = _find_player_by_peer(placer_pid)
	if placer != null and placer.has_method("release_carried_crate_for_desk"):
		placer.call("release_carried_crate_for_desk")
	if crate.get_parent() != self:
		if crate.get_parent() != null:
			crate.get_parent().remove_child(crate)
		add_child(crate)
	crate.place_on_desk(_slot_marker.global_transform)
	_placed_crate = crate
	_scan_progress = 0.0
	_set_indicator(Color("#e0b000"), "target_stripe_a", 1.35)


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_scanning_desk()
	add_child(visual)
	_indicator_mesh = visual.find_child("IndicatorMesh", true, false) as MeshInstance3D
	_indicator_light = visual.find_child("IndicatorLight", true, false) as OmniLight3D
	_scan_beam = visual.find_child("ScanBeam", true, false) as MeshInstance3D
	_scan_spot = visual.find_child("ScanSpotLight", true, false) as SpotLight3D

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
	ashape.size = Vector3(2.5, 2.0, 1.4)
	acol.shape = ashape
	acol.position = Vector3(0.0, 1.0, 0.0)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if _laser_scan_timer > 0.0:
		if _placed_crate == null or not is_instance_valid(_placed_crate):
			cancel_scan()
		else:
			_laser_scan_timer = maxf(0.0, _laser_scan_timer - delta)
			_scan_progress = clampf(1.0 - (_laser_scan_timer / maxf(0.1, scan_duration)), 0.0, 1.0)
			_is_scanning_now = true
			if _laser_scan_timer <= 0.0:
				_complete_scan()
	if _green_flash_timer > 0.0:
		_green_flash_timer -= delta
		if _green_flash_timer <= 0.0 and _placed_crate == null:
			_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)
	if _scan_beam != null:
		_scan_beam.visible = _is_scanning_now and _placed_crate != null
		if _scan_beam.visible:
			var sweep_speed: float = TAU / maxf(1.0, scan_duration * 0.5)
			_beam_phase += delta * sweep_speed
			_scan_beam.position.z = sin(_beam_phase) * 0.24
	if _scan_spot != null:
		_scan_spot.light_energy = 1.65 if (_is_scanning_now and _placed_crate != null) else 0.0
	if _laser_scan_timer <= 0.0:
		_is_scanning_now = false


func _set_indicator(col: Color, mat_name: String, energy: float) -> void:
	if _indicator_mesh != null:
		_indicator_mesh.material_override = ProceduralMaterials.get_material(mat_name)
	if _indicator_light != null:
		_indicator_light.light_color = col
		_indicator_light.light_energy = energy


func has_unscanned_crate() -> bool:
	return _placed_crate != null


func get_prompt_text(player: Node) -> String:
	if _placed_crate != null:
		if _placed_crate.is_scanned:
			return ""
		return LocalizationManager.t("prompt_desk_verify", [_placed_crate.crate_code])
	if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
		return LocalizationManager.t("prompt_bio_canister_deliver")
	if player.has_method("get_carried_crate"):
		var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
		if carried != null:
			if carried.task_id != "":
				return LocalizationManager.t("prompt_desk_place", [carried.crate_code])
			return LocalizationManager.t("prompt_desk_need_target")
	return LocalizationManager.t("prompt_desk_empty")


func can_interact(player: Node) -> bool:
	if _placed_crate != null:
		return not _placed_crate.is_scanned
	if player.has_method("is_carrying_bio_canister") and bool(player.call("is_carrying_bio_canister")):
		return true
	if player.has_method("get_carried_crate"):
		var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
		return carried != null and carried.task_id != ""
	return false


func interact(player: Node) -> void:
	if _placed_crate != null:
		if not _placed_crate.is_scanned:
			scan_math_requested.emit(self, _placed_crate)
		return
	if player.has_method("get_carried_bio_canister"):
		var cn: Node3D = player.call("get_carried_bio_canister") as Node3D
		if cn != null:
			if player.has_method("clear_carried_bio_canister"):
				player.call("clear_carried_bio_canister")
			if cn.has_method("mark_delivered"):
				cn.call("mark_delivered")
			_green_flash_timer = 1.6
			_set_indicator(Color("#26e06a"), "emissive_green", 1.45)
			return
	if not player.has_method("get_carried_crate"):
		return
	var carried: CargoCrate = player.call("get_carried_crate") as CargoCrate
	if carried == null or carried.task_id == "":
		return
	var placer_pid: int = int(player.get("peer_id")) if player != null else 1
	if NetworkManager.is_online():
		var cpath: String = str(carried.get_path())
		if NetworkManager.is_authority():
			_rpc_sync_place_crate.rpc(cpath, placer_pid)
		else:
			_rpc_req_place_crate.rpc_id(1, cpath, placer_pid)
		return
	_apply_place_crate_local(carried, placer_pid)


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return


func _apply_start_scan_local() -> void:
	if _placed_crate == null or _placed_crate.is_scanned:
		return
	scan_duration = get_effective_scan_duration()
	_laser_scan_timer = scan_duration
	_scan_progress = 0.0
	_is_scanning_now = true
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.04)
	_scan_sfx_handle = AudioManager.play_managed_sfx("scanner_laser_sweep", global_position + Vector3(0.0, 1.3, 0.0), false, false, -1.0, 22.0)


func start_laser_scan() -> void:
	if _placed_crate == null or _placed_crate.is_scanned:
		return
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_start_scan.rpc()
		else:
			_rpc_req_start_scan.rpc_id(1)
		return
	_apply_start_scan_local()


func _apply_cancel_scan_local(release_crate: bool) -> void:
	_laser_scan_timer = 0.0
	_scan_progress = 0.0
	_is_scanning_now = false
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.08)
		_scan_sfx_handle = -1
	if release_crate and _placed_crate != null and is_instance_valid(_placed_crate):
		var c: CargoCrate = _placed_crate
		_placed_crate = null
		c.is_placed_on_desk = false
		c.holder_peer_id = 0
		c.position = Vector3(0.75, 1.13, 0.0)
		c.visible = true
		if c._interact_shape != null:
			c._interact_shape.disabled = false
		if c._physics_col != null:
			c._physics_col.disabled = false
		c.freeze = true
	if _placed_crate == null:
		_set_indicator(Color("#ff3b2f"), "emissive_red", 0.9)


func cancel_scan() -> void:
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_cancel_scan.rpc(false)
		else:
			_rpc_req_cancel_scan.rpc_id(1, false)
		return
	_apply_cancel_scan_local(false)


func remove_placed_crate(_canceller_pid: int = 0) -> void:
	if _placed_crate == null:
		return
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_cancel_scan.rpc(true)
		else:
			_rpc_req_cancel_scan.rpc_id(1, true)
		return
	_apply_cancel_scan_local(true)


func complete_math_scan() -> void:
	_complete_scan()


func on_math_solved() -> void:
	_complete_scan()


func _complete_scan() -> void:
	if _placed_crate == null:
		return
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_complete_scan.rpc()
		else:
			_rpc_req_complete_scan.rpc_id(1)
		return
	_apply_complete_scan_local()


func _apply_complete_scan_local() -> void:
	if _placed_crate == null:
		return
	var crate: CargoCrate = _placed_crate
	_placed_crate = null
	_scan_progress = 0.0
	_laser_scan_timer = 0.0
	_is_scanning_now = false
	crate.is_scanned = true
	crate.is_placed_on_desk = false
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 18.0 * float(mods.get("task_noise_mult", 1.0))
	if _scan_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_scan_sfx_handle, 0.08)
		_scan_sfx_handle = -1
	_scan_sfx_handle = AudioManager.play_managed_sfx("scanner_laser_sweep", global_position + Vector3(0.0, 1.3, 0.0), false, false, -1.5, 22.0)
	AudioManager.play_sfx_3d("scanner_conveyor_roll", global_position + Vector3(0.0, 1.1, 0.0), 18.0, -3.0, 1.0)
	AudioManager.play_sfx_3d("math_accept_chime", global_position + Vector3(0.0, 1.5, 0.0), 22.0, 0.0, 1.0)
	NoiseBus.emit_noise(global_position, n_rad, 80.0, "scanner")
	_set_indicator(Color("#26e06a"), "emissive_green", 2.1)
	_green_flash_timer = maxf(4.0, get_effective_scan_duration())
	# Keep scanned crate visible & pickupable on the output edge of the scanner desk for CargoReceiver delivery
	crate.position = Vector3(0.75, 1.13, 0.0)
	crate.visible = true
	if crate._interact_shape != null:
		crate._interact_shape.disabled = false
	if crate._physics_col != null:
		crate._physics_col.disabled = false
	crate.freeze = true


@rpc("any_peer", "reliable")
func _rpc_req_place_crate(crate_path: String, placer_pid: int) -> void:
	if not multiplayer.is_server() or _placed_crate != null:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_place_crate.rpc(crate_path, sender_id if sender_id > 0 else placer_pid)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_place_crate(crate_path: String, placer_pid: int) -> void:
	var crate: CargoCrate = _find_crate_by_path(crate_path)
	if crate != null:
		_apply_place_crate_local(crate, placer_pid)


@rpc("any_peer", "reliable")
func _rpc_req_start_scan() -> void:
	if not multiplayer.is_server() or _placed_crate == null or _placed_crate.is_scanned:
		return
	_rpc_sync_start_scan.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_start_scan() -> void:
	_apply_start_scan_local()


@rpc("any_peer", "reliable")
func _rpc_req_cancel_scan(release_crate: bool) -> void:
	if not multiplayer.is_server():
		return
	_rpc_sync_cancel_scan.rpc(release_crate)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_cancel_scan(release_crate: bool) -> void:
	_apply_cancel_scan_local(release_crate)


@rpc("any_peer", "reliable")
func _rpc_req_complete_scan() -> void:
	if not multiplayer.is_server() or _placed_crate == null:
		return
	_rpc_sync_complete_scan.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_complete_scan() -> void:
	_apply_complete_scan_local()
