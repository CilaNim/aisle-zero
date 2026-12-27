class_name DataUploadTerminal
extends InteractableBase

signal upload_ready_requested(task_id: String)

enum State { IDLE, UPLOADING, READY_TO_COLLECT, DONE }

const UPLOAD_DURATION: float = 12.0
const PING_INTERVAL: float = 2.5

@export var task_id: String = ""
@export var terminal_label: String = "UPLINK"

var state: State = State.IDLE
var _elapsed: float = 0.0
var _ping_timer: float = 0.0
var _pulse_phase: float = 0.0

var _screen_mesh: MeshInstance3D
var _beacon_mesh: MeshInstance3D
var _status_light: OmniLight3D


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_data_upload_terminal()
	add_child(visual)
	_screen_mesh = visual.find_child("ScreenMesh", true, false) as MeshInstance3D
	_beacon_mesh = visual.find_child("BeaconMesh", true, false) as MeshInstance3D
	_status_light = visual.find_child("StatusLight", true, false) as OmniLight3D

	var lbl: Label3D = Label3D.new()
	lbl.text = terminal_label
	lbl.font_size = 28
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.95, 0.86, 0.56)
	lbl.position = Vector3(0.0, 1.64, 0.14)
	add_child(lbl)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = Vector3(0.78, 1.50, 0.58)
	bcol.shape = bshape
	bcol.position = Vector3(0.0, 0.75, 0.0)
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
	ashape.size = Vector3(1.10, 1.75, 0.95)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.88, 0.18)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if state == State.UPLOADING:
		_elapsed += delta
		_ping_timer += delta
		_pulse_phase += delta * 6.5
		if _status_light != null:
			_status_light.light_energy = 0.85 + 0.65 * absf(sin(_pulse_phase))
		if _ping_timer >= PING_INTERVAL:
			_ping_timer -= PING_INTERVAL
			_emit_ping()
		if _elapsed >= _get_duration():
			_enter_ready()
	elif state == State.READY_TO_COLLECT:
		_pulse_phase += delta * 4.2
		if _status_light != null:
			_status_light.light_energy = 1.0 + 0.45 * absf(sin(_pulse_phase))


func _get_duration() -> float:
	return UPLOAD_DURATION


func _emit_ping() -> void:
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 15.0 * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("upload_ping", global_position + Vector3(0.0, 1.5, 0.15), 24.0, -3.5, 1.0)
	NoiseBus.emit_noise(global_position, n_rad, 65.0, "terminal_upload")


func _enter_ready() -> void:
	state = State.READY_TO_COLLECT
	_elapsed = _get_duration()
	if _screen_mesh != null:
		_screen_mesh.material_override = ProceduralMaterials.get_material("emissive_green")
	if _beacon_mesh != null:
		_beacon_mesh.material_override = ProceduralMaterials.get_material("emissive_green")
	if _status_light != null:
		_status_light.light_color = Color("#26e06a")
		_status_light.light_energy = 1.35
	AudioManager.play_sfx_3d("scanner_beep", global_position + Vector3(0.0, 1.4, 0.15), 26.0, -1.5, 1.15)
	upload_ready_requested.emit(task_id)


func is_ready_to_collect() -> bool:
	return state == State.READY_TO_COLLECT


func is_uploading() -> bool:
	return state == State.UPLOADING


func get_progress_ratio() -> float:
	return clampf(_elapsed / maxf(0.1, _get_duration()), 0.0, 1.0)


func get_prompt_text(_player: Node) -> String:
	match state:
		State.IDLE:
			return LocalizationManager.t("prompt_upload_start")
		State.UPLOADING:
			return LocalizationManager.t("prompt_upload_progress", [int(round(get_progress_ratio() * 100.0))])
		State.READY_TO_COLLECT:
			return LocalizationManager.t("prompt_upload_collect")
		State.DONE:
			return LocalizationManager.t("prompt_upload_done")
	return ""


func can_interact(_player: Node) -> bool:
	return state == State.IDLE or state == State.READY_TO_COLLECT


func interact(_player: Node) -> void:
	if state == State.IDLE:
		state = State.UPLOADING
		_elapsed = 0.0
		_ping_timer = 0.0
		if _screen_mesh != null:
			_screen_mesh.material_override = ProceduralMaterials.get_material("emissive_red")
		if _beacon_mesh != null:
			_beacon_mesh.material_override = ProceduralMaterials.get_material("emissive_red")
		if _status_light != null:
			_status_light.light_color = Color("#ff5028")
		_emit_ping()
	elif state == State.READY_TO_COLLECT:
		state = State.DONE
		if _status_light != null:
			_status_light.light_color = Color("#26e06a")
			_status_light.light_energy = 0.7
		AudioManager.play_sfx_3d("scanner_beep", global_position + Vector3(0.0, 1.35, 0.15), 18.0, -3.0, 1.35)
		if task_id != "":
			TaskManager.complete_task(task_id)
