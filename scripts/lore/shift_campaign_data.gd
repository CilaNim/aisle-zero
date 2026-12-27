class_name ShiftCampaignData
extends RefCounted

const MAX_CAMPAIGN_SHIFT: int = 10


static func _base_config(shift_level: int) -> Dictionary:
	return {
		"shift_level": shift_level,
		"act": 1,
		"code": "SHIFT-%02d" % shift_level,
		"name_key": "shift_name_%d" % shift_level if shift_level <= MAX_CAMPAIGN_SHIFT else "shift_name_endless",
		"mod_key": "shift_mod_%d" % shift_level if shift_level <= MAX_CAMPAIGN_SHIFT else "shift_mod_endless",
		"zone_heat_mult": 1.0,
		"task_noise_mult": 1.0,
		"flicker_intensity": 1.0,
		"brownout": false,
		"brownout_min": 55.0,
		"brownout_max": 75.0,
		"brownout_dur": 8.0,
		"cold_fog_boost": 0.0,
		"valve_time_mult": 1.0,
		"valve_noise_bonus": 0.0,
		"cold_storage_bias": 1.0,
		"battery_drain_bonus": 1.0,
		"sensor_glitch": false,
		"glitch_min": 60.0,
		"glitch_max": 85.0,
		"glitch_dur": 4.5,
		"stalk_bonus": 0.0,
		"locker_bonus": 0.0,
		"grace_mult": 1.0,
		"emergency_red": false,
		"start_aggression": 0.0,
		"time_limit": 0.0,
		"airlock_hold": 0.0,
		"task_ids": ["box_a14", "box_b07", "fuse_1", "fuse_2", "vent_1", "vent_2"],
	}


static func get_shift_config(shift_level: int) -> Dictionary:
	var s: int = maxi(1, shift_level)
	var cfg: Dictionary = _base_config(s)

	match s:
		1:
			cfg["act"] = 1
			cfg["start_aggression"] = 0.0
			cfg["task_ids"] = ["box_a14", "box_b07", "fuse_1", "fuse_2", "vent_1", "vent_2"]
		2:
			cfg["act"] = 1
			cfg["zone_heat_mult"] = 1.15
			cfg["start_aggression"] = 5.0
			cfg["task_ids"] = ["upload_sec", "upload_pack", "box_c03", "box_d11", "fuse_1", "vent_2"]
		3:
			cfg["act"] = 1
			cfg["task_noise_mult"] = 1.15
			cfg["flicker_intensity"] = 1.5
			cfg["start_aggression"] = 10.0
			cfg["task_ids"] = ["beacon_a", "beacon_b", "beacon_c", "box_a14", "box_b07", "upload_pack"]
		4:
			cfg["act"] = 2
			cfg["brownout"] = true
			cfg["brownout_min"] = 55.0
			cfg["brownout_max"] = 75.0
			cfg["brownout_dur"] = 8.0
			cfg["start_aggression"] = 15.0
			cfg["task_ids"] = ["gen_breaker", "gen_packing", "fuse_1", "fuse_2", "fuse_3", "upload_sec"]
		5:
			cfg["act"] = 2
			cfg["cold_fog_boost"] = 0.014
			cfg["valve_time_mult"] = 1.15
			cfg["valve_noise_bonus"] = 3.0
			cfg["cold_storage_bias"] = 1.6
			cfg["start_aggression"] = 20.0
			cfg["task_ids"] = ["clamp_1", "clamp_2", "vent_1", "vent_2", "vent_3", "box_b07"]
		6:
			cfg["act"] = 2
			cfg["battery_drain_bonus"] = 1.15
			cfg["sensor_glitch"] = true
			cfg["glitch_min"] = 60.0
			cfg["glitch_max"] = 85.0
			cfg["glitch_dur"] = 4.5
			cfg["start_aggression"] = 25.0
			cfg["task_ids"] = ["beacon_b", "beacon_c", "upload_sec", "upload_cold", "gen_breaker", "fuse_2"]
		7:
			cfg["act"] = 2
			cfg["stalk_bonus"] = 0.20
			cfg["locker_bonus"] = 0.20
			cfg["grace_mult"] = 0.75
			cfg["start_aggression"] = 30.0
			cfg["task_ids"] = ["upload_pack", "box_c03", "clamp_1", "fuse_3", "beacon_a", "vent_1"]
		8:
			cfg["act"] = 3
			cfg["emergency_red"] = true
			cfg["task_noise_mult"] = 1.15
			cfg["start_aggression"] = 35.0
			cfg["task_ids"] = ["gen_breaker", "gen_packing", "fuse_1", "fuse_3", "upload_cold", "clamp_2"]
		9:
			cfg["act"] = 3
			cfg["time_limit"] = 450.0
			cfg["brownout"] = true
			cfg["brownout_min"] = 70.0
			cfg["brownout_max"] = 95.0
			cfg["brownout_dur"] = 6.0
			cfg["start_aggression"] = 45.0
			cfg["task_ids"] = ["clamp_1", "clamp_2", "vent_1", "vent_2", "vent_3", "gen_breaker"]
		10:
			cfg["act"] = 3
			cfg["emergency_red"] = true
			cfg["stalk_bonus"] = 0.20
			cfg["locker_bonus"] = 0.20
			cfg["grace_mult"] = 0.65
			cfg["start_aggression"] = 60.0
			cfg["airlock_hold"] = 5.0
			cfg["task_ids"] = ["box_a14", "beacon_b", "gen_breaker", "clamp_1", "fuse_3", "upload_cold"]
		_:
			# Endless Shift 11+
			cfg["act"] = 4
			cfg["emergency_red"] = (s % 2 == 0)
			cfg["brownout"] = (s % 3 == 0)
			cfg["brownout_min"] = 60.0
			cfg["brownout_max"] = 85.0
			cfg["brownout_dur"] = 6.5
			cfg["sensor_glitch"] = (s % 2 == 1)
			cfg["glitch_min"] = 60.0
			cfg["glitch_max"] = 85.0
			cfg["glitch_dur"] = 4.5
			cfg["start_aggression"] = clampf(40.0 + float(s - 10) * 5.0, 40.0, 80.0)
			cfg["task_ids"] = _pick_endless_tasks(s)

	return cfg


static func _pick_endless_tasks(shift_level: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = shift_level * 7919
	var categories: Array[Array] = [
		["box_a14", "box_b07", "box_c03", "box_d11"],
		["fuse_1", "fuse_2", "fuse_3"],
		["vent_1", "vent_2", "vent_3"],
		["upload_sec", "upload_pack", "upload_cold"],
		["gen_breaker", "gen_packing"],
		["beacon_a", "beacon_b", "beacon_c"],
		["clamp_1", "clamp_2"],
	]
	# Guarantee >= 4 distinct mechanic categories
	var cat_indices: Array[int] = [0, 1, 2, 3, 4, 5, 6]
	for i: int in range(cat_indices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = cat_indices[i]
		cat_indices[i] = cat_indices[j]
		cat_indices[j] = tmp

	var picked: Array[String] = []
	for k: int in range(4):
		var pool: Array = categories[cat_indices[k]]
		picked.append(str(pool[rng.randi_range(0, pool.size() - 1)]))

	var rest: Array[String] = []
	for pool: Array in categories:
		for item_var: Variant in pool:
			var id_s: String = str(item_var)
			if not (id_s in picked):
				rest.append(id_s)
	for i: int in range(rest.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp_s: String = rest[i]
		rest[i] = rest[j]
		rest[j] = tmp_s
	while picked.size() < 6 and not rest.is_empty():
		picked.append(rest.pop_back())
	return picked


static func get_task_ids_for_shift(shift_level: int) -> Array[String]:
	var cfg: Dictionary = get_shift_config(shift_level)
	var out: Array[String] = []
	for v: Variant in cfg.get("task_ids", []) as Array:
		out.append(str(v))
	return out
