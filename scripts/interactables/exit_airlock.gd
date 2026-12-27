class_name ExitAirlock
extends InteractableBase

const HOLD_DECAY_DELAY: float = 2.5
const HOLD_DECAY_RATE: float = 0.12
const SIREN_INTERVAL: float = 1.5

var _beacon_mesh: MeshInstance3D
var _beacon_light: OmniLight3D
var _override_progress: float = 0.0
var _siren_timer: float = 0.0
var _decay_delay_timer: float = 0.0
var _is_holding: bool = false


func _ready() -> void:
	_build_visuals()
	TaskManager.all_tasks_completed.connect(_on_all_tasks_completed)
	TaskManager.task_updated.connect(_on_task_updated)
	_refresh_status()


func _build_visuals() -> void:
	var frame: MeshInstance3D = MeshInstance3D.new()
	var fbox: BoxMesh = BoxMesh.new()
	fbox.size = Vector3(2.4, 2.8, 0.45)
	frame.mesh = fbox
	frame.position = Vector3(0.0, 1.4, 0.0)
	frame.material_override = ProceduralMaterials.get_material("rack_metal")
	add_child(frame)

	var door_slab: MeshInstance3D = MeshInstance3D.new()
	var dbox: BoxMesh = BoxMesh.new()
	dbox.size = Vector3(1.8, 2.5, 0.25)
	door_slab.mesh = dbox
	door_slab.position = Vector3(0.0, 1.25, 0.16)
	door_slab.material_override = ProceduralMaterials.get_material("locker_metal")
	add_child(door_slab)

	_beacon_mesh = MeshInstance3D.new()
	var bbox: BoxMesh = BoxMesh.new()
	bbox.size = Vector3(1.4, 0.18, 0.12)
	_beacon_mesh.mesh = bbox
	_beacon_mesh.position = Vector3(0.0, 2.66, 0.26)
	_beacon_mesh.material_override = ProceduralMaterials.get_material("emissive_red")
	add_child(_beacon_mesh)

	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(0.0, 2.55, 0.72)
	_beacon_light.light_color = Color("#ff2424")
	_beacon_light.light_energy = 1.6
	_beacon_light.omni_range = 6.0
	_beacon_light.shadow_enabled = false
	_beacon_light.distance_fade_enabled = true
	_beacon_light.distance_fade_begin = 20.0
	_beacon_light.distance_fade_length = 6.0
	add_child(_beacon_light)

	var lbl: Label3D = Label3D.new()
	lbl.text = "EXIT AIRLOCK"
	lbl.font_size = 42
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.92, 0.90, 0.84)
	lbl.position = Vector3(0.0, 3.05, 0.30)
	add_child(lbl)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = Vector3(2.4, 2.8, 0.45)
	bcol.shape = bshape
	bcol.position = Vector3(0.0, 1.4, 0.0)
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
	var ashape: BoxShape3D = BoxShape3D.new()
	ashape.size = Vector3(2.7, 3.0, 0.90)
	acol.shape = ashape
	acol.position = Vector3(0.0, 1.5, 0.25)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if not _is_holding and _override_progress > 0.0 and _override_progress < 1.0:
		if _decay_delay_timer > 0.0:
			_decay_delay_timer -= delta
		else:
			_override_progress = maxf(0.0, _override_progress - HOLD_DECAY_RATE * delta)
	_is_holding = false


func _get_hold_duration() -> float:
	var mods: Dictionary = GameManager.get_effective_modifiers()
	return float(mods.get("airlock_hold", 0.0))


func _refresh_status() -> void:
	var unlocked: bool = TaskManager.are_all_tasks_done()
	if _beacon_mesh != null:
		_beacon_mesh.material_override = ProceduralMaterials.get_material("emissive_green" if unlocked else "emissive_red")
	if _beacon_light != null:
		_beacon_light.light_color = Color("#26e06a") if unlocked else Color("#ff2424")


func _on_all_tasks_completed() -> void:
	_refresh_status()


func _on_task_updated(_task_id: String, _completed: bool) -> void:
	_refresh_status()


func get_prompt_text(_player: Node) -> String:
	if TaskManager.are_all_tasks_done():
		if _get_hold_duration() > 0.01:
			return LocalizationManager.t("prompt_airlock_hold", [int(round(_override_progress * 100.0))])
		return LocalizationManager.t("prompt_airlock_exit")
	return LocalizationManager.t("prompt_airlock_locked", [TaskManager.get_completed_count(), TaskManager.get_total_count()])


func can_interact(_player: Node) -> bool:
	return TaskManager.are_all_tasks_done()


func _emit_siren_pulse() -> void:
	AudioManager.play_sfx_3d("override_siren", global_position + Vector3(0.0, 2.0, 0.4), 32.0, 2.0, 1.0)
	NoiseBus.emit_noise(global_position, 26.0, 95.0, "airlock_siren")


func _request_victory() -> void:
	if NetworkManager.is_online():
		if NetworkManager.is_authority():
			GameManager.trigger_victory()
		else:
			_rpc_request_victory.rpc_id(1)
		return
	GameManager.trigger_victory()


@rpc("any_peer", "reliable")
func _rpc_request_victory() -> void:
	if not multiplayer.is_server():
		return
	if TaskManager.are_all_tasks_done():
		GameManager.trigger_victory()


func interact(_player: Node) -> void:
	if not TaskManager.are_all_tasks_done():
		return
	if _get_hold_duration() > 0.01:
		# Shift 10: trigger initial siren pulse, require 5.0 s hold via interact_hold
		if _siren_timer <= 0.0:
			_emit_siren_pulse()
			_siren_timer = SIREN_INTERVAL
		return
	_request_victory()


func interact_hold(_player: Node, delta: float) -> float:
	if not TaskManager.are_all_tasks_done():
		return -1.0
	var hold_dur: float = _get_hold_duration()
	if hold_dur <= 0.01:
		return -1.0
	_is_holding = true
	_decay_delay_timer = HOLD_DECAY_DELAY
	_siren_timer -= delta
	if _siren_timer <= 0.0:
		_emit_siren_pulse()
		_siren_timer = SIREN_INTERVAL
	_override_progress = minf(1.0, _override_progress + delta / hold_dur)
	if _override_progress >= 1.0:
		_request_victory()
		return 1.0
	return _override_progress


func interact_release(_player: Node) -> void:
	_is_holding = false
	_decay_delay_timer = HOLD_DECAY_DELAY
