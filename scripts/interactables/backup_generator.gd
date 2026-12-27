class_name BackupGenerator
extends InteractableBase

const TOTAL_STAGES: int = 3
const STAGE_HOLD_DURATION: float = 1.6
const DECAY_DELAY: float = 1.4
const DECAY_RATE: float = 0.25

@export var task_id: String = ""
@export var gen_label: String = "GEN"

var stages_done: int = 0
var is_done: bool = false

var _stage_progress: float = 0.0
var _decay_delay_timer: float = 0.0
var _is_holding: bool = false
var _spin_boost: float = 0.0

var _rotor_pivot: Node3D
var _leds: Array[MeshInstance3D] = []
var _status_light: OmniLight3D


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_backup_generator()
	add_child(visual)
	_rotor_pivot = visual.find_child("RotorPivot", true, false) as Node3D
	_status_light = visual.find_child("StatusLight", true, false) as OmniLight3D
	_leds.clear()
	for i: int in range(TOTAL_STAGES):
		var led: MeshInstance3D = visual.find_child("Led%d" % i, true, false) as MeshInstance3D
		if led != null:
			_leds.append(led)

	var lbl: Label3D = Label3D.new()
	lbl.text = gen_label
	lbl.font_size = 28
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.95, 0.72, 0.42)
	lbl.position = Vector3(0.0, 1.56, 0.25)
	add_child(lbl)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bcol: CollisionShape3D = CollisionShape3D.new()
	var bshape: BoxShape3D = BoxShape3D.new()
	bshape.size = Vector3(1.36, 1.24, 0.88)
	bcol.shape = bshape
	bcol.position = Vector3(0.0, 0.62, 0.0)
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
	ashape.size = Vector3(1.66, 1.50, 1.22)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.75, 0.14)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if _rotor_pivot != null:
		if is_done:
			_rotor_pivot.rotation.x += delta * 10.5
		elif _is_holding:
			_rotor_pivot.rotation.x += delta * (3.5 + _stage_progress * 6.5)
		elif _spin_boost > 0.01:
			_rotor_pivot.rotation.x += delta * _spin_boost
			_spin_boost = maxf(0.0, _spin_boost - delta * 4.5)

	if not is_done and not _is_holding and _stage_progress > 0.0:
		if _decay_delay_timer > 0.0:
			_decay_delay_timer -= delta
		else:
			_stage_progress = maxf(0.0, _stage_progress - DECAY_RATE * delta)
	_is_holding = false


func get_prompt_text(_player: Node) -> String:
	if is_done:
		return LocalizationManager.t("prompt_gen_done")
	return LocalizationManager.t("prompt_gen_hold", [stages_done, TOTAL_STAGES, int(round(_stage_progress * 100.0))])


func can_interact(_player: Node) -> bool:
	return not is_done


func interact(_player: Node) -> void:
	return


func interact_hold(_player: Node, delta: float) -> float:
	if is_done:
		return -1.0
	_is_holding = true
	_decay_delay_timer = DECAY_DELAY
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var effective_dur: float = maxf(0.8, STAGE_HOLD_DURATION * float(mods.get("task_time_mult", 1.0)))
	_stage_progress = minf(1.0, _stage_progress + delta / effective_dur)
	if _stage_progress >= 1.0:
		_complete_stage()
		return 1.0 if is_done else 0.0
	return _stage_progress


func interact_release(_player: Node) -> void:
	_is_holding = false
	_decay_delay_timer = DECAY_DELAY


func _complete_stage() -> void:
	_stage_progress = 0.0
	_spin_boost = 9.0
	if stages_done < _leds.size():
		_leds[stages_done].material_override = ProceduralMaterials.get_material("emissive_green")
	stages_done += 1

	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = 20.0 * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("generator_crank", global_position + Vector3(0.0, 0.9, 0.2), 30.0, 1.5, 0.92 + float(stages_done) * 0.08)
	NoiseBus.emit_noise(global_position, n_rad, 85.0, "generator")

	if stages_done >= TOTAL_STAGES:
		is_done = true
		if _status_light != null:
			_status_light.light_color = Color("#26e06a")
			_status_light.light_energy = 1.25
		if task_id != "":
			TaskManager.complete_task(task_id)
	else:
		if _status_light != null:
			_status_light.light_color = Color("#ffba44")
