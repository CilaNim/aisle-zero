class_name CargoCrate
extends RigidBody3D

const CRATE_SIZE: Vector3 = Vector3(0.55, 0.45, 0.55)
const THROW_IMPULSE: float = 9.0
const IMPACT_SPEED_THRESHOLD: float = 2.5

@export var task_id: String = ""
@export var crate_code: String = ""
@export var stripe_material_name: String = ""

var is_carried: bool = false
var is_placed_on_desk: bool = false
var is_scanned: bool = false
var is_delivered: bool = false
var holder_peer_id: int = 0

var _armed_for_throw: bool = false
var _last_impact_time: float = -10.0
var _last_speed: float = 0.0
var _physics_col: CollisionShape3D
var _interact_area: Area3D
var _interact_shape: CollisionShape3D


func _ready() -> void:
	collision_layer = 8 | 16
	collision_mask = 1 | 16
	mass = 2.0
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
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


func _physics_process(_delta: float) -> void:
	if not freeze:
		_last_speed = linear_velocity.length()


func get_prompt_text(player: Node) -> String:
	if is_carried or is_delivered or (is_placed_on_desk and not is_scanned):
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
	if is_carried or is_delivered or (is_placed_on_desk and not is_scanned) or holder_peer_id != 0:
		return false
	if player.has_method("is_carrying_crate") and bool(player.call("is_carrying_crate")):
		return false
	if player.has_method("is_carrying_beacon") and bool(player.call("is_carrying_beacon")):
		return false
	return true


func interact(player: Node) -> void:
	if not can_interact(player):
		return
	var pid: int = int(player.get("peer_id")) if player != null else 1
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			if holder_peer_id == 0:
				_rpc_sync_carried.rpc(true, pid)
		else:
			_rpc_req_pickup.rpc_id(1)
		return
	holder_peer_id = pid
	if player.has_method("pick_up_crate"):
		player.call("pick_up_crate", self)


@rpc("any_peer", "reliable")
func _rpc_req_pickup() -> void:
	if not multiplayer.is_server() or holder_peer_id != 0 or is_delivered or (is_placed_on_desk and not is_scanned):
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_carried.rpc(true, sender_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_carried(carried: bool, owner_pid: int) -> void:
	holder_peer_id = owner_pid if carried else 0
	if carried:
		for p: Node in get_tree().get_nodes_in_group("player"):
			if int(p.get("peer_id")) == owner_pid and p.has_method("pick_up_crate"):
				p.call("pick_up_crate", self)
				return
		set_carried_state(true)
	else:
		set_carried_state(false)


@rpc("any_peer", "call_local", "reliable")
func _rpc_sync_drop(world_pos: Vector3) -> void:
	if NetworkManager.is_online() and multiplayer.get_remote_sender_id() != 1 and multiplayer.get_remote_sender_id() != 0:
		return
	holder_peer_id = 0
	var root_n: Node = get_tree().current_scene
	if root_n != null and get_parent() != root_n:
		if get_parent() != null:
			get_parent().remove_child(self)
		root_n.add_child(self)
	drop_gentle(world_pos)


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return


func set_carried_state(carried: bool) -> void:
	is_carried = carried
	freeze = carried
	_armed_for_throw = false
	if _physics_col != null:
		_physics_col.disabled = carried
	if _interact_shape != null:
		_interact_shape.disabled = carried
	if carried:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		reset_physics_interpolation()
	else:
		collision_layer = 8 | 16
		collision_mask = 1 | 16


func place_on_desk(target_transform: Transform3D) -> void:
	is_carried = false
	is_placed_on_desk = true
	freeze = true
	_armed_for_throw = false
	global_transform = target_transform
	reset_physics_interpolation()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if _physics_col != null:
		_physics_col.disabled = true
	if _interact_shape != null:
		_interact_shape.disabled = true


func drop_gentle(world_pos: Vector3) -> void:
	holder_peer_id = 0
	set_carried_state(false)
	global_position = world_pos
	reset_physics_interpolation()
	linear_velocity = Vector3(0.0, -0.5, 0.0)
	AudioManager.play_sfx_3d("crate_drop", global_position, 16.0, -6.0, randf_range(0.92, 1.08))
	NoiseBus.emit_noise(global_position, 6.0, 30.0, "crate_drop")


func throw_crate(world_pos: Vector3, direction: Vector3) -> void:
	holder_peer_id = 0
	set_carried_state(false)
	global_position = world_pos
	reset_physics_interpolation()
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	linear_velocity = Vector3.ZERO
	apply_central_impulse(dir * (THROW_IMPULSE * mass))
	_armed_for_throw = true
	_last_speed = THROW_IMPULSE


func _on_body_entered(_body: Node) -> void:
	if freeze or is_carried:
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
