class_name VFXFactory
extends RefCounted

static var _soft_disc_tex: GradientTexture2D = null
static var _smoke_puff_tex: ImageTexture = null
static var _spark_streak_tex: ImageTexture = null


static func _is_mobile_ui() -> bool:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var gm: Node = (ml as SceneTree).root.get_node_or_null("GameManager")
		if gm != null and gm.has_method("is_mobile_ui"):
			return bool(gm.call("is_mobile_ui"))
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


static func get_soft_disc_texture() -> GradientTexture2D:
	if _soft_disc_tex != null:
		return _soft_disc_tex
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.42),
		Color(1.0, 1.0, 1.0, 0.08),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_soft_disc_tex = tex
	return _soft_disc_tex


static func get_smoke_puff_texture() -> ImageTexture:
	if _smoke_puff_tex != null:
		return _smoke_puff_tex
	var size: int = 128
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 4421
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.055
	noise.fractal_octaves = 4
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var nx: float = (float(x) - center) / center
			var ny: float = (float(y) - center) / center
			var dist: float = sqrt(nx * nx + ny * ny)
			var vig: float = clampf(1.0 - dist, 0.0, 1.0)
			vig = vig * vig
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var alpha: float = clampf(vig * (0.45 + 0.55 * n), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_smoke_puff_tex = ImageTexture.create_from_image(img)
	return _smoke_puff_tex


static func get_spark_streak_texture() -> ImageTexture:
	if _spark_streak_tex != null:
		return _spark_streak_tex
	var w: int = 16
	var h: int = 64
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx: float = (float(w) - 1.0) * 0.5
	var cy: float = (float(h) - 1.0) * 0.5
	for y: int in range(h):
		for x: int in range(w):
			var nx: float = absf(float(x) - cx) / cx
			var ny: float = absf(float(y) - cy) / cy
			var fx: float = clampf(1.0 - nx, 0.0, 1.0)
			var fy: float = clampf(1.0 - ny * ny, 0.0, 1.0)
			var alpha: float = fx * fx * fy
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_spark_streak_tex = ImageTexture.create_from_image(img)
	return _spark_streak_tex


static func _make_particle_material(
	tex: Texture2D,
	albedo: Color,
	fade_min: float,
	fade_max: float,
	billboard: bool = true,
	additive: bool = false
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = albedo
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = fade_min
	mat.distance_fade_max_distance = fade_max
	return mat


static func create_ambient_dust_particles() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "DustParticles"
	p.add_to_group("decor_particles")
	p.position = Vector3(0.0, 1.7, 0.0)
	p.amount = 16 if _is_mobile_ui() else 32
	p.lifetime = 5.5
	p.preprocess = 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 2.8
	pm.emission_ring_radius = 7.0
	pm.emission_ring_inner_radius = 2.0
	pm.gravity = Vector3(0.0, -0.018, 0.0)
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.07
	pm.scale_min = 0.015
	pm.scale_max = 0.035
	pm.color = Color(0.72, 0.75, 0.80, 0.12)
	p.process_material = pm

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = _make_particle_material(get_soft_disc_texture(), Color(0.72, 0.75, 0.80, 0.85), 1.6, 2.6, true, false)
	p.draw_pass_1 = quad
	return p


static func create_cold_vapor_particles() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "ColdVaporParticles"
	p.add_to_group("decor_particles")
	p.amount = 12 if _is_mobile_ui() else 20
	p.lifetime = 6.0
	p.preprocess = 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13.0, 0.25, 5.5)
	pm.gravity = Vector3(0.0, 0.03, 0.0)
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.24
	pm.scale_min = 0.9
	pm.scale_max = 2.1

	var fade_grad: Gradient = Gradient.new()
	fade_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	fade_grad.colors = PackedColorArray([
		Color(0.56, 0.64, 0.72, 0.0),
		Color(0.56, 0.64, 0.72, 0.14),
		Color(0.56, 0.64, 0.72, 0.10),
		Color(0.56, 0.64, 0.72, 0.0),
	])
	var color_ramp: GradientTexture1D = GradientTexture1D.new()
	color_ramp.gradient = fade_grad
	pm.color_ramp = color_ramp
	p.process_material = pm

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.2, 1.5)
	quad.material = _make_particle_material(get_smoke_puff_texture(), Color(0.75, 0.85, 0.95, 1.0), 1.6, 2.8, true, false)
	p.draw_pass_1 = quad
	return p


static func create_fuse_spark_burst() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "FuseSparks"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 16
	p.lifetime = 0.35
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.03, 0.12, 0.12)
	pm.direction = Vector3(1.0, 0.35, 0.0)
	pm.spread = 48.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 4.6
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	pm.scale_min = 0.75
	pm.scale_max = 1.25

	var spark_grad: Gradient = Gradient.new()
	spark_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	spark_grad.colors = PackedColorArray([
		Color(1.0, 0.70, 0.28, 1.0),
		Color(1.0, 0.27, 0.0, 0.85),
		Color(0.6, 0.08, 0.0, 0.0),
	])
	var color_ramp: GradientTexture1D = GradientTexture1D.new()
	color_ramp.gradient = spark_grad
	pm.color_ramp = color_ramp
	p.process_material = pm

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.015, 0.12)
	quad.material = _make_particle_material(get_spark_streak_texture(), Color(1.0, 0.85, 0.55, 0.95), 1.4, 2.4, false, true)
	p.draw_pass_1 = quad
	return p


static func create_valve_steam_particles() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "ValveSteam"
	p.emitting = false
	p.amount = 22
	p.lifetime = 1.4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.05
	# Emit sideways along +X perpendicular to player facing valve front (-Z)
	pm.direction = Vector3(1.0, 0.18, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0.0, 0.35, 0.0)

	var scale_curve: Curve = Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.15))
	scale_curve.add_point(Vector2(1.0, 0.85))
	var scale_tex: CurveTexture = CurveTexture.new()
	scale_tex.curve = scale_curve
	pm.scale_curve = scale_tex

	var steam_grad: Gradient = Gradient.new()
	steam_grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	steam_grad.colors = PackedColorArray([
		Color(0.56, 0.64, 0.72, 0.0),
		Color(0.56, 0.64, 0.72, 0.16),
		Color(0.56, 0.64, 0.72, 0.0),
	])
	var color_ramp: GradientTexture1D = GradientTexture1D.new()
	color_ramp.gradient = steam_grad
	pm.color_ramp = color_ramp
	p.process_material = pm

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = _make_particle_material(get_smoke_puff_texture(), Color(0.85, 0.90, 0.95, 1.0), 1.4, 2.4, true, false)
	p.draw_pass_1 = quad
	return p
