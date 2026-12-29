class_name StealthVisibility
extends RefCounted

enum ConcealmentState {
	HIDDEN_IN_SHADOW,
	DIM_LIGHT,
	EXPOSED,
}

const SHADOW_THRESHOLD: float = 0.28
const DIM_THRESHOLD: float = 0.60

const GRATE_AISLE_ZS: Array[float] = [6.0, 12.0, 18.0, 24.0, 30.0]
const GRATE_COLD_XS: Array[float] = [20.0, 27.0, 34.0]


static func compute_exposure(
	player_pos: Vector3,
	flashlight_on: bool,
	is_uv_mode: bool,
	is_crouching: bool,
	in_locker: bool,
	zone_culler: Node,
	brownout_active: bool
) -> float:
	if in_locker:
		return 0.0
	var exposure: float = 0.04 if brownout_active else 0.10
	if zone_culler != null and zone_culler.has_method("get_light_exposure_at"):
		var lamp_exp: float = float(zone_culler.call("get_light_exposure_at", player_pos))
		exposure += lamp_exp * (0.18 if brownout_active else 0.72)
	if flashlight_on:
		exposure += 0.36 if is_uv_mode else 0.62
	if is_crouching:
		exposure *= 0.78
	return clampf(exposure, 0.0, 1.0)


static func classify_state(exposure: float) -> ConcealmentState:
	if exposure < SHADOW_THRESHOLD:
		return ConcealmentState.HIDDEN_IN_SHADOW
	if exposure < DIM_THRESHOLD:
		return ConcealmentState.DIM_LIGHT
	return ConcealmentState.EXPOSED


static func get_vision_multiplier(exposure: float, is_crouching: bool) -> float:
	if exposure < SHADOW_THRESHOLD and is_crouching:
		return 0.55
	if exposure < SHADOW_THRESHOLD:
		return 0.75
	if exposure < DIM_THRESHOLD:
		return 0.95
	return 1.12


static func get_floor_surface(world_pos: Vector3) -> String:
	# Metal drainage grates along AISLE 00 and COLD STORAGE
	for gz: float in GRATE_AISLE_ZS:
		if absf(world_pos.x - 23.0) < 0.95 and absf(world_pos.z - gz) < 1.65:
			return "metal_grate"
	for gx: float in GRATE_COLD_XS:
		if absf(world_pos.x - gx) < 1.65 and absf(world_pos.z - 45.2) < 0.95:
			return "metal_grate"
	# Quiet rubber mats in SECURITY POST and around ScanningDesk in PACKING BAY
	if world_pos.x >= 1.2 and world_pos.x <= 9.4 and world_pos.z >= 1.2 and world_pos.z <= 9.4:
		return "rubber_mat"
	if world_pos.x >= 38.5 and world_pos.x <= 44.8 and world_pos.z >= 9.0 and world_pos.z <= 15.0:
		return "rubber_mat"
	return "concrete"


static func get_floor_noise_mult(world_pos: Vector3) -> float:
	var surf: String = get_floor_surface(world_pos)
	if surf == "metal_grate":
		return 1.35
	if surf == "rubber_mat":
		return 0.70
	return 1.00
