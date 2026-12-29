class_name CoolingValve
extends InteractableBase

const HOLD_DURATION: float = 4.5
const NOISE_INTERVAL: float = 1.0
const HOLD_DECAY_DELAY: float = 3.0
const DECAY_RATE: float = 0.15

@export var task_id: String = ""
@export var is_cooling_station: bool = true
var is_done: bool = false

var _progress: float = 0.0
var _noise_timer: float = 0.0
var _decay_delay_timer: float = 0.0
var _is_holding: bool = false
var _cryo_sfx_handle: int = -1
var _hold_duration: float = 2.5

var _wheel_pivot: Node3D
var _status_mesh: MeshInstance3D
var _status_light: OmniLight3D
var _steam_particles: GPUParticles3D
var _steam_burst_timer: float = 0.0


func _ready() -> void:
	_hold_duration = get_effective_cryo_duration()
	_build_visuals()


func _exit_tree() -> void:
	if _cryo_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_cryo_sfx_handle, 0.0)
		_cryo_sfx_handle = -1


func get_effective_cryo_duration() -> float:
	return AudioManager.get_sfx_duration("cryo_air_blast", 2.5)


func _build_visuals() -> void:
	var visual: Node3D
	if is_cooling_station:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "CryoStationMesh"
		mi.mesh = MeshFactory.get_cryo_air_station_mesh()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_wheel_pivot = mi
	else:
		visual = MeshFactory.create_cooling_valve()
		add_child(visual)
		_wheel_pivot = visual.find_child("WheelPivot", true, false) as Node3D
		_status_mesh = visual.find_child("StatusMesh", true, false) as MeshInstance3D
		_status_light = visual.find_child("StatusLight", true, false) as OmniLight3D

	_steam_particles = VFXFactory.create_valve_steam_particles()
	_steam_particles.position = Vector3(0.18, 0.05, 0.0)
	add_child(_steam_particles)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(0.65, 0.65, 0.50)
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
	ashape.size = Vector3(0.95, 0.95, 0.85)
	acol.shape = ashape
	acol.position = Vector3(0.0, 0.0, 0.12)
	area.add_child(acol)
	add_child(area)


func _process(delta: float) -> void:
	if _steam_burst_timer > 0.0:
		_steam_burst_timer -= delta
		if _steam_particles != null:
			_steam_particles.emitting = true
		if _steam_burst_timer <= 0.0 and _steam_particles != null:
			_steam_particles.emitting = false
	if is_done:
		return
	if _steam_particles != null:
		_steam_particles.emitting = _is_holding
	if not _is_holding and _progress > 0.0:
		if _decay_delay_timer > 0.0:
			_decay_delay_timer -= delta
		else:
			_progress = maxf(0.0, _progress - DECAY_RATE * delta)
			if _wheel_pivot != null:
				_wheel_pivot.rotation.z += delta * 1.4
	_is_holding = false


func get_prompt_text(_player: Node) -> String:
	if is_cooling_station:
		return LocalizationManager.t("prompt_cryo_station_hold", [int(round(_progress * 100.0))])
	if is_done:
		return LocalizationManager.t("prompt_valve_done")
	return LocalizationManager.t("prompt_valve_hold", [int(round(_progress * 100.0))])


func can_interact(_player: Node) -> bool:
	return is_cooling_station or not is_done


func interact(_player: Node) -> void:
	return


func interact_hold(player: Node, delta: float) -> float:
	if not is_cooling_station and is_done:
		return -1.0
	_is_holding = true
	_decay_delay_timer = HOLD_DECAY_DELAY
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var base_dur: float = get_effective_cryo_duration() if is_cooling_station else HOLD_DURATION
	var effective_duration: float = maxf(0.8, base_dur * float(mods["task_time_mult"]) * float(mods.get("valve_time_mult", 1.0)))
	_hold_duration = effective_duration
	_progress = minf(1.0, _progress + delta / effective_duration)
	if _wheel_pivot != null and not is_cooling_station:
		_wheel_pivot.rotation.z -= delta * 3.8
	if is_cooling_station and (_cryo_sfx_handle == -1 or not AudioManager.is_managed_sfx_playing(_cryo_sfx_handle)):
		_cryo_sfx_handle = AudioManager.play_managed_sfx("cryo_air_blast", global_position + Vector3(0.0, 1.1, 0.0), false, true, -2.0, 20.0)

	_noise_timer += delta
	if _noise_timer >= NOISE_INTERVAL:
		_noise_timer -= NOISE_INTERVAL
		var n_rad: float = (12.0 if is_cooling_station else (10.0 + float(mods.get("valve_noise_bonus", 0.0)))) * float(mods.get("task_noise_mult", 1.0))
		AudioManager.play_sfx_3d("cryo_valve_turn" if is_cooling_station else "locker_door", global_position, 18.0, -4.0, 1.0)
		NoiseBus.emit_noise(global_position, n_rad, 58.0, "cryo_cool" if is_cooling_station else "vent")

	if _progress >= 1.0:
		if is_cooling_station:
			_trigger_cryo_burst(player)
		else:
			_complete_valve()
		return 1.0
	return _progress


func interact_release(_player: Node) -> void:
	_is_holding = false
	_decay_delay_timer = HOLD_DECAY_DELAY
	if _cryo_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_cryo_sfx_handle, 0.08)
		_cryo_sfx_handle = -1


func _trigger_cryo_burst(player: Node) -> void:
	_progress = 0.0
	_steam_burst_timer = maxf(1.2, get_effective_cryo_duration())
	if _cryo_sfx_handle != -1:
		AudioManager.stop_managed_sfx(_cryo_sfx_handle, 0.08)
		_cryo_sfx_handle = -1
	if _steam_particles != null:
		_steam_particles.emitting = true
	if player != null and player.has_method("apply_cryo_cooling"):
		player.call("apply_cryo_cooling", 25.0)
	AudioManager.play_sfx_3d("vent_hiss", global_position, 28.0, 1.0, 1.05)
	NoiseBus.emit_noise(global_position, 18.0, 72.0, "cryo_cool")


func _complete_valve() -> void:
	is_done = true
	_progress = 1.0
	_steam_burst_timer = 1.8
	if _steam_particles != null:
		_steam_particles.emitting = true
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var n_rad: float = (22.0 + float(mods.get("valve_noise_bonus", 0.0))) * float(mods.get("task_noise_mult", 1.0))
	AudioManager.play_sfx_3d("vent_hiss", global_position, 32.0, 2.5, 1.0)
	NoiseBus.emit_noise(global_position, n_rad, 95.0, "vent")
	if _status_mesh != null:
		_status_mesh.material_override = ProceduralMaterials.get_material("emissive_green")
	if _status_light != null:
		_status_light.light_color = Color("#26e06a")
		_status_light.light_energy = 1.2
	if task_id != "":
		TaskManager.complete_task(task_id)
