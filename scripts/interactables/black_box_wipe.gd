class_name BlackBoxWipe
extends InteractableBase

signal black_box_ready_requested(task_id: String)

enum State { IDLE, WIPING, READY_TO_COLLECT, DONE }

const WIPE_DURATION: float = 8.5

@export var task_id: String = ""
@export var box_label: String = "BLK-BOX"

var state: State = State.IDLE
var _elapsed: float = 0.0
var _pulse: float = 0.0
var _mesh_inst: MeshInstance3D = null


func _ready() -> void:
	add_to_group("black_box_wipe")
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "BlackBoxMesh"
	_mesh_inst.mesh = MeshFactory.get_black_box_wipe_mesh()
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_inst)

	var lbl: Label3D = Label3D.new()
	lbl.text = box_label
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.modulate = Color(1.0, 0.56, 0.25)
	lbl.position = Vector3(0.0, 0.52, 0.34)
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
	sh.size = Vector3(0.95, 0.95, 0.85)
	col.shape = sh
	col.position = Vector3(0.0, 0.0, 0.24)
	area.add_child(col)
	add_child(area)


func _set_led(mat_name: String) -> void:
	if _mesh_inst != null:
		_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material(mat_name))


func _process(delta: float) -> void:
	if state == State.WIPING:
		_elapsed += delta
		_pulse += delta * 5.0
		_set_led("emissive_red" if sin(_pulse) > 0.0 else "emissive_amber")
		if _elapsed >= WIPE_DURATION:
			_enter_ready()


func _enter_ready() -> void:
	state = State.READY_TO_COLLECT
	_elapsed = WIPE_DURATION
	_set_led("emissive_green")
	AudioManager.play_sfx_3d("ui_click", global_position, 14.0, -4.0, 1.35)
	black_box_ready_requested.emit(task_id)


func get_progress_ratio() -> float:
	return clampf(_elapsed / WIPE_DURATION, 0.0, 1.0)


func is_ready_to_collect() -> bool:
	return state == State.READY_TO_COLLECT


func get_prompt_text(_player: Node) -> String:
	match state:
		State.IDLE:
			return LocalizationManager.t("prompt_black_box_start")
		State.WIPING:
			return LocalizationManager.t("prompt_black_box_wiping", [int(round(get_progress_ratio() * 100.0))])
		State.READY_TO_COLLECT:
			return LocalizationManager.t("prompt_black_box_collect")
		State.DONE:
			return LocalizationManager.t("prompt_upload_done")
	return ""


func can_interact(_player: Node) -> bool:
	return state == State.IDLE or state == State.READY_TO_COLLECT


func interact(_player: Node) -> void:
	if state == State.IDLE:
		if NetworkManager != null and NetworkManager.is_online():
			if NetworkManager.is_authority():
				_rpc_start_wipe.rpc()
			else:
				_rpc_req_start_wipe.rpc_id(1)
		else:
			_apply_start_wipe()
	elif state == State.READY_TO_COLLECT:
		if NetworkManager != null and NetworkManager.is_online():
			if NetworkManager.is_authority():
				_rpc_collect_chip.rpc()
			else:
				_rpc_req_collect_chip.rpc_id(1)
		else:
			_apply_collect_chip()


@rpc("any_peer", "reliable")
func _rpc_req_start_wipe() -> void:
	if not multiplayer.is_server() or state != State.IDLE:
		return
	_rpc_start_wipe.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_start_wipe() -> void:
	_apply_start_wipe()


func _apply_start_wipe() -> void:
	if state != State.IDLE:
		return
	state = State.WIPING
	_elapsed = 0.0
	_set_led("emissive_red")
	AudioManager.play_sfx_3d("light_switch_clack", global_position, 10.0, -5.0, 1.15)
	NoiseBus.emit_noise(global_position, 4.5, 26.0, "black_box_wipe")
	# Kills the nearest ceiling lamp leaving a pulsing red LED in the dark
	var tree: SceneTree = get_tree()
	if tree != null:
		var cullers: Array[Node] = tree.get_nodes_in_group("zone_light_culler")
		if not cullers.is_empty() and cullers[0].has_method("suppress_lights_near"):
			cullers[0].call("suppress_lights_near", global_position, WIPE_DURATION + 4.0, 1)


@rpc("any_peer", "reliable")
func _rpc_req_collect_chip() -> void:
	if not multiplayer.is_server() or state != State.READY_TO_COLLECT:
		return
	_rpc_collect_chip.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_collect_chip() -> void:
	_apply_collect_chip()


func _apply_collect_chip() -> void:
	if state != State.READY_TO_COLLECT:
		return
	state = State.DONE
	_set_led("emissive_green")
	AudioManager.play_sfx_3d("scanner_beep", global_position, 10.0, -7.0, 1.40)
	if task_id != "":
		TaskManager.complete_task(task_id)
