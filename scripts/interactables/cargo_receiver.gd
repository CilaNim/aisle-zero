class_name CargoReceiver
extends InteractableBase

signal crate_delivered(crate: CargoCrate, task_id: String)

var _delivered_count: int = 0
var _led_light: OmniLight3D = null
var _flash_timer: float = 0.0
var _deposit_lock_timer: float = 0.0
var _deposit_sfx_handle: int = -1


func _ready() -> void:
	add_to_group("cargo_receiver")
	_build_visuals()


func reset_receiver_state() -> void:
	if _deposit_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_deposit_sfx_handle, 0.0)
		_deposit_sfx_handle = -1
	_flash_timer = 0.0
	_deposit_lock_timer = 0.0
	_delivered_count = 0
	if _led_light != null and is_instance_valid(_led_light):
		_led_light.light_energy = 0.75


func _exit_tree() -> void:
	if _deposit_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_deposit_sfx_handle, 0.0)
		_deposit_sfx_handle = -1


func get_effective_deposit_duration() -> float:
	return AudioManager.get_sfx_duration("receiver_chute_deposit", 1.5)


func _build_visuals() -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "ReceiverMesh"
	mi.mesh = MeshFactory.get_cargo_receiver_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	var lbl: Label3D = Label3D.new()
	lbl.text = "DROP // CHUTE"
	lbl.font_size = 32
	lbl.pixel_size = 0.004
	lbl.modulate = Color("#4ae8a8")
	lbl.position = Vector3(0.0, 1.85, 0.45)
	add_child(lbl)

	_led_light = OmniLight3D.new()
	_led_light.light_color = Color("#26e06a")
	_led_light.light_energy = 0.75
	_led_light.omni_range = 3.5
	_led_light.position = Vector3(0.0, 1.25, 0.65)
	_led_light.shadow_enabled = false
	add_child(_led_light)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bsh: BoxShape3D = BoxShape3D.new()
	bsh.size = Vector3(1.5, 1.7, 1.1)
	bcol.shape = bsh
	bcol.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(bcol)
	add_child(body)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ash: BoxShape3D = BoxShape3D.new()
	ash.size = Vector3(1.9, 2.0, 1.6)
	acol.shape = ash
	acol.position = Vector3(0.0, 1.0, 0.2)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if _deposit_lock_timer > 0.0:
		_deposit_lock_timer = maxf(0.0, _deposit_lock_timer - dt)
	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _led_light != null:
			_led_light.light_energy = 2.8 if _flash_timer > 0.0 else 0.75


func _get_deliverable_crate(player: Node) -> CargoCrate:
	if player == null or not player.has_method("get_carried_crate"):
		return null
	var c: CargoCrate = player.call("get_carried_crate") as CargoCrate
	if c != null and c.task_id != "" and c.is_scanned and not c.is_delivered:
		return c
	return null


func _get_deliverable_bio(player: Node) -> Node3D:
	if player == null or not player.has_method("get_carried_bio_canister"):
		return null
	return player.call("get_carried_bio_canister") as Node3D


func get_prompt_text(player: Node) -> String:
	var c: CargoCrate = _get_deliverable_crate(player)
	if c != null:
		return LocalizationManager.t("prompt_receiver_deposit", [c.crate_code])
	if _get_deliverable_bio(player) != null:
		return LocalizationManager.t("prompt_bio_canister_deliver")
	if player != null and player.has_method("get_carried_crate"):
		var raw: CargoCrate = player.call("get_carried_crate") as CargoCrate
		if raw != null and raw.task_id != "" and not raw.is_scanned:
			return LocalizationManager.t("prompt_receiver_need_scan")
	return LocalizationManager.t("prompt_receiver_empty")


func can_interact(player: Node) -> bool:
	return _get_deliverable_crate(player) != null or _get_deliverable_bio(player) != null


func interact(player: Node) -> void:
	var bio: Node3D = _get_deliverable_bio(player)
	if bio != null:
		if player.has_method("clear_carried_bio_canister"):
			player.call("clear_carried_bio_canister")
		if bio.has_method("mark_delivered"):
			bio.call("mark_delivered")
		_play_accept_fx()
		return
	var c: CargoCrate = _get_deliverable_crate(player)
	if c == null:
		return
	accept_crate(c, player)


func _find_crate_by_id(target_id: int) -> CargoCrate:
	if target_id <= 0 or get_tree() == null:
		return null
	for n: Node in get_tree().get_nodes_in_group("cargo_crates"):
		var cc: CargoCrate = n as CargoCrate
		if cc != null and cc.crate_id == target_id:
			return cc
	return null


func accept_crate(crate: CargoCrate, player: Node = null) -> void:
	if crate == null or crate.is_delivered or not crate.is_scanned:
		return
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_sync_deliver_crate.rpc(crate.crate_id, str(crate.get_path()))
		else:
			_rpc_req_deliver_crate.rpc_id(1, crate.crate_id, str(crate.get_path()))
		return
	_apply_deliver_crate_local(crate, player)


func _apply_deliver_crate_local(crate: CargoCrate, player: Node = null) -> void:
	if crate == null or crate.is_delivered:
		return
	if crate.mounted_desk != null and is_instance_valid(crate.mounted_desk):
		crate.mounted_desk.call("on_crate_taken_externally", crate)
	var holder_pid: int = crate.holder_peer_id
	crate.holder_peer_id = 0
	if player != null and player.has_method("release_carried_crate_for_desk"):
		player.call("release_carried_crate_for_desk")
	elif holder_pid > 0 and get_tree() != null:
		for p: Node in get_tree().get_nodes_in_group("player"):
			if int(p.get("peer_id")) == holder_pid and p.has_method("release_carried_crate_for_desk"):
				p.call("release_carried_crate_for_desk")
				break
	crate.set_crate_state(CargoCrate.CrateState.DELIVERED)
	_delivered_count += 1
	_play_accept_fx()
	if crate.task_id != "":
		TaskManager.complete_task(crate.task_id)
	crate_delivered.emit(crate, crate.task_id)


@rpc("any_peer", "reliable")
func _rpc_req_deliver_crate(req_crate_id: int, crate_path: String = "") -> void:
	if not multiplayer.is_server():
		return
	_rpc_sync_deliver_crate.rpc(req_crate_id, crate_path)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_deliver_crate(sync_crate_id: int, crate_path: String = "") -> void:
	var crate: CargoCrate = _find_crate_by_id(sync_crate_id)
	if crate == null and crate_path != "" and get_tree() != null:
		crate = get_tree().root.get_node_or_null(crate_path) as CargoCrate
	if crate != null:
		_apply_deliver_crate_local(crate, null)


func _play_accept_fx() -> void:
	var dep_dur: float = get_effective_deposit_duration()
	_flash_timer = dep_dur
	_deposit_lock_timer = dep_dur
	if _deposit_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_deposit_sfx_handle, 0.0)
	_deposit_sfx_handle = AudioManager.play_managed_sfx("receiver_chute_deposit", global_position + Vector3(0.0, 1.0, 0.0), false, false, 1.0, 36.0)
	NoiseBus.emit_noise(global_position, 14.0, 62.0, "cargo_receiver")
