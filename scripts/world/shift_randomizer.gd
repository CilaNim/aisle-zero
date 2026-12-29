class_name ShiftRandomizer
extends RefCounted

const MIN_TASK_SEPARATION: float = 4.5
const OBSTACLE_MARGIN: float = 1.6

const ALL_TASK_TYPES: Array[String] = [
	"box",
	"fuse",
	"optical_relay",
	"upload",
	"gen",
	"beacon",
	"clamp",
	"signal_tap",
	"mag_safe",
	"bio_canister",
	"black_box",
]

const CARRYABLE_TYPES: Array[String] = ["box", "beacon", "bio_canister"]
const NEW_STEALTH_TYPES: Array[String] = ["signal_tap", "mag_safe", "bio_canister", "black_box"]
const LOUD_RISKY_TYPES: Array[String] = ["upload", "gen", "clamp", "optical_relay"]

const BEACON_SERIES_POOL: Array[String] = ["ALPHA", "BETA", "GAMMA", "DELTA"]

const TASK_POOL: Dictionary = {
	"box": {"kind": "SHELF", "ids": ["box_a14", "box_b07", "box_c03", "box_d11"], "codes": ["[A-14]", "[B-07]", "[C-03]", "[D-11]"], "stripes": ["target_stripe_a", "target_stripe_b", "target_stripe_c", "target_stripe_d"]},
	"fuse": {"kind": "WALL", "ids": ["fuse_1", "fuse_2", "fuse_3"]},
	"optical_relay": {"kind": "WALL", "ids": ["relay_1", "relay_2", "relay_3"], "labels": ["OPT-01", "OPT-02", "OPT-03"]},
	"upload": {"kind": "FLOOR", "ids": ["upload_sec", "upload_pack", "upload_cold"], "labels": ["UPLINK-A", "UPLINK-P", "UPLINK-C"]},
	"gen": {"kind": "FLOOR", "ids": ["gen_breaker", "gen_packing"], "labels": ["GEN-BRK", "GEN-PCK"]},
	"beacon": {"kind": "WALL", "ids": ["beacon_a", "beacon_b", "beacon_c"], "labels": ["BCN-A", "BCN-B", "BCN-C"]},
	"clamp": {"kind": "WALL", "ids": ["clamp_1", "clamp_2"], "labels": ["CLAMP-1", "CLAMP-2"]},
	"signal_tap": {"kind": "WALL", "ids": ["signal_tap_1", "signal_tap_2"], "labels": ["SIG-01", "SIG-02"]},
	"mag_safe": {"kind": "WALL", "ids": ["mag_safe_1", "mag_safe_2"], "labels": ["SAFE-01", "SAFE-02"]},
	"bio_canister": {"kind": "SHELF", "ids": ["bio_canister_1", "bio_canister_2"], "labels": ["BIO-01", "BIO-02"]},
	"black_box": {"kind": "WALL", "ids": ["black_box_1", "black_box_2"], "labels": ["BLK-01", "BLK-02"]},
}

const CRYO_STATIONS: Array[Dictionary] = [
	{"id": "cryo_sec_north", "pos": Vector3(13.8, 1.25, 2.2), "rot_y": PI * 0.5},
	{"id": "cryo_cold_s", "pos": Vector3(24.0, 1.20, 47.4), "rot_y": PI},
	{"id": "cryo_east_pack", "pos": Vector3(47.4, 1.20, 38.0), "rot_y": -PI * 0.5},
]

const CARGO_RECEIVERS: Array[Dictionary] = [
	{"id": "receiver_pack", "pos": Vector3(36.2, 0.0, 6.2), "rot_y": -PI * 0.5},
]

# 44 verified safe anchors (12 SHELF, 12 WALL, 8 FLOOR, 6 LOCKER_SLOT, 6 LIGHT_BREAKER)
const ANCHORS_SHELF: Array[Dictionary] = [
	{"id": "shelf_a1_n", "pos": Vector3(18.0, 0.85, 6.9), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "shelf_a2_n", "pos": Vector3(18.0, 0.85, 12.9), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "shelf_a3_n", "pos": Vector3(18.0, 0.85, 18.9), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "shelf_a4_n", "pos": Vector3(18.0, 0.85, 24.9), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "shelf_a5_n", "pos": Vector3(18.0, 0.85, 30.9), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "shelf_b1_n", "pos": Vector3(28.0, 0.85, 6.9), "rot_y": 0.0, "sector": "sector_b"},
	{"id": "shelf_b2_n", "pos": Vector3(28.0, 0.85, 12.9), "rot_y": 0.0, "sector": "sector_b"},
	{"id": "shelf_b3_n", "pos": Vector3(28.0, 0.85, 18.9), "rot_y": 0.0, "sector": "sector_b"},
	{"id": "shelf_b4_n", "pos": Vector3(28.0, 0.85, 24.9), "rot_y": 0.0, "sector": "sector_b"},
	{"id": "shelf_b5_n", "pos": Vector3(28.0, 0.85, 30.9), "rot_y": 0.0, "sector": "sector_b"},
	{"id": "shelf_pack_w", "pos": Vector3(37.2, 0.85, 10.5), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "shelf_cold_n", "pos": Vector3(29.0, 0.85, 36.2), "rot_y": 0.0, "sector": "cold_storage"},
]

const ANCHORS_WALL: Array[Dictionary] = [
	{"id": "wall_w_brk", "pos": Vector3(0.45, 1.50, 41.0), "rot_y": PI * 0.5, "sector": "breaker_room"},
	{"id": "wall_w_mid", "pos": Vector3(0.45, 1.50, 22.0), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "wall_w_n", "pos": Vector3(0.45, 1.50, 14.5), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "wall_n_a", "pos": Vector3(20.0, 1.35, 0.45), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "wall_n_b", "pos": Vector3(31.0, 1.35, 0.45), "rot_y": 0.0, "sector": "sector_b"},
	{"id": "wall_e_pack", "pos": Vector3(47.40, 1.35, 25.0), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "wall_e_cold1", "pos": Vector3(47.40, 1.25, 32.0), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "wall_e_cold2", "pos": Vector3(47.40, 1.20, 38.0), "rot_y": -PI * 0.5, "sector": "cold_storage"},
	{"id": "wall_s_cold1", "pos": Vector3(20.0, 1.25, 47.40), "rot_y": PI, "sector": "cold_storage"},
	{"id": "wall_s_cold2", "pos": Vector3(24.0, 1.20, 47.40), "rot_y": PI, "sector": "cold_storage"},
	{"id": "wall_s_cold3", "pos": Vector3(34.0, 1.20, 47.40), "rot_y": PI, "sector": "cold_storage"},
	{"id": "wall_brk_e", "pos": Vector3(13.65, 1.35, 42.5), "rot_y": -PI * 0.5, "sector": "breaker_room"},
]

const ANCHORS_FLOOR: Array[Dictionary] = [
	{"id": "floor_sec_n", "pos": Vector3(16.5, 0.0, 2.2), "rot_y": 0.0, "sector": "sector_a"},
	{"id": "floor_pack_s", "pos": Vector3(38.5, 0.0, 17.5), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "floor_pack_se", "pos": Vector3(43.0, 0.0, 22.0), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "floor_cold_s", "pos": Vector3(30.5, 0.0, 44.5), "rot_y": PI, "sector": "cold_storage"},
	{"id": "floor_brk_s", "pos": Vector3(6.5, 0.0, 44.8), "rot_y": PI, "sector": "breaker_room"},
	{"id": "floor_aisle_n", "pos": Vector3(23.25, 0.0, 3.0), "rot_y": 0.0, "sector": "aisle_00"},
	{"id": "floor_west_mid", "pos": Vector3(6.5, 0.0, 21.0), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "floor_cold_w", "pos": Vector3(19.5, 0.0, 41.5), "rot_y": 0.0, "sector": "cold_storage"},
]

const ANCHORS_LOCKER_SLOT: Array[Dictionary] = [
	{"id": "lock_slot_1", "pos": Vector3(1.05, 0.0, 27.5), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "lock_slot_2", "pos": Vector3(11.8, 0.0, 20.5), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "lock_slot_3", "pos": Vector3(33.8, 0.0, 9.5), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "lock_slot_4", "pos": Vector3(46.8, 0.0, 28.5), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "lock_slot_5", "pos": Vector3(6.2, 0.0, 35.0), "rot_y": 0.0, "sector": "breaker_room"},
	{"id": "lock_slot_6", "pos": Vector3(25.4, 0.0, 39.0), "rot_y": PI * 0.5, "sector": "cold_storage"},
]

const ANCHORS_LIGHT_BREAKER: Array[Dictionary] = [
	{"id": "lb_sec_east", "pos": Vector3(10.35, 1.45, 6.4), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "lb_west_mid", "pos": Vector3(0.45, 1.45, 18.0), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "lb_west_south", "pos": Vector3(0.45, 1.45, 30.0), "rot_y": PI * 0.5, "sector": "sector_a"},
	{"id": "lb_pack_east", "pos": Vector3(47.40, 1.45, 19.0), "rot_y": -PI * 0.5, "sector": "packing_bay"},
	{"id": "lb_brk_north", "pos": Vector3(11.8, 1.45, 34.35), "rot_y": 0.0, "sector": "breaker_room"},
	{"id": "lb_cold_north", "pos": Vector3(34.5, 1.45, 34.35), "rot_y": 0.0, "sector": "cold_storage"},
]

const HAZARD_POOL: Array[Vector2] = [
	Vector2(14.5, 9.0), Vector2(23.25, 8.5), Vector2(32.5, 13.5), Vector2(14.5, 22.5),
	Vector2(23.25, 25.5), Vector2(32.5, 23.0), Vector2(20.0, 38.0), Vector2(38.0, 35.5),
	Vector2(12.8, 18.0), Vector2(36.8, 22.0), Vector2(23.25, 33.5), Vector2(27.5, 34.5),
]


static func get_anchor_count() -> int:
	return (
		ANCHORS_SHELF.size()
		+ ANCHORS_WALL.size()
		+ ANCHORS_FLOOR.size()
		+ ANCHORS_LOCKER_SLOT.size()
		+ ANCHORS_LIGHT_BREAKER.size()
	)


static func get_all_task_types() -> Array[String]:
	return ALL_TASK_TYPES.duplicate()


static func _is_blocked_by_obstacles(pos: Vector3, obstacle_ids: Array) -> bool:
	for oid_v: Variant in obstacle_ids:
		var spec: Dictionary = ShiftDecayData.get_obstacle_spec(str(oid_v))
		if spec.is_empty():
			continue
		var opos: Vector3 = spec["pos"] as Vector3
		var osz: Vector3 = spec["size"] as Vector3
		var hx: float = osz.x * 0.5 + OBSTACLE_MARGIN
		var hz: float = osz.z * 0.5 + OBSTACLE_MARGIN
		if absf(pos.x - opos.x) <= hx and absf(pos.z - opos.z) <= hz:
			return true
	return false


static func _filter_anchors(anchors: Array[Dictionary], obstacle_ids: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in anchors:
		var pos: Vector3 = a["pos"] as Vector3
		if not _is_blocked_by_obstacles(pos, obstacle_ids):
			out.append(a.duplicate())
	return out


static func _shuffle_with_rng(arr: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)


static func _is_far_enough(pos: Vector3, used_positions: Array[Vector3], min_dist: float) -> bool:
	for up: Vector3 in used_positions:
		if _dist_xz(pos, up) < min_dist:
			return false
	return true


static func generate_shift_layout(shift_level: int, rng_seed: int, active_mutators: Array = []) -> Dictionary:
	var s: int = maxi(1, shift_level)
	var effective_seed: int = rng_seed if rng_seed != 0 else (s * 7919 + 1337)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = effective_seed

	var decay_cfg: Dictionary = ShiftDecayData.get_decay_config(s)
	var obstacle_ids: Array = decay_cfg.get("obstacle_ids", []) as Array

	var breakers: Array[Dictionary] = []
	for lb: Dictionary in ANCHORS_LIGHT_BREAKER:
		breakers.append(lb.duplicate())

	# Shift 01: fixed 6 classic onboarding tasks (OpticalRelay replaces legacy vent pressure quest)
	if s <= 1:
		var s1_tasks: Array[Dictionary] = [
			{"id": "box_a14", "contract_id": "contract_01", "type": "box", "code": "[A-14]", "stripe": "target_stripe_a", "label": "[A-14]", "pos": Vector3(18.0, 0.85, 6.9), "rot_y": 0.0, "sector": "sector_a", "anchor_id": "shelf_a1_n"},
			{"id": "box_b07", "contract_id": "contract_02", "type": "box", "code": "[B-07]", "stripe": "target_stripe_b", "label": "[B-07]", "pos": Vector3(28.0, 0.85, 24.9), "rot_y": 0.0, "sector": "sector_b", "anchor_id": "shelf_b4_n"},
			{"id": "fuse_1", "contract_id": "contract_06", "type": "fuse", "label": "FUSE-1", "pos": Vector3(0.45, 1.50, 41.0), "rot_y": 0.0, "sector": "breaker_room", "anchor_id": "wall_w_brk"},
			{"id": "fuse_2", "contract_id": "contract_07", "type": "fuse", "label": "FUSE-2", "pos": Vector3(0.45, 1.50, 22.0), "rot_y": 0.0, "sector": "sector_a", "anchor_id": "wall_w_mid"},
			{"id": "relay_1", "contract_id": "contract_11", "type": "optical_relay", "label": "OPT-01", "pos": Vector3(20.0, 1.35, 0.45), "rot_y": 0.0, "sector": "sector_a", "anchor_id": "wall_n_a"},
			{"id": "relay_2", "contract_id": "contract_12", "type": "optical_relay", "label": "OPT-02", "pos": Vector3(34.0, 1.25, 47.4), "rot_y": PI, "sector": "cold_storage", "anchor_id": "wall_s_cold3"},
		]
		var s1_decoys: Array[Vector3] = [
			Vector3(14.0, 0.35, 15.0),
			Vector3(23.2, 0.35, 21.0),
			Vector3(32.5, 0.35, 9.0),
			Vector3(19.0, 0.35, 32.5),
		]
		return {
			"seed": effective_seed,
			"shift_level": s,
			"tasks": s1_tasks,
			"keycards": [] as Array[Dictionary],
			"scattered_beacons": [] as Array[Dictionary],
			"cargo_receivers": CARGO_RECEIVERS.duplicate(true),
			"cryo_stations": CRYO_STATIONS.duplicate(true),
			"roving_lockers": [] as Array[Dictionary],
			"decoy_positions": s1_decoys,
			"light_breakers": breakers,
			"hazard_positions": [] as Array[Vector2],
		}

	# Shift 02+: Deterministic randomized 6-task contract from all 11 types
	var picked_types: Array[String] = []
	var type_counts: Dictionary = {}

	# Guarantee 1 carryable, 1 new stealth, 1 loud risky
	var carry_pool: Array = CARRYABLE_TYPES.duplicate()
	_shuffle_with_rng(carry_pool, rng)
	var first_carry: String = str(carry_pool[0])
	picked_types.append(first_carry)
	type_counts[first_carry] = 1

	var has_new: bool = first_carry in NEW_STEALTH_TYPES
	if not has_new:
		var new_pool: Array = NEW_STEALTH_TYPES.duplicate()
		_shuffle_with_rng(new_pool, rng)
		var first_new: String = str(new_pool[0])
		picked_types.append(first_new)
		type_counts[first_new] = int(type_counts.get(first_new, 0)) + 1

	var loud_pool: Array = LOUD_RISKY_TYPES.duplicate()
	_shuffle_with_rng(loud_pool, rng)
	var first_loud: String = str(loud_pool[0])
	picked_types.append(first_loud)
	type_counts[first_loud] = int(type_counts.get(first_loud, 0)) + 1

	# Fill remaining up to 6 tasks, max 2 of any type
	var rem_pool: Array = ALL_TASK_TYPES.duplicate()
	_shuffle_with_rng(rem_pool, rng)
	var guard: int = 0
	while picked_types.size() < 6 and guard < 80:
		guard += 1
		var cand: String = str(rem_pool[rng.randi_range(0, rem_pool.size() - 1)])
		var cnt: int = int(type_counts.get(cand, 0))
		var max_avail: int = (TASK_POOL[cand]["ids"] as Array).size()
		if cnt < mini(2, max_avail):
			picked_types.append(cand)
			type_counts[cand] = cnt + 1

	_shuffle_with_rng(picked_types, rng)

	var shelf_pool: Array = _filter_anchors(ANCHORS_SHELF, obstacle_ids)
	var wall_pool: Array = _filter_anchors(ANCHORS_WALL, obstacle_ids)
	var floor_pool: Array = _filter_anchors(ANCHORS_FLOOR, obstacle_ids)
	var locker_pool: Array = _filter_anchors(ANCHORS_LOCKER_SLOT, obstacle_ids)
	_shuffle_with_rng(shelf_pool, rng)
	_shuffle_with_rng(wall_pool, rng)
	_shuffle_with_rng(floor_pool, rng)
	_shuffle_with_rng(locker_pool, rng)

	var used_positions: Array[Vector3] = []
	var used_type_idx: Dictionary = {}
	var tasks_out: Array[Dictionary] = []
	var keycards_out: Array[Dictionary] = []

	for ttype: String in picked_types:
		var spec: Dictionary = TASK_POOL[ttype] as Dictionary
		var kind: String = str(spec["kind"])
		var ids: Array = spec["ids"] as Array
		var idx: int = int(used_type_idx.get(ttype, 0))
		used_type_idx[ttype] = idx + 1
		var tid: String = str(ids[idx % ids.size()])

		var target_pool: Array = shelf_pool if kind == "SHELF" else (wall_pool if kind == "WALL" else floor_pool)
		var chosen_anchor: Dictionary = {}
		var chosen_i: int = -1
		for ai: int in range(target_pool.size()):
			var a: Dictionary = target_pool[ai] as Dictionary
			if _is_far_enough(a["pos"] as Vector3, used_positions, MIN_TASK_SEPARATION):
				chosen_anchor = a
				chosen_i = ai
				break
		# Fallback to any remaining anchor in target_pool if separation too tight
		if chosen_i < 0 and not target_pool.is_empty():
			chosen_i = 0
			chosen_anchor = target_pool[0] as Dictionary
		if chosen_i < 0:
			continue
		target_pool.remove_at(chosen_i)

		var pos: Vector3 = chosen_anchor["pos"] as Vector3
		var ry: float = float(chosen_anchor["rot_y"])
		# FuseBox expects wall mesh facing +X on west wall (rot_y=0.0 in classic prefab)
		if ttype == "fuse" and absf(pos.x - 0.45) < 0.2:
			ry = 0.0
		used_positions.append(pos)

		var c_spec: Dictionary = ShiftTaskCatalog.pick_contract_for_task(tid, ttype, rng)
		var t_entry: Dictionary = {
			"id": tid,
			"contract_id": str(c_spec.get("id", "")),
			"type": ttype,
			"pos": pos,
			"rot_y": ry,
			"sector": str(chosen_anchor["sector"]),
			"anchor_id": str(chosen_anchor["id"]),
		}
		if spec.has("codes"):
			t_entry["code"] = str((spec["codes"] as Array)[idx % (spec["codes"] as Array).size()])
		if spec.has("stripes"):
			t_entry["stripe"] = str((spec["stripes"] as Array)[idx % (spec["stripes"] as Array).size()])
		if spec.has("labels"):
			t_entry["label"] = str((spec["labels"] as Array)[idx % (spec["labels"] as Array).size()])
		else:
			t_entry["label"] = str(t_entry.get("code", tid.to_upper()))
		tasks_out.append(t_entry)

	# Pair every mag_safe with a KeycardPickup in a DIFFERENT sector >= 4.5 m away
	for te: Dictionary in tasks_out:
		if str(te["type"]) != "mag_safe":
			continue
		var safe_sector: String = str(te["sector"])
		var card_anchor: Dictionary = {}
		var card_i: int = -1
		for si: int in range(shelf_pool.size()):
			var sa: Dictionary = shelf_pool[si] as Dictionary
			if str(sa["sector"]) != safe_sector and _is_far_enough(sa["pos"] as Vector3, used_positions, MIN_TASK_SEPARATION):
				card_anchor = sa
				card_i = si
				break
		if card_i < 0:
			for si: int in range(shelf_pool.size()):
				var sa2: Dictionary = shelf_pool[si] as Dictionary
				if str(sa2["sector"]) != safe_sector:
					card_anchor = sa2
					card_i = si
					break
		if card_i >= 0:
			shelf_pool.remove_at(card_i)
			var cpos: Vector3 = card_anchor["pos"] as Vector3
			used_positions.append(cpos)
			te["keycard_pos"] = cpos
			te["keycard_sector"] = str(card_anchor["sector"])
			keycards_out.append({
				"card_id": str(te["id"]),
				"pos": cpos,
				"rot_y": float(card_anchor["rot_y"]),
				"sector": str(card_anchor["sector"]),
				"anchor_id": str(card_anchor["id"]),
			})

	# 3 roving lockers from 6 LOCKER_SLOT anchors
	var roving_lockers: Array[Dictionary] = []
	for li: int in range(mini(3, locker_pool.size())):
		roving_lockers.append((locker_pool[li] as Dictionary).duplicate())

	# 4 decoy crates on unused SHELF anchors (or classic fallbacks)
	var decoys: Array[Vector3] = []
	for di: int in range(mini(4, shelf_pool.size())):
		var dp: Vector3 = (shelf_pool[di] as Dictionary)["pos"] as Vector3
		decoys.append(Vector3(dp.x, 0.35, dp.z))

	# Randomized noisy floor hazards
	var glass_mut: bool = "mut_glass_floor" in active_mutators
	var hazard_count: int = 0
	if glass_mut or s >= 9:
		hazard_count = 8
	elif s >= 7:
		hazard_count = 6
	elif s >= 5:
		hazard_count = 4
	elif s >= 3:
		hazard_count = 2
	var haz_pool: Array = HAZARD_POOL.duplicate()
	_shuffle_with_rng(haz_pool, rng)
	var hazards_out: Array[Vector2] = []
	for hi: int in range(mini(hazard_count, haz_pool.size())):
		hazards_out.append(haz_pool[hi] as Vector2)

	# Scatter BeaconModules strictly OUTSIDE SECURITY POST (x >= 11.0 || z >= 11.0)
	var scattered_beacons: Array[Dictionary] = []
	for te: Dictionary in tasks_out:
		if str(te["type"]) != "beacon":
			continue
		var bp_idx: int = -1
		for bi: int in range(shelf_pool.size()):
			var ba: Dictionary = shelf_pool[bi] as Dictionary
			var bpos: Vector3 = ba["pos"] as Vector3
			if (bpos.x >= 11.0 or bpos.z >= 11.0) and _is_far_enough(bpos, used_positions, 3.0):
				bp_idx = bi
				break
		var chosen_bpos: Vector3 = Vector3(23.25, 0.85, 18.0)
		if bp_idx >= 0:
			var b_anc: Dictionary = shelf_pool[bp_idx] as Dictionary
			shelf_pool.remove_at(bp_idx)
			chosen_bpos = b_anc["pos"] as Vector3
		used_positions.append(chosen_bpos)
		var ser: String = BEACON_SERIES_POOL[rng.randi_range(0, BEACON_SERIES_POOL.size() - 1)]
		scattered_beacons.append({
			"label": str(te.get("label", "BCN")),
			"series": ser,
			"pos": chosen_bpos,
		})

	return {
		"seed": effective_seed,
		"shift_level": s,
		"tasks": tasks_out,
		"keycards": keycards_out,
		"scattered_beacons": scattered_beacons,
		"cargo_receivers": CARGO_RECEIVERS.duplicate(true),
		"cryo_stations": CRYO_STATIONS.duplicate(true),
		"roving_lockers": roving_lockers,
		"decoy_positions": decoys,
		"light_breakers": breakers,
		"hazard_positions": hazards_out,
	}
