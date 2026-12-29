class_name OpticalRelay
extends InteractableBase

const STAGE_DURATION: float = 1.6
const TOTAL_STAGES: int = 3

@export var task_id: String = ""
@export var relay_label: String = "OPT-01"

var is_done: bool = false
var _stage: int = 0
var _progress: float = 0.0
var _is_holding: bool = false
var _status_light: OmniLight3D = null


func _ready() -> void:
	add_to_group("optical_relay")
	_build_visuals()


func _build_visuals() -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "OpticalRelayMesh"
	mi.mesh = MeshFactory.get_optical_relay_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	var lbl: Label3D = Label3D.new()
	lbl.text = relay_label
	lbl.font_size = 28
	lbl.pixel_size = 0.004
	lbl.modulate = Color("#4ae8ff")
	lbl.position = Vector3(0.0, 0.72, 0.14)
	add_child(lbl)

	_status_light = OmniLight3D.new()
	_status_light.light_color = Color("#4ae8ff")
	_status_light.light_energy = 0.85
	_status_light.omni_range = 3.2
	_status_light.position = Vector3(0.0, 0.2, 0.25)
	_status_light.shadow_enabled = false
	add_child(_status_light)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bsh: BoxShape3D = BoxShape3D.new()
	bsh.size = Vector3(0.70, 0.90, 0.45)
	bcol.shape = bsh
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
	ash.size = Vector3(1.10, 1.30, 0.95)
	acol.shape = ash
	acol.position = Vector3(0.0, 0.0, 0.20)
	area.add_child(acol)
	add_child(area)


func get_prompt_text(_player: Node) -> String:
	if is_done:
		return LocalizationManager.t("prompt_relay_done")
	return LocalizationManager.t("prompt_relay_hold", [_stage + 1, TOTAL_STAGES, int(round(_progress * 100.0))])


func can_interact(_player: Node) -> bool:
	return not is_done


func interact(_player: Node) -> void:
	return


func interact_hold(_player: Node, delta: float) -> float:
	if is_done:
		return -1.0
	_is_holding = true
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var dur: float = maxf(0.8, STAGE_DURATION * float(mods.get("task_time_mult", 1.0)))
	_progress = minf(1.0, _progress + delta / dur)
	if _progress >= 1.0:
		_stage += 1
		_progress = 0.0
		AudioManager.play_sfx_3d("relay_ping_lock", global_position, 22.0, -1.0, 0.95 + float(_stage) * 0.08)
		NoiseBus.emit_noise(global_position, 14.0, 62.0, "optical_relay")
		if _stage >= TOTAL_STAGES:
			if NetworkManager.is_online():
				if NetworkManager.is_authority():
					_rpc_sync_relay_done.rpc()
				else:
					_rpc_req_relay_done.rpc_id(1)
			else:
				_mark_done_local()
			return 1.0
	return (float(_stage) + _progress) / float(TOTAL_STAGES)


func interact_release(_player: Node) -> void:
	if _is_holding and not is_done and _progress > 0.12 and _progress < 1.0:
		_progress = maxf(0.0, _progress - 0.30)
		AudioManager.play_sfx_3d("relay_fault_buzz", global_position, 22.0, 0.0, 1.0)
		NoiseBus.emit_noise(global_position, 18.0, 75.0, "optical_relay_fault")
	_is_holding = false


@rpc("any_peer", "reliable")
func _rpc_req_relay_done() -> void:
	if multiplayer.is_server() and not is_done:
		_rpc_sync_relay_done.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_relay_done() -> void:
	_mark_done_local()


func _mark_done_local() -> void:
	if is_done:
		return
	is_done = true
	_stage = TOTAL_STAGES
	_progress = 1.0
	if _status_light != null:
		_status_light.light_color = Color("#26e06a")
		_status_light.light_energy = 1.4
	if task_id != "":
		TaskManager.complete_task(task_id)
