class_name BioContainmentCanister
extends InteractableBase

const OVERHEAT_TRIGGER_SEC: float = 0.75
const ALERT_COOLDOWN_SEC: float = 2.5

@export var task_id: String = ""
@export var canister_label: String = "BIO-01"

var is_carried: bool = false
var is_delivered: bool = false
var overheat: float = 0.0
var _alert_cooldown: float = 0.0
var _mesh_inst: MeshInstance3D = null
var _area: Area3D = null


func _ready() -> void:
	add_to_group("bio_canister")
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "BioCanisterMesh"
	_mesh_inst.mesh = MeshFactory.get_bio_canister_mesh()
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
	sh.size = Vector3(0.72, 0.90, 0.72)
	col.shape = sh
	col.position = Vector3(0.0, 0.35, 0.0)
	_area.add_child(col)
	add_child(_area)


func _process(delta: float) -> void:
	if _alert_cooldown > 0.0:
		_alert_cooldown = maxf(0.0, _alert_cooldown - delta)
	if overheat > 0.0 and not is_delivered:
		overheat = maxf(0.0, overheat - delta * 0.45)
		if overheat <= 0.15 and _mesh_inst != null:
			_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material("emissive_cyan"))


func get_prompt_text(_player: Node) -> String:
	if is_delivered:
		return ""
	return LocalizationManager.t("prompt_bio_canister_take", [canister_label])


func can_interact(_player: Node) -> bool:
	return (not is_carried) and (not is_delivered)


func interact(player: Node) -> void:
	if is_carried or is_delivered or player == null:
		return
	if player.has_method("pickup_bio_canister"):
		player.call("pickup_bio_canister", self)


func set_carried_state(carried: bool) -> void:
	is_carried = carried
	if _area != null:
		_area.monitorable = (not carried) and (not is_delivered)


func place_at(xform: Transform3D) -> void:
	global_transform = xform
	set_carried_state(false)


func on_carrier_sprinting(delta: float) -> void:
	if is_delivered or _alert_cooldown > 0.0:
		return
	overheat += delta
	if overheat >= OVERHEAT_TRIGGER_SEC * 0.45 and _mesh_inst != null:
		_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material("emissive_amber"))
	if overheat >= OVERHEAT_TRIGGER_SEC:
		trigger_impact_alert()


func trigger_impact_alert() -> void:
	if is_delivered or _alert_cooldown > 0.0:
		return
	overheat = 0.0
	_alert_cooldown = ALERT_COOLDOWN_SEC
	if _mesh_inst != null:
		_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material("emissive_red"))
	AudioManager.play_sfx_3d("bio_vial_alert", global_position, 24.0, 1.0, 1.0)
	NoiseBus.emit_noise(global_position, 22.0, 88.0, "bio_vial_alert")


func mark_delivered() -> void:
	is_delivered = true
	is_carried = false
	if _area != null:
		_area.monitorable = false
	if _mesh_inst != null:
		_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material("emissive_green"))
	AudioManager.play_sfx_3d("scanner_beep", global_position, 14.0, -4.0, 1.1)
	NoiseBus.emit_noise(global_position, 5.0, 28.0, "bio_delivered")
	if task_id != "":
		TaskManager.complete_task(task_id)
	queue_free()
