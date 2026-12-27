class_name LightProjectors
extends RefCounted

const TEX_SIZE: int = 256

static var _flashlight_tex: ImageTexture = null
static var _fluorescent_tex: ImageTexture = null
static var _cage_tex: ImageTexture = null


static func _lens_grain(x: int, y: int) -> float:
	var h: float = sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453
	var f: float = h - floor(h)
	return 0.94 + f * 0.08


static func get_flashlight_gobo() -> Texture2D:
	if _flashlight_tex != null:
		return _flashlight_tex
	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var half: float = (float(TEX_SIZE) - 1.0) * 0.5
	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var nx: float = (float(x) - half) / half
			var ny: float = (float(y) - half) / half
			var r: float = sqrt(nx * nx + ny * ny)
			# Multi-layer tactical Fresnel optics: tight hot core + Gaussian corona + subtle reflector ring + dirty glass micro-grain
			var core: float = exp(-pow(r / 0.14, 2.0)) * 0.88
			var corona: float = exp(-pow(r / 0.34, 2.0)) * 0.52
			var spill: float = clampf(1.0 - smoothstep_f(0.28, 0.98, r), 0.0, 1.0) * 0.28
			var refl_ring: float = exp(-pow((r - 0.37) / 0.032, 2.0)) * 0.11
			var rim_cut: float = 1.0 - smoothstep_f(0.84, 1.0, r)
			var grime: float = mix_f(1.0, _lens_grain(x, y), 0.55)
			var smudge: float = 0.95 + 0.05 * sin(nx * 9.0 + ny * 6.5) * cos(ny * 8.0 - nx * 4.5)
			var val: float = clampf((core + corona + spill + refl_ring) * rim_cut * grime * smudge, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val * 0.98, val * 0.93, 1.0))
	_flashlight_tex = ImageTexture.create_from_image(img)
	return _flashlight_tex


static func get_fluorescent_tube_gobo() -> Texture2D:
	if _fluorescent_tex != null:
		return _fluorescent_tex
	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var half: float = (float(TEX_SIZE) - 1.0) * 0.5
	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var nx: float = (float(x) - half) / half
			var ny: float = (float(y) - half) / half
			# Dual-tube industrial fixture projection with soft central divider & louver grid
			var fx: float = 1.0 - smoothstep_f(0.46, 0.96, absf(nx))
			var tube_a: float = exp(-pow((ny - 0.19) / 0.26, 2.0))
			var tube_b: float = exp(-pow((ny + 0.19) / 0.26, 2.0))
			var fy: float = clampf(tube_a + tube_b, 0.0, 1.0)
			var divider: float = 1.0 - 0.28 * exp(-pow(ny / 0.065, 2.0))
			var louver: float = 0.87 + 0.13 * cos(nx * PI * 7.0)
			var val: float = clampf(fx * fy * divider * louver, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	_fluorescent_tex = ImageTexture.create_from_image(img)
	return _fluorescent_tex


static func get_industrial_cage_gobo() -> Texture2D:
	if _cage_tex != null:
		return _cage_tex
	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var half: float = (float(TEX_SIZE) - 1.0) * 0.5
	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var nx: float = (float(x) - half) / half
			var ny: float = (float(y) - half) / half
			var r: float = sqrt(nx * nx + ny * ny)
			var cone: float = clampf(1.0 - smoothstep_f(0.24, 0.98, r), 0.0, 1.0)
			var angle: float = atan2(ny, nx)
			var spoke: float = absf(sin(angle * 3.0))
			var wire: float = smoothstep_f(0.035, 0.13, spoke) if r > 0.18 else 1.0
			var ring: float = 1.0 - 0.34 * exp(-pow((r - 0.56) / 0.04, 2.0))
			var val: float = clampf(cone * mix_f(0.62, 1.0, wire) * ring, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	_cage_tex = ImageTexture.create_from_image(img)
	return _cage_tex


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func mix_f(a: float, b: float, t: float) -> float:
	return a + (b - a) * t
