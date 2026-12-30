class_name ProceduralMaterials
extends RefCounted

static var _cache: Dictionary = {}
static var _normal_map_mats: Array[StandardMaterial3D] = []
static var _world_pbr_mats: Array[ShaderMaterial] = []
static var _biomech_mats: Array[ShaderMaterial] = []
static var _normal_maps_enabled: bool = true
static var _high_detail_enabled: bool = true
static var _mobile_mode: bool = false
static var _mobile_fast_1sampler: bool = false
static var _current_decay: float = 0.0
static var _current_bio_residue: float = 0.0
static var _light_shaft_shader: Shader = null
static var _world_wear_shader: Shader = null
static var _biomech_shader: Shader = null
static var _shared_detail_noise: NoiseTexture2D = null
static var _shared_normal_tex: NoiseTexture2D = null


static func get_shared_detail_noise() -> NoiseTexture2D:
	if _shared_detail_noise != null:
		return _shared_detail_noise
	_shared_detail_noise = _make_noise_texture(1337, 0.068, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, false, 4.0, 0.0, 1.0)
	return _shared_detail_noise


static func get_shared_normal_tex() -> NoiseTexture2D:
	if _shared_normal_tex != null:
		return _shared_normal_tex
	_shared_normal_tex = _make_noise_texture(2741, 0.095, FastNoiseLite.TYPE_CELLULAR, true, 5.5, 0.0, 1.0)
	return _shared_normal_tex


static func _get_world_wear_shader() -> Shader:
	if _world_wear_shader == null:
		_world_wear_shader = load("res://shaders/world_wear_pbr.gdshader") as Shader
	return _world_wear_shader


static func _get_biomech_shader() -> Shader:
	if _biomech_shader == null:
		_biomech_shader = load("res://shaders/biomech_monster.gdshader") as Shader
	return _biomech_shader


static func make_light_shaft_material(tint: Color) -> ShaderMaterial:
	if _light_shaft_shader == null:
		_light_shaft_shader = load("res://shaders/soft_light_shaft.gdshader") as Shader
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _light_shaft_shader
	sm.set_shader_parameter("shaft_color", tint)
	sm.set_shader_parameter("fade_min", 2.0)
	sm.set_shader_parameter("fade_max", 3.8)
	return sm


static func set_high_detail(enabled: bool) -> void:
	_high_detail_enabled = enabled
	for sm: ShaderMaterial in _world_pbr_mats:
		if sm != null:
			sm.set_shader_parameter("high_detail", enabled)


static func set_mobile_mode(enabled: bool) -> void:
	_mobile_mode = enabled
	for sm: ShaderMaterial in _world_pbr_mats:
		if sm != null:
			sm.set_shader_parameter("mobile_mode", enabled)
	for mat: StandardMaterial3D in _normal_map_mats:
		if mat != null and enabled:
			mat.ao_enabled = false
			mat.rim_enabled = false
			mat.clearcoat_enabled = false
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func set_mobile_fast_1sampler(enabled: bool) -> void:
	_mobile_fast_1sampler = enabled
	for sm: ShaderMaterial in _world_pbr_mats:
		if sm != null:
			sm.set_shader_parameter("mobile_fast_1sampler", enabled)


static func is_mobile_fast_1sampler() -> bool:
	return _mobile_fast_1sampler


static func set_normal_maps_enabled(enabled: bool) -> void:
	_normal_maps_enabled = enabled
	for mat: StandardMaterial3D in _normal_map_mats:
		if mat != null:
			mat.normal_enabled = enabled
	set_high_detail(enabled)


static func set_entity_pulse_energy(energy: float) -> void:
	var clamped: float = clampf(energy, 0.0, 4.0)
	for sm: ShaderMaterial in _biomech_mats:
		if sm != null:
			sm.set_shader_parameter("pulse_energy", clamped)
	MonsterTextureBaker.set_pulse_energy(clamped)


static func set_entity_horror_stage(stage: float) -> void:
	var clamped: float = clampf(stage, 0.0, 1.0)
	for sm: ShaderMaterial in _biomech_mats:
		if sm != null:
			sm.set_shader_parameter("horror_stage", clamped)
	MonsterTextureBaker.set_horror_stage(clamped)


static func refresh_orm_textures() -> void:
	for sm: ShaderMaterial in _world_pbr_mats:
		if sm == null:
			continue
		var rn: String = sm.resource_name
		var kind: String = "concrete"
		if rn == "corrugated_metal" or rn == "rack_upright_steel" or rn == "rack_beam_orange_rust" or rn == "pipe_industrial" or rn == "hazard_trim" or rn == "locker_metal":
			kind = "industrial_metal"
		elif rn == "wood_pallet" or rn == "cardboard_worn":
			kind = "wood_cardboard"
		sm.set_shader_parameter("orm_tex", ORMTextureBaker.get_orm(kind))
		sm.set_shader_parameter("normal_tex", ORMTextureBaker.get_normal(kind))
	for bm: ShaderMaterial in _biomech_mats:
		if bm != null:
			bm.set_shader_parameter("orm_tex", ORMTextureBaker.get_orm("biomech_flesh"))
			bm.set_shader_parameter("normal_tex", ORMTextureBaker.get_normal("biomech_flesh"))


static func apply_shift_decay(decay: float, bio_residue: float = -1.0) -> void:
	_current_decay = clampf(decay, 0.0, 1.0)
	if bio_residue >= 0.0:
		_current_bio_residue = clampf(bio_residue, 0.0, 1.0)
	else:
		_current_bio_residue = clampf((_current_decay - 0.65) / 0.35, 0.0, 1.0)
	for sm: ShaderMaterial in _world_pbr_mats:
		if sm != null:
			sm.set_shader_parameter("decay_level", _current_decay)
			sm.set_shader_parameter("bio_residue_strength", _current_bio_residue)


static func get_material(mat_name: String) -> Material:
	var canonical: String = mat_name
	if mat_name == "rack_metal":
		canonical = "rack_upright_steel"
	elif mat_name == "cardboard":
		canonical = "cardboard_worn"
	elif mat_name == "entity_chassis":
		canonical = "entity_biomech_carapace"

	if _cache.has(canonical):
		return _cache[canonical] as Material

	var mat: Material = _build_material(canonical)
	if mat is StandardMaterial3D and not canonical.begins_with("entity_"):
		var std: StandardMaterial3D = mat as StandardMaterial3D
		if std.normal_texture != null:
			_normal_map_mats.append(std)
			std.normal_enabled = _normal_maps_enabled
	_cache[canonical] = mat
	return mat


static func _make_world_pbr(
	mat_name: String,
	base_col: Color,
	rough: float,
	metal: float,
	normal_depth: float,
	grime: float,
	puddle: float,
	seam_scale: float,
	dirt_h: float,
	wear_scale: float = 0.35,
	wear_tint: Color = Color(0.28, 0.17, 0.10, 1.0),
	wear_strength: float = 0.18,
	orm_kind: String = "concrete"
) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.resource_name = mat_name
	sm.shader = _get_world_wear_shader()
	sm.set_shader_parameter("base_color", base_col)
	sm.set_shader_parameter("base_roughness", rough)
	sm.set_shader_parameter("base_metallic", metal)
	sm.set_shader_parameter("orm_tex", ORMTextureBaker.get_orm(orm_kind))
	sm.set_shader_parameter("normal_tex", ORMTextureBaker.get_normal(orm_kind))
	sm.set_shader_parameter("normal_depth", normal_depth)
	sm.set_shader_parameter("grime_strength", grime)
	sm.set_shader_parameter("puddle_strength", puddle)
	sm.set_shader_parameter("seam_grid_scale", seam_scale)
	sm.set_shader_parameter("floor_dirt_height", dirt_h)
	sm.set_shader_parameter("wear_scale", wear_scale)
	sm.set_shader_parameter("wear_tint", wear_tint)
	sm.set_shader_parameter("wear_strength", wear_strength)
	sm.set_shader_parameter("decay_level", _current_decay)
	sm.set_shader_parameter("bio_residue_strength", _current_bio_residue)
	sm.set_shader_parameter("high_detail", _high_detail_enabled)
	sm.set_shader_parameter("mobile_mode", _mobile_mode)
	sm.set_shader_parameter("mobile_fast_1sampler", _mobile_fast_1sampler)
	_world_pbr_mats.append(sm)
	return sm


static func _make_biomech(mat_name: String, tissue_bias: float, rim_strength: float, surface_part: int = 0) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.resource_name = mat_name
	sm.shader = _get_biomech_shader()
	sm.set_shader_parameter("carapace_color", Color("#322f2d"))
	sm.set_shader_parameter("rust_color", Color("#4d3324"))
	sm.set_shader_parameter("tissue_color", Color("#3d1417"))
	sm.set_shader_parameter("mask_color", Color("#b3ada2"))
	sm.set_shader_parameter("chrome_color", Color("#8c929a"))
	sm.set_shader_parameter("lens_color", Color("#080a0d"))
	sm.set_shader_parameter("tissue_bias", tissue_bias)
	sm.set_shader_parameter("surface_part", surface_part)
	sm.set_shader_parameter("pulse_energy", 0.22)
	sm.set_shader_parameter("orm_tex", ORMTextureBaker.get_orm("biomech_flesh"))
	sm.set_shader_parameter("normal_tex", ORMTextureBaker.get_normal("biomech_flesh"))
	sm.set_shader_parameter("rim_color", Color(0.36, 0.46, 0.60, 1.0))
	sm.set_shader_parameter("rim_strength", rim_strength)
	_biomech_mats.append(sm)
	return sm


static func _make_noise_texture(
	seed_val: int,
	frequency: float,
	noise_type: FastNoiseLite.NoiseType,
	bump_mode: bool = false,
	bump_strength: float = 4.5,
	contrast_min: float = 0.0,
	contrast_max: float = 1.0
) -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.52

	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.as_normal_map = bump_mode
	if bump_mode:
		tex.bump_strength = bump_strength
	tex.noise = noise

	var grad: Gradient = Gradient.new()
	if bump_mode:
		grad.set_color(0, Color(0.0, 0.0, 0.0, 1.0))
		grad.set_color(1, Color(1.0, 1.0, 1.0, 1.0))
	else:
		grad.set_color(0, Color(contrast_min, contrast_min, contrast_min, 1.0))
		grad.set_color(1, Color(contrast_max, contrast_max, contrast_max, 1.0))
	tex.color_ramp = grad
	return tex


static func _make_hazard_texture() -> ImageTexture:
	var size: int = 128
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var yellow: Color = Color("#d99b26")
	var black: Color = Color("#14171c")
	for y: int in range(size):
		for x: int in range(size):
			var band: int = int(floor(float(x + y) / 16.0)) % 2
			img.set_pixel(x, y, yellow if band == 0 else black)
	return ImageTexture.create_from_image(img)


static func _build_material(mat_name: String) -> Material:
	match mat_name:
		"concrete_floor":
			return _make_world_pbr(mat_name, Color("#20242b"), 0.88, 0.06, 0.72, 0.52, 0.72, 0.333, 0.0, 0.14, Color(0.10, 0.11, 0.13, 1.0), 0.25, "concrete")
		"concrete_wall":
			return _make_world_pbr(mat_name, Color("#252a32"), 0.86, 0.04, 0.62, 0.50, 0.0, 0.25, 0.75, 0.22, Color(0.14, 0.13, 0.12, 1.0), 0.22, "concrete")
		"corrugated_metal":
			return _make_world_pbr(mat_name, Color("#2c343d"), 0.54, 0.64, 0.52, 0.42, 0.0, 0.0, 0.55, 0.65, Color(0.24, 0.15, 0.10, 1.0), 0.28, "industrial_metal")
		"ceiling_dark":
			return _make_world_pbr(mat_name, Color("#12151a"), 0.94, 0.08, 0.35, 0.38, 0.0, 0.25, 0.0, 0.18, Color(0.08, 0.09, 0.11, 1.0), 0.12, "concrete")
		"rack_upright_steel":
			return _make_world_pbr(mat_name, Color("#2c323a"), 0.50, 0.72, 0.48, 0.42, 0.0, 0.0, 0.45, 0.75, Color(0.26, 0.16, 0.09, 1.0), 0.24, "industrial_metal")
		"rack_beam_orange_rust":
			return _make_world_pbr(mat_name, Color("#7a3e1c"), 0.58, 0.48, 0.56, 0.52, 0.0, 0.0, 0.40, 0.90, Color(0.20, 0.11, 0.06, 1.0), 0.42, "industrial_metal")
		"pipe_industrial":
			return _make_world_pbr(mat_name, Color("#3a444f"), 0.44, 0.76, 0.42, 0.40, 0.0, 0.0, 0.35, 0.62, Color(0.28, 0.16, 0.09, 1.0), 0.30, "industrial_metal")
		"hazard_trim":
			return _make_world_pbr(mat_name, Color("#a3721b"), 0.66, 0.10, 0.35, 0.48, 0.0, 0.0, 0.35, 0.85, Color(0.12, 0.11, 0.10, 1.0), 0.32, "industrial_metal")
		"wood_pallet":
			return _make_world_pbr(mat_name, Color("#6a5136"), 0.92, 0.0, 0.48, 0.46, 0.0, 0.0, 0.20, 1.10, Color(0.26, 0.20, 0.14, 1.0), 0.25, "wood_cardboard")
		"cardboard_worn":
			return _make_world_pbr(mat_name, Color("#6b533b"), 0.90, 0.0, 0.42, 0.40, 0.0, 0.0, 0.25, 0.95, Color(0.28, 0.22, 0.16, 1.0), 0.22, "wood_cardboard")
		"locker_metal":
			return _make_world_pbr(mat_name, Color("#2b3634"), 0.56, 0.58, 0.44, 0.44, 0.0, 0.0, 0.60, 0.70, Color(0.22, 0.15, 0.10, 1.0), 0.22, "industrial_metal")
		"entity_biomech_carapace":
			return MonsterTextureBaker.get_material("mat_unit_armor")
		"entity_wet_tissue":
			return MonsterTextureBaker.get_material("mat_unit_biomech")
		"entity_face_mask":
			return MonsterTextureBaker.get_material("mat_unit_bone")
		"entity_chrome_piston":
			return MonsterTextureBaker.get_material("mat_unit_hydraulics")
		"entity_face_lens":
			return MonsterTextureBaker.get_material("mat_unit_optics_glass")
		"entity_eye":
			return MonsterTextureBaker.get_material("mat_unit_optics_glow")

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.resource_name = mat_name

	match mat_name:
		"dark_steel_trim":
			mat.albedo_color = Color("#181c23")
			mat.metallic = 0.82
			mat.roughness = 0.40
		"hazard_yellow_black":
			mat.albedo_texture = _make_hazard_texture()
			mat.roughness = 0.65
			mat.metallic = 0.08
		"target_stripe_a":
			mat.albedo_color = Color("#e0b000")
			mat.roughness = 0.52
			mat.emission_enabled = true
			mat.emission = Color("#e0b000")
			mat.emission_energy_multiplier = 0.28
		"target_stripe_b":
			mat.albedo_color = Color("#00a8d6")
			mat.roughness = 0.52
			mat.emission_enabled = true
			mat.emission = Color("#00a8d6")
			mat.emission_energy_multiplier = 0.28
		"target_stripe_c":
			mat.albedo_color = Color("#e66a17")
			mat.roughness = 0.52
			mat.emission_enabled = true
			mat.emission = Color("#e66a17")
			mat.emission_energy_multiplier = 0.30
		"target_stripe_d":
			mat.albedo_color = Color("#b840d6")
			mat.roughness = 0.52
			mat.emission_enabled = true
			mat.emission = Color("#b840d6")
			mat.emission_energy_multiplier = 0.30
		"glass_booth":
			mat.albedo_color = Color(0.52, 0.68, 0.74, 0.25)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.14
			mat.metallic = 0.12
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"red_valve":
			mat.albedo_color = Color("#b82424")
			mat.metallic = 0.48
			mat.roughness = 0.42
		"emissive_red":
			mat.albedo_color = Color("#ff2424")
			mat.emission_enabled = true
			mat.emission = Color("#ff1a1a")
			mat.emission_energy_multiplier = 3.2
			mat.roughness = 0.25
		"emissive_green":
			mat.albedo_color = Color("#26e06a")
			mat.emission_enabled = true
			mat.emission = Color("#1fff6e")
			mat.emission_energy_multiplier = 2.8
			mat.roughness = 0.25
		"emissive_cyan":
			mat.albedo_color = Color("#24d8f2")
			mat.emission_enabled = true
			mat.emission = Color("#1be0ff")
			mat.emission_energy_multiplier = 2.6
			mat.roughness = 0.22
		"emissive_amber":
			mat.albedo_color = Color("#ffba44")
			mat.emission_enabled = true
			mat.emission = Color("#ffaa22")
			mat.emission_energy_multiplier = 2.6
			mat.roughness = 0.22
		"emissive_fluorescent":
			mat.albedo_color = Color("#d8f0e8")
			mat.emission_enabled = true
			mat.emission = Color("#b9d9cf")
			mat.emission_energy_multiplier = 3.1
			mat.roughness = 0.18
		"light_cone_volumetric":
			mat.albedo_color = Color(0.75, 0.86, 0.84, 0.045)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.disable_receive_shadows = true
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_:
			mat.albedo_color = Color("#555a64")
			mat.roughness = 0.8

	return mat
