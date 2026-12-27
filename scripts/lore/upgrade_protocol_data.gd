class_name UpgradeProtocolData
extends RefCounted

const UPGRADES: Array[Dictionary] = [
	{"id": "soft_insoles", "cost": 120, "name_key": "upg_soft_insoles_name", "desc_key": "upg_soft_insoles_desc"},
	{"id": "reinforced_cell", "cost": 150, "name_key": "upg_reinforced_cell_name", "desc_key": "upg_reinforced_cell_desc"},
	{"id": "quiet_dynamo", "cost": 140, "name_key": "upg_quiet_dynamo_name", "desc_key": "upg_quiet_dynamo_desc"},
	{"id": "task_accelerator", "cost": 180, "name_key": "upg_task_accel_name", "desc_key": "upg_task_accel_desc"},
	{"id": "sensor_pelengator", "cost": 220, "name_key": "upg_pelengator_name", "desc_key": "upg_pelengator_desc"},
]

const PROTOCOLS: Array[Dictionary] = [
	{"id": "proto_ghost", "name_key": "proto_ghost_name", "desc_key": "proto_ghost_desc"},
	{"id": "proto_dark", "name_key": "proto_dark_name", "desc_key": "proto_dark_desc"},
	{"id": "proto_sprinter", "name_key": "proto_sprinter_name", "desc_key": "proto_sprinter_desc"},
	{"id": "proto_silent", "name_key": "proto_silent_name", "desc_key": "proto_silent_desc"},
]

const DIFF_CREDIT_MULTS: Array[float] = [0.8, 1.0, 1.35, 1.75]


static func get_all_upgrades() -> Array[Dictionary]:
	return UPGRADES.duplicate(true)


static func get_upgrade(upgrade_id: String) -> Dictionary:
	for u: Dictionary in UPGRADES:
		if str(u["id"]) == upgrade_id:
			return u.duplicate(true)
	return {}


static func get_all_protocols() -> Array[Dictionary]:
	return PROTOCOLS.duplicate(true)


static func get_protocol(protocol_id: String) -> Dictionary:
	for p: Dictionary in PROTOCOLS:
		if str(p["id"]) == protocol_id:
			return p.duplicate(true)
	return PROTOCOLS[0].duplicate(true)


static func evaluate_protocol(protocol_id: String, stats: Dictionary) -> bool:
	var detections: int = int(stats.get("detections", 0))
	var fl_sec: float = float(stats.get("flashlight_on_seconds", 0.0))
	var elapsed: float = float(stats.get("elapsed_time", 0.0))
	var noise_alerts: int = int(stats.get("noise_alerts", 0))
	match protocol_id:
		"proto_ghost":
			return detections == 0
		"proto_dark":
			return fl_sec < 45.0
		"proto_sprinter":
			return elapsed < 270.0
		"proto_silent":
			return noise_alerts <= 3
	return false


static func evaluate_shift_result(
	victory: bool,
	shift_level: int,
	diff_preset: int,
	stats: Dictionary,
	protocol_id: String,
	tasks_done: int,
	new_lore_count: int
) -> Dictionary:
	if not victory:
		return {
			"rank": "—",
			"protocol_completed": false,
			"credits_earned": maxi(0, tasks_done) * 15,
		}

	var diff_idx: int = clampi(diff_preset, 0, DIFF_CREDIT_MULTS.size() - 1)
	var diff_mult: float = DIFF_CREDIT_MULTS[diff_idx]
	var base_cr: int = int(round(float(60 + maxi(1, shift_level) * 20) * diff_mult)) + maxi(0, new_lore_count) * 25
	var proto_ok: bool = evaluate_protocol(protocol_id, stats)
	var earned: int = base_cr * 2 if proto_ok else base_cr

	var detections: int = int(stats.get("detections", 0))
	var elapsed: float = float(stats.get("elapsed_time", 0.0))
	var is_hard_or_night: bool = diff_idx >= 2

	var rank: String = "C"
	if proto_ok and (detections == 0 or (is_hard_or_night and detections <= 1)):
		rank = "S"
	elif (detections <= 1 and elapsed < 390.0) or proto_ok:
		rank = "A"
	elif detections <= 3:
		rank = "B"

	return {
		"rank": rank,
		"protocol_completed": proto_ok,
		"credits_earned": earned,
	}
