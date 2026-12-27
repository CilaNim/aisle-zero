class_name MutatorAchievementData
extends RefCounted

const MUTATORS: Array[Dictionary] = [
	{"id": "mut_total_blackout", "bonus_pct": 35, "name_key": "mut_blackout_name", "desc_key": "mut_blackout_desc"},
	{"id": "mut_double_drones", "bonus_pct": 30, "name_key": "mut_drones_name", "desc_key": "mut_drones_desc"},
	{"id": "mut_live_mic", "bonus_pct": 25, "name_key": "mut_mic_name", "desc_key": "mut_mic_desc"},
	{"id": "mut_broken_sensor", "bonus_pct": 30, "name_key": "mut_sensor_name", "desc_key": "mut_sensor_desc"},
	{"id": "mut_relentless", "bonus_pct": 40, "name_key": "mut_relentless_name", "desc_key": "mut_relentless_desc"},
	{"id": "mut_glass_floor", "bonus_pct": 20, "name_key": "mut_glass_name", "desc_key": "mut_glass_desc"},
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "ach_first_shift", "title_key": "ach_first_shift_t", "desc_key": "ach_first_shift_d"},
	{"id": "ach_campaign_end", "title_key": "ach_campaign_end_t", "desc_key": "ach_campaign_end_d"},
	{"id": "ach_true_ending", "title_key": "ach_true_ending_t", "desc_key": "ach_true_ending_d"},
	{"id": "ach_rank_s", "title_key": "ach_rank_s_t", "desc_key": "ach_rank_s_d"},
	{"id": "ach_ghost", "title_key": "ach_ghost_t", "desc_key": "ach_ghost_d"},
	{"id": "ach_sky_down", "title_key": "ach_sky_down_t", "desc_key": "ach_sky_down_d"},
	{"id": "ach_blinding_light", "title_key": "ach_blinding_light_t", "desc_key": "ach_blinding_light_d"},
	{"id": "ach_last_breath", "title_key": "ach_last_breath_t", "desc_key": "ach_last_breath_d"},
	{"id": "ach_vent_runner", "title_key": "ach_vent_runner_t", "desc_key": "ach_vent_runner_d"},
	{"id": "ach_uv_tracker", "title_key": "ach_uv_tracker_t", "desc_key": "ach_uv_tracker_d"},
	{"id": "ach_mutator_win", "title_key": "ach_mutator_win_t", "desc_key": "ach_mutator_win_d"},
	{"id": "ach_coop_eyes", "title_key": "ach_coop_eyes_t", "desc_key": "ach_coop_eyes_d"},
]


static func get_all_mutators() -> Array[Dictionary]:
	return MUTATORS


static func get_mutator(mut_id: String) -> Dictionary:
	for m: Dictionary in MUTATORS:
		if str(m["id"]) == mut_id:
			return m
	return {}


static func get_all_achievements() -> Array[Dictionary]:
	return ACHIEVEMENTS


static func get_achievement(ach_id: String) -> Dictionary:
	for a: Dictionary in ACHIEVEMENTS:
		if str(a["id"]) == ach_id:
			return a
	return {}


static func compute_mutator_bonus_pct(active_ids: Array[String]) -> int:
	var total: int = 0
	for mid: String in active_ids:
		var m: Dictionary = get_mutator(mid)
		if not m.is_empty():
			total += int(m["bonus_pct"])
	return total
