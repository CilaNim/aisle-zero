class_name ORMTextureBaker
extends RefCounted

const TEX_SIZE: int = 256
const QUALITY_SIZES: Array[int] = [128, 256, 512]

const KINDS: Array[String] = [
	"concrete",
	"industrial_metal",
	"wood_cardboard",
	"biomech_flesh",
]

static var _cache: Dictionary = {}
static var texture_quality: int = 1


static func set_texture_quality(q: int) -> void:
	var clamped: int = clampi(q, 0, 2)
	if clamped == texture_quality and not _cache.is_empty():
		return
	texture_quality = clamped
	_cache.clear()
	prebake_all()
	ProceduralMaterials.refresh_orm_textures()


static func get_all_kinds() -> Array[String]:
	return KINDS.duplicate()


static func prebake_all() -> void:
	for k: String in KINDS:
		get_pair(k)


static func warm_up() -> void:
	prebake_all()


static func get_pair(kind: String) -> Dictionary:
	var canonical: String = kind if (kind in KINDS) else "concrete"
	if _cache.has(canonical):
		return _cache[canonical] as Dictionary
	var pair: Dictionary = _bake_pair(canonical)
	_cache[canonical] = pair
	return pair


static func get_orm(kind: String) -> ImageTexture:
	return get_pair(kind)["orm"] as ImageTexture


static func get_normal(kind: String) -> ImageTexture:
	return get_pair(kind)["normal"] as ImageTexture


static func _make_noise(seed_val: int, freq: float, ntype: FastNoiseLite.NoiseType, octaves: int = 4) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = ntype
	n.frequency = freq
	n.fractal_octaves = octaves
	n.fractal_lacunarity = 2.05
	n.fractal_gain = 0.52
	return n


static func _bake_pair(kind: String) -> Dictionary:
	var base_sz: int = QUALITY_SIZES[clampi(texture_quality, 0, 2)]
	var tex_sz: int = mini(512, base_sz * 2) if (kind == "biomech_flesh" and texture_quality >= 1) else base_sz
	var seed_base: int = 4401
	var freq_a: float = 0.055
	var freq_b: float = 0.12
	var ntype_a: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var ntype_b: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_CELLULAR
	var bump_strength: float = 4.5
	var ao_lo: float = 0.58
	var rough_lo: float = 0.42
	var rough_hi: float = 0.90
	var metal_gain: float = 0.18

	match kind:
		"concrete":
			seed_base = 4401
			freq_a = 0.048
			freq_b = 0.145
			ntype_a = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			ntype_b = FastNoiseLite.TYPE_CELLULAR
			bump_strength = 5.2
			ao_lo = 0.56
			rough_lo = 0.54
			rough_hi = 0.94
			metal_gain = 0.12
		"industrial_metal":
			seed_base = 5507
			freq_a = 0.068
			freq_b = 0.185
			ntype_a = FastNoiseLite.TYPE_PERLIN
			ntype_b = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			bump_strength = 4.8
			ao_lo = 0.52
			rough_lo = 0.30
			rough_hi = 0.78
			metal_gain = 0.72
		"wood_cardboard":
			seed_base = 6619
			freq_a = 0.040
			freq_b = 0.160
			ntype_a = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			ntype_b = FastNoiseLite.TYPE_PERLIN
			bump_strength = 3.8
			ao_lo = 0.62
			rough_lo = 0.68
			rough_hi = 0.96
			metal_gain = 0.04
		"biomech_flesh":
			seed_base = 7723
			freq_a = 0.072
			freq_b = 0.155
			ntype_a = FastNoiseLite.TYPE_CELLULAR
			ntype_b = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			bump_strength = 6.2
			ao_lo = 0.42
			rough_lo = 0.14
			rough_hi = 0.72
			metal_gain = 0.48

	var na: FastNoiseLite = _make_noise(seed_base, freq_a, ntype_a, 4)
	var nb: FastNoiseLite = _make_noise(seed_base + 313, freq_b, ntype_b, 3)

	var img_a: Image = na.get_seamless_image(tex_sz, tex_sz, false, false, 0.15)
	var img_b: Image = nb.get_seamless_image(tex_sz, tex_sz, false, false, 0.15)

	var orm_img: Image = Image.create(tex_sz, tex_sz, false, Image.FORMAT_RGBA8)
	var height_img: Image = Image.create(tex_sz, tex_sz, false, Image.FORMAT_L8)

	for y: int in range(tex_sz):
		for x: int in range(tex_sz):
			var va: float = img_a.get_pixel(x, y).r
			var vb: float = img_b.get_pixel(x, y).r
			var pore: float = va * 0.62 + vb * 0.38
			var streak: float = 0.0
			if kind == "industrial_metal":
				streak = sin(float(x) * 0.196 + va * 3.2) * 0.5 + 0.5
				pore = clampf(pore * 0.74 + streak * 0.26, 0.0, 1.0)
			elif kind == "wood_cardboard":
				streak = sin(float(y) * 0.36 + va * 5.0) * 0.5 + 0.5
				pore = clampf(pore * 0.55 + streak * 0.45, 0.0, 1.0)
			elif kind == "biomech_flesh":
				var ridge: float = 1.0 - absf(vb * 2.0 - 1.0)
				pore = clampf(va * 0.48 + ridge * 0.52, 0.0, 1.0)

			var ao_v: float = clampf(lerpf(ao_lo, 1.0, pore), 0.0, 1.0)
			var rough_v: float = clampf(lerpf(rough_hi, rough_lo, pore * 0.8 + vb * 0.2), 0.05, 1.0)
			var metal_v: float = clampf(metal_gain * lerpf(0.55, 1.25, vb), 0.0, 1.0)
			var height_v: float = clampf(pore, 0.0, 1.0)
			orm_img.set_pixel(x, y, Color(ao_v, rough_v, metal_v, height_v))
			height_img.set_pixel(x, y, Color(height_v, height_v, height_v, 1.0))

	orm_img.generate_mipmaps()
	if OS.has_feature("android") or OS.has_feature("ios"):
		orm_img.compress(Image.COMPRESS_ETC2)
	var orm_tex: ImageTexture = ImageTexture.create_from_image(orm_img)

	height_img.bump_map_to_normal_map(bump_strength)
	height_img.generate_mipmaps()
	if OS.has_feature("android") or OS.has_feature("ios"):
		height_img.compress(Image.COMPRESS_ETC2)
	var nrm_tex: ImageTexture = ImageTexture.create_from_image(height_img)

	# Release temporary CPU Image buffers immediately after GPU upload
	img_a = null
	img_b = null
	orm_img = null
	height_img = null

	return {
		"orm": orm_tex,
		"normal": nrm_tex,
	}
