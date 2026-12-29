class_name ZoneLightCuller
extends Node

const UPDATE_INTERVAL_SEC: float = 0.20
const MOBILE_FADE_START: float = 17.0
const MOBILE_CULL_DIST: float = 23.0
const DESKTOP_FADE_START: float = 24.0
const DESKTOP_CULL_DIST: float = 32.0

var _lights: Array[Light3D] = []
var _positions: PackedVector3Array = PackedVector3Array()
var _base_energies: PackedFloat32Array = PackedFloat32Array()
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
	_last_visible_count = _lights.size()
	return _lights.size()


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
	var fade_s: float = MOBILE_FADE_START if mobile_mode else DESKTOP_FADE_START
	var cull_d: float = MOBILE_CULL_DIST if mobile_mode else DESKTOP_CULL_DIST
	var fade_s2: float = fade_s * fade_s
	var cull_d2: float = cull_d * cull_d
	var span: float = maxf(0.1, cull_d - fade_s)
	var vis_cnt: int = 0
	var n: int = _lights.size()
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
