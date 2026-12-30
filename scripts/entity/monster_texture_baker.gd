class_name MonsterTextureBaker
extends RefCounted

# Decoupled Anti-Pixel Hero PBR Baker for UNIT-00.
# NEVER drops below 512x512 on Mobile or 1024x1024 on PC, regardless of warehouse gfx_texture_quality.

static var _hero_mats: Dictionary = {}
static var _baked_size: int = 0
static var _pulse_energy: float = 0.22
static var _horror_stage: float = 0.0


static func get_hero_texture_size() -> int:
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile"):
		return 512
	return 1024


static func _make_noise_image(seed_val: int, freq: float, noise_type: FastNoiseLite.NoiseType, size: int, octaves: int = 4) -> Image:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = noise_type
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.fractal_lacunarity = 2.05
	n.fractal_gain = 0.52
	var img: Image = n.get_seamless_image(size, size, false, false, 0.1, false)
	if img == null:
		img = Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.5, 0.5, 0.5, 1.0))
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _make_texture_from_image(img: Image) -> ImageTexture:
	if not img.has_mipmaps():
		img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	return tex


static func _make_normal_texture(seed_val: int, freq: float, noise_type: FastNoiseLite.NoiseType, size: int, strength: float, octaves: int = 4) -> ImageTexture:
	var img: Image = _make_noise_image(seed_val, freq, noise_type, size, octaves)
	img.bump_map_to_normal_map(strength)
	return _make_texture_from_image(img)


static func _make_base_hero_mat(mat_name: String) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.resource_name = mat_name
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(2.2, 2.2, 2.2)
	mat.uv1_triplanar_sharpness = 4.0
	return mat


static func _ensure_baked() -> void:
	var target_sz: int = get_hero_texture_size()
	if not _hero_mats.is_empty() and _baked_size == target_sz:
		return
	_hero_mats.clear()
	_baked_size = target_sz

	# 1. Forged oxidized dark steel armor (carapace, ribs, spine, pauldrons, limbs)
	var armor_albedo_img: Image = _make_noise_image(4101, 0.018, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, target_sz, 5)
	var armor_rough_img: Image = _make_noise_image(4102, 0.024, FastNoiseLite.TYPE_PERLIN, target_sz, 4)
	var armor_ao_img: Image = _make_noise_image(4103, 0.032, FastNoiseLite.TYPE_CELLULAR, target_sz, 3)
	var armor_nrm: ImageTexture = _make_normal_texture(4104, 0.022, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, target_sz, 4.2, 5)
	var armor: StandardMaterial3D = _make_base_hero_mat("mat_unit_armor")
	armor.albedo_color = Color("#5a5149")
	armor.albedo_texture = _make_texture_from_image(armor_albedo_img)
	armor.metallic = 0.65
	armor.metallic_specular = 0.68
	armor.roughness = 0.64
	armor.roughness_texture = _make_texture_from_image(armor_rough_img)
	armor.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	armor.normal_enabled = true
	armor.normal_texture = armor_nrm
	armor.normal_scale = 0.85
	armor.ao_enabled = true
	armor.ao_texture = _make_texture_from_image(armor_ao_img)
	armor.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	armor.ao_light_affect = 0.48
	armor.rim_enabled = true
	armor.rim = 0.36
	armor.rim_tint = 0.42
	armor.vertex_color_use_as_albedo = true
	_hero_mats["mat_unit_armor"] = armor

	# 2. Wet fibrous dark-crimson muscle & tendons
	var bio_albedo_img: Image = _make_noise_image(4201, 0.030, FastNoiseLite.TYPE_CELLULAR, target_sz, 4)
	var bio_rough_img: Image = _make_noise_image(4202, 0.035, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, target_sz, 4)
	var bio_nrm: ImageTexture = _make_normal_texture(4203, 0.032, FastNoiseLite.TYPE_CELLULAR, target_sz, 5.2, 4)
	var bio: StandardMaterial3D = _make_base_hero_mat("mat_unit_biomech")
	bio.albedo_color = Color("#6e1a1f")
	bio.albedo_texture = _make_texture_from_image(bio_albedo_img)
	bio.metallic = 0.06
	bio.metallic_specular = 0.88
	bio.roughness = 0.28
	bio.roughness_texture = _make_texture_from_image(bio_rough_img)
	bio.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bio.normal_enabled = true
	bio.normal_texture = bio_nrm
	bio.normal_scale = 0.95
	bio.ao_enabled = true
	bio.ao_texture = bio.albedo_texture
	bio.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bio.ao_light_affect = 0.50
	bio.rim_enabled = true
	bio.rim = 0.62
	bio.rim_tint = 0.25
	bio.emission_enabled = true
	bio.emission = Color(0.62, 0.035, 0.03)
	bio.emission_energy_multiplier = 0.32
	_hero_mats["mat_unit_biomech"] = bio

	# 3. Cracked dirty bone-ivory cranium & jaw
	var bone_albedo_img: Image = _make_noise_image(4301, 0.016, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, target_sz, 4)
	var bone_rough_img: Image = _make_noise_image(4302, 0.022, FastNoiseLite.TYPE_PERLIN, target_sz, 4)
	var bone_nrm: ImageTexture = _make_normal_texture(4303, 0.024, FastNoiseLite.TYPE_CELLULAR, target_sz, 4.8, 4)
	var bone: StandardMaterial3D = _make_base_hero_mat("mat_unit_bone")
	bone.albedo_color = Color("#cdc5b8")
	bone.albedo_texture = _make_texture_from_image(bone_albedo_img)
	bone.metallic = 0.08
	bone.metallic_specular = 0.50
	bone.roughness = 0.66
	bone.roughness_texture = _make_texture_from_image(bone_rough_img)
	bone.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bone.normal_enabled = true
	bone.normal_texture = bone_nrm
	bone.normal_scale = 1.05
	bone.ao_enabled = true
	bone.ao_texture = bone.albedo_texture
	bone.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bone.ao_light_affect = 0.55
	bone.rim_enabled = true
	bone.rim = 0.28
	bone.rim_tint = 0.35
	bone.vertex_color_use_as_albedo = true
	_hero_mats["mat_unit_bone"] = bone

	# 4. Brushed steel/chrome hydraulic pistons, rods & joints
	var hyd_albedo_img: Image = _make_noise_image(4401, 0.028, FastNoiseLite.TYPE_PERLIN, target_sz, 3)
	var hyd_rough_img: Image = _make_noise_image(4402, 0.045, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, target_sz, 3)
	var hyd_nrm: ImageTexture = _make_normal_texture(4403, 0.036, FastNoiseLite.TYPE_PERLIN, target_sz, 2.2, 3)
	var hyd: StandardMaterial3D = _make_base_hero_mat("mat_unit_hydraulics")
	hyd.albedo_color = Color("#a2aab4")
	hyd.albedo_texture = _make_texture_from_image(hyd_albedo_img)
	hyd.metallic = 0.92
	hyd.metallic_specular = 0.90
	hyd.roughness = 0.30
	hyd.roughness_texture = _make_texture_from_image(hyd_rough_img)
	hyd.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	hyd.normal_enabled = true
	hyd.normal_texture = hyd_nrm
	hyd.normal_scale = 0.38
	hyd.ao_enabled = true
	hyd.ao_texture = hyd.albedo_texture
	hyd.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	hyd.ao_light_affect = 0.35
	hyd.rim_enabled = true
	hyd.rim = 0.48
	hyd.rim_tint = 0.60
	hyd.vertex_color_use_as_albedo = true
	_hero_mats["mat_unit_hydraulics"] = hyd

	# 5. Multi-layer glossy black optical lens glass
	var lens_nrm: ImageTexture = _make_normal_texture(4501, 0.015, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, target_sz, 1.0, 2)
	var lens: StandardMaterial3D = _make_base_hero_mat("mat_unit_optics_glass")
	lens.albedo_color = Color("#080a0e")
	lens.metallic = 0.35
	lens.metallic_specular = 1.0
	lens.roughness = 0.06
	lens.clearcoat_enabled = true
	lens.clearcoat = 1.0
	lens.clearcoat_roughness = 0.04
	lens.normal_enabled = true
	lens.normal_texture = lens_nrm
	lens.normal_scale = 0.12
	lens.rim_enabled = true
	lens.rim = 0.72
	lens.rim_tint = 0.75
	_hero_mats["mat_unit_optics_glass"] = lens

	# 6. Pulsing crimson optic slit & micro-sensors
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.resource_name = "mat_unit_optics_glow"
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	glow.albedo_color = Color("#ff1e1e")
	glow.roughness = 0.10
	glow.emission_enabled = true
	glow.emission = Color("#ff1010")
	glow.emission_energy_multiplier = 6.2
	_hero_mats["mat_unit_optics_glow"] = glow

	_apply_dynamic_params()


static func get_material(key: String) -> StandardMaterial3D:
	_ensure_baked()
	return _hero_mats.get(key, _hero_mats.get("mat_unit_armor")) as StandardMaterial3D


static func get_all_hero_materials() -> Array[StandardMaterial3D]:
	_ensure_baked()
	var out: Array[StandardMaterial3D] = []
	for k: Variant in _hero_mats.keys():
		var m: StandardMaterial3D = _hero_mats[k] as StandardMaterial3D
		if m != null:
			out.append(m)
	return out


static func set_pulse_energy(energy: float) -> void:
	_pulse_energy = clampf(energy, 0.0, 4.0)
	if not _hero_mats.is_empty():
		_apply_dynamic_params()


static func set_horror_stage(stage: float) -> void:
	_horror_stage = clampf(stage, 0.0, 1.0)
	if not _hero_mats.is_empty():
		_apply_dynamic_params()


static func _apply_dynamic_params() -> void:
	var bio: StandardMaterial3D = _hero_mats.get("mat_unit_biomech") as StandardMaterial3D
	if bio != null:
		bio.emission_energy_multiplier = clampf(0.18 + _pulse_energy * 0.45 + _horror_stage * 0.35, 0.10, 2.4)
	var armor: StandardMaterial3D = _hero_mats.get("mat_unit_armor") as StandardMaterial3D
	if armor != null:
		armor.albedo_color = Color("#5a5149").lerp(Color("#4a2622"), _horror_stage * 0.42)
	var glow: StandardMaterial3D = _hero_mats.get("mat_unit_optics_glow") as StandardMaterial3D
	if glow != null:
		glow.emission_energy_multiplier = clampf(4.6 + _pulse_energy * 1.1 + _horror_stage * 1.4, 3.0, 10.0)
