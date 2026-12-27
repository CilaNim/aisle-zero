class_name ShiftDecayData
extends RefCounted

const MAX_CAMPAIGN_SHIFT: int = 10

const OBSTACLE_COORDS: Dictionary = {
	"obs_pallet_west_north": {"pos": Vector3(12.4, 0.0, 4.2), "size": Vector3(2.0, 1.5, 1.8)},
	"obs_crates_a_mid": {"pos": Vector3(18.0, 0.0, 15.0), "size": Vector3(3.2, 1.7, 1.8)},
	"obs_beam_b_north": {"pos": Vector3(28.0, 0.0, 9.0), "size": Vector3(3.2, 1.6, 1.8)},
	"obs_barrels_east": {"pos": Vector3(34.0, 0.0, 16.5), "size": Vector3(2.0, 1.3, 2.0)},
	"obs_duct_aisle00_mid": {"pos": Vector3(23.25, 0.0, 15.0), "size": Vector3(2.3, 1.8, 2.2)},
	"obs_collapse_b_south": {"pos": Vector3(28.0, 0.0, 27.0), "size": Vector3(3.2, 1.7, 1.8)},
	"obs_truss_cold_mid": {"pos": Vector3(30.0, 0.0, 42.0), "size": Vector3(3.6, 1.7, 2.0)},
	"obs_collapse_a_south": {"pos": Vector3(18.0, 0.0, 27.0), "size": Vector3(3.2, 1.7, 1.8)},
	"obs_barricade_pack_south": {"pos": Vector3(39.5, 0.0, 24.5), "size": Vector3(2.6, 1.6, 1.8)},
}


static func get_decay_config(shift_level: int) -> Dictionary:
	var s: int = maxi(1, shift_level)
	var cfg: Dictionary = {
		"shift_level": s,
		"decay_level": 0.0,
		"status_key": "decay_status_clean",
		"puddle_amount": 0.0,
		"bio_residue": 0.0,
		"debris_count": 0,
		"hanging_cables_count": 0,
		"claw_marks_count": 0,
		"bio_veins_count": 0,
		"window_crack_level": 0,
		"tilted_rack_indices": [] as Array[int],
		"dead_lamp_count": 0,
		"flicker_mult": 0.0,
		"fog_density": 0.026,
		"obstacle_ids": [] as Array[String],
	}

	match s:
		1:
			pass
		2:
			cfg["decay_level"] = 0.12
			cfg["status_key"] = "decay_status_minor"
			cfg["puddle_amount"] = 0.10
			cfg["debris_count"] = 6
			cfg["hanging_cables_count"] = 1
			cfg["claw_marks_count"] = 2
			cfg["flicker_mult"] = 0.35
			cfg["fog_density"] = 0.028
			cfg["obstacle_ids"] = ["obs_pallet_west_north"]
		3:
			cfg["decay_level"] = 0.24
			cfg["status_key"] = "decay_status_minor"
			cfg["puddle_amount"] = 0.20
			cfg["debris_count"] = 10
			cfg["hanging_cables_count"] = 2
			cfg["claw_marks_count"] = 4
			cfg["flicker_mult"] = 0.55
			cfg["fog_density"] = 0.030
			cfg["obstacle_ids"] = ["obs_crates_a_mid", "obs_pallet_west_north"]
		4:
			cfg["decay_level"] = 0.36
			cfg["status_key"] = "decay_status_leaks"
			cfg["puddle_amount"] = 0.34
			cfg["debris_count"] = 16
			cfg["hanging_cables_count"] = 4
			cfg["claw_marks_count"] = 5
			cfg["dead_lamp_count"] = 1
			cfg["flicker_mult"] = 0.78
			cfg["fog_density"] = 0.032
			cfg["obstacle_ids"] = ["obs_beam_b_north", "obs_barrels_east"]
		5:
			cfg["decay_level"] = 0.48
			cfg["status_key"] = "decay_status_leaks"
			cfg["puddle_amount"] = 0.46
			cfg["debris_count"] = 20
			cfg["hanging_cables_count"] = 5
			cfg["claw_marks_count"] = 7
			cfg["dead_lamp_count"] = 1
			cfg["flicker_mult"] = 0.95
			cfg["fog_density"] = 0.034
			cfg["obstacle_ids"] = ["obs_crates_a_mid", "obs_barrels_east", "obs_truss_cold_mid"]
		6:
			cfg["decay_level"] = 0.60
			cfg["status_key"] = "decay_status_collapses"
			cfg["puddle_amount"] = 0.56
			cfg["debris_count"] = 24
			cfg["hanging_cables_count"] = 7
			cfg["claw_marks_count"] = 8
			cfg["window_crack_level"] = 1
			cfg["tilted_rack_indices"] = [3]
			cfg["dead_lamp_count"] = 1
			cfg["flicker_mult"] = 1.15
			cfg["fog_density"] = 0.036
			cfg["obstacle_ids"] = ["obs_duct_aisle00_mid", "obs_beam_b_north"]
		7:
			cfg["decay_level"] = 0.72
			cfg["status_key"] = "decay_status_collapses"
			cfg["puddle_amount"] = 0.66
			cfg["bio_residue"] = 0.25
			cfg["debris_count"] = 28
			cfg["hanging_cables_count"] = 8
			cfg["claw_marks_count"] = 10
			cfg["bio_veins_count"] = 4
			cfg["window_crack_level"] = 1
			cfg["tilted_rack_indices"] = [3, 6]
			cfg["dead_lamp_count"] = 1
			cfg["flicker_mult"] = 1.32
			cfg["fog_density"] = 0.038
			cfg["obstacle_ids"] = ["obs_duct_aisle00_mid", "obs_collapse_b_south", "obs_pallet_west_north"]
		8:
			cfg["decay_level"] = 0.84
			cfg["status_key"] = "decay_status_severe"
			cfg["puddle_amount"] = 0.76
			cfg["bio_residue"] = 0.55
			cfg["debris_count"] = 34
			cfg["hanging_cables_count"] = 10
			cfg["claw_marks_count"] = 11
			cfg["bio_veins_count"] = 6
			cfg["window_crack_level"] = 2
			cfg["tilted_rack_indices"] = [2, 5, 7]
			cfg["dead_lamp_count"] = 2
			cfg["flicker_mult"] = 1.50
			cfg["fog_density"] = 0.040
			cfg["obstacle_ids"] = ["obs_collapse_a_south", "obs_barricade_pack_south", "obs_truss_cold_mid"]
		9:
			cfg["decay_level"] = 0.92
			cfg["status_key"] = "decay_status_severe"
			cfg["puddle_amount"] = 0.84
			cfg["bio_residue"] = 0.78
			cfg["debris_count"] = 38
			cfg["hanging_cables_count"] = 11
			cfg["claw_marks_count"] = 13
			cfg["bio_veins_count"] = 8
			cfg["window_crack_level"] = 2
			cfg["tilted_rack_indices"] = [1, 4, 6, 8]
			cfg["dead_lamp_count"] = 2
			cfg["flicker_mult"] = 1.65
			cfg["fog_density"] = 0.042
			cfg["obstacle_ids"] = ["obs_duct_aisle00_mid", "obs_beam_b_north", "obs_collapse_a_south", "obs_barricade_pack_south"]
		10:
			cfg["decay_level"] = 1.00
			cfg["status_key"] = "decay_status_critical"
			cfg["puddle_amount"] = 0.90
			cfg["bio_residue"] = 1.00
			cfg["debris_count"] = 42
			cfg["hanging_cables_count"] = 12
			cfg["claw_marks_count"] = 14
			cfg["bio_veins_count"] = 10
			cfg["window_crack_level"] = 2
			cfg["tilted_rack_indices"] = [1, 3, 6, 8]
			cfg["dead_lamp_count"] = 2
			cfg["flicker_mult"] = 1.80
			cfg["fog_density"] = 0.044
			cfg["obstacle_ids"] = ["obs_duct_aisle00_mid", "obs_crates_a_mid", "obs_collapse_b_south", "obs_truss_cold_mid"]
		_:
			# Deterministic Endless 11+ layout & maximum decay
			cfg["decay_level"] = 1.00
			cfg["status_key"] = "decay_status_critical"
			cfg["puddle_amount"] = 0.90
			cfg["bio_residue"] = 1.00
			cfg["debris_count"] = 42
			cfg["hanging_cables_count"] = 12
			cfg["claw_marks_count"] = 14
			cfg["bio_veins_count"] = 10
			cfg["window_crack_level"] = 2
			cfg["tilted_rack_indices"] = [1, 3, 6, 8]
			cfg["dead_lamp_count"] = 2
			cfg["flicker_mult"] = 1.80
			cfg["fog_density"] = 0.044
			cfg["obstacle_ids"] = _pick_endless_obstacles(s)

	return cfg


static func _pick_endless_obstacles(shift_level: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = shift_level * 9137
	var pool: Array[String] = [
		"obs_pallet_west_north",
		"obs_crates_a_mid",
		"obs_beam_b_north",
		"obs_barrels_east",
		"obs_duct_aisle00_mid",
		"obs_collapse_b_south",
		"obs_truss_cold_mid",
		"obs_collapse_a_south",
		"obs_barricade_pack_south",
	]
	for i: int in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var target_count: int = 3 + (shift_level % 2)
	var picked: Array[String] = []
	for oid: String in pool:
		if picked.size() >= target_count:
			break
		# Never block both sides of Sector A or Sector B simultaneously
		if oid == "obs_crates_a_mid" and ("obs_collapse_a_south" in picked):
			continue
		if oid == "obs_collapse_a_south" and ("obs_crates_a_mid" in picked):
			continue
		if oid == "obs_beam_b_north" and ("obs_collapse_b_south" in picked):
			continue
		if oid == "obs_collapse_b_south" and ("obs_beam_b_north" in picked):
			continue
		picked.append(oid)
	return picked


static func get_obstacle_spec(obs_id: String) -> Dictionary:
	if OBSTACLE_COORDS.has(obs_id):
		return OBSTACLE_COORDS[obs_id] as Dictionary
	return {}
