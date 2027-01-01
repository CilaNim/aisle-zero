class_name CargoCrate
extends RigidBody3D

enum CrateState { FREE, CARRIED, MOUNTED_ON_SCANNER, DELIVERED }

const CRATE_SIZE: Vector3 = Vector3(0.55, 0.45, 0.55)
const THROW_IMPULSE: float = 9.0
const IMPACT_SPEED_THRESHOLD: float = 2.5

@export var crate_id: int = 0
@export var task_id: String = ""
@export var crate_code: String = ""
@export var stripe_material_name: String = ""

var state: CrateState = CrateState.FREE
var mounted_desk: Node = null

var is_carried: bool = false
var is_placed_on_desk: bool = false
var is_scanned: bool = false
var is_delivered: bool = false
var holder_peer_id: int = 0

var _carrier_anchor: Node3D = null
var _floor_y: float = 0.0
var _snap_on_first_follow: bool = false
var _armed_for_throw: bool = false
var _last_impact_time: float = -10.0
var _last_speed: float = 0.0
var _physics_col: CollisionShape3D
var _interact_area: Area3D
var _interact_shape: CollisionShape3D


func _ready() -> void:
	add_to_group("cargo_crates")
	collision_layer = 8 | 16
	collision_mask = 1 | 16
	mass = 2.0
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body_entered.connect(_on_body_entered)
	_build_visuals()


func _build_visuals() -> void:
	var variant: String = "empty"
	if task_id == "box_a14":
		variant = "a14"
	elif task_id == "box_b07":
		variant = "b07"
	elif task_id == "box_c03":
		variant = "c03"
	elif task_id == "box_d11":
		variant = "d11"
	var visual: Node3D = MeshFactory.create_cargo_crate(variant)
	add_child(visual)

	_physics_col = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = CRATE_SIZE
	_physics_col.shape = box_shape
	add_child(_physics_col)

	if crate_code != "":
		for side: Dictionary in [
			{"pos": Vector3(0.0, 0.0, CRATE_SIZE.z * 0.5 + 0.016), "rot": Vector3.ZERO},
			{"pos": Vector3(0.0, 0.0, -CRATE_SIZE.z * 0.5 - 0.016), "rot": Vector3(0.0, PI, 0.0)},
		]:
			var lbl: Label3D = Label3D.new()
			lbl.text = crate_code
			lbl.font_size = 32
			lbl.pixel_size = 0.004
			lbl.modulate = Color(0.95, 0.92, 0.84)
			lbl.position = side["pos"] as Vector3
			lbl.rotation = side["rot"] as Vector3
			add_child(lbl)

	# Generous Layer 4 interaction collider (+0.15 m margin on each side)
	_interact_area = Area3D.new()
	_interact_area.name = "InteractArea"
	_interact_area.collision_layer = 8
	_interact_area.collision_mask = 0
	_interact_area.monitoring = false
	_interact_area.monitorable = true
	_interact_area.set_meta("interactable", self)
	_interact_shape = CollisionShape3D.new()
	var margin_box: BoxShape3D = BoxShape3D.new()
	margin_box.size = CRATE_SIZE + Vector3(0.30, 0.30, 0.30)
	_interact_shape.shape = margin_box
	_interact_area.add_child(_interact_shape)
	add_child(_interact_area)


func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if state == CrateState.CARRIED:
		if _carrier_anchor != null and is_instance_valid(_carrier_anchor):
			if _snap_on_first_follow:
				_snap_on_first_follow = false
				global_transform = _carrier_anchor.global_transform
				reset_physics_interpolation()
			else:
				var alpha: float = clampf(1.0 - exp(-28.0 * dt), 0.0, 1.0)
				global_transform = global_transform.interpolate_with(_carrier_anchor.global_transform, alpha)
		return
	if state == CrateState.FREE and not freeze:
		if global_position.y < _floor_y + 0.15:
			global_position = Vector3(global_position.x, _floor_y + 0.25, global_position.z)
			linear_velocity = Vector3(linear_velocity.x, maxf(0.0, linear_velocity.y), linear_velocity.z)
			reset_physics_interpolation()
		_last_speed = linear_velocity.length()


func set_crate_state(
	new_state: CrateState,
	carrier_anchor: Node3D = null,
	desk: Node = null,
	world_xform: Transform3D = Transform3D.IDENTITY
) -> void:
	state = new_state
	_armed_for_throw = false
	match new_state:
		CrateState.FREE:
			is_carried = false
			is_placed_on_desk = false
			is_delivered = false
			mounted_desk = null
			_carrier_anchor = null
			holder_peer_id = 0
			visible = true
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = false
			collision_layer = 8 | 16
			collision_mask = 1 | 16
			if _physics_col != null:
				_physics_col.disabled = false
			if _interact_shape != null:
				_interact_shape.disabled = false
			if _interact_area != null:
				_interact_area.collision_layer = 8
			if world_xform != Transform3D.IDENTITY:
				var clamped_xf: Transform3D = world_xform
				clamped_xf.origin.y = maxf(clamped_xf.origin.y, _floor_y + 0.25)
				global_transform = clamped_xf
				reset_physics_interpolation()
		CrateState.CARRIED:
			is_carried = true
			is_placed_on_desk = false
			is_delivered = false
			mounted_desk = null
			_carrier_anchor = carrier_anchor
			_snap_on_first_follow = true
			visible = true
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = true
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			collision_layer = 0
			collision_mask = 0
			if _physics_col != null:
				_physics_col.disabled = true
			if _interact_shape != null:
				_interact_shape.disabled = true
			if _interact_area != null:
				_interact_area.collision_layer = 0
			if carrier_anchor != null and is_instance_valid(carrier_anchor):
				global_transform = carrier_anchor.global_transform
			reset_physics_interpolation()
		CrateState.MOUNTED_ON_SCANNER:
			is_carried = false
			is_placed_on_desk = true
			is_delivered = false
			holder_peer_id = 0
			mounted_desk = desk
			_carrier_anchor = null
			visible = true
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = true
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			collision_layer = 0
			collision_mask = 0
			if _physics_col != null:
				_physics_col.disabled = true
			if _interact_shape != null:
				_interact_shape.disabled = true
			if _interact_area != null:
				_interact_area.collision_layer = 0
			if world_xform != Transform3D.IDENTITY:
				global_transform = world_xform
			reset_physics_interpolation()
		CrateState.DELIVERED:
			is_carried = false
			is_placed_on_desk = false
			is_delivered = true
			holder_peer_id = 0
			mounted_desk = null
			_carrier_anchor = null
			visible = false
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = true
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			collision_layer = 0
			collision_mask = 0
			if _physics_col != null:
				_physics_col.disabled = true
			if _interact_shape != null:
				_interact_shape.disabled = true
			if _interact_area != null:
				_interact_area.collision_layer = 0


func reset_for_shift(spawn_pos: Vector3) -> void:
	is_scanned = false
	is_delivered = false
	holder_peer_id = 0
	_last_speed = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	set_crate_state(CrateState.FREE, null, null, Transform3D(Basis.IDENTITY, spawn_pos))


func get_prompt_text(player: Node) -> String:
	if state == CrateState.MOUNTED_ON_SCANNER and mounted_desk != null and is_instance_valid(mounted_desk):
		return str(mounted_desk.call("get_prompt_text", player))
	if state == CrateState.CARRIED or state == CrateState.DELIVERED:
		return ""
	if player.has_method("is_carrying_crate") and bool(player.call("is_carrying_crate")):
		return ""
	if player.has_method("is_carrying_beacon") and bool(player.call("is_carrying_beacon")):
		return ""
	if is_scanned:
		return LocalizationManager.t("prompt_crate_scanned_pickup", [crate_code])
	if crate_code != "":
		return LocalizationManager.t("prompt_crate_code", [crate_code])
	return LocalizationManager.t("prompt_crate_empty")


func can_interact(player: Node) -> bool:
	if state == CrateState.MOUNTED_ON_SCANNER and mounted_desk != null and is_instance_valid(mounted_desk):
		return bool(mounted_desk.call("can_interact", player))
	if state != CrateState.FREE or holder_peer_id != 0:
		return false
	if player.has_method("is_carrying_crate") and bool(player.call("is_carrying_crate")):
		return false
	if player.has_method("is_carrying_beacon") and bool(player.call("is_carrying_beacon")):
		return false
	return true


func interact(player: Node) -> void:
	if state == CrateState.MOUNTED_ON_SCANNER and mounted_desk != null and is_instance_valid(mounted_desk):
		mounted_desk.call("interact", player)
		return
	if not can_interact(player):
		return
	var pid: int = int(player.get("peer_id")) if player != null else 1
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			if holder_peer_id == 0 and state == CrateState.FREE:
				_rpc_sync_carried.rpc(true, pid, crate_id)
		else:
			_rpc_req_pickup.rpc_id(1, crate_id)
		return
	holder_peer_id = pid
	if player.has_method("pick_up_crate"):
		player.call("pick_up_crate", self)


@rpc("any_peer", "reliable")
func _rpc_req_pickup(req_crate_id: int = 0) -> void:
	if not multiplayer.is_server():
		return
	if req_crate_id > 0 and req_crate_id != crate_id:
		return
	if holder_peer_id != 0 or state != CrateState.FREE:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_carried.rpc(true, sender_id, crate_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_carried(carried: bool, owner_pid: int, sync_crate_id: int = 0) -> void:
	if sync_crate_id > 0 and sync_crate_id != crate_id:
		return
	holder_peer_id = owner_pid if carried else 0
	if carried:
		for p: Node in get_tree().get_nodes_in_group("player"):
			if int(p.get("peer_id")) == owner_pid and p.has_method("pick_up_crate"):
				p.call("pick_up_crate", self)
				return
		set_crate_state(CrateState.CARRIED, null, null)
	else:
		set_crate_state(CrateState.FREE, null, null)


@rpc("any_peer", "call_local", "reliable")
func _rpc_sync_drop(world_pos: Vector3) -> void:
	if NetworkManager.is_online() and multiplayer.get_remote_sender_id() != 1 and multiplayer.get_remote_sender_id() != 0:
		return
	holder_peer_id = 0
	drop_gentle(world_pos)


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return


func set_carried_state(carried: bool) -> void:
	if carried:
		set_crate_state(CrateState.CARRIED, _carrier_anchor, null)
	else:
		set_crate_state(CrateState.FREE, null, null)


func place_on_desk(target_transform: Transform3D, desk: Node = null) -> void:
	set_crate_state(CrateState.MOUNTED_ON_SCANNER, null, desk, target_transform)


func drop_gentle(world_pos: Vector3) -> void:
	holder_peer_id = 0
	var prev_desk: Node = mounted_desk
	mounted_desk = null
	if prev_desk != null and is_instance_valid(prev_desk) and prev_desk.has_method("on_crate_taken_externally"):
		prev_desk.call("on_crate_taken_externally", self)
	var clamped_pos: Vector3 = Vector3(world_pos.x, maxf(world_pos.y, _floor_y + 0.25), world_pos.z)
	set_crate_state(CrateState.FREE, null, null, Transform3D(Basis.IDENTITY, clamped_pos))
	linear_velocity = Vector3(0.0, -0.5, 0.0)
	angular_velocity = Vector3.ZERO
	AudioManager.play_sfx_3d("crate_drop", global_position, 16.0, -6.0, randf_range(0.92, 1.08))
	NoiseBus.emit_noise(global_position, 6.0, 30.0, "crate_drop")


func throw_crate(world_pos: Vector3, direction: Vector3) -> void:
	holder_peer_id = 0
	var prev_desk: Node = mounted_desk
	mounted_desk = null
	if prev_desk != null and is_instance_valid(prev_desk) and prev_desk.has_method("on_crate_taken_externally"):
		prev_desk.call("on_crate_taken_externally", self)
	var clamped_pos: Vector3 = Vector3(world_pos.x, maxf(world_pos.y, _floor_y + 0.25), world_pos.z)
	set_crate_state(CrateState.FREE, null, null, Transform3D(Basis.IDENTITY, clamped_pos))
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	apply_central_impulse(dir * (THROW_IMPULSE * mass))
	_armed_for_throw = true
	_last_speed = THROW_IMPULSE


func _on_body_entered(_body: Node) -> void:
	if state != CrateState.FREE or freeze:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_impact_time < 0.35:
		return
	var speed: float = maxf(_last_speed, linear_velocity.length())
	if _armed_for_throw and speed > IMPACT_SPEED_THRESHOLD:
		_last_impact_time = now
		_armed_for_throw = false
		AudioManager.play_sfx_3d("crate_drop", global_position, 28.0, 2.0, randf_range(0.88, 1.05))
		NoiseBus.emit_noise(global_position, 22.0, 90.0, "crate_throw")
	elif speed > 3.2:
		_last_impact_time = now
		AudioManager.play_sfx_3d("crate_drop", global_position, 16.0, -4.0, randf_range(0.9, 1.1))
		NoiseBus.emit_noise(global_position, 6.0, 30.0, "crate_drop")
