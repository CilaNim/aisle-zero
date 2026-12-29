class_name BeaconSocket
extends InteractableBase

signal wire_cut_requested(socket: BeaconSocket, player: Node, series: String)

const HOLD_DURATION: float = 2.5
const DECAY_RATE: float = 0.25

@export var task_id: String = ""
@export var socket_label: String = "SLOT"

var is_done: bool = false
var _progress: float = 0.0
var _is_holding: bool = false

var _mounted_beacon: Node3D
var _status_mesh: MeshInstance3D
var _status_light: OmniLight3D


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_beacon_socket()
	add_child(visual)
	_mounted_beacon = visual.find_child("MountedBeacon", true, false) as Node3D
	_status_mesh = visual.find_child("StatusMesh", true, false) as MeshInstance3D
	_status_light = visual.find_child("StatusLight", true, false) as OmniLight3D

	var lbl: Label3D = Label3D.new()
	lbl.text = socket_label
	lbl.font_size = 28
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.56, 0.92, 1.0)
	lbl.position = Vector3(0.0, 0.60, 0.14)
	add_child(lbl)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = Vector3(0.66, 0.80, 0.44)
	bcol.shape = bshape
	bcol.position = Vector3(0.0, 0.0, 0.10)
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
	ashape.size = Vector3(1.02, 1.15, 0.92)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.04, 0.24)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if not is_done and not _is_holding and _progress > 0.0:
		_progress = maxf(0.0, _progress - DECAY_RATE * delta)
	_is_holding = false


func _player_has_beacon(player: Node) -> bool:
	return player != null and player.has_method("is_carrying_beacon") and bool(player.call("is_carrying_beacon"))


func get_prompt_text(player: Node) -> String:
	if is_done:
		return LocalizationManager.t("prompt_socket_done")
	if not _player_has_beacon(player):
		return LocalizationManager.t("prompt_socket_need_beacon")
	return LocalizationManager.t("prompt_socket_hold", [int(round(_progress * 100.0))])


func can_interact(player: Node) -> bool:
	return not is_done and _player_has_beacon(player)


func interact(player: Node) -> void:
	if not can_interact(player):
		return
	var ser: String = "ALPHA"
	if player != null and player.has_method("get_carried_beacon"):
		var bm: Node = player.call("get_carried_beacon") as Node
		if bm != null and "beacon_series" in bm:
			ser = str(bm.get("beacon_series"))
	wire_cut_requested.emit(self, player, ser)


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return


func complete_mount_after_wires(player: Node) -> void:
	_complete_mount(player)


func _complete_mount(player: Node) -> void:
	is_done = true
	_progress = 1.0
	if player != null and player.has_method("consume_carried_beacon"):
		player.call("consume_carried_beacon")
	if _mounted_beacon != null:
		_mounted_beacon.visible = true
		var core: MeshInstance3D = _mounted_beacon.find_child("CoreLed", true, false) as MeshInstance3D
		if core != null:
			core.material_override = ProceduralMaterials.get_material("emissive_green")
	if _status_mesh != null:
		_status_mesh.material_override = ProceduralMaterials.get_material("emissive_green")
	if _status_light != null:
		_status_light.light_color = Color("#26e06a")
		_status_light.light_energy = 1.25

	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 16.0 * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("beacon_lock", global_position + Vector3(0.0, 0.2, 0.2), 26.0, 0.5, 1.0)
	NoiseBus.emit_noise(global_position, n_rad, 75.0, "beacon")
	if task_id != "":
		TaskManager.complete_task(task_id)
