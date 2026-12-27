class_name EntityMemory
extends RefCounted

const ZONES: Array[String] = [
	"security_post",
	"sector_a",
	"sector_b",
	"packing_bay",
	"breaker_room",
	"cold_storage",
]

const CRATE_ABUSE_WINDOW_SEC: float = 45.0

var zone_heat: Dictionary = {}
var zone_heat_mult: float = 1.0
var aggression: float = 0.0
var locker_suspicion: Dictionary = {}
var _crate_throw_times: Array[float] = []


func _init() -> void:
	reset()


func reset() -> void:
	zone_heat.clear()
	for z: String in ZONES:
		zone_heat[z] = 0.0
	zone_heat_mult = 1.0
	aggression = 0.0
	locker_suspicion.clear()
	_crate_throw_times.clear()


func set_initial_aggression(val: float) -> void:
	aggression = clampf(val, 0.0, 100.0)


static func get_zone_for_pos(pos: Vector3) -> String:
	if pos.x < 10.5 and pos.z < 10.5:
		return "security_post"
	if pos.z > 32.0:
		return "cold_storage"
	if pos.x > 36.0 and pos.z < 18.0:
		return "breaker_room"
	if pos.x > 30.0 and pos.z >= 18.0:
		return "packing_bay"
	if pos.z < 20.0:
		return "sector_a"
	return "sector_b"


func add_heat(zone: String, amount: float) -> void:
	if not zone_heat.has(zone):
		zone_heat[zone] = 0.0
	zone_heat[zone] = clampf(float(zone_heat[zone]) + amount * zone_heat_mult, 0.0, 100.0)


func add_heat_at_pos(pos: Vector3, amount: float) -> void:
	add_heat(get_zone_for_pos(pos), amount)


func get_zone_heat(zone: String) -> float:
	return float(zone_heat.get(zone, 0.0))


func get_hottest_zone() -> String:
	var best_z: String = "sector_a"
	var best_v: float = -1.0
	for z: String in ZONES:
		var v: float = float(zone_heat.get(z, 0.0))
		if v > best_v:
			best_v = v
			best_z = z
	return best_z


func add_aggression(amount: float, gain_mult: float = 1.0) -> void:
	aggression = clampf(aggression + amount * gain_mult, 0.0, 100.0)


func mark_locker_suspicious(locker_id: int, amount: float) -> void:
	var cur: float = float(locker_suspicion.get(locker_id, 0.0))
	locker_suspicion[locker_id] = clampf(cur + amount, 0.0, 100.0)


func get_locker_suspicion(locker_id: int) -> float:
	return float(locker_suspicion.get(locker_id, 0.0))


func _prune_throws(now_sec: float) -> void:
	var kept: Array[float] = []
	for t: float in _crate_throw_times:
		if now_sec - t <= CRATE_ABUSE_WINDOW_SEC:
			kept.append(t)
	_crate_throw_times = kept


func get_crate_throw_count(now_sec: float) -> int:
	_prune_throws(now_sec)
	return _crate_throw_times.size()


func register_crate_throw(now_sec: float) -> Dictionary:
	_prune_throws(now_sec)
	_crate_throw_times.append(now_sec)
	var count: int = _crate_throw_times.size()
	var inspect_dur: float = 4.0
	var flank: bool = false
	if count == 2:
		inspect_dur = 2.0
	elif count >= 3:
		inspect_dur = 1.0
		flank = true
	return {
		"count": count,
		"inspect_duration": inspect_dur,
		"flank": flank,
	}


func decay(delta: float) -> void:
	for z: String in ZONES:
		zone_heat[z] = maxf(0.0, float(zone_heat.get(z, 0.0)) - 1.8 * delta)
	var to_erase: Array[int] = []
	for k: Variant in locker_suspicion.keys():
		var lid: int = int(k)
		var v: float = maxf(0.0, float(locker_suspicion[lid]) - 1.2 * delta)
		if v <= 0.01:
			to_erase.append(lid)
		else:
			locker_suspicion[lid] = v
	for lid: int in to_erase:
		locker_suspicion.erase(lid)
