class_name BeaconModule
extends InteractableBase

@export var beacon_label: String = "BCN"
@export var beacon_series: String = "ALPHA"

var is_carried: bool = false
var is_mounted: bool = false
var holder_peer_id: int = 0
var _interact_shape: CollisionShape3D


func _ready() -> void:
	add_to_group("beacon_module")
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_beacon_module()
	add_child(visual)

	var lbl: Label3D = Label3D.new()
	lbl.text = "%s [%s]" % [beacon_label, beacon_series]
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.56, 0.92, 1.0)
	lbl.position = Vector3(0.0, 0.56, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	_interact_shape = CollisionShape3D.new()
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(0.68, 0.72, 0.68)
	_interact_shape.shape = ashape
	_interact_shape.position = Vector3(0.0, 0.28, 0.0)
	area.add_child(_interact_shape)
	add_child(area)


func get_prompt_text(player: Node) -> String:
	if is_carried or is_mounted:
		return ""
	if player.has_method("is_carrying_crate") and bool(player.call("is_carrying_crate")):
		return ""
	if player.has_method("is_carrying_beacon") and bool(player.call("is_carrying_beacon")):
		return ""
	return LocalizationManager.t("prompt_beacon_pickup")


func can_interact(player: Node) -> bool:
	if is_carried or is_mounted or holder_peer_id != 0:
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
	if player.has_method("pick_up_beacon"):
		player.call("pick_up_beacon", self)


@rpc("any_peer", "reliable")
func _rpc_req_pickup() -> void:
	if not multiplayer.is_server() or holder_peer_id != 0 or is_mounted:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_rpc_sync_carried.rpc(true, sender_id)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_carried(carried: bool, owner_pid: int) -> void:
	holder_peer_id = owner_pid if carried else 0
	if carried:
		for p: Node in get_tree().get_nodes_in_group("player"):
			if int(p.get("peer_id")) == owner_pid and p.has_method("pick_up_beacon"):
				p.call("pick_up_beacon", self)
				return
		set_carried_state(true)
	else:
		set_carried_state(false)


func set_carried_state(carried: bool) -> void:
	is_carried = carried
	if _interact_shape != null:
		_interact_shape.disabled = carried
	reset_physics_interpolation()


func place_at(target_xform: Transform3D) -> void:
	holder_peer_id = 0
	is_carried = false
	global_transform = target_xform
	if _interact_shape != null:
		_interact_shape.disabled = false
	reset_physics_interpolation()
