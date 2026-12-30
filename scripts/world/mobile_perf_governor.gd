class_name MobilePerfGovernor
extends Node

const SAMPLE_WINDOW_SEC: float = 0.75
const RING_SIZE: int = 90
const MIN_SCALE_FLOOR: float = 0.42
const STEP_DOWN: float = 0.04
const STEP_UP: float = 0.04
const MAX_LOD_THRESHOLD: float = 4.0
const LOD_STEP_UP: float = 0.45
const LOD_STEP_DOWN: float = 0.40
const MIN_PARTICLE_RATIO: float = 0.40
const RECOVER_HYSTERESIS_SEC: float = 5.0

var dynamic_res_enabled: bool = true
var target_fps: int = 60
var base_scale: float = 0.78
var min_scale: float = MIN_SCALE_FLOOR
var current_scale: float = 0.78
var current_lod_threshold: float = 1.0
var current_particle_ratio: float = 1.0
var current_stage: int = 0

var _samples: PackedFloat32Array = PackedFloat32Array()
var _sample_sort: PackedFloat32Array = PackedFloat32Array()
var _ring_idx: int = 0
var _ring_count: int = 0
var _accum_time: float = 0.0
var _cool_time: float = 0.0
var _cool_windows: int = 0


func _ready() -> void:
	add_to_group("mobile_perf_governor")
	_samples.resize(RING_SIZE)
	_sample_sort.resize(RING_SIZE)
	var mobile: bool = GameManager.is_mobile_ui()
	var cap: int = GameManager.mobile_fps_limit if GameManager.is_mobile_platform() else int(GameManager.settings.get("gfx_fps_limit", GameManager.settings.get("fps_limit", 60)))
	if cap <= 0:
		cap = 60
	var b_scale: float = float(GameManager.settings.get("gfx_render_scale", GameManager.settings.get("render_scale", 0.78 if mobile else 0.85)))
	configure(cap, b_scale, GameManager.dynamic_res_enabled)


func configure(target: int, base: float, enabled: bool) -> void:
	target_fps = clampi(target, 30, 120)
	base_scale = clampf(base, MIN_SCALE_FLOOR, 1.0)
	min_scale = minf(MIN_SCALE_FLOOR, base_scale)
	dynamic_res_enabled = enabled
	current_scale = base_scale
	current_lod_threshold = 1.0
	current_particle_ratio = 1.0
	current_stage = 0
	_ring_idx = 0
	_ring_count = 0
	_accum_time = 0.0
	_cool_time = 0.0
	_cool_windows = 0
	_apply_to_engine()


func get_current_scale() -> float:
	return current_scale


func get_lod_threshold() -> float:
	return current_lod_threshold


func get_particle_ratio() -> float:
	return current_particle_ratio


func get_stage() -> int:
	return current_stage


func _apply_to_engine() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = current_scale
		vp.mesh_lod_threshold = current_lod_threshold
	if get_tree() != null:
		for n: Node in get_tree().get_nodes_in_group("decor_particles"):
			if n is GPUParticles3D:
				(n as GPUParticles3D).amount_ratio = current_particle_ratio


func evaluate_frame_time_ms(avg_ms: float, p95_ms: float = -1.0, window_sec: float = SAMPLE_WINDOW_SEC) -> float:
	if not dynamic_res_enabled:
		return current_scale
	var eff_p95: float = avg_ms if p95_ms < 0.0 else p95_ms
	var budget_ms: float = 1000.0 / float(maxi(30, target_fps))
	var s1_thresh: float = (1000.0 / 58.0) if target_fps == 60 else (budget_ms / 0.90)
	var s2_thresh: float = budget_ms / 0.83
	var recover_thresh: float = budget_ms / 0.98  # > target_fps * 0.98
	var changed: bool = false

	if avg_ms > s1_thresh or eff_p95 > budget_ms * 1.25:
		_cool_windows = 0
		_cool_time = 0.0
		if current_scale > min_scale + 0.005:
			# Stage 1: lower 3D render scale by 0.05 down to 0.55 while keeping 2D UI 100% native
			current_scale = maxf(min_scale, current_scale - STEP_DOWN)
			current_stage = 1
			changed = true
		elif avg_ms > s2_thresh or eff_p95 > budget_ms * 1.30:
			# Stage 2: sustained overload — raise mesh_lod_threshold up to 4.0 & trim particles
			current_lod_threshold = minf(MAX_LOD_THRESHOLD, current_lod_threshold + LOD_STEP_UP)
			current_particle_ratio = maxf(MIN_PARTICLE_RATIO, current_particle_ratio - 0.20)
			current_stage = 2
			changed = true
	elif avg_ms < recover_thresh:
		_cool_windows += 1
		_cool_time += maxf(0.0, window_sec)
		if _cool_time >= RECOVER_HYSTERESIS_SEC:
			_cool_time = 0.0
			if current_lod_threshold > 1.005 or current_particle_ratio < 0.995:
				current_lod_threshold = maxf(1.0, current_lod_threshold - LOD_STEP_DOWN)
				current_particle_ratio = minf(1.0, current_particle_ratio + 0.20)
				current_stage = 1 if current_scale < base_scale - 0.005 else 0
				changed = true
			elif current_scale < base_scale - 0.005:
				current_scale = minf(base_scale, current_scale + STEP_UP)
				current_stage = 0 if current_scale >= base_scale - 0.005 else 1
				changed = true
	else:
		_cool_windows = 0
		_cool_time = 0.0

	if changed:
		_apply_to_engine()
	return current_scale


func _process(delta: float) -> void:
	if not dynamic_res_enabled:
		return
	if delta <= 0.0 or delta > 0.5:
		return
	var ms: float = delta * 1000.0
	if _samples.size() < RING_SIZE:
		_samples.resize(RING_SIZE)
		_sample_sort.resize(RING_SIZE)
	_samples[_ring_idx] = ms
	_ring_idx = (_ring_idx + 1) % RING_SIZE
	if _ring_count < RING_SIZE:
		_ring_count += 1
	_accum_time += delta
	if _accum_time >= SAMPLE_WINDOW_SEC and _ring_count > 0:
		var win_sec: float = _accum_time
		_accum_time = 0.0
		var sum: float = 0.0
		for i: int in range(_ring_count):
			var v: float = _samples[i]
			sum += v
			_sample_sort[i] = v
		var avg_ms: float = sum / float(_ring_count)
		# Simple partial max check for P95 proxy with 0 allocations
		var hi_1: float = 0.0
		var hi_2: float = 0.0
		for i: int in range(_ring_count):
			var sv: float = _sample_sort[i]
			if sv >= hi_1:
				hi_2 = hi_1
				hi_1 = sv
			elif sv > hi_2:
				hi_2 = sv
		evaluate_frame_time_ms(avg_ms, hi_2, win_sec)
