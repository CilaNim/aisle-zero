class_name SharedVisualProfile
extends RefCounted

const CRT_SHADER_PATH: String = "res://shaders/aisle_zero_crt.gdshader"
const CRT_MOBILE_SHADER_PATH: String = "res://shaders/aisle_zero_crt_mobile.gdshader"

static var _mobile_crt_tex_cache: ImageTexture = null


static func get_mobile_crt_texture() -> ImageTexture:
	if _mobile_crt_tex_cache != null:
		return _mobile_crt_tex_cache
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		var vy: float = (float(y) / float(sz - 1)) - 0.5
		var scan: float = 0.06 if (y % 2 == 0) else 0.0
		for x: int in range(sz):
			var vx: float = (float(x) / float(sz - 1)) - 0.5
			var dist: float = Vector2(vx * 1.18, vy * 1.02).length()
			var vig: float = clampf((dist - 0.36) / 0.48, 0.0, 1.0)
			vig = vig * vig * 0.58
			var a: float = clampf(vig + scan, 0.0, 0.68)
			img.set_pixel(x, y, Color(0.012, 0.016, 0.024, a))
	_mobile_crt_tex_cache = ImageTexture.create_from_image(img)
	return _mobile_crt_tex_cache

const AMBIENT_COLOR: Color = Color(0.0392157, 0.0588235, 0.0941176, 1.0)
const AMBIENT_ENERGY: float = 0.10
const TONEMAP_EXPOSURE: float = 1.05
const TONEMAP_AGX_CONTRAST: float = 1.24
const GLOW_INTENSITY: float = 0.48
const GLOW_BLOOM: float = 0.14
const GLOW_HDR_THRESHOLD: float = 1.05
const SHIFT01_FOG_COLOR: Color = Color("#0b1018")
const SHIFT01_FOG_DENSITY: float = 0.026


static func apply_shift_01_environment(env: Environment, is_mobile: bool, quality_preset: int) -> void:
	if env == null:
		return
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOR
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = TONEMAP_EXPOSURE
	env.tonemap_agx_contrast = TONEMAP_AGX_CONTRAST
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = (quality_preset >= 2) or (quality_preset == 1 and not is_mobile)
	env.glow_intensity = GLOW_INTENSITY
	env.glow_bloom = GLOW_BLOOM
	env.glow_hdr_threshold = GLOW_HDR_THRESHOLD
	env.fog_enabled = true
	env.fog_light_color = SHIFT01_FOG_COLOR
	env.fog_density = SHIFT01_FOG_DENSITY


static func get_crt_shader(is_mobile: bool, quality_preset: int) -> Shader:
	var path: String = CRT_MOBILE_SHADER_PATH if (is_mobile and quality_preset <= 1) else CRT_SHADER_PATH
	return load(path) as Shader


static func create_game_crt_material(is_mobile: bool, quality_preset: int, crt_enabled: bool = true) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = get_crt_shader(is_mobile, quality_preset)
	sm.set_shader_parameter("crt_enabled", crt_enabled)
	sm.set_shader_parameter("fast_mode", (quality_preset == 0) or (is_mobile and quality_preset <= 1))
	sm.set_shader_parameter("danger_pulse", 0.0)
	sm.set_shader_parameter("grain_strength", 0.032)
	sm.set_shader_parameter("dread_aberration", 0.0)
	sm.set_shader_parameter("signal_lost_amount", 0.0)
	return sm
