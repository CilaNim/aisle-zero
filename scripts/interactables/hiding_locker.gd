class_name HidingLocker
extends InteractableBase

signal inspection_changed(active: bool)

const LOCKER_SIZE: Vector3 = Vector3(1.1, 2.2, 0.9)
const SEEN_DISTANCE: float = 7.0
const BREATH_UNHELD_LIMIT: float = 0.85

var is_occupied: bool = false
var occupant_peer_id: int = 0
var entered_unseen: bool = true
var is_being_inspected: bool = false
var batch_body: bool = false

var _breath_compromised: bool = false
var _unheld_timer: float = 0.0
var _occupant: Node = null
var _seen_ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _noise_inside_db: float = 0.0
var _inside_marker: Marker3D
var _exit_marker: Marker3D
var _door_pivot: Node3D
var _body_collider: StaticBody3D


func _ready() -> void:
	add_to_group("locker")
	_build_visuals()
	NoiseBus.noise_emitted.connect(_on_noise_emitted)


func _exit_tree() -> void:
	if NoiseBus != null and NoiseBus.noise_emitted.is_connected(_on_noise_emitted):
		NoiseBus.noise_emitted.disconnect(_on_noise_emitted)


func _process(delta: float) -> void:
	if _noise_inside_db > 0.0:
		_noise_inside_db = maxf(0.0, _noise_inside_db - 8.0 * delta)


func _on_noise_emitted(pos: Vector3, _radius: float, intensity: float, source_type: String) -> void:
	if not is_occupied or source_type == "entity" or source_type == "locker":
		return
	if global_position.distance_to(pos) <= 2.2:
		_noise_inside_db = maxf(_noise_inside_db, intensity)


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_hiding_locker()
	if batch_body:
		var bmesh: MeshInstance3D = visual.find_child("LockerBodyMesh", true, false) as MeshInstance3D
		if bmesh != null:
			set_meta("locker_body_mesh", bmesh.mesh)
			if bmesh.get_parent() != null:
				bmesh.get_parent().remove_child(bmesh)
			bmesh.free()
	add_child(visual)
	_door_pivot = visual.find_child("DoorPivot", true, false) as Node3D

	# Outer collision (disabled when player hides inside)
	_body_collider = StaticBody3D.new()
	_body_collider.collision_layer = 1
	_body_collider.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = LOCKER_SIZE
	bcol.shape = bshape
	bcol.position = Vector3(0.0, 1.1, 0.0)
	_body_collider.add_child(bcol)
	add_child(_body_collider)

	_inside_marker = Marker3D.new()
	_inside_marker.position = Vector3(0.0, 0.08, -0.02)
	add_child(_inside_marker)

	_exit_marker = Marker3D.new()
	_exit_marker.position = Vector3(0.0, 0.08, 1.05)
	add_child(_exit_marker)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var acol: CollisionShape3D = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = LOCKER_SIZE + Vector3(0.30, 0.20, 0.30)
	acol.shape = ashape
	acol.position = Vector3(0.0, 1.1, 0.0)
	area.add_child(acol)
	add_child(area)


func _add_panel(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	add_child(m)


func get_prompt_text(_player: Node) -> String:
	var local_pid: int = NetworkManager.get_local_peer_id() if NetworkManager != null else 1
	if occupant_peer_id != 0 and occupant_peer_id != local_pid:
		return LocalizationManager.t("prompt_locker_occupied")
	if is_occupied:
		return LocalizationManager.t("prompt_locker_exit")
	return LocalizationManager.t("prompt_locker_enter")


func can_interact(_player: Node) -> bool:
	var local_pid: int = NetworkManager.get_local_peer_id() if NetworkManager != null else 1
	if occupant_peer_id != 0 and occupant_peer_id != local_pid:
		return false
	return true


func interact(player: Node) -> void:
	var pid: int = int(player.get("peer_id")) if player != null else 1
	if occupant_peer_id != 0 and occupant_peer_id != pid:
		return
	if is_occupied:
		is_occupied = false
		occupant_peer_id = 0
		if NetworkManager.is_online():
			_rpc_sync_occupant.rpc_id(1, 0)
		entered_unseen = true
		is_being_inspected = false
		_breath_compromised = false
		_unheld_timer = 0.0
		_occupant = null
		_noise_inside_db = 0.0
		if _body_collider != null:
			_body_collider.process_mode = Node.PROCESS_MODE_INHERIT
			for c: Node in _body_collider.get_children():
				if c is CollisionShape3D:
					(c as CollisionShape3D).disabled = false
		if _door_pivot != null:
			_door_pivot.rotation.y = 0.0
		AudioManager.play_sfx_3d("locker_door", global_position, 18.0, 0.0, 1.04)
		NoiseBus.emit_noise(global_position, 7.0, 35.0, "locker")
		if player.has_method("exit_locker"):
			player.call("exit_locker", _exit_marker.global_position)
	else:
		entered_unseen = _check_entered_unseen(player)
		is_occupied = true
		_occupant = player
		_noise_inside_db = 0.0
		for c: Node in _body_collider.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true
		if _door_pivot != null:
			_door_pivot.rotation.y = 0.0
		AudioManager.play_sfx_3d("locker_door", global_position, 18.0, 0.0, 0.96)
		NoiseBus.emit_noise(global_position, 7.0, 35.0, "locker")
		var forward_dir: Vector3 = global_transform.basis.z.normalized()
		if player.has_method("enter_locker"):
			occupant_peer_id = pid
			if NetworkManager.is_online():
				_rpc_sync_occupant.rpc_id(1, pid)
			player.call("enter_locker", self, _inside_marker.global_position, forward_dir)


@rpc("any_peer", "reliable")
func _rpc_sync_occupant(pid: int) -> void:
	if not multiplayer.is_server():
		return
	_rpc_apply_occupant.rpc(pid)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_occupant(pid: int) -> void:
	occupant_peer_id = pid
	is_occupied = (pid != 0)


func set_being_inspected(active: bool) -> void:
	if is_being_inspected == active:
		return
	is_being_inspected = active
	_unheld_timer = 0.0
	if not active:
		_breath_compromised = false
	inspection_changed.emit(active)


func mark_compromised() -> void:
	_breath_compromised = true


func update_breath_inspection(holding_breath: bool, delta: float) -> void:
	if not is_being_inspected or not is_occupied:
		_unheld_timer = 0.0
		return
	if holding_breath:
		_unheld_timer = 0.0
	else:
		_unheld_timer += delta
		if _unheld_timer > BREATH_UNHELD_LIMIT:
			_breath_compromised = true


func is_player_compromised() -> bool:
	if not is_occupied:
		return false
	if not entered_unseen or _breath_compromised:
		return true
	if _noise_inside_db > 15.0:
		return true
	if _occupant != null and _occupant.has_method("is_flashlight_on") and bool(_occupant.call("is_flashlight_on")):
		return true
	return false


func force_open_by_entity() -> void:
	entered_unseen = false
	AudioManager.play_sfx_3d("locker_door", global_position, 22.0, 2.5, 0.85)
	AudioManager.play_sfx_3d("glass_slam", global_position, 20.0, -2.0, 0.92)
	if _door_pivot != null:
		var tw: Tween = create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(_door_pivot, "rotation:y", deg_to_rad(105.0), 0.24)
	if is_occupied:
		is_occupied = false
		is_being_inspected = false
		_breath_compromised = false
		_unheld_timer = 0.0
		var p: Node = _occupant
		_occupant = null
		_noise_inside_db = 0.0
		for c: Node in _body_collider.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = false
		if p != null and p.has_method("exit_locker"):
			p.call("exit_locker", _exit_marker.global_position)


func get_exit_position() -> Vector3:
	if _exit_marker != null:
		return _exit_marker.global_position
	return global_position + global_transform.basis.z.normalized() * 1.05


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return


func _check_entered_unseen(player: Node) -> bool:
	var entities: Array[Node] = get_tree().get_nodes_in_group("entity")
	if entities.is_empty():
		return true
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var target_pos: Vector3 = (player as Node3D).global_position + Vector3(0.0, 1.3, 0.0)
	for ent: Node in entities:
		if not (ent is Node3D):
			continue
		var e3d: Node3D = ent as Node3D
		var eye_pos: Vector3 = e3d.global_position + Vector3(0.0, 2.1, 0.0)
		if eye_pos.distance_squared_to(target_pos) >= SEEN_DISTANCE * SEEN_DISTANCE:
			continue
		_seen_ray_query.from = eye_pos
		_seen_ray_query.to = target_pos
		_seen_ray_query.collision_mask = 1
		var hit: Dictionary = space_state.intersect_ray(_seen_ray_query)
		if hit.is_empty():
			return false
	return true
