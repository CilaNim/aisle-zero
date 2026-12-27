class_name MonsterFaceBuilder
extends RefCounted


static func _make_part_mi(parent: Node3D, groups: Array[Dictionary], node_name: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MeshFactory.build_multi_surface_mesh(groups)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func _seg(parts: Array[Dictionary], p0: Vector3, p1: Vector3, r_top: float, r_bot: float, segs: int = 6) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.004:
		return
	var dir: Vector3 = diff / length
	var up: Vector3 = Vector3.UP
	var basis: Basis
	if absf(dir.dot(up)) > 0.995:
		basis = Basis.IDENTITY if dir.y > 0.0 else Basis(Vector3.RIGHT, PI)
	else:
		basis = Basis(Quaternion(up, dir))
	parts.append({
		"type": "cyl",
		"xform": Transform3D(basis, (p0 + p1) * 0.5),
		"top_r": r_top,
		"bot_r": r_bot,
		"height": length * 1.06,
		"segs": segs,
	})


static func build_head(torso_pivot: Node3D) -> Node3D:
	# Total MeshInstance3D under HeadPivot: EXACTLY 7 (keeps entire UNIT-00 <= 16 Draw Calls)
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.04, -0.08)
	torso_pivot.add_child(head_pivot)

	# 1. HeadSkullMesh: angular skull, fractured bone-gray mask, exposed flesh, gill slits, upper teeth, nape cables
	var skull_cara: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.24, 0.05), "size": Vector3(0.28, 0.36, 0.32)},
		{"pos": Vector3(0.0, 0.39, 0.01), "size": Vector3(0.26, 0.10, 0.30), "rot_deg": Vector3(12.0, 0.0, 0.0)},
		{"pos": Vector3(0.0, 0.21, 0.17), "size": Vector3(0.24, 0.30, 0.10), "rot_deg": Vector3(-8.0, 0.0, 0.0)},
		# Angular brow ridge overhangs creating deep shadowed sockets
		{"pos": Vector3(-0.082, 0.305, -0.135), "size": Vector3(0.145, 0.068, 0.11), "rot_deg": Vector3(16.0, 12.0, -14.0)},
		{"pos": Vector3(0.082, 0.298, -0.135), "size": Vector3(0.145, 0.068, 0.11), "rot_deg": Vector3(16.0, -12.0, 12.0)},
		# Sharp nasal bridge crest & sunken cheekbones
		{"pos": Vector3(0.0, 0.215, -0.155), "size": Vector3(0.036, 0.145, 0.085), "rot_deg": Vector3(-12.0, 0.0, 0.0)},
		{"pos": Vector3(-0.125, 0.145, -0.095), "size": Vector3(0.068, 0.085, 0.145), "rot_deg": Vector3(8.0, 18.0, -10.0)},
		{"pos": Vector3(0.125, 0.145, -0.095), "size": Vector3(0.068, 0.085, 0.145), "rot_deg": Vector3(8.0, -18.0, 10.0)},
	]
	# Asymmetrically fractured bone-gray industrial mask (right intact, left torn diagonally)
	var skull_mask: Array[Dictionary] = [
		{"pos": Vector3(0.072, 0.315, -0.152), "size": Vector3(0.155, 0.165, 0.032), "rot_deg": Vector3(6.0, -10.0, 6.0)},
		{"pos": Vector3(0.105, 0.175, -0.150), "size": Vector3(0.092, 0.175, 0.030), "rot_deg": Vector3(-4.0, -16.0, 10.0)},
		{"pos": Vector3(-0.042, 0.365, -0.148), "size": Vector3(0.115, 0.092, 0.030), "rot_deg": Vector3(10.0, 8.0, -18.0)},
		{"pos": Vector3(0.012, 0.238, -0.175), "size": Vector3(0.056, 0.105, 0.026), "rot_deg": Vector3(-10.0, 0.0, -8.0)},
	]
	# Exposed wet muscle fibers on torn left cheek, brow & dark inner throat
	var skull_tissue: Array[Dictionary] = [
		{"pos": Vector3(-0.072, 0.225, -0.126), "size": Vector3(0.12, 0.19, 0.045)},
		{"pos": Vector3(0.0, 0.092, -0.082), "size": Vector3(0.17, 0.11, 0.14)},
	]
	_seg(skull_tissue, Vector3(-0.118, 0.295, -0.125), Vector3(-0.068, 0.115, -0.138), 0.014, 0.010, 6)
	_seg(skull_tissue, Vector3(-0.085, 0.265, -0.132), Vector3(-0.122, 0.125, -0.105), 0.012, 0.010, 6)
	_seg(skull_tissue, Vector3(-0.048, 0.275, -0.135), Vector3(-0.045, 0.105, -0.135), 0.011, 0.009, 6)

	# Deep dark sockets, gill slits (3 pairs), skull bolts & 4 nape cables into shoulders
	var skull_trim: Array[Dictionary] = [
		{"pos": Vector3(-0.078, 0.225, -0.132), "size": Vector3(0.105, 0.088, 0.052)},
		{"pos": Vector3(0.078, 0.225, -0.132), "size": Vector3(0.105, 0.088, 0.052)},
	]
	for gi: int in range(3):
		var gy: float = 0.165 + float(gi) * 0.052
		for side: float in [-1.0, 1.0]:
			skull_trim.append({
				"pos": Vector3(side * 0.152, gy, 0.025 + float(gi) * 0.018),
				"size": Vector3(0.026, 0.020, 0.115),
				"rot_deg": Vector3(22.0, side * 8.0, 0.0),
			})
	for cx_n: float in [-0.095, -0.035, 0.035, 0.095]:
		_seg(skull_trim, Vector3(cx_n, 0.22, 0.205), Vector3(cx_n * 2.2, -0.18, 0.13), 0.014, 0.018, 6)

	# Steel mask clamps/pins & 8 uneven upper staple-teeth
	var skull_steel: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.115, 0.345, -0.162), "top_r": 0.012, "bot_r": 0.012, "height": 0.042, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 6},
		{"type": "cyl", "pos": Vector3(0.125, 0.195, -0.158), "top_r": 0.012, "bot_r": 0.012, "height": 0.042, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 6},
		{"type": "cyl", "pos": Vector3(-0.072, 0.355, -0.158), "top_r": 0.012, "bot_r": 0.012, "height": 0.042, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 6},
	]
	for ti: int in range(8):
		var tx: float = -0.098 + float(ti) * 0.028
		var t_len: float = 0.048 + (0.024 if (ti == 1 or ti == 6) else (0.012 if ti == 4 else 0.0))
		skull_steel.append({
			"type": "cyl",
			"pos": Vector3(tx, 0.078, -0.148),
			"top_r": 0.009,
			"bot_r": 0.002,
			"height": t_len,
			"rot_deg": Vector3(8.0, 0.0, float(ti - 3) * 3.8),
			"segs": 5,
		})

	_make_part_mi(head_pivot, [
		{"parts": skull_cara, "mat": "entity_biomech_carapace"},
		{"parts": skull_mask, "mat": "entity_face_mask"},
		{"parts": skull_tissue, "mat": "entity_wet_tissue"},
		{"parts": skull_trim, "mat": "dark_steel_trim"},
		{"parts": skull_steel, "mat": "rack_upright_steel"},
	], "HeadSkullMesh")

	# 2. EyeArrayPivot -> EyeMesh (1 sharp crimson slit in right socket + 2 dead asymmetrical wet lenses in left socket)
	var eye_array: Node3D = Node3D.new()
	eye_array.name = "EyeArrayPivot"
	eye_array.position = Vector3(0.0, 0.225, -0.148)
	head_pivot.add_child(eye_array)
	var eye_mi: MeshInstance3D = _make_part_mi(eye_array, [
		{"parts": [{"pos": Vector3(0.076, 0.004, -0.016), "size": Vector3(0.076, 0.024, 0.024), "rot_deg": Vector3(0.0, -8.0, -4.0)}], "mat": "entity_eye"},
		{"parts": [
			{"type": "sphere", "pos": Vector3(-0.078, 0.008, -0.012), "radius": 0.028},
			{"type": "sphere", "pos": Vector3(-0.048, -0.022, -0.014), "radius": 0.019},
		], "mat": "entity_face_lens"},
		{"parts": [
			{"type": "sphere", "pos": Vector3(-0.078, 0.008, -0.036), "radius": 0.009},
			{"type": "sphere", "pos": Vector3(-0.048, -0.022, -0.030), "radius": 0.006},
		], "mat": "entity_eye"},
	], "EyeMesh")
	eye_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 3 & 4. LeftEyelidPivot & RightEyelidPivot (rusted shutter eyelids over orbital sockets)
	for el: Dictionary in [
		{"pivot": "LeftEyelidPivot", "mesh": "LeftEyelidMesh", "x": -0.078, "rot_z": -6.0},
		{"pivot": "RightEyelidPivot", "mesh": "RightEyelidMesh", "x": 0.078, "rot_z": 6.0},
	]:
		var ep: Node3D = Node3D.new()
		ep.name = str(el["pivot"])
		ep.position = Vector3(float(el["x"]), 0.268, -0.158)
		head_pivot.add_child(ep)
		_make_part_mi(ep, [
			{"parts": [{"pos": Vector3(0.0, -0.024, -0.016), "size": Vector3(0.118, 0.056, 0.034), "rot_deg": Vector3(0.0, 0.0, float(el["rot_z"]))}], "mat": "rack_beam_orange_rust"},
			{"parts": [{"pos": Vector3(0.0, -0.046, -0.022), "size": Vector3(0.122, 0.014, 0.028), "rot_deg": Vector3(0.0, 0.0, float(el["rot_z"]))}], "mat": "dark_steel_trim"},
		], str(el["mesh"]))

	# 5. JawPivot -> JawMesh (split lower jaw + 10 jagged staple-teeth + inner crimson throat)
	var jaw_pivot: Node3D = Node3D.new()
	jaw_pivot.name = "JawPivot"
	jaw_pivot.position = Vector3(0.0, 0.058, -0.042)
	head_pivot.add_child(jaw_pivot)
	var jaw_teeth: Array[Dictionary] = []
	for ti: int in range(10):
		var tx: float = -0.099 + float(ti) * 0.022
		var t_len: float = 0.044 + (0.026 if (ti == 0 or ti == 4 or ti == 9) else (0.012 if (ti == 2 or ti == 7) else 0.0))
		jaw_teeth.append({
			"type": "cyl",
			"pos": Vector3(tx, 0.026, -0.146),
			"top_r": 0.002,
			"bot_r": 0.009,
			"height": t_len,
			"rot_deg": Vector3(-6.0, 0.0, float(ti - 4) * -3.5),
			"segs": 5,
		})
	_make_part_mi(jaw_pivot, [
		{"parts": [
			{"pos": Vector3(-0.062, -0.044, -0.088), "size": Vector3(0.095, 0.072, 0.165), "rot_deg": Vector3(0.0, 8.0, 0.0)},
			{"pos": Vector3(0.062, -0.044, -0.088), "size": Vector3(0.095, 0.072, 0.165), "rot_deg": Vector3(0.0, -8.0, 0.0)},
		], "mat": "entity_biomech_carapace"},
		{"parts": [{"pos": Vector3(0.0, -0.026, -0.098), "size": Vector3(0.115, 0.042, 0.125)}], "mat": "entity_wet_tissue"},
		{"parts": jaw_teeth, "mat": "rack_upright_steel"},
		{"parts": [{"pos": Vector3(0.0, -0.012, -0.132), "size": Vector3(0.088, 0.016, 0.042)}], "mat": "entity_eye"},
	], "JawMesh")

	# 6 & 7. LeftMandiblePivot & RightMandiblePivot (hinged side mandibles + wet cheek tendons)
	for md: Dictionary in [
		{"pivot": "LeftMandiblePivot", "mesh": "LeftMandibleMesh", "side": -1.0},
		{"pivot": "RightMandiblePivot", "mesh": "RightMandibleMesh", "side": 1.0},
	]:
		var side: float = float(md["side"])
		var mp: Node3D = Node3D.new()
		mp.name = str(md["pivot"])
		mp.position = Vector3(side * 0.118, 0.092, -0.082)
		head_pivot.add_child(mp)
		var m_cara: Array[Dictionary] = []
		var m_steel: Array[Dictionary] = []
		var m_tissue: Array[Dictionary] = []
		_seg(m_cara, Vector3.ZERO, Vector3(side * 0.042, -0.068, -0.095), 0.026, 0.018, 6)
		_seg(m_cara, Vector3(side * 0.042, -0.068, -0.095), Vector3(-side * 0.018, -0.082, -0.155), 0.018, 0.012, 6)
		_seg(m_steel, Vector3(side * 0.022, -0.072, -0.118), Vector3(-side * 0.042, -0.068, -0.168), 0.002, 0.011, 5)
		_seg(m_steel, Vector3(side * 0.006, -0.056, -0.105), Vector3(-side * 0.036, -0.052, -0.148), 0.002, 0.009, 5)
		_seg(m_tissue, Vector3(side * 0.012, 0.062, -0.035), Vector3(side * 0.026, -0.048, -0.088), 0.010, 0.008, 5)
		_make_part_mi(mp, [
			{"parts": m_cara, "mat": "entity_biomech_carapace"},
			{"parts": m_steel, "mat": "rack_upright_steel"},
			{"parts": m_tissue, "mat": "entity_wet_tissue"},
		], str(md["mesh"]))

	# Monster lights (strictly 0 shadows!)
	var eye_light: OmniLight3D = OmniLight3D.new()
	eye_light.name = "EyeLight"
	eye_light.position = Vector3(0.065, 0.225, -0.30)
	eye_light.light_color = Color("#ff1e1e")
	eye_light.light_energy = 1.85
	eye_light.omni_range = 4.2
	eye_light.shadow_enabled = false
	eye_light.distance_fade_enabled = true
	eye_light.distance_fade_begin = 20.0
	eye_light.distance_fade_length = 6.0
	head_pivot.add_child(eye_light)

	var eye_spot: SpotLight3D = SpotLight3D.new()
	eye_spot.name = "EyeSpotLight"
	eye_spot.position = Vector3(0.065, 0.225, -0.22)
	eye_spot.light_color = Color("#ff1818")
	eye_spot.light_energy = 3.4
	eye_spot.spot_range = 13.5
	eye_spot.spot_angle = 19.0
	eye_spot.spot_angle_attenuation = 1.8
	eye_spot.light_projector = LightProjectors.get_flashlight_gobo()
	eye_spot.shadow_enabled = false
	eye_spot.distance_fade_enabled = true
	eye_spot.distance_fade_begin = 20.0
	eye_spot.distance_fade_length = 6.0
	head_pivot.add_child(eye_spot)

	return head_pivot
