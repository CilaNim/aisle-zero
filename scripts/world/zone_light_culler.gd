class_name ZoneLightCuller
extends Node

const UPDATE_INTERVAL_SEC: float = 0.20
const MOBILE_LOW_CULL_DIST: float = 18.5
const MOBILE_LOW_MAX_LIGHTS: int = 3
const MOBILE_MED_CULL_DIST: float = 18.5
const MOBILE_MED_MAX_LIGHTS: int = 3
const MOBILE_FADE_START: float = 13.0
const DESKTOP_FADE_START: float = 24.0
const DESKTOP_CULL_DIST: float = 32.0

var _lights: Array[Light3D] = []
var _positions: PackedVector3Array = PackedVector3Array()
var _base_energies: PackedFloat32Array = PackedFloat32Array()
var _dist_buf: PackedFloat32Array = PackedFloat32Array()
var _idx_buf: PackedInt32Array = PackedInt32Array()
var _excluded_names: Array[String] = ["SpotLight3D", "SpillLight3D", "FloorBounceLight", "SpectatorNightVision", "EyeLight", "EyeSpotLight", "ScannerSpot", "RemoteFlashlight"]
var _timer: float = 0.0
var _last_visible_count: int = 0


func register_scene_lights(root_node: Node) -> int:
	_lights.clear()
	_positions.clear()
	_base_energies.clear()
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


func update_culling_for_pos(cam_pos: Vector3, mobile_mode: bool) -> int:
	var n: int = _lights.size()
	if n == 0:
		_last_visible_count = 0
		return 0

	var quality: int = int(GameManager.settings.get("graphics_quality", 1)) if GameManager != null else 1
	var cap_active: bool = mobile_mode and quality <= 1
	var max_lights: int = MOBILE_LOW_MAX_LIGHTS if quality == 0 else MOBILE_MED_MAX_LIGHTS
	var cull_d: float = (MOBILE_LOW_CULL_DIST if quality == 0 else MOBILE_MED_CULL_DIST) if cap_active else DESKTOP_CULL_DIST
	var fade_s: float = MOBILE_FADE_START if mobile_mode else DESKTOP_FADE_START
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
			var d2: float = cam_pos.distance_squared_to(_positions[i])
			if d2 <= cull_d2:
				_dist_buf[cand_count] = d2
				_idx_buf[cand_count] = i
				cand_count += 1
			elif lt.visible:
				lt.visible = false
		# First hide all candidates, then enable closest max_lights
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
			var d2_on: float = _dist_buf[k]
			if d2_on > fade_s2 and lt_on.light_energy > 0.0:
				var dist: float = sqrt(d2_on)
				var t: float = clampf(1.0 - (dist - fade_s) / span, 0.0, 1.0)
				if not (lt_on.name.begins_with("Fluorescent") or lt_on.name.begins_with("Breaker")):
					lt_on.light_energy = _base_energies[li] * t
		_last_visible_count = keep
		return keep

	var vis_cnt: int = 0
	for i: int in range(n):
		var lt: Light3D = _lights[i]
		if not is_instance_valid(lt):
			continue
		var d2: float = cam_pos.distance_squared_to(_positions[i])
		if d2 > cull_d2:
			if lt.visible:
				lt.visible = false
		else:
			if not lt.visible:
				lt.visible = true
			if d2 > fade_s2 and lt.light_energy > 0.0:
				var dist: float = sqrt(d2)
				var t: float = clampf(1.0 - (dist - fade_s) / span, 0.0, 1.0)
				if not (lt.name.begins_with("Fluorescent") or lt.name.begins_with("Breaker")):
					lt.light_energy = _base_energies[i] * t
			vis_cnt += 1
	_last_visible_count = vis_cnt
	return vis_cnt


func _process(delta: float) -> void:
	if _lights.is_empty():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = UPDATE_INTERVAL_SEC
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return
	update_culling_for_pos(cam.global_position, GameManager.is_mobile_ui())
