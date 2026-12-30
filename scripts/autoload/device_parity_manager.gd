extends Node

enum DeviceClass { PC, MOBILE }

const FAIR_PLAY_LOCKS: Dictionary = {
	"fog_enabled": true,
	"fog_density_min": 0.024,
	"fog_density_max": 0.055,
	"fog_density_shift01": 0.026,
	"fog_density_default": 0.038,
	"camera_far_min": 36.0,
	"ambient_energy_min": 0.08,
	"ambient_energy_max": 0.14,
	"flashlight_range": 27.0,
	"flashlight_angle": 40.0,
	"flashlight_attenuation": 1.35,
	"flashlight_energy": 3.85,
	"net_replication_interval": 0.05,
	"mobile_max_3d_short_side": 760.0,
}

var current_device_class: DeviceClass = DeviceClass.PC


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_device_class = get_device_class()


func get_device_class() -> DeviceClass:
	var is_mob: bool = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	if not is_mob:
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null and bool(gm.get("mobile_preview_mode")):
			is_mob = true
	return DeviceClass.MOBILE if is_mob else DeviceClass.PC


static func damp(a: float, b: float, speed: float, delta: float) -> float:
	if delta <= 0.0:
		return a
	return lerpf(a, b, 1.0 - exp(-speed * delta))


static func damp_angle(a: float, b: float, speed: float, delta: float) -> float:
	if delta <= 0.0:
		return a
	return lerp_angle(a, b, 1.0 - exp(-speed * delta))


static func damp_vec3(a: Vector3, b: Vector3, speed: float, delta: float) -> Vector3:
	if delta <= 0.0:
		return a
	return a.lerp(b, 1.0 - exp(-speed * delta))


static func get_mobile_target_3d_scale(quality_preset: int, vp_size: Vector2, user_mult: float = 1.0) -> float:
	var short_side: float = minf(vp_size.x, vp_size.y)
	if short_side <= 0.0:
		short_side = 1080.0
	var target_h: float = 600.0
	var min_c: float = 0.46
	var max_c: float = 0.72
	if quality_preset <= 0:
		target_h = 500.0
		min_c = 0.42
		max_c = 0.60
	elif quality_preset >= 2:
		target_h = 720.0
		min_c = 0.58
		max_c = 0.78
	var raw: float = (target_h / short_side) * clampf(user_mult, 0.75, 1.15)
	return clampf(raw, min_c, max_c)


static func get_capped_3d_scale(requested_scale: float, vp_size: Vector2, is_mobile: bool) -> float:
	var clamped: float = clampf(requested_scale, 0.42 if is_mobile else 0.55, 1.0)
	if not is_mobile:
		return clamped
	var short_side: float = minf(vp_size.x, vp_size.y)
	if short_side <= 0.0:
		return clamped
	var max_short: float = float(FAIR_PLAY_LOCKS["mobile_max_3d_short_side"])
	if short_side * clamped > max_short:
		clamped = maxf(0.42, max_short / short_side)
	return clampf(clamped, 0.42, maxf(0.42, requested_scale))


static func get_normalized_touch_scale(vp_size: Vector2) -> float:
	var short_side: float = maxf(360.0, minf(vp_size.x, vp_size.y))
	return 1080.0 / short_side


static func get_fair_play_preset(is_mobile: bool) -> Dictionary:
	return {
		"graphics_quality": 1,
		"gfx_lighting_quality": 1,
		"gfx_shadows_mode": 1 if is_mobile else 2,
		"gfx_shadow_resolution": 512 if is_mobile else 1024,
		"gfx_texture_quality": 1,
		"gfx_normal_wear_detail": not is_mobile,
		"gfx_reflections_enabled": not is_mobile,
		"gfx_particles_level": 0 if is_mobile else 2,
		"gfx_light_shafts": not is_mobile,
		"gfx_glow_enabled": not is_mobile,
		"gfx_crt_mode": 1 if is_mobile else 2,
		"gfx_view_distance": 36 if is_mobile else 55,
		"gfx_render_scale": 0.60 if is_mobile else 0.90,
		"render_scale": 0.60 if is_mobile else 0.90,
		"gfx_fps_limit": 60,
		"fps_limit": 60,
		"gfx_vsync_mode": not is_mobile,
		"vsync": not is_mobile,
		"dynamic_res_enabled": true,
	}


func apply_fair_parity_locks(scene_root: Node, world_env: WorldEnvironment = null) -> void:
	var target_env: WorldEnvironment = world_env
	if target_env == null and scene_root != null:
		target_env = scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if target_env != null and target_env.environment != null:
		var env: Environment = target_env.environment
		env.fog_enabled = bool(FAIR_PLAY_LOCKS["fog_enabled"])
		env.fog_density = clampf(
			env.fog_density,
			float(FAIR_PLAY_LOCKS["fog_density_min"]),
			float(FAIR_PLAY_LOCKS["fog_density_max"])
		)
		env.ambient_light_energy = clampf(
			env.ambient_light_energy,
			float(FAIR_PLAY_LOCKS["ambient_energy_min"]),
			float(FAIR_PLAY_LOCKS["ambient_energy_max"])
		)

	var min_far: float = float(FAIR_PLAY_LOCKS["camera_far_min"])
	var fl_range: float = float(FAIR_PLAY_LOCKS["flashlight_range"])
	var fl_angle: float = float(FAIR_PLAY_LOCKS["flashlight_angle"])
	var fl_atten: float = float(FAIR_PLAY_LOCKS["flashlight_attenuation"])
	var net_iv: float = float(FAIR_PLAY_LOCKS["net_replication_interval"])

	var tree: SceneTree = get_tree()
	if tree != null:
		for pn: Node in tree.get_nodes_in_group("player"):
			var is_local: bool = true
			if pn.has_method("is_local_player"):
				is_local = bool(pn.call("is_local_player"))
			if is_local:
				var cam: Camera3D = pn.get_node_or_null("Head/Camera3D") as Camera3D
				if cam != null:
					cam.far = maxf(cam.far, min_far)
				var is_uv: bool = bool(pn.get("is_uv_mode")) if pn.get("is_uv_mode") != null else false
				var fl: SpotLight3D = pn.get_node_or_null("FlashlightPivot/SpotLight3D") as SpotLight3D
				if fl != null and not is_uv:
					fl.spot_range = fl_range
					fl.spot_angle = fl_angle
					fl.spot_angle_attenuation = fl_atten

	if scene_root != null:
		_lock_sync_intervals(scene_root, net_iv)


func _lock_sync_intervals(node: Node, interval: float) -> void:
	if node is MultiplayerSynchronizer:
		(node as MultiplayerSynchronizer).replication_interval = interval
	for ch: Node in node.get_children():
		_lock_sync_intervals(ch, interval)
