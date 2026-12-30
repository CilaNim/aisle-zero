class_name MonsterFaceBuilder
extends RefCounted


static func _make_hero_mi(parent: Node3D, groups: Array[Dictionary], node_name: String, cast_sh: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MonsterGeometryBuilder.get_or_build_hero_mesh("unit00_" + node_name, groups)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 22.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	parent.add_child(mi)
	return mi


static func _tube(parts: Array[Dictionary], p0: Vector3, p1: Vector3, p2: Vector3, r0: float, r1: float, col0: Color, col1: Color, len_s: int = 6, rad_s: int = 10) -> void:
	parts.append({
		"type": "smooth_tube",
		"p0": p0,
		"p1": p1,
		"p2": p2,
		"r0": r0,
		"r1": r1,
		"len_segs": len_s,
		"rad_segs": rad_s,
		"col0": col0,
		"col1": col1,
	})


static func build_head(torso_pivot: Node3D) -> Node3D:
	# Hero UNIT-00 Head: 4 MeshInstance3D (4 Draw Calls TOTAL), 0 shadow lights. Facing -Z (+X right, -X left).
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.00, -0.06)
	torso_pivot.add_child(head_pivot)

	var c_bone: Color = Color(0.96, 0.94, 0.89)
	var c_blood: Color = Color(0.46, 0.055, 0.06)
	var c_socket: Color = Color(0.05, 0.04, 0.04)
	var c_crack: Color = Color(0.16, 0.13, 0.12)
	var c_steel: Color = Color(0.56, 0.59, 0.63)
	var c_dark: Color = Color(0.18, 0.19, 0.21)

	# 1. HeadSkullMesh (1 DC: mat_unit_bone with vertex color tint)
	# 24x16 sculpted anatomical cranium + fractured left temple muscle fibers + nape cables + upper fangs
	var skull_parts: Array[Dictionary] = [
		{
			"type": "cranium",
			"pos": Vector3(0.0, 0.245, 0.015),
			"col_bone": c_bone,
			"col_blood": c_blood,
			"col_socket": c_socket,
			"col_crack": c_crack,
		},
		# Upper maxilla teeth ridge
		{"type": "beveled_plate", "pos": Vector3(0.0, 0.098, -0.118), "size": Vector3(0.158, 0.052, 0.088), "bevel": 0.012, "col": c_bone},
		# Steel optical aperture bezel around left camera-lens socket (-X)
		{"type": "cyl", "pos": Vector3(-0.070, 0.236, -0.136), "top_r": 0.044, "bot_r": 0.046, "height": 0.028, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 14, "col": c_steel},
		# Temple fixation pins & rivets
		{"type": "cyl", "pos": Vector3(-0.134, 0.285, -0.058), "top_r": 0.011, "bot_r": 0.011, "height": 0.042, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 8, "col": c_steel},
		{"type": "cyl", "pos": Vector3(0.128, 0.268, -0.072), "top_r": 0.010, "bot_r": 0.010, "height": 0.036, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 8, "col": c_steel},
	]
	# Exposed fibrous crimson muscle strands bridging the torn left temple (-X)
	_tube(skull_parts, Vector3(-0.136, 0.328, -0.068), Vector3(-0.142, 0.240, -0.082), Vector3(-0.105, 0.148, -0.096), 0.014, 0.010, c_blood, c_blood.darkened(0.2), 6, 8)
	_tube(skull_parts, Vector3(-0.122, 0.342, -0.014), Vector3(-0.134, 0.252, 0.008), Vector3(-0.122, 0.165, 0.036), 0.015, 0.011, c_blood, c_blood.darkened(0.2), 6, 8)
	# Neck tendons & rear hydraulic hoses anchoring skull into spine
	_tube(skull_parts, Vector3(-0.068, 0.155, 0.120), Vector3(-0.098, 0.045, 0.138), Vector3(-0.115, -0.075, 0.098), 0.018, 0.022, c_blood, c_blood.darkened(0.25), 6, 8)
	_tube(skull_parts, Vector3(0.068, 0.155, 0.120), Vector3(0.098, 0.045, 0.138), Vector3(0.115, -0.075, 0.098), 0.018, 0.022, c_blood, c_blood.darkened(0.25), 6, 8)
	for cx_n: float in [-0.082, -0.026, 0.026, 0.082]:
		_tube(skull_parts, Vector3(cx_n, 0.195, 0.165), Vector3(cx_n * 1.45, 0.035, 0.225), Vector3(cx_n * 1.95, -0.14, 0.130), 0.013, 0.016, c_dark, c_dark, 6, 8)
	# 8 sharp uneven upper fangs
	for ti: int in range(8):
		var tx: float = -0.070 + float(ti) * 0.020
		var t_len: float = 0.042 + (0.024 if (ti == 1 or ti == 6) else (0.010 if ti == 4 else 0.0))
		skull_parts.append({
			"type": "cyl",
			"pos": Vector3(tx, 0.062, -0.142),
			"top_r": 0.008,
			"bot_r": 0.002,
			"height": t_len,
			"rot_deg": Vector3(6.0, 0.0, float(ti - 3) * 3.2),
			"segs": 8,
			"col": c_bone if (ti == 1 or ti == 6) else c_steel,
		})

	_make_hero_mi(head_pivot, [{"parts": skull_parts, "mat": "mat_unit_bone"}], "HeadSkullMesh", true)

	# 2 & 3. EyeArrayPivot -> OpticsGlassMesh (1 DC: glossy clearcoat lenses) + EyeMesh (1 DC: crimson slit)
	var eye_array: Node3D = Node3D.new()
	eye_array.name = "EyeArrayPivot"
	eye_array.position = Vector3(0.0, 0.236, -0.144)
	head_pivot.add_child(eye_array)

	_make_hero_mi(eye_array, [{
		"parts": [
			{"type": "sphere", "pos": Vector3(-0.070, 0.002, -0.016), "radius": 0.029, "segs": 16, "rings": 10},
			{"type": "sphere", "pos": Vector3(-0.040, -0.018, -0.014), "radius": 0.015, "segs": 12, "rings": 8},
			{"type": "sphere", "pos": Vector3(-0.098, 0.019, -0.012), "radius": 0.013, "segs": 12, "rings": 8},
		],
		"mat": "mat_unit_optics_glass",
	}], "OpticsGlassMesh", false)

	_make_hero_mi(eye_array, [{
		"parts": [
			# Right socket (+X): piercing glowing crimson horizontal optical slit
			{"type": "beveled_plate", "pos": Vector3(0.072, 0.002, -0.014), "size": Vector3(0.076, 0.022, 0.022), "bevel": 0.006, "rot_deg": Vector3(0.0, -10.0, -3.0)},
			{"type": "sphere", "pos": Vector3(0.072, 0.002, -0.022), "radius": 0.016, "segs": 12, "rings": 8},
			# Subtle crimson pinpoint inside left satellite lenses
			{"type": "sphere", "pos": Vector3(-0.040, -0.018, -0.026), "radius": 0.004, "segs": 8, "rings": 6},
			{"type": "sphere", "pos": Vector3(-0.098, 0.019, -0.023), "radius": 0.004, "segs": 8, "rings": 6},
		],
		"mat": "mat_unit_optics_glow",
	}], "EyeMesh", false)

	# Keep eyelid pivots intact for EntityVisuals animation compatibility (0 extra Draw Calls)
	for el: Dictionary in [
		{"pivot": "LeftEyelidPivot", "x": -0.070},
		{"pivot": "RightEyelidPivot", "x": 0.072},
	]:
		var ep: Node3D = Node3D.new()
		ep.name = str(el["pivot"])
		ep.position = Vector3(float(el["x"]), 0.270, -0.156)
		head_pivot.add_child(ep)

	# 4. JawPivot -> JawMesh (1 DC: mat_unit_bone with vertex color tint)
	# Articulated split jaw + vocoder grille + jaw pistons + 10 teeth + 2 iconic upward-curving side fang-mandibles!
	var jaw_pivot: Node3D = Node3D.new()
	jaw_pivot.name = "JawPivot"
	jaw_pivot.position = Vector3(0.0, 0.056, -0.036)
	head_pivot.add_child(jaw_pivot)

	var jaw_parts: Array[Dictionary] = [
		{"type": "beveled_plate", "pos": Vector3(-0.055, -0.044, -0.078), "size": Vector3(0.080, 0.064, 0.156), "bevel": 0.012, "rot_deg": Vector3(0.0, 10.0, 0.0), "col": c_bone},
		{"type": "beveled_plate", "pos": Vector3(0.055, -0.044, -0.078), "size": Vector3(0.080, 0.064, 0.156), "bevel": 0.012, "rot_deg": Vector3(0.0, -10.0, 0.0), "col": c_bone},
		# Wet crimson inner mouth cavity & dark recessed vocoder grille
		{"type": "beveled_plate", "pos": Vector3(0.0, -0.024, -0.086), "size": Vector3(0.106, 0.038, 0.118), "bevel": 0.008, "col": c_blood},
		{"type": "beveled_plate", "pos": Vector3(0.0, -0.012, -0.118), "size": Vector3(0.072, 0.018, 0.034), "bevel": 0.004, "col": c_dark},
		# Twin metallic jaw hinge pistons
		{"type": "cyl", "pos": Vector3(-0.098, 0.012, -0.032), "top_r": 0.010, "bot_r": 0.012, "height": 0.115, "rot_deg": Vector3(14.0, 0.0, 0.0), "segs": 8, "col": c_steel},
		{"type": "cyl", "pos": Vector3(0.098, 0.012, -0.032), "top_r": 0.010, "bot_r": 0.012, "height": 0.115, "rot_deg": Vector3(14.0, 0.0, 0.0), "segs": 8, "col": c_steel},
	]
	# 10 sharp lower teeth
	for ti: int in range(10):
		var tx: float = -0.072 + float(ti) * 0.016
		var t_len: float = 0.038 + (0.026 if (ti == 1 or ti == 4 or ti == 8) else 0.0)
		jaw_parts.append({
			"type": "cyl",
			"pos": Vector3(tx, 0.020, -0.132),
			"top_r": 0.002,
			"bot_r": 0.007,
			"height": t_len,
			"rot_deg": Vector3(-5.0, 0.0, float(ti - 4) * -2.8),
			"segs": 7,
			"col": c_bone if (ti == 1 or ti == 8) else c_steel,
		})
	# Two iconic upward-sweeping curved side fang-mandibles merged cleanly into JawMesh
	for side: float in [-1.0, 1.0]:
		_tube(jaw_parts, Vector3(side * 0.104, 0.028, -0.032), Vector3(side * 0.168, -0.068, -0.096), Vector3(side * 0.172, -0.056, -0.152), 0.026, 0.019, c_dark, c_steel, 7, 10)
		_tube(jaw_parts, Vector3(side * 0.172, -0.056, -0.152), Vector3(side * 0.184, 0.018, -0.188), Vector3(side * 0.162, 0.098, -0.194), 0.018, 0.003, c_bone, c_bone.darkened(0.1), 7, 10)
		_tube(jaw_parts, Vector3(side * 0.096, 0.068, -0.044), Vector3(side * 0.122, 0.012, -0.064), Vector3(side * 0.134, -0.034, -0.088), 0.011, 0.008, c_blood, c_blood.darkened(0.2), 5, 8)

	_make_hero_mi(jaw_pivot, [{"parts": jaw_parts, "mat": "mat_unit_bone"}], "JawMesh", true)

	# Keep Mandible pivots intact for EntityVisuals animation compatibility
	for md: Dictionary in [
		{"pivot": "LeftMandiblePivot", "side": -1.0},
		{"pivot": "RightMandiblePivot", "side": 1.0},
	]:
		var mp: Node3D = Node3D.new()
		mp.name = str(md["pivot"])
		mp.position = Vector3(float(md["side"]) * 0.118, 0.094, -0.072)
		head_pivot.add_child(mp)

	# Monster lights (strictly 0 shadows!)
	var eye_light: OmniLight3D = OmniLight3D.new()
	eye_light.name = "EyeLight"
	eye_light.position = Vector3(0.068, 0.236, -0.29)
	eye_light.light_color = Color("#ff1e1e")
	eye_light.light_energy = 1.9
	eye_light.omni_range = 4.4
	eye_light.shadow_enabled = false
	eye_light.distance_fade_enabled = true
	eye_light.distance_fade_begin = 20.0
	eye_light.distance_fade_length = 6.0
	head_pivot.add_child(eye_light)

	var eye_spot: SpotLight3D = SpotLight3D.new()
	eye_spot.name = "EyeSpotLight"
	eye_spot.position = Vector3(0.068, 0.236, -0.22)
	eye_spot.light_color = Color("#ff1818")
	eye_spot.light_energy = 3.6
	eye_spot.spot_range = 14.0
	eye_spot.spot_angle = 19.0
	eye_spot.spot_angle_attenuation = 1.8
	eye_spot.light_projector = LightProjectors.get_flashlight_gobo()
	eye_spot.shadow_enabled = false
	eye_spot.distance_fade_enabled = true
	eye_spot.distance_fade_begin = 20.0
	eye_spot.distance_fade_length = 6.0
	head_pivot.add_child(eye_spot)

	return head_pivot
