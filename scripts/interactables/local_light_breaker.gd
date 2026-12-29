class_name LocalLightBreaker
extends InteractableBase

signal breaker_toggled(breaker_id: String, active_darkness: bool, batched_index: int)

@export var breaker_id: String = ""
@export var sector_id: String = ""
@export var duration_sec: float = 35.0
@export var use_batched_visual: bool = false
@export var batched_index: int = -1

var remaining_sec: float = 0.0
var _mesh_inst: MeshInstance3D = null


func _ready() -> void:
	add_to_group("light_breaker")
	if not use_batched_visual:
		_mesh_inst = MeshInstance3D.new()
		_mesh_inst.name = "BreakerMesh"
		_mesh_inst.mesh = MeshFactory.get_light_breaker_mesh()
		_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh_inst)

	var area: Area3D = Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interactable", self)
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(0.75, 0.95, 0.55)
	col.shape = sh
	col.position = Vector3(0.0, 0.0, 0.15)
	area.add_child(col)
	add_child(area)


func _process(delta: float) -> void:
	if remaining_sec > 0.0:
		remaining_sec = maxf(0.0, remaining_sec - delta)
		if remaining_sec <= 0.0:
			breaker_toggled.emit(breaker_id, false, batched_index)


func get_prompt_text(_player: Node) -> String:
	if remaining_sec > 0.0:
		return LocalizationManager.t("prompt_light_breaker_cd", [int(ceil(remaining_sec))])
	return LocalizationManager.t("prompt_light_breaker")


func can_interact(_player: Node) -> bool:
	return remaining_sec <= 0.0


func interact(_player: Node) -> void:
	if remaining_sec > 0.0:
		return
	if NetworkManager != null and NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_apply_toggle.rpc()
		else:
			_rpc_req_toggle.rpc_id(1)
		return
	_apply_toggle()


@rpc("any_peer", "reliable")
func _rpc_req_toggle() -> void:
	if not multiplayer.is_server() or remaining_sec > 0.0:
		return
	_rpc_apply_toggle.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_apply_toggle() -> void:
	_apply_toggle()


func _apply_toggle() -> void:
	remaining_sec = duration_sec
	AudioManager.play_sfx_3d("light_switch_clack", global_position, 14.0, 0.0, 1.0)
	NoiseBus.emit_noise(global_position, 5.0, 22.0, "light_breaker")
	var tree: SceneTree = get_tree()
	if tree != null:
		var cullers: Array[Node] = tree.get_nodes_in_group("zone_light_culler")
		if not cullers.is_empty() and cullers[0].has_method("suppress_lights_near"):
			cullers[0].call("suppress_lights_near", global_position, duration_sec, 2)
	breaker_toggled.emit(breaker_id, true, batched_index)
