class_name MobilePerfGovernor
extends Node

const SAMPLE_WINDOW_SEC: float = 0.75
const MIN_SCALE_FLOOR: float = 0.58
const STEP_DOWN: float = 0.06
const STEP_UP: float = 0.03

var dynamic_res_enabled: bool = true
var target_fps: int = 60
var base_scale: float = 0.78
var min_scale: float = MIN_SCALE_FLOOR
var current_scale: float = 0.78

var _accum_time: float = 0.0
var _frame_count: int = 0


func _ready() -> void:
	add_to_group("mobile_perf_governor")
	var mobile: bool = GameManager.is_mobile_ui()
	var cap: int = GameManager.mobile_fps_limit if GameManager.is_mobile_platform() else int(GameManager.settings.get("fps_limit", 60))
	if cap <= 0:
		cap = 60
	var b_scale: float = float(GameManager.settings.get("render_scale", 0.78 if mobile else 0.85))
	configure(cap, b_scale, GameManager.dynamic_res_enabled and mobile)


func configure(target: int, base: float, enabled: bool) -> void:
	target_fps = 30 if target == 30 else 60
	base_scale = clampf(base, MIN_SCALE_FLOOR, 1.0)
	min_scale = minf(MIN_SCALE_FLOOR, base_scale)
	dynamic_res_enabled = enabled
	current_scale = base_scale
	_accum_time = 0.0
	_frame_count = 0
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = current_scale


func get_current_scale() -> float:
	return current_scale


func evaluate_frame_time_ms(avg_ms: float) -> float:
	if not dynamic_res_enabled:
		return current_scale
	var budget_ms: float = 1000.0 / float(maxi(30, target_fps))
	var high_thresh: float = budget_ms * 1.12
	var low_thresh: float = budget_ms * 0.88
	var next_scale: float = current_scale
	if avg_ms > high_thresh:
		next_scale = maxf(min_scale, current_scale - STEP_DOWN)
	elif avg_ms < low_thresh:
		next_scale = minf(base_scale, current_scale + STEP_UP)
	if absf(next_scale - current_scale) > 0.001:
		current_scale = next_scale
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.scaling_3d_scale = current_scale
	return current_scale


func _process(delta: float) -> void:
	if not dynamic_res_enabled:
		return
	if delta <= 0.0 or delta > 0.5:
		return
	_accum_time += delta
	_frame_count += 1
	if _accum_time >= SAMPLE_WINDOW_SEC and _frame_count > 0:
		var avg_ms: float = (_accum_time / float(_frame_count)) * 1000.0
		_accum_time = 0.0
		_frame_count = 0
		evaluate_frame_time_ms(avg_ms)
