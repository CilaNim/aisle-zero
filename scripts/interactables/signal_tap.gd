class_name SignalTap
extends InteractableBase

signal signal_spike_changed(active: bool)

enum Phase { CALM, SPIKE }

const HOLD_DURATION: float = 5.5
const CALM_DURATION: float = 1.7
const SPIKE_DURATION: float = 1.1
const SPIKE_GRACE: float = 0.35
const PENALTY_DROP: float = 0.25

@export var task_id: String = ""
@export var tap_label: String = "SIG-TAP"

var is_completed: bool = false
var _progress: float = 0.0
var _is_holding: bool = false
var _phase: Phase = Phase.CALM
var _phase_timer: float = CALM_DURATION
var _spike_hold_accum: float = 0.0
var _lockout_timer: float = 0.0
var _mesh_inst: MeshInstance3D = null


func _ready() -> void:
	add_to_group("signal_tap")
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "SignalTapMesh"
	_mesh_inst.mesh = MeshFactory.get_signal_tap_mesh()
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_inst)

	var lbl: Label3D = Label3D.new()
	lbl.text = tap_label
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.95, 0.80, 0.42)
	lbl.position = Vector3(0.0, 0.62, 0.26)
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
	sh.size = Vector3(0.95, 1.05, 0.85)
	col.shape = sh
	col.position = Vector3(0.0, 0.05, 0.22)
	area.add_child(col)
	add_child(area)


func _set_led(mat_name: String) -> void:
	if _mesh_inst != null:
		_mesh_inst.set_surface_override_material(2, ProceduralMaterials.get_material(mat_name))


func _process(delta: float) -> void:
	if _lockout_timer > 0.0:
		_lockout_timer = maxf(0.0, _lockout_timer - delta)
	if is_completed:
		return
	if _is_holding or _phase == Phase.SPIKE:
		_phase_timer -= delta
		if _phase_timer <= 0.0:
			if _phase == Phase.CALM:
				_phase = Phase.SPIKE
				_phase_timer = SPIKE_DURATION
				_spike_hold_accum = 0.0
				_set_led("emissive_red")
				AudioManager.play_sfx_3d("pipe_rattle", global_position + Vector3(0.0, 0.2, 0.2), 14.0, -5.0, 1.38)
				signal_spike_changed.emit(true)
			else:
				_phase = Phase.CALM
				_phase_timer = CALM_DURATION
				_spike_hold_accum = 0.0
				_set_led("emissive_amber")
				signal_spike_changed.emit(false)
	_is_holding = false


func get_prompt_text(_player: Node) -> String:
	if is_completed:
		return LocalizationManager.t("prompt_upload_done")
	if _phase == Phase.SPIKE:
		return LocalizationManager.t("hud_signal_spike_warn")
	return LocalizationManager.t("prompt_signal_tap")


func can_interact(_player: Node) -> bool:
	return (not is_completed) and _lockout_timer <= 0.0


func interact_hold(player: Node, delta: float) -> float:
	if is_completed or _lockout_timer > 0.0:
		return -1.0
	_is_holding = true
	if _phase == Phase.SPIKE:
		_spike_hold_accum += delta
		if _spike_hold_accum > SPIKE_GRACE:
			_trigger_feedback_spike(player)
		return _progress
	var mods: Dictionary = GameManager.get_effective_modifiers()
	var dur: float = maxf(2.0, HOLD_DURATION * float(mods.get("task_time_mult", 1.0)))
	_progress = minf(1.0, _progress + delta / dur)
	if _progress >= 1.0:
		_finish_intercept()
		return 1.0
	return _progress


func interact_release(_player: Node) -> void:
	_is_holding = false
	_spike_hold_accum = 0.0


func _trigger_feedback_spike(player: Node) -> void:
	_progress = maxf(0.0, _progress - PENALTY_DROP)
	_lockout_timer = 0.65
	_spike_hold_accum = 0.0
	_phase = Phase.CALM
	_phase_timer = CALM_DURATION
	_set_led("emissive_amber")
	signal_spike_changed.emit(false)
	AudioManager.play_sfx_3d("fuse_spark", global_position, 24.0, 1.5, 1.25)
	NoiseBus.emit_noise(global_position, 19.0, 84.0, "signal_spike")
	if player != null and player.has_method("add_camera_trauma"):
		player.call("add_camera_trauma", 0.35)


func _finish_intercept() -> void:
	if NetworkManager != null and NetworkManager.is_online():
		if NetworkManager.is_authority():
			_rpc_complete_tap.rpc()
		else:
			_rpc_req_complete_tap.rpc_id(1)
		return
	_apply_complete()


@rpc("any_peer", "reliable")
func _rpc_req_complete_tap() -> void:
	if not multiplayer.is_server() or is_completed:
		return
	_rpc_complete_tap.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_complete_tap() -> void:
	_apply_complete()


func _apply_complete() -> void:
	if is_completed:
		return
	is_completed = true
	_progress = 1.0
	_phase = Phase.CALM
	_set_led("emissive_green")
	signal_spike_changed.emit(false)
	AudioManager.play_sfx_3d("scanner_beep", global_position, 10.0, -7.0, 1.25)
	NoiseBus.emit_noise(global_position, 4.5, 22.0, "signal_tap")
	if task_id != "":
		TaskManager.complete_task(task_id)
