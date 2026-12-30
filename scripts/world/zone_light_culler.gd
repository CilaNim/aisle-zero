class_name ZoneLightCuller
extends Node

const UPDATE_INTERVAL_SEC: float = 0.15
const MOBILE_UPDATE_INTERVAL_SEC: float = 0.20
const MOBILE_LOW_CULL_DIST: float = 18.5
const MOBILE_LOW_MAX_LIGHTS: int = 3
const MOBILE_MED_CULL_DIST: float = 18.5
const MOBILE_MED_MAX_LIGHTS: int = 3
const MOBILE_FADE_START: float = 13.0
const DESKTOP_FADE_START: float = 24.0
const DESKTOP_CULL_DIST: float = 32.0
const MONSTER_AURA_RADIUS: float = 7.5
const MONSTER_AURA_RADIUS_SQ: float = MONSTER_AURA_RADIUS * MONSTER_AURA_RADIUS

var _lights: Array[Light3D] = []
var _positions: PackedVector3Array = PackedVector3Array()
var _base_energies: PackedFloat32Array = PackedFloat32Array()
var _breaker_off_timers: PackedFloat32Array = PackedFloat32Array()
var _aura_dim_mult: PackedFloat32Array = PackedFloat32Array()
var _dist_buf: PackedFloat32Array = PackedFloat32Array()
var _idx_buf: PackedInt32Array = PackedInt32Array()
var _excluded_names: Array[String] = ["SpotLight3D", "SpillLight3D", "FloorBounceLight", "SpectatorNightVision", "EyeLight", "EyeSpotLight", "ScannerSpot", "RemoteFlashlight"]
var _timer: float = 0.0
var _last_visible_count: int = 0
var _monster_aura_pos: Vector3 = Vector3(9999.0, 0.0, 9999.0)
var _monster_aura_active: bool = false
var _aura_flicker_phase: float = 0.0


func _ready() -> void:
	add_to_group("zone_light_culler")


func register_scene_lights(root_node: Node) -> int:
	_lights.clear()
	_positions.clear()
	_base_energies.clear()
	_breaker_off_timers.clear()
	_aura_dim_mult.clear()
	if root_node == null:
		return 0
	var wb: Node = root_node.get_node_or_null("WarehouseBuilder")
	var lc: Node = root_node.get_node_or_null("LightingController")
	if lc != null:
		_collect_lights(lc)
	if wb != null:
		_collect_lights(wb)
	var n: int = _lights.size()
	_dist_buf.resize(n)
	_idx_buf.resize(n)
	_breaker_off_timers.resize(n)
	_aura_dim_mult.resize(n)
	for i: int in range(n):
		_breaker_off_timers[i] = 0.0
		_aura_dim_mult[i] = 1.0
	_last_visible_count = n
	return n


func _collect_lights(node: Node) -> void:
	if node is Light3D:
		var lt: Light3D = node as Light3D
		if not (lt.name in _excluded_names):
			_lights.append(lt)
			_positions.append(lt.global_position)
			_base_energies.append(lt.light_energy)
	for ch: Node in node.get_children():
		_collect_lights(ch)


func get_registered_count() -> int:
	return _lights.size()


func get_visible_count() -> int:
	return _last_visible_count


func suppress_lights_near(world_pos: Vector3, duration_sec: float = 35.0, max_count: int = 2) -> int:
	var n: int = _lights.size()
	if n == 0 or max_count <= 0:
		return 0
	var max_r2: float = 11.5 * 11.5
	var cand_cnt: int = 0
	for i: int in range(n):
		var lt: Light3D = _lights[i]
		if not is_instance_valid(lt):
			continue
		var d2: float = world_pos.distance_squared_to(_positions[i])
		if d2 <= max_r2:
			_dist_buf[cand_cnt] = d2
			_idx_buf[cand_cnt] = i
			cand_cnt += 1
	var pick_cnt: int = mini(cand_cnt, max_count)
	for k: int in range(pick_cnt):
		var best: int = k
		for m: int in range(k + 1, cand_cnt):
			if _dist_buf[m] < _dist_buf[best]:
				best = m
		if best != k:
			var tmp_d: float = _dist_buf[k]
			_dist_buf[k] = _dist_buf[best]
			_dist_buf[best] = tmp_d
			var tmp_i: int = _idx_buf[k]
			_idx_buf[k] = _idx_buf[best]
			_idx_buf[best] = tmp_i
		var li: int = _idx_buf[k]
		_breaker_off_timers[li] = maxf(_breaker_off_timers[li], duration_sec)
		var lt_off: Light3D = _lights[li]
		if is_instance_valid(lt_off):
			lt_off.visible = false
			lt_off.light_energy = 0.0
	return pick_cnt


func is_light_suppressed_near(world_pos: Vector3, radius: float = 10.0) -> bool:
	var r2: float = radius * radius
	for i: int in range(_lights.size()):
		if _breaker_off_timers[i] > 0.0 and world_pos.distance_squared_to(_positions[i]) <= r2:
			return true
	return false


func set_monster_aura(world_pos: Vector3, active: bool) -> void:
	_monster_aura_pos = world_pos
	_monster_aura_active = active


func get_light_exposure_at(world_pos: Vector3) -> float:
	var total: float = 0.0
	var n: int = _lights.size()
	for i: int in range(n):
		if _breaker_off_timers[i] > 0.0:
			continue
		var lt: Light3D = _lights[i]
		if not is_instance_valid(lt) or not lt.visible or lt.light_energy <= 0.01:
			continue
		var rng_m: float = 12.0
		if lt is OmniLight3D:
			rng_m = (lt as OmniLight3D).omni_range
		elif lt is SpotLight3D:
			rng_m = (lt as SpotLight3D).spot_range
		var dx: float = world_pos.x - _positions[i].x
		var dz: float = world_pos.z - _positions[i].z
		var flat_d2: float = dx * dx + dz * dz
		var rng_eff: float = maxf(2.0, rng_m * 0.85)
		if flat_d2 >= rng_eff * rng_eff:
			continue
		var dist: float = sqrt(flat_d2)
		var att: float = 1.0 - (dist / rng_eff)
		total += (att * att) * clampf(lt.light_energy / 3.0, 0.2, 1.5)
	return clampf(total, 0.0, 1.0)


func update_culling_for_pos(cam_pos: Vector3, mobile_mode: bool) -> int:
	var n: int = _lights.size()
	if n == 0:
		_last_visible_count = 0
		return 0

	var l_qual: int = int(GameManager.settings.get("gfx_lighting_quality", 1)) if GameManager != null else 1
	var cap_active: bool = true
	var max_lights: int = (1 if l_qual == 0 else 2) if mobile_mode else (2 if l_qual == 0 else (4 if l_qual == 1 else 6))
	var cull_d: float = 16.0 if l_qual == 0 else (MOBILE_MED_CULL_DIST if mobile_mode else (26.0 if l_qual == 1 else 30.0))
	var fade_s: float = 11.0 if l_qual == 0 else (MOBILE_FADE_START if mobile_mode else 20.0)
	var fade_s2: float = fade_s * fade_s
	var cull_d2: float = cull_d * cull_d
	var span: float = maxf(0.1, cull_d - fade_s)

	if cap_active:
		# Zero-allocation partial selection of the closest max_lights within cull_d
		var cand_count: int = 0
		for i: int in range(n):
			var lt: Light3D = _lights[i]
			if not is_instance_valid(lt):
				continue
			if _breaker_off_timers[i] > 0.0:
				if lt.visible:
					lt.visible = false
				continue
			var d2: float = cam_pos.distance_squared_to(_positions[i])
			if d2 <= cull_d2:
				_dist_buf[cand_count] = d2
				_idx_buf[cand_count] = i
				cand_count += 1
			elif lt.visible:
				lt.visible = false
		for j: int in range(cand_count):
			var l_hide: Light3D = _lights[_idx_buf[j]]
			if l_hide.visible:
				l_hide.visible = false
		var keep: int = mini(cand_count, max_lights)
		for k: int in range(keep):
			var best: int = k
			for m: int in range(k + 1, cand_count):
				if _dist_buf[m] < _dist_buf[best]:
					best = m
			if best != k:
				var tmp_d: float = _dist_buf[k]
				_dist_buf[k] = _dist_buf[best]
				_dist_buf[best] = tmp_d
				var tmp_i: int = _idx_buf[k]
				_idx_buf[k] = _idx_buf[best]
				_idx_buf[best] = tmp_i
			var li: int = _idx_buf[k]
			var lt_on: Light3D = _lights[li]
			if not lt_on.visible:
				lt_on.visible = true
			if mobile_mode and lt_on is OmniLight3D:
				var om: OmniLight3D = lt_on as OmniLight3D
				if om.omni_range > 9.5:
					om.omni_range = 9.5
				om.distance_fade_enabled = true
			var d2_on: float = _dist_buf[k]
			var dist_mult: float = 1.0
			if d2_on > fade_s2:
				var dist: float = sqrt(d2_on)
				dist_mult = clampf(1.0 - (dist - fade_s) / span, 0.0, 1.0)
			if not (lt_on.name.begins_with("Fluorescent") or lt_on.name.begins_with("Breaker")):
				lt_on.light_energy = _base_energies[li] * dist_mult * _aura_dim_mult[li]
			elif _aura_dim_mult[li] < 0.99:
				lt_on.light_energy = _base_energies[li] * _aura_dim_mult[li]
		_last_visible_count = keep
		return keep

	var vis_cnt: int = 0
	for i: int in range(n):
		var lt: Light3D = _lights[i]
		if not is_instance_valid(lt):
			continue
		if _breaker_off_timers[i] > 0.0:
			if lt.visible:
				lt.visible = false
			continue
		var d2: float = cam_pos.distance_squared_to(_positions[i])
		if d2 > cull_d2:
			if lt.visible:
				lt.visible = false
		else:
			if not lt.visible:
				lt.visible = true
			var dist_mult: float = 1.0
			if d2 > fade_s2:
				var dist: float = sqrt(d2)
				dist_mult = clampf(1.0 - (dist - fade_s) / span, 0.0, 1.0)
			if not (lt.name.begins_with("Fluorescent") or lt.name.begins_with("Breaker")):
				lt.light_energy = _base_energies[i] * dist_mult * _aura_dim_mult[i]
			elif _aura_dim_mult[i] < 0.99:
				lt.light_energy = _base_energies[i] * _aura_dim_mult[i]
			vis_cnt += 1
	_last_visible_count = vis_cnt
	return vis_cnt


func _process(delta: float) -> void:
	var n: int = _lights.size()
	if n == 0:
		return
	for i: int in range(n):
		if _breaker_off_timers[i] > 0.0:
			_breaker_off_timers[i] = maxf(0.0, _breaker_off_timers[i] - delta)
			if _breaker_off_timers[i] <= 0.0:
				var lt_rst: Light3D = _lights[i]
				if is_instance_valid(lt_rst):
					lt_rst.light_energy = _base_energies[i]
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = MOBILE_UPDATE_INTERVAL_SEC if GameManager.is_mobile_ui() else UPDATE_INTERVAL_SEC
	_aura_flicker_phase += UPDATE_INTERVAL_SEC * 14.0
	for i: int in range(n):
		if _monster_aura_active:
			var dx: float = _positions[i].x - _monster_aura_pos.x
			var dz: float = _positions[i].z - _monster_aura_pos.z
			if (dx * dx + dz * dz) <= MONSTER_AURA_RADIUS_SQ:
				var flk: float = 0.22 + 0.14 * absf(sin(_aura_flicker_phase + float(i) * 2.13))
				_aura_dim_mult[i] = flk
			else:
				_aura_dim_mult[i] = 1.0
		else:
			_aura_dim_mult[i] = 1.0
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return
	update_culling_for_pos(cam.global_position, GameManager.is_mobile_ui())
