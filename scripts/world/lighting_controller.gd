class_name LightingController
extends Node3D

const SHADOW_BIAS: float = 0.03
const SHADOW_NORMAL_BIAS: float = 1.4
const SHADOW_BLUR: float = 1.2
const LIGHT_FADE_BEGIN: float = 14.0
const LIGHT_FADE_LENGTH: float = 6.0

var _flicker_lights: Array[Dictionary] = []
var _volumetric_cones: Array[MeshInstance3D] = []
var _cold_vapor_particles: GPUParticles3D
var _breaker_beacon_pivot: Node3D
var _breaker_spot: SpotLight3D
var _breaker_omni: OmniLight3D
var _breaker_white_spot: SpotLight3D
var _breaker_white_omni: OmniLight3D
var _breaker_bulb_mesh: MeshInstance3D
var _breaker_fixed: bool = false
var _security_spot: SpotLight3D
var _security_fill: OmniLight3D
var _packing_spot: SpotLight3D
var _high_area_light: Node3D = null
var _security_override_mult: float = 1.0
var _crackle_cooldown: float = 0.0
var _flicker_intensity: float = 1.0
var _brownout_timer: float = 0.0
var _brownout_mult: float = 1.0
var _emergency_red_mode: bool = false
var _aisle_spots: Array[Dictionary] = []
var _aisle_bounces: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_security_post_lighting()
	_build_aisle_fluorescents()
	_build_packing_bay_lighting()
	_build_breaker_room_lighting()
	_build_cold_storage_lighting()
	_build_high_preset_area_light()

	TaskManager.task_updated.connect(_on_task_updated)
	_apply_breaker_state(TaskManager.is_task_completed("fuse_1"))


func _exit_tree() -> void:
	if TaskManager != null and TaskManager.task_updated.is_connected(_on_task_updated):
		TaskManager.task_updated.disconnect(_on_task_updated)


func _process(delta: float) -> void:
	if _crackle_cooldown > 0.0:
		_crackle_cooldown -= delta

	# Smooth brownout dip to 25% without affecting player flashlight
	if _brownout_timer > 0.0:
		_brownout_timer = maxf(0.0, _brownout_timer - delta)
		_brownout_mult = DeviceParityManager.damp(_brownout_mult, 0.25, 8.0, delta)
	else:
		_brownout_mult = DeviceParityManager.damp(_brownout_mult, 1.0, 3.5, delta)

	# Synchronized failing-ballast flicker (0.0 on Shift 01 = completely steady clean lighting!)
	if _flicker_intensity <= 0.001:
		for item: Dictionary in _flicker_lights:
			var spot: SpotLight3D = item["spot"] as SpotLight3D
			var bounce: OmniLight3D = item["bounce"] as OmniLight3D
			var tubes: MeshInstance3D = item["tubes"] as MeshInstance3D
			var cone_mat: ShaderMaterial = item["cone_mat"] as ShaderMaterial
			var is_dead: bool = bool(item.get("dead", false))
			var eff: float = 0.0 if is_dead else _brownout_mult
			if tubes != null:
				tubes.visible = not is_dead
			if cone_mat != null:
				cone_mat.set_shader_parameter("intensity_mult", eff)
			if spot != null:
				spot.light_energy = float(item["base_spot"]) * eff
			if bounce != null:
				bounce.light_energy = float(item["base_bounce"]) * eff
	else:
		var drop_chance: float = clampf(0.20 * _flicker_intensity, 0.10, 0.50)
		var spike_chance: float = clampf(0.34 * _flicker_intensity, 0.22, 0.64)
		for item: Dictionary in _flicker_lights:
			var timer: float = float(item["timer"]) - delta
			var spot: SpotLight3D = item["spot"] as SpotLight3D
			var bounce: OmniLight3D = item["bounce"] as OmniLight3D
			var tubes: MeshInstance3D = item["tubes"] as MeshInstance3D
			var cone_mat: ShaderMaterial = item["cone_mat"] as ShaderMaterial
			var base_spot: float = float(item["base_spot"])
			var base_bounce: float = float(item["base_bounce"])
			if bool(item.get("dead", false)):
				if tubes != null:
					tubes.visible = false
				if cone_mat != null:
					cone_mat.set_shader_parameter("intensity_mult", 0.0)
				if spot != null:
					spot.light_energy = 0.0
				if bounce != null:
					bounce.light_energy = 0.0
				continue
			if timer <= 0.0:
				var roll: float = _rng.randf()
				if roll < drop_chance:
					var mult_low: float = _rng.randf_range(0.05, 0.20)
					item["cur_mult"] = mult_low
					if tubes != null:
						tubes.visible = false
					if cone_mat != null:
						cone_mat.set_shader_parameter("intensity_mult", mult_low * _brownout_mult)
					if _crackle_cooldown <= 0.0 and _rng.randf() < 0.14 and spot != null:
						_crackle_cooldown = _rng.randf_range(4.5, 9.0)
						AudioManager.play_sfx_3d("fuse_spark", spot.global_position, 10.0, -21.0, _rng.randf_range(1.25, 1.6))
					timer = _rng.randf_range(0.04, 0.14)
				elif roll < spike_chance:
					var mult_hi: float = _rng.randf_range(1.20, 1.48)
					item["cur_mult"] = mult_hi
					if tubes != null:
						tubes.visible = true
					if cone_mat != null:
						cone_mat.set_shader_parameter("intensity_mult", mult_hi * _brownout_mult)
					timer = _rng.randf_range(0.03, 0.08)
				else:
					item["cur_mult"] = 1.0
					if tubes != null:
						tubes.visible = true
					if cone_mat != null:
						cone_mat.set_shader_parameter("intensity_mult", _brownout_mult)
					timer = _rng.randf_range(0.28, 1.05) / maxf(0.5, _flicker_intensity)
			var eff_mult: float = float(item.get("cur_mult", 1.0)) * _brownout_mult
			if spot != null:
				spot.light_energy = base_spot * eff_mult
			if bounce != null:
				bounce.light_energy = base_bounce * eff_mult
			item["timer"] = timer

	# Keep non-flickering aisle lights synced to brownout multiplier
	for s_info: Dictionary in _aisle_spots:
		var sp: SpotLight3D = s_info["light"] as SpotLight3D
		if sp != null and not bool(s_info.get("flicker", false)):
			sp.light_energy = 0.0 if bool(s_info.get("dead", false)) else (float(s_info["base_energy"]) * _brownout_mult)
	for b_info: Dictionary in _aisle_bounces:
		var bn: OmniLight3D = b_info["light"] as OmniLight3D
		if bn != null and not bool(b_info.get("flicker", false)):
			bn.light_energy = 0.0 if bool(b_info.get("dead", false)) else (float(b_info["base_energy"]) * _brownout_mult)

	# Breaker room emergency beacon rotation / pulse until fuse_1 is repaired
	if not _breaker_fixed and _breaker_beacon_pivot != null:
		_breaker_beacon_pivot.rotation.y += delta * 2.1
		var pulse: float = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.0045)
		if _breaker_omni != null:
			_breaker_omni.light_energy = 0.38 * pulse
		if _breaker_spot != null:
			_breaker_spot.light_energy = 3.2 * pulse


func _configure_shadow(light: Light3D, enabled: bool) -> void:
	# Strictly zero shadow-casting OmniLight3D (6 passes each)
	if light is OmniLight3D:
		light.shadow_enabled = false
	else:
		light.shadow_enabled = enabled
	if light.shadow_enabled:
		light.shadow_bias = SHADOW_BIAS
		light.shadow_normal_bias = SHADOW_NORMAL_BIAS
		light.shadow_blur = SHADOW_BLUR
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_BEGIN
	light.distance_fade_length = LIGHT_FADE_LENGTH


func apply_graphics_quality(quality: int) -> void:
	# 0 = LOW, 1 = MEDIUM (stock), 2 = HIGH/ULTRA (max 1 shadow on mobile, max 2 on PC; 0 Omni shadows)
	var mobile: bool = GameManager.is_mobile_ui()
	if _packing_spot != null:
		_packing_spot.shadow_enabled = (quality == 2 and not mobile)
		_packing_spot.shadow_contact_shadows_allow = false
		if _packing_spot.shadow_enabled:
			_packing_spot.shadow_bias = SHADOW_BIAS
			_packing_spot.shadow_normal_bias = SHADOW_NORMAL_BIAS
			_packing_spot.shadow_blur = SHADOW_BLUR
	if _high_area_light != null:
		_high_area_light.visible = (quality == 2 and not mobile)
		_high_area_light.shadow_enabled = false
	for cone: MeshInstance3D in _volumetric_cones:
		if cone != null:
			cone.visible = (not mobile) and (quality >= 1)
	if _cold_vapor_particles != null:
		_cold_vapor_particles.emitting = quality >= 1


func _add_cone(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, tint: Color, node_name: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = height
	cyl.radial_segments = 14
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	mi.position = pos
	mi.material_override = ProceduralMaterials.make_light_shaft_material(tint)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_volumetric_cones.append(mi)
	return mi


func _build_security_post_lighting() -> void:
	# Warm tungsten refuge lighting (#ffd091)
	var holder: Node3D = Node3D.new()
	holder.name = "SecurityPostLights"
	add_child(holder)

	var housing: MeshInstance3D = MeshInstance3D.new()
	var hbox: BoxMesh = BoxMesh.new()
	hbox.size = Vector3(0.9, 0.12, 0.9)
	housing.mesh = hbox
	housing.position = Vector3(5.5, 6.08, 4.5)
	housing.material_override = ProceduralMaterials.get_material("dark_steel_trim")
	holder.add_child(housing)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "SecurityDeskSpot"
	spot.position = Vector3(7.6, 5.4, 2.4)
	spot.rotation_degrees = Vector3(-82.0, -25.0, 0.0)
	spot.light_color = Color("#ffd091")
	spot.light_energy = 3.2
	spot.spot_range = 12.0
	spot.spot_angle = 52.0
	spot.light_projector = LightProjectors.get_industrial_cage_gobo()
	_configure_shadow(spot, false)
	holder.add_child(spot)
	_security_spot = spot

	# Small ceiling bounce fill illuminating surrounding beams
	var fill: OmniLight3D = OmniLight3D.new()
	fill.name = "SecurityWarmFill"
	fill.position = Vector3(5.5, 5.35, 4.5)
	fill.light_color = Color("#ffd091")
	fill.light_energy = 0.55
	fill.omni_range = 3.8
	_configure_shadow(fill, false)
	holder.add_child(fill)
	_security_fill = fill

	_add_cone(holder, Vector3(5.5, 3.3, 4.5), 0.35, 2.4, 5.2, Color(1.0, 0.82, 0.56, 0.036))


func _build_aisle_fluorescents() -> void:
	# 4 dual-tube suspended fluorescent fixtures (#b9d9cf), 2 flickering
	var group: Node3D = Node3D.new()
	group.name = "AisleFluorescents"
	add_child(group)

	var specs: Array[Dictionary] = [
		{"pos": Vector3(23.25, 5.55, 8.5), "spot_energy": 2.9, "bounce_energy": 0.42, "flicker": false},
		{"pos": Vector3(23.25, 5.55, 18.0), "spot_energy": 3.1, "bounce_energy": 0.44, "flicker": true},
		{"pos": Vector3(18.0, 5.55, 21.0), "spot_energy": 2.4, "bounce_energy": 0.36, "flicker": false},
		{"pos": Vector3(28.5, 5.55, 22.0), "spot_energy": 2.7, "bounce_energy": 0.40, "flicker": true},
	]
	var fixture_mesh: ArrayMesh = MeshFactory.get_lamp_fixture_mesh()
	var dual_tubes_mesh: ArrayMesh = MeshFactory.merge_box_primitives_to_mesh([
		{"pos": Vector3(0.0, -0.055, -0.085), "size": Vector3(1.76, 0.048, 0.055)},
		{"pos": Vector3(0.0, -0.055, 0.085), "size": Vector3(1.76, 0.048, 0.055)},
	], ProceduralMaterials.get_material("emissive_fluorescent"))

	for idx: int in range(specs.size()):
		var sp: Dictionary = specs[idx]
		var p: Vector3 = sp["pos"] as Vector3
		var fix: Node3D = Node3D.new()
		fix.name = "Fluorescent_%d" % idx
		fix.position = p
		group.add_child(fix)

		var hood: MeshInstance3D = MeshInstance3D.new()
		hood.mesh = fixture_mesh
		hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fix.add_child(hood)

		var tubes: MeshInstance3D = MeshInstance3D.new()
		tubes.mesh = dual_tubes_mesh
		tubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fix.add_child(tubes)

		var bounce: OmniLight3D = OmniLight3D.new()
		bounce.position = Vector3(0.0, -0.22, 0.0)
		bounce.light_color = Color("#b9d9cf")
		bounce.light_energy = float(sp["bounce_energy"])
		bounce.omni_range = 3.8
		_configure_shadow(bounce, false)
		fix.add_child(bounce)

		var proj: SpotLight3D = SpotLight3D.new()
		proj.position = Vector3(0.0, -0.14, 0.0)
		proj.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		proj.light_color = Color("#b9d9cf")
		proj.light_energy = float(sp["spot_energy"])
		proj.spot_range = 11.5
		proj.spot_angle = 58.0
		proj.light_projector = LightProjectors.get_fluorescent_tube_gobo()
		_configure_shadow(proj, false)
		fix.add_child(proj)

		var cone: MeshInstance3D = _add_cone(fix, Vector3(0.0, -2.55, 0.0), 0.35, 2.35, 4.9, Color(0.72, 0.85, 0.81, 0.032))

		var is_fl: bool = bool(sp["flicker"])
		_aisle_spots.append({"light": proj, "base_color": Color("#b9d9cf"), "base_energy": float(sp["spot_energy"]), "flicker": is_fl})
		_aisle_bounces.append({"light": bounce, "base_color": Color("#b9d9cf"), "base_energy": float(sp["bounce_energy"]), "flicker": is_fl})
		if is_fl:
			_flicker_lights.append({
				"spot": proj,
				"bounce": bounce,
				"tubes": tubes,
				"cone_mat": cone.material_override as ShaderMaterial,
				"base_spot": float(sp["spot_energy"]),
				"base_bounce": float(sp["bounce_energy"]),
				"cur_mult": 1.0,
				"timer": _rng.randf_range(0.15, 0.65),
			})


func _build_packing_bay_lighting() -> void:
	# Sodium-amber directional pool (#ffba66) over ScanningDesk
	var group: Node3D = Node3D.new()
	group.name = "PackingBayLights"
	add_child(group)

	var hood: MeshInstance3D = MeshInstance3D.new()
	var hcyl: CylinderMesh = CylinderMesh.new()
	hcyl.top_radius = 0.25
	hcyl.bottom_radius = 0.55
	hcyl.height = 0.30
	hood.mesh = hcyl
	hood.position = Vector3(42.0, 5.75, 12.0)
	hood.material_override = ProceduralMaterials.get_material("dark_steel_trim")
	group.add_child(hood)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "PackingAmberSpot"
	spot.position = Vector3(42.0, 5.55, 12.0)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color("#ffba66")
	spot.light_energy = 4.2
	spot.spot_range = 13.0
	spot.spot_angle = 44.0
	spot.light_projector = LightProjectors.get_industrial_cage_gobo()
	_configure_shadow(spot, false)
	group.add_child(spot)
	_packing_spot = spot

	var bounce: OmniLight3D = OmniLight3D.new()
	bounce.position = Vector3(42.0, 5.3, 12.0)
	bounce.light_color = Color("#ffba66")
	bounce.light_energy = 0.42
	bounce.omni_range = 3.8
	_configure_shadow(bounce, false)
	group.add_child(bounce)

	_add_cone(group, Vector3(42.0, 3.0, 12.0), 0.42, 2.6, 5.2, Color(1.0, 0.73, 0.40, 0.038))


func _build_breaker_room_lighting() -> void:
	var group: Node3D = Node3D.new()
	group.name = "BreakerRoomLights"
	add_child(group)

	_breaker_beacon_pivot = Node3D.new()
	_breaker_beacon_pivot.name = "BeaconPivot"
	_breaker_beacon_pivot.position = Vector3(6.0, 5.4, 41.0)
	group.add_child(_breaker_beacon_pivot)

	_breaker_bulb_mesh = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	_breaker_bulb_mesh.mesh = sm
	_breaker_bulb_mesh.material_override = ProceduralMaterials.get_material("emissive_red")
	_breaker_beacon_pivot.add_child(_breaker_bulb_mesh)

	_breaker_spot = SpotLight3D.new()
	_breaker_spot.name = "BreakerBeaconSpot"
	_breaker_spot.light_color = Color("#ff2424")
	_breaker_spot.light_energy = 3.2
	_breaker_spot.spot_range = 15.0
	_breaker_spot.spot_angle = 40.0
	_breaker_spot.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	_breaker_spot.light_projector = LightProjectors.get_industrial_cage_gobo()
	_configure_shadow(_breaker_spot, false)
	_breaker_beacon_pivot.add_child(_breaker_spot)

	_breaker_omni = OmniLight3D.new()
	_breaker_omni.name = "BreakerEmergencyOmni"
	_breaker_omni.position = Vector3(6.0, 5.05, 41.0)
	_breaker_omni.light_color = Color("#ff2424")
	_breaker_omni.light_energy = 0.38
	_breaker_omni.omni_range = 3.8
	_configure_shadow(_breaker_omni, false)
	group.add_child(_breaker_omni)

	_breaker_white_spot = SpotLight3D.new()
	_breaker_white_spot.name = "BreakerRestoredSpot"
	_breaker_white_spot.position = Vector3(6.0, 5.45, 41.0)
	_breaker_white_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_breaker_white_spot.light_color = Color("#d8e8f8")
	_breaker_white_spot.light_energy = 0.0
	_breaker_white_spot.spot_range = 14.0
	_breaker_white_spot.spot_angle = 62.0
	_breaker_white_spot.light_projector = LightProjectors.get_fluorescent_tube_gobo()
	_configure_shadow(_breaker_white_spot, false)
	group.add_child(_breaker_white_spot)

	_breaker_white_omni = OmniLight3D.new()
	_breaker_white_omni.name = "BreakerRestoredWhite"
	_breaker_white_omni.position = Vector3(6.0, 5.2, 41.0)
	_breaker_white_omni.light_color = Color("#d8e8f8")
	_breaker_white_omni.light_energy = 0.0
	_breaker_white_omni.omni_range = 3.8
	_configure_shadow(_breaker_white_omni, false)
	group.add_child(_breaker_white_omni)


func _build_cold_storage_lighting() -> void:
	# Icy cyan-blue (#4688d6) downward projector pools + low-lying cold vapor
	var group: Node3D = Node3D.new()
	group.name = "ColdStorageLights"
	add_child(group)

	for pos: Vector3 in [Vector3(26.0, 5.4, 41.0), Vector3(38.0, 5.4, 41.0)]:
		var sp: SpotLight3D = SpotLight3D.new()
		sp.position = pos
		sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		sp.light_color = Color("#4688d6")
		sp.light_energy = 2.65
		sp.spot_range = 14.0
		sp.spot_angle = 62.0
		sp.light_projector = LightProjectors.get_fluorescent_tube_gobo()
		_configure_shadow(sp, false)
		group.add_child(sp)

		var l: OmniLight3D = OmniLight3D.new()
		l.position = pos + Vector3(0.0, -0.18, 0.0)
		l.light_color = Color("#4688d6")
		l.light_energy = 0.36
		l.omni_range = 3.8
		_configure_shadow(l, false)
		group.add_child(l)
		_add_cone(group, pos + Vector3(0.0, -2.5, 0.0), 0.35, 2.4, 5.0, Color(0.27, 0.53, 0.84, 0.034))

	var mist: GPUParticles3D = VFXFactory.create_cold_vapor_particles()
	mist.position = Vector3(32.0, 0.35, 41.0)
	group.add_child(mist)
	_cold_vapor_particles = mist


func _build_high_preset_area_light() -> void:
	# Godot 4.8 AreaLight3D enabled strictly on HIGH preset (verified on Mobile)
	if not ClassDB.class_exists("AreaLight3D"):
		return
	var al: Node = ClassDB.instantiate("AreaLight3D")
	if al is Node3D:
		var a3d: Node3D = al as Node3D
		a3d.name = "Aisle00HighAreaLight"
		a3d.position = Vector3(23.25, 5.38, 13.0)
		a3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		a3d.set("area_size", Vector2(1.8, 0.45))
		a3d.set("area_range", 12.0)
		a3d.set("light_color", Color("#b9d9cf"))
		a3d.set("light_energy", 1.35)
		a3d.set("shadow_enabled", false)
		a3d.visible = false
		add_child(a3d)
		_high_area_light = a3d


func _on_task_updated(task_id: String, completed: bool) -> void:
	if task_id == "fuse_1":
		_apply_breaker_state(completed)


func _apply_breaker_state(fixed: bool) -> void:
	_breaker_fixed = fixed
	if _breaker_spot != null:
		_breaker_spot.visible = not fixed
	if _breaker_omni != null:
		_breaker_omni.visible = not fixed
	if _breaker_white_spot != null:
		_breaker_white_spot.light_energy = 2.6 if fixed else 0.0
	if _breaker_white_omni != null:
		_breaker_white_omni.light_energy = 0.45 if fixed else 0.0
	if _breaker_bulb_mesh != null:
		_breaker_bulb_mesh.material_override = ProceduralMaterials.get_material("emissive_fluorescent" if fixed else "emissive_red")


func is_breaker_restored() -> bool:
	return _breaker_fixed


func set_security_light_override(energy_mult: float) -> void:
	_security_override_mult = clampf(energy_mult, 0.0, 2.5)
	if _security_spot != null:
		_security_spot.light_energy = 3.2 * _security_override_mult
	if _security_fill != null:
		_security_fill.light_energy = 0.55 * _security_override_mult


func set_flicker_intensity(mult: float) -> void:
	_flicker_intensity = clampf(mult, 0.0, 2.5)


func apply_shift_decay(decay_cfg: Dictionary, world_env: WorldEnvironment) -> void:
	var decay: float = clampf(float(decay_cfg.get("decay_level", 0.0)), 0.0, 1.0)
	var fl_mult: float = float(decay_cfg.get("flicker_mult", 0.0))
	var dead_cnt: int = int(decay_cfg.get("dead_lamp_count", 0))
	var fog_d: float = float(decay_cfg.get("fog_density", 0.026))
	_flicker_intensity = clampf(fl_mult, 0.0, 2.5)

	var total_blackout: bool = GameManager.has_mutator("mut_total_blackout")
	# Clean brighter working warehouse on S01 -> dimmer/denser decay toward S10 (or total blackout mutator)
	var energy_scale: float = 0.0 if total_blackout else lerpf(1.18, 0.76, decay)
	for i: int in range(_aisle_spots.size()):
		var s_info: Dictionary = _aisle_spots[i]
		var orig_e: float = float(s_info.get("orig_energy", s_info["base_energy"]))
		s_info["orig_energy"] = orig_e
		s_info["base_energy"] = orig_e * energy_scale
		s_info["dead"] = total_blackout or (i < dead_cnt)
		var sp: SpotLight3D = s_info["light"] as SpotLight3D
		if sp != null:
			sp.light_energy = 0.0 if bool(s_info["dead"]) else float(s_info["base_energy"])
	for i: int in range(_aisle_bounces.size()):
		var b_info: Dictionary = _aisle_bounces[i]
		var orig_be: float = float(b_info.get("orig_energy", b_info["base_energy"]))
		b_info["orig_energy"] = orig_be
		b_info["base_energy"] = orig_be * energy_scale
		b_info["dead"] = total_blackout or (i < dead_cnt)
		var bn: OmniLight3D = b_info["light"] as OmniLight3D
		if bn != null:
			bn.light_energy = 0.0 if bool(b_info["dead"]) else float(b_info["base_energy"])
	for i: int in range(_flicker_lights.size()):
		_flicker_lights[i]["dead"] = total_blackout or (dead_cnt >= 2 and i == 0)
		var fl_orig_s: float = float(_flicker_lights[i].get("orig_spot", _flicker_lights[i]["base_spot"]))
		var fl_orig_b: float = float(_flicker_lights[i].get("orig_bounce", _flicker_lights[i]["base_bounce"]))
		_flicker_lights[i]["orig_spot"] = fl_orig_s
		_flicker_lights[i]["orig_bounce"] = fl_orig_b
		_flicker_lights[i]["base_spot"] = fl_orig_s * energy_scale
		_flicker_lights[i]["base_bounce"] = fl_orig_b * energy_scale

	if world_env != null and world_env.environment != null:
		if decay <= 0.001:
			SharedVisualProfile.apply_shift_01_environment(
				world_env.environment,
				GameManager.is_mobile_ui(),
				int(GameManager.settings.get("graphics_quality", 1))
			)
		world_env.environment.fog_density = fog_d
		world_env.environment.fog_light_color = Color("#0b1018").lerp(Color("#070a10"), decay)


func trigger_brownout(duration: float) -> void:
	_brownout_timer = maxf(_brownout_timer, duration)


func set_emergency_red_mode(enabled: bool) -> void:
	_emergency_red_mode = enabled
	var target_col: Color = Color("#c42222")
	for s_info: Dictionary in _aisle_spots:
		var sp: SpotLight3D = s_info["light"] as SpotLight3D
		if sp != null:
			sp.light_color = target_col if enabled else (s_info["base_color"] as Color)
	for b_info: Dictionary in _aisle_bounces:
		var bn: OmniLight3D = b_info["light"] as OmniLight3D
		if bn != null:
			bn.light_color = target_col if enabled else (b_info["base_color"] as Color)
	if _breaker_white_spot != null:
		_breaker_white_spot.light_color = target_col if enabled else Color("#d8e8f8")
	if _breaker_white_omni != null:
		_breaker_white_omni.light_color = target_col if enabled else Color("#d8e8f8")


func is_emergency_red_mode() -> bool:
	return _emergency_red_mode
