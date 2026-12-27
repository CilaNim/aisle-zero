class_name CryoPipeClamp
extends InteractableBase

signal clamp_warning_changed(active: bool)

enum CyclePhase { CALM, WARNING, BURST }

const HOLD_DURATION: float = 5.0
const WARNING_DURATION: float = 0.65
const BURST_DURATION: float = 0.75
const PENALTY_DROP: float = 0.22
const BURST_LOCKOUT: float = 0.60

@export var task_id: String = ""
@export var clamp_label: String = "CLAMP"

var is_done: bool = false
var _progress: float = 0.0
var _is_holding: bool = false
var _lockout_timer: float = 0.0

var _phase: CyclePhase = CyclePhase.CALM
var _phase_timer: float = 1.55
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _clamp_pivot: Node3D
var _clamp_base_pos: Vector3 = Vector3(0.0, 0.0, -0.06)
var _status_mesh: MeshInstance3D
var _status_light: OmniLight3D
var _steam_particles: GPUParticles3D


func _ready() -> void:
	_rng.randomize()
	_phase_timer = _rng.randf_range(1.4, 1.8)
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_cryo_pipe_clamp()
	add_child(visual)
	_clamp_pivot = visual.find_child("ClampPivot", true, false) as Node3D
	if _clamp_pivot != null:
		_clamp_base_pos = _clamp_pivot.position
	_status_mesh = visual.find_child("StatusMesh", true, false) as MeshInstance3D
	_status_light = visual.find_child("StatusLight", true, false) as OmniLight3D

	_steam_particles = VFXFactory.create_valve_steam_particles()
	_steam_particles.position = Vector3(0.0, 0.0, 0.24)
	add_child(_steam_particles)

	var lbl: Label3D = Label3D.new()
	lbl.text = clamp_label
	lbl.font_size = 26
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.95, 0.72, 0.50)
	lbl.position = Vector3(0.0, 0.68, 0.22)
	add_child(lbl)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = Vector3(0.62, 0.78, 0.54)
	bcol.shape = bshape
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
	ashape.size = Vector3(0.98, 1.08, 0.88)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.0, 0.14)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if _lockout_timer > 0.0:
		_lockout_timer = maxf(0.0, _lockout_timer - delta)
	if is_done:
		if _steam_particles != null:
			_steam_particles.emitting = false
		return

	if _is_holding or _phase != CyclePhase.CALM:
		_phase_timer -= delta
		if _phase == CyclePhase.WARNING and _clamp_pivot != null:
			_clamp_pivot.position = _clamp_base_pos + Vector3(
				_rng.randf_range(-0.022, 0.022),
				_rng.randf_range(-0.015, 0.015),
				0.0
			)
		elif _clamp_pivot != null:
			_clamp_pivot.position = _clamp_base_pos

		if _phase_timer <= 0.0:
			_advance_phase()
	elif _clamp_pivot != null:
		_clamp_pivot.position = _clamp_base_pos

	if _steam_particles != null:
		_steam_particles.emitting = (_phase == CyclePhase.BURST)

	_is_holding = false


func _advance_phase() -> void:
	match _phase:
		CyclePhase.CALM:
			_phase = CyclePhase.WARNING
			_phase_timer = WARNING_DURATION
			AudioManager.play_sfx_3d("pipe_rattle", global_position + Vector3(0.0, 0.1, 0.25), 20.0, -1.5, 1.0)
			if _status_mesh != null:
				_status_mesh.material_override = ProceduralMaterials.get_material("emissive_amber")
			if _status_light != null:
				_status_light.light_color = Color("#ffba44")
				_status_light.light_energy = 1.6
			clamp_warning_changed.emit(true)
		CyclePhase.WARNING:
			_phase = CyclePhase.BURST
			_phase_timer = BURST_DURATION
			AudioManager.play_sfx_3d("vent_hiss", global_position + Vector3(0.0, 0.0, 0.25), 22.0, -2.5, 1.15)
			if _status_light != null:
				_status_light.light_color = Color("#ff2a2a")
				_status_light.light_energy = 1.85
		CyclePhase.BURST:
			_phase = CyclePhase.CALM
			_phase_timer = _rng.randf_range(1.4, 1.8)
			if _status_mesh != null:
				_status_mesh.material_override = ProceduralMaterials.get_material("emissive_red")
			if _status_light != null:
				_status_light.light_color = Color("#ff2a2a")
				_status_light.light_energy = 1.05
			clamp_warning_changed.emit(false)


func _trigger_burst_penalty(player: Node) -> void:
	_progress = maxf(0.0, _progress - PENALTY_DROP)
	_lockout_timer = BURST_LOCKOUT
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 22.0 * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("vent_hiss", global_position + Vector3(0.0, 0.0, 0.25), 32.0, 2.5, 0.92)
	NoiseBus.emit_noise(global_position, n_rad, 95.0, "pipe_burst")
	if player != null and player.has_method("add_camera_trauma"):
		player.call("add_camera_trauma", 0.45)
	_phase = CyclePhase.CALM
	_phase_timer = _rng.randf_range(1.4, 1.8)
	if _clamp_pivot != null:
		_clamp_pivot.position = _clamp_base_pos
	if _status_mesh != null:
		_status_mesh.material_override = ProceduralMaterials.get_material("emissive_red")
	if _status_light != null:
		_status_light.light_color = Color("#ff2a2a")
		_status_light.light_energy = 1.05
	clamp_warning_changed.emit(false)


func get_phase_name() -> String:
	match _phase:
		CyclePhase.WARNING: return "WARNING"
		CyclePhase.BURST: return "BURST"
	return "CALM"


func get_prompt_text(_player: Node) -> String:
	if is_done:
		return LocalizationManager.t("prompt_clamp_done")
	if _phase != CyclePhase.CALM:
		return LocalizationManager.t("prompt_clamp_warning")
	return LocalizationManager.t("prompt_clamp_hold", [int(round(_progress * 100.0))])


func can_interact(_player: Node) -> bool:
	return not is_done and _lockout_timer <= 0.0


func interact(_player: Node) -> void:
	return


func interact_hold(player: Node, delta: float) -> float:
	if not can_interact(player):
		return -1.0
	if _phase == CyclePhase.BURST:
		_trigger_burst_penalty(player)
		return _progress
	_is_holding = true
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var effective_dur: float = maxf(2.0, HOLD_DURATION * float(mods.get("task_time_mult", 1.0)))
	_progress = minf(1.0, _progress + delta / effective_dur)
	if _progress >= 1.0:
		_complete_clamp()
		return 1.0
	return _progress


func interact_release(_player: Node) -> void:
	_is_holding = false


func _complete_clamp() -> void:
	is_done = true
	_progress = 1.0
	_phase = CyclePhase.CALM
	if _clamp_pivot != null:
		_clamp_pivot.position = _clamp_base_pos
	if _steam_particles != null:
		_steam_particles.emitting = false
	if _status_mesh != null:
		_status_mesh.material_override = ProceduralMaterials.get_material("emissive_green")
	if _status_light != null:
		_status_light.light_color = Color("#26e06a")
		_status_light.light_energy = 1.25
	clamp_warning_changed.emit(false)
	AudioManager.play_sfx_3d("beacon_lock", global_position + Vector3(0.0, 0.2, 0.25), 22.0, -0.5, 1.08)
	if task_id != "":
		TaskManager.complete_task(task_id)
