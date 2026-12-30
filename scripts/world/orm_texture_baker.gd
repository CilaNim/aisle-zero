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
static var bake_count: int = 0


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


static func get_expected_cache_keys() -> Array[String]:
	var keys: Array[String] = []
	for k: String in KINDS:
		keys.append("orm_%s_orm" % k)
		keys.append("orm_%s_nrm" % k)
	return keys


static func is_fully_uploaded() -> bool:
	for k: String in KINDS:
		if not _cache.has(k):
			return false
	return true


static func get_resolution_for_quality(q: int) -> int:
	return QUALITY_SIZES[clampi(q, 0, 2)]


static func prebake_all() -> void:
	for k: String in KINDS:
		get_pair(k)


static func warm_up() -> void:
	prebake_all()


static func get_pair(kind: String) -> Dictionary:
	var canonical: String = kind if (kind in KINDS) else "concrete"
	if _cache.has(canonical):
		return _cache[canonical] as Dictionary
	var raw: Dictionary = bake_kind_cpu(canonical, texture_quality)
	return upload_kind_to_cache(canonical, raw)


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


# Thread-safe CPU phase: safe to invoke from WorkerThreadPool (NO RenderingServer/SceneTree calls!)
static func bake_raw_images_cpu(q: int) -> Dictionary:
	var out: Dictionary = {}
	for k: String in KINDS:
		var pair: Dictionary = bake_kind_cpu(k, q)
		out["orm_%s_orm" % k] = pair["orm_img"]
		out["orm_%s_nrm" % k] = pair["nrm_img"]
	return out


# Thread-safe CPU phase for a single kind. Uses fast PackedByteArray writes.
static func bake_kind_cpu(kind: String, q: int) -> Dictionary:
	bake_count += 1
	var base_sz: int = QUALITY_SIZES[clampi(q, 0, 2)]
	var tex_sz: int = mini(512, base_sz * 2) if (kind == "biomech_flesh" and q >= 1) else base_sz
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
	var da: PackedByteArray = img_a.get_data()
	var db: PackedByteArray = img_b.get_data()
	var px_count: int = tex_sz * tex_sz
	var orm_bytes: PackedByteArray = PackedByteArray()
	orm_bytes.resize(px_count * 4)
	var h_bytes: PackedByteArray = PackedByteArray()
	h_bytes.resize(px_count)
	var inv_255: float = 1.0 / 255.0

	var is_metal: bool = (kind == "industrial_metal")
	var is_wood: bool = (kind == "wood_cardboard")
	var is_bio: bool = (kind == "biomech_flesh")

	for y: int in range(tex_sz):
		var row_off: int = y * tex_sz
		var wood_sin: float = float(y) * 0.36
		for x: int in range(tex_sz):
			var idx: int = row_off + x
			var va: float = float(da[idx]) * inv_255
			var vb: float = float(db[idx]) * inv_255
			var pore: float = va * 0.62 + vb * 0.38
			if is_metal:
				var streak: float = sin(float(x) * 0.196 + va * 3.2) * 0.5 + 0.5
				pore = clampf(pore * 0.74 + streak * 0.26, 0.0, 1.0)
			elif is_wood:
				var streak_w: float = sin(wood_sin + va * 5.0) * 0.5 + 0.5
				pore = clampf(pore * 0.55 + streak_w * 0.45, 0.0, 1.0)
			elif is_bio:
				var ridge: float = 1.0 - absf(vb * 2.0 - 1.0)
				pore = clampf(va * 0.48 + ridge * 0.52, 0.0, 1.0)

			var ao_v: float = clampf(lerpf(ao_lo, 1.0, pore), 0.0, 1.0)
			var rough_v: float = clampf(lerpf(rough_hi, rough_lo, pore * 0.8 + vb * 0.2), 0.05, 1.0)
			var metal_v: float = clampf(metal_gain * lerpf(0.55, 1.25, vb), 0.0, 1.0)
			var o4: int = idx * 4
			orm_bytes[o4] = int(ao_v * 255.0)
			orm_bytes[o4 + 1] = int(rough_v * 255.0)
			orm_bytes[o4 + 2] = int(metal_v * 255.0)
			orm_bytes[o4 + 3] = int(pore * 255.0)
			h_bytes[idx] = orm_bytes[o4 + 3]

	var orm_img: Image = Image.create_from_data(tex_sz, tex_sz, false, Image.FORMAT_RGBA8, orm_bytes)
	orm_img.generate_mipmaps()
	if OS.has_feature("android") or OS.has_feature("ios"):
		orm_img.compress(Image.COMPRESS_ETC2)

	var nrm_img: Image = Image.create_from_data(tex_sz, tex_sz, false, Image.FORMAT_L8, h_bytes)
	nrm_img.bump_map_to_normal_map(bump_strength)
	nrm_img.generate_mipmaps()
	if OS.has_feature("android") or OS.has_feature("ios"):
		nrm_img.compress(Image.COMPRESS_ETC2)

	return {
		"orm_img": orm_img,
		"nrm_img": nrm_img,
	}


# Main-thread GPU upload phase: creates ImageTextures & frees CPU Image references
static func upload_kind_to_cache(kind: String, raw_pair: Dictionary) -> Dictionary:
	var orm_img: Image = raw_pair.get("orm_img") as Image
	var nrm_img: Image = raw_pair.get("nrm_img") as Image
	var orm_tex: ImageTexture = ImageTexture.create_from_image(orm_img) if orm_img != null else null
	var nrm_tex: ImageTexture = ImageTexture.create_from_image(nrm_img) if nrm_img != null else null
	var pair: Dictionary = {
		"orm": orm_tex,
		"normal": nrm_tex,
	}
	_cache[kind] = pair
	raw_pair.clear()
	return pair


static func upload_kind_from_flat_dict(kind: String, raw_images: Dictionary) -> bool:
	var k_orm: String = "orm_%s_orm" % kind
	var k_nrm: String = "orm_%s_nrm" % kind
	if not raw_images.has(k_orm) or not raw_images.has(k_nrm):
		return false
	var orm_img: Image = raw_images[k_orm] as Image
	var nrm_img: Image = raw_images[k_nrm] as Image
	if orm_img == null or nrm_img == null:
		return false
	var orm_tex: ImageTexture = ImageTexture.create_from_image(orm_img)
	var nrm_tex: ImageTexture = ImageTexture.create_from_image(nrm_img)
	_cache[kind] = {"orm": orm_tex, "normal": nrm_tex}
	raw_images.erase(k_orm)
	raw_images.erase(k_nrm)
	return true
