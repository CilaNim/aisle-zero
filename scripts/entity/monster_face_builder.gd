class_name MonsterFaceBuilder
extends RefCounted


static func _make_part_mi(parent: Node3D, groups: Array[Dictionary], node_name: String, cast_sh: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MeshFactory.build_multi_surface_mesh(groups)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	# Strictly 7 MeshInstance3D under HeadPivot, 0 shadow lights. Facing -Z (+X = right, -X = left).
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.00, -0.06)
	torso_pivot.add_child(head_pivot)

	# 1. HeadSkullMesh: cracked bone-ivory skull, torn left temple exposing crimson muscle, upper teeth, nape cables
	var skull_bone: Array[Dictionary] = [
		# Smooth rounded elongated cranium dome (dirty bone-ivory)
		{"type": "sphere", "pos": Vector3(0.0, 0.255, 0.025), "radius": 0.162},
		{"pos": Vector3(0.0, 0.255, 0.075), "size": Vector3(0.275, 0.295, 0.235)},
		# Angular brow & intact right cheek/maxilla
		{"pos": Vector3(0.078, 0.292, -0.118), "size": Vector3(0.145, 0.074, 0.112), "rot_deg": Vector3(14.0, -14.0, 10.0)},
		{"pos": Vector3(0.032, 0.342, -0.112), "size": Vector3(0.195, 0.105, 0.118), "rot_deg": Vector3(22.0, -6.0, 4.0)},
		{"pos": Vector3(0.098, 0.168, -0.105), "size": Vector3(0.105, 0.115, 0.135), "rot_deg": Vector3(-4.0, -16.0, 8.0)},
		# Narrow cheekbone & upper maxilla teeth ridge
		{"pos": Vector3(-0.088, 0.148, -0.098), "size": Vector3(0.082, 0.068, 0.118), "rot_deg": Vector3(6.0, 18.0, -8.0)},
		{"pos": Vector3(0.0, 0.105, -0.132), "size": Vector3(0.175, 0.056, 0.092)},
		# Partial broken left brow edge framing the torn temple cavity
		{"pos": Vector3(-0.072, 0.285, -0.125), "size": Vector3(0.092, 0.054, 0.096), "rot_deg": Vector3(16.0, 16.0, -18.0)},
		# Nasal bridge bone
		{"pos": Vector3(0.0, 0.215, -0.148), "size": Vector3(0.038, 0.125, 0.065), "rot_deg": Vector3(-14.0, 0.0, 0.0)},
		# Occipital skull plates tapering to nape
		{"pos": Vector3(0.0, 0.175, 0.155), "size": Vector3(0.245, 0.205, 0.115), "rot_deg": Vector3(-18.0, 0.0, 0.0)},
	]

	# Exposed wet dark-crimson muscle fibers at torn left temple (-X) & throat
	var skull_tissue: Array[Dictionary] = [
		{"pos": Vector3(-0.102, 0.268, -0.032), "size": Vector3(0.112, 0.165, 0.165), "rot_deg": Vector3(10.0, 18.0, -14.0)},
		{"pos": Vector3(0.0, 0.082, -0.058), "size": Vector3(0.165, 0.115, 0.145)},
	]
	_seg(skull_tissue, Vector3(-0.145, 0.325, -0.078), Vector3(-0.112, 0.148, -0.098), 0.015, 0.011, 6)
	_seg(skull_tissue, Vector3(-0.125, 0.345, -0.018), Vector3(-0.132, 0.162, 0.035), 0.016, 0.012, 6)
	_seg(skull_tissue, Vector3(-0.112, 0.305, -0.105), Vector3(-0.072, 0.138, -0.122), 0.013, 0.010, 6)
	# Rear neck tendon cords anchoring into nape
	_seg(skull_tissue, Vector3(-0.068, 0.155, 0.135), Vector3(-0.115, -0.065, 0.105), 0.018, 0.022, 6)
	_seg(skull_tissue, Vector3(0.068, 0.155, 0.135), Vector3(0.115, -0.065, 0.105), 0.018, 0.022, 6)

	# Deep dark sockets, sunken nasal cavity, jagged skull crack seams & nape hydraulic hoses
	var skull_trim: Array[Dictionary] = [
		# Right & left deep eye sockets
		{"pos": Vector3(0.076, 0.222, -0.126), "size": Vector3(0.098, 0.084, 0.056)},
		{"pos": Vector3(-0.076, 0.222, -0.126), "size": Vector3(0.098, 0.086, 0.056)},
		# Dark inverted-heart nasal cavity
		{"pos": Vector3(0.0, 0.158, -0.148), "size": Vector3(0.044, 0.056, 0.044), "rot_deg": Vector3(0.0, 0.0, 45.0)},
		# Jagged fracture seams across forehead & back skull
		{"pos": Vector3(-0.018, 0.335, -0.145), "size": Vector3(0.010, 0.105, 0.024), "rot_deg": Vector3(12.0, 0.0, -28.0)},
		{"pos": Vector3(0.048, 0.305, 0.165), "size": Vector3(0.012, 0.145, 0.022), "rot_deg": Vector3(-16.0, 0.0, 32.0)},
		{"pos": Vector3(-0.065, 0.255, 0.168), "size": Vector3(0.012, 0.115, 0.022), "rot_deg": Vector3(-12.0, 0.0, -24.0)},
	]
	for cx_n: float in [-0.088, -0.028, 0.028, 0.088]:
		_seg(skull_trim, Vector3(cx_n, 0.195, 0.195), Vector3(cx_n * 2.0, -0.14, 0.135), 0.013, 0.017, 6)

	# Chrome temple pins, riveted skull bolts & 8 sharp uneven upper teeth
	var skull_chrome: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(-0.138, 0.295, -0.072), "top_r": 0.011, "bot_r": 0.011, "height": 0.044, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 6},
		{"type": "cyl", "pos": Vector3(-0.122, 0.195, -0.095), "top_r": 0.010, "bot_r": 0.010, "height": 0.042, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 6},
		{"type": "cyl", "pos": Vector3(0.128, 0.265, -0.098), "top_r": 0.011, "bot_r": 0.011, "height": 0.036, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 6},
		# Steel optical frame bezel around left camera-lens socket
		{"type": "cyl", "pos": Vector3(-0.076, 0.222, -0.146), "top_r": 0.042, "bot_r": 0.044, "height": 0.026, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
	]
	for ti: int in range(8):
		var tx: float = -0.078 + float(ti) * 0.022
		var t_len: float = 0.042 + (0.022 if (ti == 1 or ti == 6) else (0.010 if ti == 4 else 0.0))
		skull_chrome.append({
			"type": "cyl",
			"pos": Vector3(tx, 0.068, -0.148),
			"top_r": 0.008,
			"bot_r": 0.002,
			"height": t_len,
			"rot_deg": Vector3(6.0, 0.0, float(ti - 3) * 3.5),
			"segs": 5,
		})

	_make_part_mi(head_pivot, [
		{"parts": skull_bone, "mat": "entity_face_mask"},
		{"parts": skull_tissue, "mat": "entity_wet_tissue"},
		{"parts": skull_trim, "mat": "dark_steel_trim"},
		{"parts": skull_chrome, "mat": "entity_chrome_piston"},
	], "HeadSkullMesh", true)

	# 2. EyeArrayPivot -> EyeMesh: right glowing crimson slit (+X), left cluster of 3 black glossy lenses (-X)
	var eye_array: Node3D = Node3D.new()
	eye_array.name = "EyeArrayPivot"
	eye_array.position = Vector3(0.0, 0.222, -0.142)
	head_pivot.add_child(eye_array)
	_make_part_mi(eye_array, [
		# Right socket (+X): razor-sharp glowing crimson horizontal optical slit
		{"parts": [
			{"pos": Vector3(0.076, 0.002, -0.016), "size": Vector3(0.078, 0.022, 0.022), "rot_deg": Vector3(0.0, -10.0, -3.0)},
			{"type": "sphere", "pos": Vector3(0.076, 0.002, -0.024), "radius": 0.015},
		], "mat": "entity_eye"},
		# Left socket (-X): cluster of 3 glossy black camera lenses (1 large central + 2 side micro-lenses)
		{"parts": [
			{"type": "sphere", "pos": Vector3(-0.076, 0.004, -0.018), "radius": 0.029},
			{"type": "sphere", "pos": Vector3(-0.044, -0.018, -0.016), "radius": 0.015},
			{"type": "sphere", "pos": Vector3(-0.104, 0.020, -0.014), "radius": 0.013},
		], "mat": "entity_face_lens"},
		# Chrome micro-bezels framing the left lens cluster
		{"parts": [
			{"type": "cyl", "pos": Vector3(-0.076, 0.004, -0.015), "top_r": 0.032, "bot_r": 0.034, "height": 0.018, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
			{"type": "cyl", "pos": Vector3(-0.044, -0.018, -0.014), "top_r": 0.018, "bot_r": 0.018, "height": 0.014, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 8},
			{"type": "cyl", "pos": Vector3(-0.104, 0.020, -0.012), "top_r": 0.016, "bot_r": 0.016, "height": 0.014, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 8},
		], "mat": "entity_chrome_piston"},
	], "EyeMesh", false)

	# 3 & 4. LeftEyelidPivot & RightEyelidPivot (dark forged shutter lids)
	for el: Dictionary in [
		{"pivot": "LeftEyelidPivot", "mesh": "LeftEyelidMesh", "x": -0.076, "rot_z": -6.0},
		{"pivot": "RightEyelidPivot", "mesh": "RightEyelidMesh", "x": 0.076, "rot_z": 6.0},
	]:
		var ep: Node3D = Node3D.new()
		ep.name = str(el["pivot"])
		ep.position = Vector3(float(el["x"]), 0.264, -0.156)
		head_pivot.add_child(ep)
		_make_part_mi(ep, [
			{"parts": [{"pos": Vector3(0.0, -0.022, -0.014), "size": Vector3(0.112, 0.048, 0.028), "rot_deg": Vector3(0.0, 0.0, float(el["rot_z"]))}], "mat": "entity_biomech_carapace"},
			{"parts": [{"pos": Vector3(0.0, -0.042, -0.020), "size": Vector3(0.116, 0.012, 0.026), "rot_deg": Vector3(0.0, 0.0, float(el["rot_z"]))}], "mat": "dark_steel_trim"},
		], str(el["mesh"]), false)

	# 5. JawPivot -> JawMesh: hinged split bone/steel lower jaw + sharp uneven teeth + wet crimson inner mouth
	var jaw_pivot: Node3D = Node3D.new()
	jaw_pivot.name = "JawPivot"
	jaw_pivot.position = Vector3(0.0, 0.056, -0.036)
	head_pivot.add_child(jaw_pivot)
	var jaw_teeth: Array[Dictionary] = []
	for ti: int in range(8):
		var tx: float = -0.077 + float(ti) * 0.022
		var t_len: float = 0.042 + (0.028 if (ti == 0 or ti == 3 or ti == 7) else (0.012 if ti == 5 else 0.0))
		jaw_teeth.append({
			"type": "cyl",
			"pos": Vector3(tx, 0.024, -0.138),
			"top_r": 0.002,
			"bot_r": 0.008,
			"height": t_len,
			"rot_deg": Vector3(-5.0, 0.0, float(ti - 3) * -3.2),
			"segs": 5,
		})
	_make_part_mi(jaw_pivot, [
		{"parts": [
			{"pos": Vector3(-0.058, -0.046, -0.082), "size": Vector3(0.086, 0.068, 0.162), "rot_deg": Vector3(0.0, 10.0, 0.0)},
			{"pos": Vector3(0.058, -0.046, -0.082), "size": Vector3(0.086, 0.068, 0.162), "rot_deg": Vector3(0.0, -10.0, 0.0)},
		], "mat": "entity_face_mask"},
		{"parts": [{"pos": Vector3(0.0, -0.024, -0.092), "size": Vector3(0.112, 0.040, 0.122)}], "mat": "entity_wet_tissue"},
		{"parts": jaw_teeth, "mat": "entity_chrome_piston"},
		{"parts": [{"pos": Vector3(0.0, -0.010, -0.124), "size": Vector3(0.072, 0.016, 0.036)}], "mat": "entity_eye"},
	], "JawMesh", true)

	# 6 & 7. LeftMandiblePivot & RightMandiblePivot: two iconic large upward-curving side fang-mandibles
	for md: Dictionary in [
		{"pivot": "LeftMandiblePivot", "mesh": "LeftMandibleMesh", "side": -1.0},
		{"pivot": "RightMandiblePivot", "mesh": "RightMandibleMesh", "side": 1.0},
	]:
		var side: float = float(md["side"])
		var mp: Node3D = Node3D.new()
		mp.name = str(md["pivot"])
		mp.position = Vector3(side * 0.118, 0.094, -0.072)
		head_pivot.add_child(mp)
		var m_cara: Array[Dictionary] = []
		var m_bone: Array[Dictionary] = []
		var m_tissue: Array[Dictionary] = []
		# Sweeps down-and-out from cheek hinge, then curves sharply UPWARD into a tusk-like fang
		_seg(m_cara, Vector3.ZERO, Vector3(side * 0.052, -0.088, -0.056), 0.026, 0.022, 6)
		_seg(m_cara, Vector3(side * 0.052, -0.088, -0.056), Vector3(side * 0.068, -0.112, -0.112), 0.022, 0.018, 6)
		_seg(m_bone, Vector3(side * 0.068, -0.112, -0.112), Vector3(side * 0.076, -0.036, -0.152), 0.011, 0.018, 6)
		_seg(m_bone, Vector3(side * 0.076, -0.036, -0.152), Vector3(side * 0.064, 0.048, -0.168), 0.002, 0.011, 5)
		# Wet crimson cheek tendons spanning jaw corner to temple
		_seg(m_tissue, Vector3(-side * 0.008, 0.052, -0.016), Vector3(side * 0.032, -0.068, -0.048), 0.010, 0.008, 5)
		_make_part_mi(mp, [
			{"parts": m_cara, "mat": "entity_biomech_carapace"},
			{"parts": m_bone, "mat": "entity_face_mask"},
			{"parts": m_tissue, "mat": "entity_wet_tissue"},
		], str(md["mesh"]), false)

	# Monster lights (strictly 0 shadows!)
	var eye_light: OmniLight3D = OmniLight3D.new()
	eye_light.name = "EyeLight"
	eye_light.position = Vector3(0.068, 0.222, -0.29)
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
	eye_spot.position = Vector3(0.068, 0.222, -0.22)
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
