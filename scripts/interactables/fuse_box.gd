class_name FuseBox
extends InteractableBase

signal minigame_requested(fuse_box: FuseBox)

@export var task_id: String = ""
var is_fixed: bool = false
var sequence: Array[int] = [1, 2, 3, 4]

var _blink_timer: float = 0.0
var _red_mesh: MeshInstance3D
var _red_light: OmniLight3D
var _work_light: OmniLight3D
var _spark_particles: GPUParticles3D
var _spark_flash_light: OmniLight3D
var _spark_flash_timer: float = 0.0


func _ready() -> void:
	_generate_sequence()
	_build_visuals()


func _generate_sequence() -> void:
	var pool: Array[int] = [1, 2, 3, 4]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	sequence.clear()
	while not pool.is_empty():
		var idx: int = rng.randi_range(0, pool.size() - 1)
		sequence.append(pool[idx])
		pool.remove_at(idx)


func _build_visuals() -> void:
	var visual: Node3D = MeshFactory.create_fuse_box()
	add_child(visual)
	_red_mesh = visual.find_child("BeaconMesh", true, false) as MeshInstance3D
	_red_light = visual.find_child("RedLight", true, false) as OmniLight3D
	_work_light = visual.find_child("WorkLight", true, false) as OmniLight3D

	_spark_particles = VFXFactory.create_fuse_spark_burst()
	_spark_particles.position = Vector3(0.22, 0.02, 0.0)
	add_child(_spark_particles)

	_spark_flash_light = OmniLight3D.new()
	_spark_flash_light.name = "SparkFlashLight"
	_spark_flash_light.position = Vector3(0.40, 0.04, 0.0)
	_spark_flash_light.light_color = Color("#ff8c33")
	_spark_flash_light.light_energy = 0.0
	_spark_flash_light.omni_range = 4.2
	_spark_flash_light.shadow_enabled = false
	_spark_flash_light.distance_fade_enabled = true
	_spark_flash_light.distance_fade_begin = 20.0
	_spark_flash_light.distance_fade_length = 6.0
	add_child(_spark_flash_light)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(0.32, 0.92, 0.68)
	col.shape = sh
	body.add_child(col)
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
	ashape.size = Vector3(0.62, 1.22, 0.98)
	acol.shape = ashape
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if _spark_flash_timer > 0.0:
		_spark_flash_timer = maxf(0.0, _spark_flash_timer - delta)
		if _spark_flash_light != null:
			_spark_flash_light.light_energy = 3.2 * (_spark_flash_timer / 0.22)
	elif _spark_flash_light != null and _spark_flash_light.light_energy > 0.0:
		_spark_flash_light.light_energy = 0.0
	if is_fixed:
		return
	_blink_timer += delta
	var on_phase: bool = fmod(_blink_timer, 1.1) < 0.55
	if _red_light != null:
		_red_light.light_energy = 1.5 if on_phase else 0.15
	if _red_mesh != null:
		_red_mesh.visible = on_phase


func get_prompt_text(_player: Node) -> String:
	if is_fixed:
		return LocalizationManager.t("prompt_fuse_fixed")
	return LocalizationManager.t("prompt_fuse_open")


func can_interact(_player: Node) -> bool:
	return not is_fixed


func interact(_player: Node) -> void:
	if is_fixed:
		return
	minigame_requested.emit(self)


func interact_hold(_player: Node, _delta: float) -> float:
	return -1.0


func interact_release(_player: Node) -> void:
	return


func on_switch_flipped() -> void:
	AudioManager.play_sfx_3d("breaker_switch", global_position, 18.0, 0.0, randf_range(0.95, 1.05))
	NoiseBus.emit_noise(global_position, 8.0, 40.0, "fuse")


func on_wrong_switch() -> void:
	if _spark_particles != null:
		_spark_particles.restart()
		_spark_particles.emitting = true
	_spark_flash_timer = 0.22
	if _spark_flash_light != null:
		_spark_flash_light.light_energy = 3.2
	AudioManager.play_sfx_3d("fuse_spark", global_position, 22.0, 2.0, randf_range(0.92, 1.08))
	NoiseBus.emit_noise(global_position, 14.0, 65.0, "fuse")


func on_minigame_solved() -> void:
	if is_fixed:
		return
	is_fixed = true
	if _red_light != null:
		_red_light.light_energy = 0.0
	if _red_mesh != null:
		_red_mesh.visible = true
		_red_mesh.material_override = ProceduralMaterials.get_material("emissive_green")
	if _work_light != null:
		_work_light.light_energy = 1.9
	AudioManager.play_sfx_3d("breaker_switch", global_position, 18.0, 1.0, 1.08)
	if task_id != "":
		TaskManager.complete_task(task_id)
