class_name KeycardPickup
extends InteractableBase

signal keycard_picked(card_id: String)

@export var card_id: String = ""
@export var sector_hint: String = ""

var collected: bool = false
var _mesh_inst: MeshInstance3D = null
var _area: Area3D = null


func _ready() -> void:
	add_to_group("keycard_pickup")
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "KeycardMesh"
	_mesh_inst.mesh = MeshFactory.get_keycard_mesh()
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_inst)

	_area = Area3D.new()
	_area.name = "InteractArea"
	_area.collision_layer = 8
	_area.collision_mask = 0
	_area.monitoring = false
	_area.monitorable = true
	_area.set_meta("interactable", self)
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(0.68, 0.55, 0.68)
	col.shape = sh
	col.position = Vector3(0.0, 0.14, 0.0)
	_area.add_child(col)
	add_child(_area)


func get_prompt_text(_player: Node) -> String:
	if collected:
		return ""
	return LocalizationManager.t("prompt_keycard_take")


func can_interact(_player: Node) -> bool:
	return not collected


func interact(player: Node) -> void:
	if collected:
		return
	if player != null and player.has_method("add_keycard"):
		player.call("add_keycard", card_id)
	if NetworkManager != null and NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_collect.rpc()
		else:
			_rpc_req_collect.rpc_id(1)
		return
	_apply_collected()


@rpc("any_peer", "reliable")
func _rpc_req_collect() -> void:
	if not multiplayer.is_server() or collected:
		return
	_rpc_collect.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_collect() -> void:
	_apply_collected()


func _apply_collected() -> void:
	if collected:
		return
	collected = true
	visible = false
	if _area != null:
		_area.monitorable = false
	AudioManager.play_sfx_2d("ui_click", -6.0, 1.28)
	# Notify paired MagLockSafe(s) so Co-op teams never soft-lock on carrier disconnect
	var tree: SceneTree = get_tree()
	if tree != null:
		for safe_n: Node in tree.get_nodes_in_group("mag_lock_safe"):
			if safe_n.has_method("notify_team_keycard_found"):
				safe_n.call("notify_team_keycard_found", card_id)
	keycard_picked.emit(card_id)
