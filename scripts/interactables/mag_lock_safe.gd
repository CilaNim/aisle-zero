class_name MagLockSafe
extends InteractableBase

const HOLD_DURATION: float = 2.5

@export var task_id: String = ""
@export var safe_label: String = "MAG-SAFE"
@export var required_card_id: String = ""

var is_completed: bool = false
var team_has_keycard: bool = false
var _progress: float = 0.0
var _mesh_inst: MeshInstance3D = null


func _ready() -> void:
	add_to_group("mag_lock_safe")
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "MagSafeMesh"
	_mesh_inst.mesh = MeshFactory.get_mag_lock_safe_mesh()
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_inst)

	var lbl: Label3D = Label3D.new()
	lbl.text = safe_label
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.55, 0.88, 1.0)
	lbl.position = Vector3(0.0, 0.62, 0.46)
	add_child(lbl)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(1.00, 1.15, 0.90)
	col.shape = sh
	col.position = Vector3(0.0, 0.05, 0.28)
	area.add_child(col)
	add_child(area)


func notify_team_keycard_found(card_id: String) -> void:
	if card_id == required_card_id or (required_card_id == "" and card_id == task_id):
		team_has_keycard = true
		if not is_completed and _mesh_inst != null:
			_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material("emissive_cyan"))


func _player_has_card(player: Node) -> bool:
	if team_has_keycard:
		return true
	var cid: String = required_card_id if required_card_id != "" else task_id
	if player != null and player.has_method("has_keycard"):
		return bool(player.call("has_keycard", cid))
	return false


func get_prompt_text(player: Node) -> String:
	if is_completed:
		return LocalizationManager.t("prompt_upload_done")
	if not _player_has_card(player):
		return LocalizationManager.t("prompt_mag_safe_need_keycard")
	return LocalizationManager.t("prompt_mag_safe_unlock")


func can_interact(player: Node) -> bool:
	return (not is_completed) and _player_has_card(player)


func interact_hold(player: Node, delta: float) -> float:
	if is_completed or not _player_has_card(player):
		return -1.0
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var dur: float = maxf(1.2, HOLD_DURATION * float(mods.get("task_time_mult", 1.0)))
	_progress = minf(1.0, _progress + delta / dur)
	if _progress >= 1.0:
		var cid: String = required_card_id if required_card_id != "" else task_id
		if player != null and player.has_method("consume_keycard"):
			player.call("consume_keycard", cid)
		if NetworkManager != null and NetworkManager.is_online():
			if NetworkManager.is_authority():
				_rpc_unlock.rpc()
			else:
				_rpc_req_unlock.rpc_id(1)
		else:
			_apply_unlock()
		return 1.0
	return _progress


func interact_release(_player: Node) -> void:
	if not is_completed:
		_progress = maxf(0.0, _progress - 0.15)


@rpc("any_peer", "reliable")
func _rpc_req_unlock() -> void:
	if not multiplayer.is_server() or is_completed:
		return
	_rpc_unlock.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_unlock() -> void:
	_apply_unlock()


func _apply_unlock() -> void:
	if is_completed:
		return
	is_completed = true
	_progress = 1.0
	if _mesh_inst != null:
		_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material("emissive_green"))
	AudioManager.play_sfx_3d("beacon_lock", global_position, 12.0, -5.0, 0.85)
	NoiseBus.emit_noise(global_position, 5.0, 30.0, "mag_safe")
	if task_id != "":
		TaskManager.complete_task(task_id)
