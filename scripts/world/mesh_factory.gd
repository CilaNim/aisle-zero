class_name MeshFactory
extends RefCounted

const MODELS_DIR: String = "res://assets/models/"

static var _rack_metal_cache: Dictionary = {}
static var _rack_trim_cache: Dictionary = {}
static var _pallet_mesh_cache: ArrayMesh = null
static var _decor_crate_mesh_cache: ArrayMesh = null
static var _plastic_crate_mesh_cache: ArrayMesh = null
static var _drum_mesh_cache: ArrayMesh = null
static var _ibeam_col_cache: ArrayMesh = null
static var _ceiling_truss_cache: Dictionary = {}
static var _cable_tray_cache: Dictionary = {}
static var _flanged_pipe_cache: Dictionary = {}
static var _lamp_fixture_cache: ArrayMesh = null
static var _bollard_cache: ArrayMesh = null
static var _floor_grate_cache: ArrayMesh = null
static var _wall_conduit_cache: ArrayMesh = null
static var _overhead_duct_cache: Dictionary = {}
static var _extinguisher_cache: ArrayMesh = null
static var _pallet_jack_cache: ArrayMesh = null
static var _zone_props_cache: Dictionary = {}
static var _debris_chunk_cache: ArrayMesh = null
static var _hanging_cable_cache: ArrayMesh = null
static var _claw_mark_cache: ArrayMesh = null
static var _bio_vein_cache: ArrayMesh = null
static var _hazard_debris_cache: ArrayMesh = null
static var _crawlway_frame_cache: ArrayMesh = null
static var _light_breaker_cache: ArrayMesh = null
static var _signal_tap_cache: ArrayMesh = null
static var _mag_lock_safe_cache: ArrayMesh = null
static var _keycard_cache: ArrayMesh = null
static var _bio_canister_cache: ArrayMesh = null
static var _black_box_wipe_cache: ArrayMesh = null
static var _cargo_receiver_cache: ArrayMesh = null
static var _cryo_air_station_cache: ArrayMesh = null
static var _optical_relay_cache: ArrayMesh = null


static func _try_load_glb(model_name: String) -> Node3D:
	var glb_path: String = MODELS_DIR + model_name + ".glb"
	if not FileAccess.file_exists(glb_path) or not ResourceLoader.exists(glb_path):
		return null
	var res: Resource = load(glb_path)
	if res is PackedScene:
		var inst: Node = (res as PackedScene).instantiate()
		if inst is Node3D:
			return inst as Node3D
		if inst != null:
			inst.queue_free()
	return null


static func merge_box_primitives_to_mesh(parts: Array[Dictionary], material: Material = null) -> ArrayMesh:
	var typed: Array[Dictionary] = []
	for p: Dictionary in parts:
		var d: Dictionary = p.duplicate()
		d["type"] = "box"
		typed.append(d)
	return merge_primitives_to_mesh(typed, material)


static func merge_primitives_to_mesh(parts: Array[Dictionary], material: Material = null) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	if parts.is_empty():
		return out
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Dictionary in parts:
		var ptype: String = str(p.get("type", "box"))
		var pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
		var rot_deg: Vector3 = p.get("rot_deg", Vector3.ZERO) as Vector3
		var rot_rad: Vector3 = Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))
		var xform: Transform3D = Transform3D(Basis.from_euler(rot_rad), pos)
		var prim: PrimitiveMesh = null
		if ptype == "cyl":
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = float(p.get("top_r", 0.1))
			cyl.bottom_radius = float(p.get("bot_r", 0.1))
			cyl.height = float(p.get("height", 1.0))
			cyl.radial_segments = int(p.get("segs", 8))
			prim = cyl
		elif ptype == "sphere":
			var sph: SphereMesh = SphereMesh.new()
			var r: float = float(p.get("radius", 0.1))
			sph.radius = r
			sph.height = r * 2.0
			sph.radial_segments = 8
			sph.rings = 5
			prim = sph
		else:
			var bx: BoxMesh = BoxMesh.new()
			bx.size = p.get("size", Vector3.ONE) as Vector3
			prim = bx
		st.append_from(prim, 0, xform)
	st.index()
	st.optimize_indices_for_cache()
	st.commit(out)
	if material != null and out.get_surface_count() > 0:
		out.surface_set_material(0, material)
	return out


static func _make_batched_mi(parent: Node3D, parts: Array[Dictionary], mat_name: String, node_name: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	mi.mesh = merge_primitives_to_mesh(parts, ProceduralMaterials.get_material(mat_name))
	parent.add_child(mi)
	return mi


static func build_multi_surface_mesh(groups: Array[Dictionary]) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	var surf_idx: int = 0
	for g: Dictionary in groups:
		var parts: Array = g["parts"] as Array
		if parts.is_empty():
			continue
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p_var: Variant in parts:
			var p: Dictionary = p_var as Dictionary
			var ptype: String = str(p.get("type", "box"))
			var xform: Transform3D
			if p.has("xform"):
				xform = p["xform"] as Transform3D
			else:
				var pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
				var rot_deg: Vector3 = p.get("rot_deg", Vector3.ZERO) as Vector3
				var rot_rad: Vector3 = Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))
				xform = Transform3D(Basis.from_euler(rot_rad), pos)
			var prim: PrimitiveMesh = null
			if ptype == "cyl":
				var cyl: CylinderMesh = CylinderMesh.new()
				cyl.top_radius = float(p.get("top_r", 0.1))
				cyl.bottom_radius = float(p.get("bot_r", 0.1))
				cyl.height = float(p.get("height", 1.0))
				cyl.radial_segments = int(p.get("segs", 8))
				prim = cyl
			elif ptype == "sphere":
				var sph: SphereMesh = SphereMesh.new()
				var r: float = float(p.get("radius", 0.1))
				sph.radius = r
				sph.height = r * 2.0
				sph.radial_segments = 8
				sph.rings = 5
				prim = sph
			else:
				var bx: BoxMesh = BoxMesh.new()
				bx.size = p.get("size", Vector3.ONE) as Vector3
				prim = bx
			st.append_from(prim, 0, xform)
		st.index()
		st.optimize_indices_for_cache()
		st.commit(out)
		var mat_name: String = str(g.get("mat", ""))
		if mat_name != "":
			out.surface_set_material(surf_idx, ProceduralMaterials.get_material(mat_name))
		surf_idx += 1
	return out


static func _make_multi_mi(parent: Node3D, groups: Array[Dictionary], node_name: String = "", vis_range: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	mi.mesh = build_multi_surface_mesh(groups)
	if vis_range > 0.0:
		mi.visibility_range_end = vis_range
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat_name: String, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = ProceduralMaterials.get_material(mat_name)
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, mat_name: String, rot_deg: Vector3 = Vector3.ZERO, segs: int = 12, node_name: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = segs
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = ProceduralMaterials.get_material(mat_name)
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, pos: Vector3, radius: float, mat_name: String, node_name: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = ProceduralMaterials.get_material(mat_name)
	parent.add_child(mi)
	return mi


static func get_rack_metal_mesh(length: float = 7.0) -> ArrayMesh:
	var key: String = "%.2f" % length
	if _rack_metal_cache.has(key):
		return _rack_metal_cache[key] as ArrayMesh
	var depth: float = 1.6
	var height: float = 4.6
	var half_l: float = length * 0.48
	var half_d: float = depth * 0.44
	var upright_parts: Array[Dictionary] = []
	var brace_parts: Array[Dictionary] = []
	var guard_parts: Array[Dictionary] = []

	for x_off: float in [-half_l, half_l]:
		for z_off: float in [-half_d, half_d]:
			# U-channel steel upright (web + 2 flanges)
			upright_parts.append({"pos": Vector3(x_off, height * 0.5, z_off), "size": Vector3(0.055, height, 0.12)})
			brace_parts.append({"pos": Vector3(x_off, height * 0.5, z_off - 0.058), "size": Vector3(0.13, height, 0.024)})
			brace_parts.append({"pos": Vector3(x_off, height * 0.5, z_off + 0.058), "size": Vector3(0.13, height, 0.024)})
			# Bolted baseplate + 4 anchor bolts
			brace_parts.append({"pos": Vector3(x_off, 0.02, z_off), "size": Vector3(0.26, 0.04, 0.26)})
			for bx: float in [-0.09, 0.09]:
				for bz: float in [-0.09, 0.09]:
					upright_parts.append({"type": "cyl", "pos": Vector3(x_off + bx, 0.05, z_off + bz), "top_r": 0.015, "bot_r": 0.015, "height": 0.03, "segs": 6})
			# Yellow-black corner protector guard at post base
			guard_parts.append({"pos": Vector3(x_off, 0.24, z_off + (0.095 if z_off > 0.0 else -0.095)), "size": Vector3(0.21, 0.44, 0.032)})
			guard_parts.append({"pos": Vector3(x_off + (0.095 if x_off > 0.0 else -0.095), 0.24, z_off), "size": Vector3(0.032, 0.44, 0.21)})
		# Side horizontal & diagonal truss braces
		for hy: float in [0.58, 1.50, 2.42, 3.34, 4.35]:
			brace_parts.append({"pos": Vector3(x_off, hy, 0.0), "size": Vector3(0.036, 0.042, depth * 0.90)})
		for dy: float in [1.04, 1.96, 2.88, 3.84]:
			var tilt: float = 34.0 if int(round(dy * 10.0)) % 2 == 0 else -34.0
			brace_parts.append({"pos": Vector3(x_off, dy, 0.0), "size": Vector3(0.032, 0.038, depth * 1.02), "rot_deg": Vector3(tilt, 0.0, 0.0)})

	var mesh: ArrayMesh = build_multi_surface_mesh([
		{"parts": upright_parts, "mat": "rack_upright_steel"},
		{"parts": brace_parts, "mat": "dark_steel_trim"},
		{"parts": guard_parts, "mat": "hazard_yellow_black"},
	])
	_rack_metal_cache[key] = mesh
	return mesh


static func get_rack_trim_mesh(length: float = 7.0) -> ArrayMesh:
	var key: String = "%.2f" % length
	if _rack_trim_cache.has(key):
		return _rack_trim_cache[key] as ArrayMesh
	var depth: float = 1.6
	var half_l: float = length * 0.48
	var half_d: float = depth * 0.44
	var beam_parts: Array[Dictionary] = []
	var deck_parts: Array[Dictionary] = []

	for sy: float in [0.585, 2.05, 3.50]:
		# Paired industrial rusty-orange box beams
		beam_parts.append({"pos": Vector3(0.0, sy - 0.03, half_d + 0.045), "size": Vector3(length + 0.04, 0.125, 0.068)})
		beam_parts.append({"pos": Vector3(0.0, sy - 0.03, -half_d - 0.045), "size": Vector3(length + 0.04, 0.125, 0.068)})
		# End hook connector plates + longitudinal stiffening ribs + bay tag plates
		for ex: float in [-half_l, half_l]:
			beam_parts.append({"pos": Vector3(ex, sy - 0.03, half_d + 0.065), "size": Vector3(0.14, 0.19, 0.032)})
			beam_parts.append({"pos": Vector3(ex, sy - 0.03, -half_d - 0.065), "size": Vector3(0.14, 0.19, 0.032)})
		beam_parts.append({"pos": Vector3(0.0, sy - 0.088, half_d + 0.056), "size": Vector3(length * 0.96, 0.018, 0.024)})
		beam_parts.append({"pos": Vector3(0.0, sy - 0.088, -half_d - 0.056), "size": Vector3(length * 0.96, 0.018, 0.024)})
		deck_parts.append({"pos": Vector3(-half_l * 0.45, sy - 0.02, half_d + 0.082), "size": Vector3(0.28, 0.085, 0.010)})
		deck_parts.append({"pos": Vector3(half_l * 0.45, sy - 0.02, half_d + 0.082), "size": Vector3(0.28, 0.085, 0.010)})
		# Wire-mesh cross-decking slats between beams
		for i: int in range(11):
			var sx: float = -half_l + (float(i) + 0.5) * (length * 0.96 / 11.0)
			deck_parts.append({"pos": Vector3(sx, sy + 0.015, 0.0), "size": Vector3(0.038, 0.042, depth * 0.92)})
		for sz_off: float in [-0.42, 0.0, 0.42]:
			deck_parts.append({"pos": Vector3(0.0, sy + 0.032, sz_off), "size": Vector3(length * 0.97, 0.018, 0.045)})

	var mesh: ArrayMesh = build_multi_surface_mesh([
		{"parts": beam_parts, "mat": "rack_beam_orange_rust"},
		{"parts": deck_parts, "mat": "dark_steel_trim"},
	])
	_rack_trim_cache[key] = mesh
	return mesh


static func get_pallet_mesh() -> ArrayMesh:
	if _pallet_mesh_cache != null:
		return _pallet_mesh_cache
	# Euro-pallet 1.2 x 0.14 x 1.0 m: 3 bottom stringers + 9 spacer blocks + 5 top slats
	var parts: Array[Dictionary] = []
	for bx: float in [-0.50, 0.0, 0.50]:
		parts.append({"pos": Vector3(bx, -0.052, 0.0), "size": Vector3(0.12, 0.026, 1.0)})
		for bz: float in [-0.42, 0.0, 0.42]:
			parts.append({"pos": Vector3(bx, -0.005, bz), "size": Vector3(0.12, 0.072, 0.12)})
	for si: int in range(5):
		var sz: float = -0.42 + float(si) * 0.21
		parts.append({"pos": Vector3(0.0, 0.048, sz), "size": Vector3(1.20, 0.026, 0.14)})
	_pallet_mesh_cache = merge_box_primitives_to_mesh(parts, ProceduralMaterials.get_material("wood_pallet"))
	return _pallet_mesh_cache


static func get_decor_crate_mesh() -> ArrayMesh:
	if _decor_crate_mesh_cache != null:
		return _decor_crate_mesh_cache
	# Variant (a): strapped cardboard box stack with tape & manifest patch
	var box_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.14, 0.0, 0.02), "size": Vector3(0.56, 0.54, 0.58)},
		{"pos": Vector3(0.28, -0.08, -0.06), "size": Vector3(0.36, 0.38, 0.44)},
		{"pos": Vector3(-0.08, 0.43, -0.02), "size": Vector3(0.42, 0.32, 0.42), "rot_deg": Vector3(0.0, 9.0, 0.0)},
	]
	var strap_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.14, 0.0, 0.02), "size": Vector3(0.028, 0.552, 0.592)},
		{"pos": Vector3(0.02, 0.0, 0.02), "size": Vector3(0.028, 0.552, 0.592)},
		{"pos": Vector3(-0.08, 0.43, -0.02), "size": Vector3(0.432, 0.332, 0.026), "rot_deg": Vector3(0.0, 9.0, 0.0)},
	]
	var label_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.22, 0.08, 0.316), "size": Vector3(0.16, 0.11, 0.008)},
		{"pos": Vector3(-0.22, 0.08, -0.276), "size": Vector3(0.16, 0.11, 0.008)},
		# Raised packing tape strip across top box flaps
		{"pos": Vector3(-0.14, 0.274, 0.02), "size": Vector3(0.56, 0.008, 0.068)},
		{"pos": Vector3(-0.08, 0.594, -0.02), "size": Vector3(0.42, 0.008, 0.056), "rot_deg": Vector3(0.0, 9.0, 0.0)},
	]
	_decor_crate_mesh_cache = build_multi_surface_mesh([
		{"parts": box_parts, "mat": "cardboard_worn"},
		{"parts": strap_parts, "mat": "dark_steel_trim"},
		{"parts": label_parts, "mat": "hazard_trim"},
	])
	return _decor_crate_mesh_cache


static func get_plastic_crate_mesh() -> ArrayMesh:
	if _plastic_crate_mesh_cache != null:
		return _plastic_crate_mesh_cache
	# Variant (b): ribbed industrial plastic storage totes
	var body_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.16, -0.04, 0.0), "size": Vector3(0.56, 0.44, 0.54)},
		{"pos": Vector3(0.28, -0.08, 0.04), "size": Vector3(0.36, 0.36, 0.48)},
		{"pos": Vector3(-0.16, 0.34, 0.0), "size": Vector3(0.52, 0.32, 0.48)},
	]
	var rib_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.16, 0.17, 0.0), "size": Vector3(0.60, 0.045, 0.58)},
		{"pos": Vector3(-0.16, 0.49, 0.0), "size": Vector3(0.56, 0.04, 0.52)},
		{"pos": Vector3(0.28, 0.09, 0.04), "size": Vector3(0.40, 0.04, 0.52)},
	]
	for rx: float in [-0.36, -0.16, 0.04]:
		rib_parts.append({"pos": Vector3(rx, -0.04, 0.275), "size": Vector3(0.032, 0.42, 0.025)})
		rib_parts.append({"pos": Vector3(rx, -0.04, -0.275), "size": Vector3(0.032, 0.42, 0.025)})
	_plastic_crate_mesh_cache = build_multi_surface_mesh([
		{"parts": body_parts, "mat": "corrugated_metal"},
		{"parts": rib_parts, "mat": "dark_steel_trim"},
	])
	return _plastic_crate_mesh_cache


static func get_industrial_drum_mesh() -> ArrayMesh:
	if _drum_mesh_cache != null:
		return _drum_mesh_cache
	# Variant (c): 200L ribbed metal drums (pair on pallet)
	var drum_parts: Array[Dictionary] = []
	var hoop_parts: Array[Dictionary] = []
	for dx: float in [-0.26, 0.26]:
		var dz: float = -0.04 if dx < 0.0 else 0.06
		drum_parts.append({"type": "cyl", "pos": Vector3(dx, 0.14, dz), "top_r": 0.22, "bot_r": 0.22, "height": 0.82, "segs": 12})
		for hy: float in [-0.26, 0.02, 0.26, 0.54]:
			hoop_parts.append({"type": "cyl", "pos": Vector3(dx, hy, dz), "top_r": 0.238, "bot_r": 0.238, "height": 0.034, "segs": 12})
		hoop_parts.append({"type": "cyl", "pos": Vector3(dx + 0.08, 0.56, dz), "top_r": 0.028, "bot_r": 0.028, "height": 0.03, "segs": 8})
	_drum_mesh_cache = build_multi_surface_mesh([
		{"parts": drum_parts, "mat": "pipe_industrial"},
		{"parts": hoop_parts, "mat": "dark_steel_trim"},
	])
	return _drum_mesh_cache


static func get_i_beam_column_mesh() -> ArrayMesh:
	if _ibeam_col_cache != null:
		return _ibeam_col_cache
	var h: float = 6.3
	var steel_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, h * 0.5 + 0.30, 0.0), "size": Vector3(0.09, h - 0.3, 0.42)},
		{"pos": Vector3(0.0, h * 0.5 + 0.30, -0.22), "size": Vector3(0.36, h - 0.3, 0.065)},
		{"pos": Vector3(0.0, h * 0.5 + 0.30, 0.22), "size": Vector3(0.36, h - 0.3, 0.065)},
	]
	for ry: float in [1.8, 3.6, 5.2]:
		steel_parts.append({"pos": Vector3(0.0, ry, 0.0), "size": Vector3(0.34, 0.04, 0.40)})
	var plinth_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.32, 0.0), "size": Vector3(0.56, 0.64, 0.66)},
	]
	_ibeam_col_cache = build_multi_surface_mesh([
		{"parts": steel_parts, "mat": "rack_upright_steel"},
		{"parts": plinth_parts, "mat": "concrete_wall"},
		{"parts": [{"pos": Vector3(0.0, 0.58, 0.0), "size": Vector3(0.58, 0.14, 0.68)}], "mat": "hazard_yellow_black"},
	])
	return _ibeam_col_cache


static func get_ceiling_truss_mesh(span: float = 47.4) -> ArrayMesh:
	var key: String = "%.1f" % span
	if _ceiling_truss_cache.has(key):
		return _ceiling_truss_cache[key] as ArrayMesh
	var parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.14, 0.0), "size": Vector3(span, 0.10, 0.28)},
		{"pos": Vector3(0.0, -0.18, 0.0), "size": Vector3(span, 0.10, 0.24)},
		{"pos": Vector3(0.0, -0.02, 0.0), "size": Vector3(span, 0.24, 0.06)},
	]
	var step: float = 4.0
	var count: int = int(floor(span / step))
	var start_x: float = -span * 0.5 + step * 0.5
	for i: int in range(count):
		var sx: float = start_x + float(i) * step
		parts.append({"pos": Vector3(sx, -0.02, 0.0), "size": Vector3(0.07, 0.28, 0.22)})
		parts.append({"pos": Vector3(sx + step * 0.25, -0.02, 0.0), "size": Vector3(0.045, 0.42, 0.05), "rot_deg": Vector3(0.0, 0.0, 56.0)})
	var mesh: ArrayMesh = merge_box_primitives_to_mesh(parts, ProceduralMaterials.get_material("dark_steel_trim"))
	_ceiling_truss_cache[key] = mesh
	return mesh


static func get_cable_tray_mesh(length: float = 46.8) -> ArrayMesh:
	var key: String = "%.1f" % length
	if _cable_tray_cache.has(key):
		return _cable_tray_cache[key] as ArrayMesh
	var parts: Array[Dictionary] = [
		{"pos": Vector3(-0.20, 0.0, 0.0), "size": Vector3(0.045, 0.10, length)},
		{"pos": Vector3(0.20, 0.0, 0.0), "size": Vector3(0.045, 0.10, length)},
	]
	var rung_step: float = 2.4
	var rungs: int = int(floor(length / rung_step))
	var z0: float = -length * 0.5 + rung_step * 0.5
	for i: int in range(rungs):
		var rz: float = z0 + float(i) * rung_step
		parts.append({"pos": Vector3(0.0, -0.035, rz), "size": Vector3(0.42, 0.025, 0.06)})
		if i % 3 == 0:
			parts.append({"pos": Vector3(-0.19, 0.46, rz), "size": Vector3(0.025, 0.90, 0.025)})
			parts.append({"pos": Vector3(0.19, 0.46, rz), "size": Vector3(0.025, 0.90, 0.025)})
	var mesh: ArrayMesh = merge_box_primitives_to_mesh(parts, ProceduralMaterials.get_material("rack_upright_steel"))
	_cable_tray_cache[key] = mesh
	return mesh


static func get_flanged_pipe_mesh(length: float = 28.0) -> ArrayMesh:
	var key: String = "%.1f" % length
	if _flanged_pipe_cache.has(key):
		return _flanged_pipe_cache[key] as ArrayMesh
	var pipe_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3.ZERO, "top_r": 0.14, "bot_r": 0.14, "height": length, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 10},
	]
	var flange_parts: Array[Dictionary] = []
	var step: float = 4.0
	var count: int = int(floor(length / step))
	var x0: float = -length * 0.5 + step * 0.5
	for i: int in range(count):
		var px: float = x0 + float(i) * step
		flange_parts.append({"type": "cyl", "pos": Vector3(px, 0.0, 0.0), "top_r": 0.21, "bot_r": 0.21, "height": 0.06, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 10})
		flange_parts.append({"pos": Vector3(px, 0.20, 0.0), "size": Vector3(0.07, 0.36, 0.06)})
	var mesh: ArrayMesh = build_multi_surface_mesh([
		{"parts": pipe_parts, "mat": "pipe_industrial"},
		{"parts": flange_parts, "mat": "dark_steel_trim"},
	])
	_flanged_pipe_cache[key] = mesh
	return mesh


static func get_lamp_fixture_mesh() -> ArrayMesh:
	if _lamp_fixture_cache != null:
		return _lamp_fixture_cache
	var parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.04, 0.0), "size": Vector3(1.94, 0.06, 0.38)},
		{"pos": Vector3(0.0, -0.02, 0.20), "size": Vector3(1.94, 0.11, 0.03), "rot_deg": Vector3(24.0, 0.0, 0.0)},
		{"pos": Vector3(0.0, -0.02, -0.20), "size": Vector3(1.94, 0.11, 0.03), "rot_deg": Vector3(-24.0, 0.0, 0.0)},
		{"pos": Vector3(-0.97, -0.01, 0.0), "size": Vector3(0.04, 0.12, 0.42)},
		{"pos": Vector3(0.97, -0.01, 0.0), "size": Vector3(0.04, 0.12, 0.42)},
		{"pos": Vector3(0.0, -0.04, 0.0), "size": Vector3(1.88, 0.04, 0.04)},
		{"type": "cyl", "pos": Vector3(-0.76, 0.50, 0.0), "top_r": 0.016, "bot_r": 0.016, "height": 0.90, "segs": 6},
		{"type": "cyl", "pos": Vector3(0.76, 0.50, 0.0), "top_r": 0.016, "bot_r": 0.016, "height": 0.90, "segs": 6},
	]
	_lamp_fixture_cache = merge_primitives_to_mesh(parts, ProceduralMaterials.get_material("dark_steel_trim"))
	return _lamp_fixture_cache


static func create_industrial_rack(length: float = 7.0) -> Node3D:
	var glb: Node3D = _try_load_glb("industrial_rack")
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "IndustrialRackVisual"

	var mi_metal: MeshInstance3D = MeshInstance3D.new()
	mi_metal.mesh = get_rack_metal_mesh(length)
	root.add_child(mi_metal)

	var mi_trim: MeshInstance3D = MeshInstance3D.new()
	mi_trim.mesh = get_rack_trim_mesh(length)
	root.add_child(mi_trim)

	var pallet_parts: Array[Dictionary] = []
	var crate_parts: Array[Dictionary] = []
	for px: float in [-2.1, 0.0, 2.1]:
		pallet_parts.append({"pos": Vector3(px, 2.14, 0.0), "size": Vector3(1.18, 0.11, 1.0)})
		crate_parts.append({"pos": Vector3(px, 2.52, 0.04), "size": Vector3(0.78, 0.64, 0.70)})
		if absf(px) > 1.0:
			pallet_parts.append({"pos": Vector3(px * 0.95, 3.59, 0.0), "size": Vector3(1.10, 0.11, 0.98)})
			crate_parts.append({"pos": Vector3(px * 0.95, 3.96, -0.05), "size": Vector3(0.70, 0.62, 0.64)})

	_make_batched_mi(root, pallet_parts, "wood_pallet")
	_make_batched_mi(root, crate_parts, "cardboard_worn")
	return root


static func create_cargo_crate(variant: String = "empty") -> Node3D:
	var glb: Node3D = _try_load_glb("cargo_crate_" + variant)
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "CargoCrateVisual"
	var sz: Vector3 = Vector3(0.55, 0.45, 0.55)

	var body_parts: Array[Dictionary] = [
		{"pos": Vector3.ZERO, "size": sz},
		{"pos": Vector3(0.0, 0.228, 0.0), "size": Vector3(sz.x - 0.06, 0.025, sz.z - 0.06)},
	]
	var trim_parts: Array[Dictionary] = []
	for x_off: float in [-0.20, 0.0, 0.20]:
		trim_parts.append({"pos": Vector3(x_off, 0.0, 0.0), "size": Vector3(0.026, sz.y - 0.04, sz.z + 0.014)})
	# Beveled corner protectors & lid rim
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz_s: float in [-1.0, 1.0]:
				trim_parts.append({"pos": Vector3(sx * 0.256, sy * 0.206, sz_s * 0.256), "size": Vector3(0.072, 0.072, 0.072), "rot_deg": Vector3(0.0, 0.0, 0.0)})
	trim_parts.append({"pos": Vector3(0.0, 0.215, 0.0), "size": Vector3(sz.x + 0.022, 0.036, sz.z + 0.022)})
	# Recessed side grip handles
	for side_x: float in [-0.278, 0.278]:
		trim_parts.append({"pos": Vector3(side_x, 0.06, 0.0), "size": Vector3(0.022, 0.032, 0.17)})
		trim_parts.append({"pos": Vector3(side_x, 0.02, 0.075), "size": Vector3(0.022, 0.07, 0.026)})
		trim_parts.append({"pos": Vector3(side_x, 0.02, -0.075), "size": Vector3(0.022, 0.07, 0.026)})

	var metal_parts: Array[Dictionary] = []
	for lx: float in [-0.14, 0.14]:
		metal_parts.append({"pos": Vector3(lx, 0.175, 0.284), "size": Vector3(0.052, 0.072, 0.022)})
		metal_parts.append({"pos": Vector3(lx, 0.175, -0.284), "size": Vector3(0.052, 0.072, 0.022)})
	# Lid stiffener ribs
	for rz: float in [-0.14, 0.0, 0.14]:
		metal_parts.append({"pos": Vector3(0.0, 0.242, rz), "size": Vector3(0.42, 0.014, 0.032)})
	# Barcode plate
	for face_z: float in [0.282, -0.282]:
		metal_parts.append({"pos": Vector3(0.14, -0.09, face_z), "size": Vector3(0.14, 0.088, 0.01)})

	var groups: Array[Dictionary] = [
		{"parts": body_parts, "mat": "cardboard_worn"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": metal_parts, "mat": "rack_upright_steel"},
	]
	if variant == "a14":
		groups.append({"parts": [{"pos": Vector3(0.0, 0.07, 0.0), "size": Vector3(sz.x + 0.02, 0.075, sz.z + 0.02)}], "mat": "target_stripe_a"})
	elif variant == "b07":
		groups.append({"parts": [{"pos": Vector3(0.0, 0.07, 0.0), "size": Vector3(sz.x + 0.02, 0.075, sz.z + 0.02)}], "mat": "target_stripe_b"})
	elif variant == "c03":
		groups.append({"parts": [{"pos": Vector3(0.0, 0.07, 0.0), "size": Vector3(sz.x + 0.02, 0.075, sz.z + 0.02)}], "mat": "target_stripe_c"})
	elif variant == "d11":
		groups.append({"parts": [{"pos": Vector3(0.0, 0.07, 0.0), "size": Vector3(sz.x + 0.02, 0.075, sz.z + 0.02)}], "mat": "target_stripe_d"})

	_make_multi_mi(root, groups, "CrateMesh", 36.0)
	return root


static func create_scanning_desk() -> Node3D:
	var glb: Node3D = _try_load_glb("scanning_desk")
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "ScanningDeskVisual"

	var trim_parts: Array[Dictionary] = []
	for lx: float in [-0.98, 0.98]:
		for lz: float in [-0.46, 0.46]:
			trim_parts.append({"pos": Vector3(lx, 0.42, lz), "size": Vector3(0.09, 0.84, 0.09)})
		trim_parts.append({"pos": Vector3(lx, 0.46, 0.0), "size": Vector3(0.05, 0.72, 0.05), "rot_deg": Vector3(52.0, 0.0, 0.0)})
	for gx: float in [-0.68, 0.68]:
		trim_parts.append({"pos": Vector3(gx, 1.38, 0.0), "size": Vector3(0.11, 0.96, 0.14)})
	# Deep CRT monitor housing + power cable to floor
	trim_parts.append({"pos": Vector3(0.86, 1.07, -0.24), "size": Vector3(0.38, 0.34, 0.42), "rot_deg": Vector3(0.0, -25.0, 0.0)})
	trim_parts.append({"type": "cyl", "pos": Vector3(0.95, 0.44, -0.44), "top_r": 0.022, "bot_r": 0.022, "height": 0.88, "segs": 6})
	# Optical scanner head beneath gantry
	trim_parts.append({"pos": Vector3(0.0, 1.72, 0.0), "size": Vector3(0.32, 0.12, 0.24)})

	var metal_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.20, 0.0), "size": Vector3(1.98, 0.06, 0.92)},
		{"pos": Vector3(0.0, 0.87, 0.0), "size": Vector3(2.2, 0.08, 1.1)},
		# Tabletop rim lip
		{"pos": Vector3(0.0, 0.925, -0.535), "size": Vector3(2.22, 0.05, 0.04)},
		{"pos": Vector3(-1.085, 0.925, 0.0), "size": Vector3(0.04, 0.05, 1.12)},
		{"pos": Vector3(1.085, 0.925, 0.0), "size": Vector3(0.04, 0.05, 1.12)},
		{"pos": Vector3(0.0, 1.86, 0.0), "size": Vector3(1.52, 0.15, 0.22)},
		{"pos": Vector3(0.82, 0.925, 0.16), "size": Vector3(0.38, 0.032, 0.15), "rot_deg": Vector3(0.0, -20.0, 0.0)},
	]
	# Adjacent decorative roller-conveyor section
	for r_i: int in range(6):
		var rx: float = 1.24 + float(r_i) * 0.16
		metal_parts.append({"type": "cyl", "pos": Vector3(rx, 0.86, 0.0), "top_r": 0.038, "bot_r": 0.038, "height": 0.86, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 8})
	trim_parts.append({"pos": Vector3(1.64, 0.84, -0.45), "size": Vector3(1.06, 0.08, 0.06)})
	trim_parts.append({"pos": Vector3(1.64, 0.84, 0.45), "size": Vector3(1.06, 0.08, 0.06)})
	trim_parts.append({"pos": Vector3(2.10, 0.42, -0.44), "size": Vector3(0.07, 0.84, 0.07)})
	trim_parts.append({"pos": Vector3(2.10, 0.42, 0.44), "size": Vector3(0.07, 0.84, 0.07)})

	_make_multi_mi(root, [
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": metal_parts, "mat": "rack_upright_steel"},
		{"parts": [{"pos": Vector3(0.0, 0.915, 0.0), "size": Vector3(0.84, 0.025, 0.78)}], "mat": "hazard_yellow_black"},
		{"parts": [{"pos": Vector3(0.79, 1.08, -0.06), "size": Vector3(0.28, 0.22, 0.018), "rot_deg": Vector3(0.0, -25.0, 0.0)}], "mat": "emissive_green"},
	], "DeskStaticMesh", 36.0)

	# Thin sweeping laser line along top of crate (visible only while scanning)
	var beam_mat: StandardMaterial3D = StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.118, 0.118, 0.55)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var scan_beam: MeshInstance3D = MeshInstance3D.new()
	scan_beam.name = "ScanBeam"
	var bbox: BoxMesh = BoxMesh.new()
	bbox.size = Vector3(0.56, 0.006, 0.008)
	scan_beam.mesh = bbox
	scan_beam.position = Vector3(0.0, 1.37, 0.0)
	scan_beam.material_override = beam_mat
	scan_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scan_beam.visible = false
	root.add_child(scan_beam)

	var scan_spot: SpotLight3D = SpotLight3D.new()
	scan_spot.name = "ScanSpotLight"
	scan_spot.position = Vector3(0.0, 1.70, 0.0)
	scan_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	scan_spot.light_color = Color("#ff1e1e")
	scan_spot.light_energy = 0.0
	scan_spot.spot_angle = 34.0
	scan_spot.spot_range = 2.6
	scan_spot.shadow_enabled = false
	scan_spot.distance_fade_enabled = true
	scan_spot.distance_fade_begin = 20.0
	scan_spot.distance_fade_length = 6.0
	root.add_child(scan_spot)

	_box(root, Vector3(0.0, 1.77, 0.0), Vector3(0.95, 0.08, 0.20), "emissive_red", Vector3.ZERO, "IndicatorMesh")

	var ind_light: OmniLight3D = OmniLight3D.new()
	ind_light.name = "IndicatorLight"
	ind_light.position = Vector3(0.0, 1.65, 0.0)
	ind_light.light_color = Color("#ff3b2f")
	ind_light.light_energy = 1.15
	ind_light.omni_range = 4.6
	ind_light.shadow_enabled = false
	ind_light.distance_fade_enabled = true
	ind_light.distance_fade_begin = 20.0
	ind_light.distance_fade_length = 6.0
	root.add_child(ind_light)

	return root


static func create_fuse_box() -> Node3D:
	var glb: Node3D = _try_load_glb("fuse_box")
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "FuseBoxVisual"

	var trim_parts: Array[Dictionary] = [
		{"pos": Vector3(0.17, 0.0, 0.0), "size": Vector3(0.04, 0.84, 0.60)},
		{"type": "cyl", "pos": Vector3(0.06, 0.50, 0.0), "top_r": 0.075, "bot_r": 0.085, "height": 0.08, "segs": 10},
		# Beveled door frame trim
		{"pos": Vector3(0.185, 0.43, 0.0), "size": Vector3(0.04, 0.036, 0.64)},
		{"pos": Vector3(0.185, -0.43, 0.0), "size": Vector3(0.04, 0.036, 0.64)},
		{"pos": Vector3(0.185, 0.0, 0.31), "size": Vector3(0.04, 0.88, 0.036)},
		{"pos": Vector3(0.185, 0.0, -0.31), "size": Vector3(0.04, 0.88, 0.036)},
	]
	# Protective wire cage bars over red beacon lamp
	for ci: int in range(4):
		var ang: float = float(ci) * 45.0
		trim_parts.append({"pos": Vector3(0.06, 0.635, 0.0), "size": Vector3(0.165, 0.012, 0.012), "rot_deg": Vector3(0.0, ang, 0.0)})
	# 2 upper & 2 lower steel conduits with wall couplings
	for cz: float in [-0.18, 0.18]:
		trim_parts.append({"type": "cyl", "pos": Vector3(0.0, 0.72, cz), "top_r": 0.036, "bot_r": 0.036, "height": 0.62, "segs": 8})
		trim_parts.append({"type": "cyl", "pos": Vector3(0.0, -0.72, cz), "top_r": 0.036, "bot_r": 0.036, "height": 0.62, "segs": 8})
		trim_parts.append({"type": "cyl", "pos": Vector3(0.0, 0.48, cz), "top_r": 0.056, "bot_r": 0.056, "height": 0.06, "segs": 8})
		trim_parts.append({"type": "cyl", "pos": Vector3(0.0, -0.48, cz), "top_r": 0.056, "bot_r": 0.056, "height": 0.06, "segs": 8})
	for i: int in range(4):
		var lz: float = -0.18 + float(i) * 0.12
		trim_parts.append({"pos": Vector3(0.20, 0.06, lz), "size": Vector3(0.04, 0.14, 0.052)})

	var amber_levers: Array[Dictionary] = []
	var red_levers: Array[Dictionary] = []
	for i: int in range(4):
		var lz: float = -0.18 + float(i) * 0.12
		var entry: Dictionary = {"pos": Vector3(0.235, 0.08, lz), "size": Vector3(0.072, 0.032, 0.032), "rot_deg": Vector3(0.0, 0.0, -25.0)}
		if i % 2 == 0:
			amber_levers.append(entry)
		else:
			red_levers.append(entry)

	_make_multi_mi(root, [
		{"parts": [{"pos": Vector3.ZERO, "size": Vector3(0.32, 0.92, 0.68)}], "mat": "rack_upright_steel"},
		{"parts": [{"pos": Vector3(0.195, -0.22, 0.0), "size": Vector3(0.015, 0.15, 0.46)}], "mat": "hazard_yellow_black"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": amber_levers, "mat": "emissive_amber"},
		{"parts": red_levers, "mat": "red_valve"},
	], "FuseBoxMesh", 36.0)

	_sphere(root, Vector3(0.06, 0.57, 0.0), 0.068, "emissive_red", "BeaconMesh")

	var red_light: OmniLight3D = OmniLight3D.new()
	red_light.name = "RedLight"
	red_light.position = Vector3(0.32, 0.58, 0.0)
	red_light.light_color = Color("#ff2424")
	red_light.light_energy = 1.4
	red_light.omni_range = 4.6
	red_light.shadow_enabled = false
	red_light.distance_fade_enabled = true
	red_light.distance_fade_begin = 20.0
	red_light.distance_fade_length = 6.0
	root.add_child(red_light)

	var work_light: OmniLight3D = OmniLight3D.new()
	work_light.name = "WorkLight"
	work_light.position = Vector3(1.1, 1.5, 0.0)
	work_light.light_color = Color("#dce8f5")
	work_light.light_energy = 0.0
	work_light.omni_range = 10.5
	work_light.shadow_enabled = false
	work_light.distance_fade_enabled = true
	work_light.distance_fade_begin = 20.0
	work_light.distance_fade_length = 6.0
	root.add_child(work_light)

	return root


static func create_cooling_valve() -> Node3D:
	var glb: Node3D = _try_load_glb("cooling_valve")
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "CoolingValveVisual"

	var metal_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.0, -0.10), "top_r": 0.14, "bot_r": 0.14, "height": 2.4, "segs": 12},
		{"type": "cyl", "pos": Vector3(0.0, 0.0, 0.20), "top_r": 0.045, "bot_r": 0.045, "height": 0.24, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 8},
	]
	var trim_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.0, 0.06), "top_r": 0.165, "bot_r": 0.165, "height": 0.36, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 12},
		{"type": "cyl", "pos": Vector3(0.24, 0.34, 0.02), "top_r": 0.11, "bot_r": 0.11, "height": 0.055, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 12},
	]
	# Twin 6-bolt flanges on vertical pipe
	for fy: float in [-0.48, 0.48]:
		trim_parts.append({"type": "cyl", "pos": Vector3(0.0, fy, -0.10), "top_r": 0.22, "bot_r": 0.22, "height": 0.065, "segs": 12})
		for i: int in range(6):
			var a: float = float(i) * TAU / 6.0
			metal_parts.append({"type": "cyl", "pos": Vector3(cos(a) * 0.18, fy, -0.10 + sin(a) * 0.18), "top_r": 0.018, "bot_r": 0.018, "height": 0.095, "segs": 6})
	_make_multi_mi(root, [
		{"parts": metal_parts, "mat": "pipe_industrial"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": [{"type": "cyl", "pos": Vector3(0.24, 0.34, 0.05), "top_r": 0.088, "bot_r": 0.088, "height": 0.015, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 12}], "mat": "emissive_fluorescent"},
		{"parts": [{"pos": Vector3(0.25, 0.36, 0.062), "size": Vector3(0.015, 0.082, 0.01), "rot_deg": Vector3(0.0, 0.0, -35.0)}], "mat": "emissive_red"},
	], "ValveStaticMesh", 36.0)

	# Glass lens over pressure gauge
	var gauge_glass: MeshInstance3D = MeshInstance3D.new()
	var gg_cyl: CylinderMesh = CylinderMesh.new()
	gg_cyl.top_radius = 0.094
	gg_cyl.bottom_radius = 0.094
	gg_cyl.height = 0.01
	gg_cyl.radial_segments = 12
	gauge_glass.mesh = gg_cyl
	gauge_glass.position = Vector3(0.24, 0.34, 0.068)
	gauge_glass.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	gauge_glass.material_override = ProceduralMaterials.get_material("glass_booth")
	gauge_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gauge_glass)

	# Rotating 6-spoke red handwheel under WheelPivot
	var wheel_pivot: Node3D = Node3D.new()
	wheel_pivot.name = "WheelPivot"
	wheel_pivot.position = Vector3(0.0, 0.0, 0.28)
	root.add_child(wheel_pivot)

	var torus_mi: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.30
	torus_mi.mesh = torus
	torus_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	torus_mi.material_override = ProceduralMaterials.get_material("red_valve")
	wheel_pivot.add_child(torus_mi)

	var spokes: Array[Dictionary] = []
	for si: int in range(3):
		spokes.append({"pos": Vector3.ZERO, "size": Vector3(0.56, 0.048, 0.048), "rot_deg": Vector3(0.0, 0.0, float(si) * 60.0)})
	_make_batched_mi(wheel_pivot, spokes, "red_valve")
	_cyl(wheel_pivot, Vector3.ZERO, 0.072, 0.072, 0.075, "dark_steel_trim", Vector3(90.0, 0.0, 0.0), 10)

	_sphere(root, Vector3(0.0, 0.52, 0.06), 0.062, "emissive_red", "StatusMesh")
	var status_light: OmniLight3D = OmniLight3D.new()
	status_light.name = "StatusLight"
	status_light.position = Vector3(0.0, 0.54, 0.28)
	status_light.light_color = Color("#ff2a2a")
	status_light.light_energy = 1.05
	status_light.omni_range = 4.0
	status_light.shadow_enabled = false
	status_light.distance_fade_enabled = true
	status_light.distance_fade_begin = 20.0
	status_light.distance_fade_length = 6.0
	root.add_child(status_light)

	return root


static func create_hiding_locker() -> Node3D:
	var glb: Node3D = _try_load_glb("hiding_locker")
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "HidingLockerVisual"

	var body_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 1.1, -0.42), "size": Vector3(1.1, 2.2, 0.06)},
		{"pos": Vector3(-0.52, 1.1, 0.0), "size": Vector3(0.06, 2.2, 0.9)},
		{"pos": Vector3(0.52, 1.1, 0.0), "size": Vector3(0.06, 2.2, 0.9)},
		# Sloped top roof for industrial silhouette
		{"pos": Vector3(0.0, 2.22, -0.02), "size": Vector3(1.12, 0.055, 0.96), "rot_deg": Vector3(8.0, 0.0, 0.0)},
		{"pos": Vector3(0.0, 0.03, 0.0), "size": Vector3(1.1, 0.06, 0.9)},
	]
	var trim_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.54, 1.1, 0.44), "size": Vector3(0.055, 2.2, 0.055)},
		{"pos": Vector3(0.54, 1.1, 0.44), "size": Vector3(0.055, 2.2, 0.055)},
		{"pos": Vector3(0.0, 0.50, -0.10), "size": Vector3(0.98, 0.04, 0.62)},
		# Internal stiffener ribs
		{"pos": Vector3(-0.48, 1.1, -0.12), "size": Vector3(0.03, 2.0, 0.05)},
		{"pos": Vector3(0.48, 1.1, -0.12), "size": Vector3(0.03, 2.0, 0.05)},
		{"pos": Vector3(0.0, 1.56, -0.38), "size": Vector3(0.98, 0.04, 0.04)},
	]
	_make_multi_mi(root, [
		{"parts": body_parts, "mat": "locker_metal"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
	], "LockerBodyMesh", 36.0)

	var door_pivot: Node3D = Node3D.new()
	door_pivot.name = "DoorPivot"
	door_pivot.position = Vector3(-0.50, 0.0, 0.43)
	root.add_child(door_pivot)

	var door_metal_parts: Array[Dictionary] = [
		{"pos": Vector3(0.5, 0.64, 0.0), "size": Vector3(1.0, 1.28, 0.05)},
		{"pos": Vector3(0.5, 2.04, 0.0), "size": Vector3(1.0, 0.24, 0.05)},
	]
	# 7 real angled louver slats with clear gaps for corridor & UNIT-00 eye beam
	for i: int in range(7):
		var sy: float = 1.33 + float(i) * 0.088
		door_metal_parts.append({"pos": Vector3(0.5, sy, 0.0), "size": Vector3(0.84, 0.028, 0.056), "rot_deg": Vector3(26.0, 0.0, 0.0)})

	var door_trim_parts: Array[Dictionary] = [
		{"pos": Vector3(0.05, 1.60, 0.0), "size": Vector3(0.10, 0.68, 0.055)},
		{"pos": Vector3(0.95, 1.60, 0.0), "size": Vector3(0.10, 0.68, 0.055)},
		# Recessed handle + lock cylinder
		{"pos": Vector3(0.88, 1.08, 0.048), "size": Vector3(0.045, 0.20, 0.04)},
		{"type": "cyl", "pos": Vector3(0.88, 1.24, 0.042), "top_r": 0.022, "bot_r": 0.022, "height": 0.03, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 8},
	]
	_make_multi_mi(door_pivot, [
		{"parts": door_metal_parts, "mat": "locker_metal"},
		{"parts": door_trim_parts, "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.5, 2.04, 0.035), "size": Vector3(0.24, 0.10, 0.015)}], "mat": "emissive_amber"},
	], "LockerDoorMesh", 36.0)

	return root


static func create_charging_dock() -> Node3D:
	var glb: Node3D = _try_load_glb("charging_dock")
	if glb != null:
		return glb

	var root: Node3D = Node3D.new()
	root.name = "ChargingDockVisual"

	var metal_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.575, 0.0), "size": Vector3(0.62, 1.15, 0.45)},
		{"pos": Vector3(0.0, 0.82, 0.26), "size": Vector3(0.28, 0.06, 0.08)},
	]
	var trim_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.04, 0.0), "size": Vector3(0.74, 0.08, 0.56)},
		{"pos": Vector3(0.0, 0.88, 0.22), "size": Vector3(0.42, 0.28, 0.08)},
	]
	for i: int in range(5):
		trim_parts.append({"type": "cyl", "pos": Vector3(0.32, 0.45 + float(i) * 0.09, 0.06), "top_r": 0.032, "bot_r": 0.032, "height": 0.04, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 8})
	var led_parts: Array[Dictionary] = []
	for i: int in range(5):
		led_parts.append({"pos": Vector3(-0.14 + float(i) * 0.07, 1.06, 0.24), "size": Vector3(0.045, 0.065, 0.02)})
	_make_multi_mi(root, [
		{"parts": metal_parts, "mat": "rack_metal"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": led_parts, "mat": "emissive_green"},
	], "ChargingDockMesh", 36.0)

	var light: OmniLight3D = OmniLight3D.new()
	light.name = "DockLight"
	light.position = Vector3(0.0, 1.05, 0.48)
	light.light_color = Color("#26e06a")
	light.light_energy = 0.85
	light.omni_range = 3.6
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.0
	light.distance_fade_length = 6.0
	root.add_child(light)

	return root


static func create_data_upload_terminal() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DataUploadTerminalVisual"

	var body_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.56, 0.0), "size": Vector3(0.74, 1.12, 0.52)},
		{"pos": Vector3(0.0, 1.24, -0.06), "size": Vector3(0.68, 0.48, 0.36), "rot_deg": Vector3(-16.0, 0.0, 0.0)},
	]
	var trim_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.04, 0.0), "size": Vector3(0.86, 0.08, 0.64)},
		{"pos": Vector3(0.0, 0.96, 0.24), "size": Vector3(0.64, 0.08, 0.24), "rot_deg": Vector3(22.0, 0.0, 0.0)},
		{"type": "cyl", "pos": Vector3(0.28, 1.66, -0.14), "top_r": 0.014, "bot_r": 0.022, "height": 0.68, "segs": 6},
		{"pos": Vector3(-0.22, 0.48, 0.27), "size": Vector3(0.22, 0.42, 0.03)},
		{"pos": Vector3(0.18, 0.48, 0.27), "size": Vector3(0.22, 0.42, 0.03)},
	]
	var hazard_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.14, 0.268), "size": Vector3(0.70, 0.09, 0.015)},
	]
	_make_multi_mi(root, [
		{"parts": body_parts, "mat": "rack_upright_steel"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": hazard_parts, "mat": "hazard_yellow_black"},
	], "TerminalStaticMesh", 36.0)

	_box(root, Vector3(0.0, 1.25, 0.13), Vector3(0.54, 0.34, 0.025), "emissive_amber", Vector3(-16.0, 0.0, 0.0), "ScreenMesh")
	_sphere(root, Vector3(0.28, 2.02, -0.14), 0.052, "emissive_amber", "BeaconMesh")

	var ind_light: OmniLight3D = OmniLight3D.new()
	ind_light.name = "StatusLight"
	ind_light.position = Vector3(0.0, 1.38, 0.42)
	ind_light.light_color = Color("#ffba44")
	ind_light.light_energy = 1.05
	ind_light.omni_range = 4.2
	ind_light.shadow_enabled = false
	ind_light.distance_fade_enabled = true
	ind_light.distance_fade_begin = 20.0
	ind_light.distance_fade_length = 6.0
	root.add_child(ind_light)
	return root


static func create_backup_generator() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BackupGeneratorVisual"

	var body_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.56, 0.0), "size": Vector3(1.26, 0.92, 0.78)},
		{"pos": Vector3(-0.34, 1.12, 0.0), "size": Vector3(0.46, 0.24, 0.62)},
		{"pos": Vector3(0.24, 1.08, -0.06), "size": Vector3(0.58, 0.18, 0.48)},
	]
	var trim_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.06, 0.0), "size": Vector3(1.38, 0.12, 0.90)},
		{"type": "cyl", "pos": Vector3(-0.46, 1.48, -0.22), "top_r": 0.055, "bot_r": 0.062, "height": 0.72, "segs": 8},
		{"pos": Vector3(0.0, 0.56, 0.40), "size": Vector3(0.86, 0.56, 0.04)},
	]
	for lx: float in [-0.56, 0.56]:
		for lz: float in [-0.34, 0.34]:
			trim_parts.append({"pos": Vector3(lx, 0.08, lz), "size": Vector3(0.16, 0.16, 0.16)})
	var accent_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.16, 0.398), "size": Vector3(1.22, 0.09, 0.016)},
	]
	_make_multi_mi(root, [
		{"parts": body_parts, "mat": "rack_beam_orange_rust"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": accent_parts, "mat": "hazard_yellow_black"},
	], "GeneratorStaticMesh", 36.0)

	var rotor_pivot: Node3D = Node3D.new()
	rotor_pivot.name = "RotorPivot"
	rotor_pivot.position = Vector3(0.68, 0.62, 0.0)
	root.add_child(rotor_pivot)
	_make_multi_mi(rotor_pivot, [
		{"parts": [{"type": "cyl", "pos": Vector3.ZERO, "top_r": 0.24, "bot_r": 0.24, "height": 0.10, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 12}], "mat": "dark_steel_trim"},
		{"parts": [
			{"pos": Vector3(0.07, 0.0, 0.0), "size": Vector3(0.05, 0.42, 0.06)},
			{"pos": Vector3(0.07, 0.0, 0.0), "size": Vector3(0.05, 0.06, 0.42)},
		], "mat": "red_valve"},
	], "GeneratorRotorMesh", 36.0)

	for i: int in range(3):
		_box(root, Vector3(-0.22 + float(i) * 0.22, 1.06, 0.38), Vector3(0.14, 0.075, 0.03), "emissive_red", Vector3.ZERO, "Led%d" % i)

	var ind_light: OmniLight3D = OmniLight3D.new()
	ind_light.name = "StatusLight"
	ind_light.position = Vector3(0.0, 1.32, 0.56)
	ind_light.light_color = Color("#ff2424")
	ind_light.light_energy = 1.1
	ind_light.omni_range = 4.4
	ind_light.shadow_enabled = false
	ind_light.distance_fade_enabled = true
	ind_light.distance_fade_begin = 20.0
	ind_light.distance_fade_length = 6.0
	root.add_child(ind_light)
	return root


static func create_beacon_module() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BeaconModuleVisual"

	var body_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.18, 0.0), "top_r": 0.15, "bot_r": 0.17, "height": 0.36, "segs": 10},
	]
	var trim_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.025, 0.0), "top_r": 0.19, "bot_r": 0.20, "height": 0.05, "segs": 10},
		{"type": "cyl", "pos": Vector3(0.0, 0.38, 0.0), "top_r": 0.12, "bot_r": 0.14, "height": 0.06, "segs": 10},
		{"pos": Vector3(0.0, 0.45, 0.0), "size": Vector3(0.18, 0.03, 0.03)},
		{"pos": Vector3(-0.08, 0.41, 0.0), "size": Vector3(0.03, 0.08, 0.03)},
		{"pos": Vector3(0.08, 0.41, 0.0), "size": Vector3(0.03, 0.08, 0.03)},
	]
	var band_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.24, 0.0), "top_r": 0.158, "bot_r": 0.158, "height": 0.055, "segs": 10},
	]
	_make_multi_mi(root, [
		{"parts": body_parts, "mat": "rack_upright_steel"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": band_parts, "mat": "target_stripe_b"},
	], "BeaconModuleMesh", 32.0)

	_sphere(root, Vector3(0.0, 0.35, 0.0), 0.055, "emissive_amber", "CoreLed")
	return root


static func create_beacon_socket() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BeaconSocketVisual"

	var body_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.0, -0.04), "size": Vector3(0.62, 0.78, 0.14)},
		{"pos": Vector3(0.0, -0.22, 0.16), "size": Vector3(0.48, 0.08, 0.42)},
	]
	var trim_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.22, 0.04, 0.10), "size": Vector3(0.06, 0.50, 0.24)},
		{"pos": Vector3(0.22, 0.04, 0.10), "size": Vector3(0.06, 0.50, 0.24)},
		{"type": "cyl", "pos": Vector3(0.0, -0.17, 0.16), "top_r": 0.19, "bot_r": 0.20, "height": 0.04, "segs": 10},
		{"type": "cyl", "pos": Vector3(0.0, 0.62, -0.02), "top_r": 0.022, "bot_r": 0.022, "height": 0.64, "segs": 6},
	]
	_make_multi_mi(root, [
		{"parts": body_parts, "mat": "rack_upright_steel"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.0, -0.32, 0.036), "size": Vector3(0.56, 0.08, 0.015)}], "mat": "hazard_yellow_black"},
	], "BeaconSocketMesh", 36.0)

	var mounted: Node3D = create_beacon_module()
	mounted.name = "MountedBeacon"
	mounted.position = Vector3(0.0, -0.15, 0.16)
	mounted.visible = false
	root.add_child(mounted)

	_sphere(root, Vector3(0.0, 0.34, 0.06), 0.062, "emissive_amber", "StatusMesh")
	var ind_light: OmniLight3D = OmniLight3D.new()
	ind_light.name = "StatusLight"
	ind_light.position = Vector3(0.0, 0.32, 0.38)
	ind_light.light_color = Color("#ffba44")
	ind_light.light_energy = 1.0
	ind_light.omni_range = 4.2
	ind_light.shadow_enabled = false
	ind_light.distance_fade_enabled = true
	ind_light.distance_fade_begin = 20.0
	ind_light.distance_fade_length = 6.0
	root.add_child(ind_light)
	return root


static func create_cryo_pipe_clamp() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CryoPipeClampVisual"

	var pipe_parts: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.0, -0.06), "top_r": 0.17, "bot_r": 0.17, "height": 2.6, "segs": 12},
	]
	var trim_parts: Array[Dictionary] = []
	for fy: float in [-0.52, 0.52]:
		trim_parts.append({"type": "cyl", "pos": Vector3(0.0, fy, -0.06), "top_r": 0.25, "bot_r": 0.25, "height": 0.075, "segs": 12})
	_make_multi_mi(root, [
		{"parts": pipe_parts, "mat": "pipe_industrial"},
		{"parts": trim_parts, "mat": "dark_steel_trim"},
	], "ClampPipeMesh", 36.0)

	var clamp_pivot: Node3D = Node3D.new()
	clamp_pivot.name = "ClampPivot"
	clamp_pivot.position = Vector3(0.0, 0.0, -0.06)
	root.add_child(clamp_pivot)
	_make_multi_mi(clamp_pivot, [
		{"parts": [{"type": "cyl", "pos": Vector3.ZERO, "top_r": 0.215, "bot_r": 0.215, "height": 0.34, "segs": 12}], "mat": "rack_beam_orange_rust"},
		{"parts": [
			{"pos": Vector3(-0.23, 0.0, 0.12), "size": Vector3(0.08, 0.28, 0.14)},
			{"pos": Vector3(0.23, 0.0, 0.12), "size": Vector3(0.08, 0.28, 0.14)},
			{"pos": Vector3(0.0, 0.0, 0.22), "size": Vector3(0.56, 0.06, 0.06)},
		], "mat": "hazard_trim"},
	], "ClampCollarMesh", 36.0)

	_sphere(root, Vector3(0.0, 0.44, 0.18), 0.062, "emissive_red", "StatusMesh")
	var ind_light: OmniLight3D = OmniLight3D.new()
	ind_light.name = "StatusLight"
	ind_light.position = Vector3(0.0, 0.42, 0.38)
	ind_light.light_color = Color("#ff2a2a")
	ind_light.light_energy = 1.05
	ind_light.omni_range = 4.2
	ind_light.shadow_enabled = false
	ind_light.distance_fade_enabled = true
	ind_light.distance_fade_begin = 20.0
	ind_light.distance_fade_length = 6.0
	root.add_child(ind_light)
	return root


static func _append_segment_cyl(parts: Array[Dictionary], p0: Vector3, p1: Vector3, r_top: float, r_bot: float, segs: int = 6) -> void:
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
	var mid: Vector3 = (p0 + p1) * 0.5
	parts.append({
		"type": "cyl",
		"xform": Transform3D(basis, mid),
		"top_r": r_top,
		"bot_r": r_bot,
		"height": length * 1.06,
		"segs": segs,
	})


static func _append_catenary_cable(parts: Array[Dictionary], p0: Vector3, p1: Vector3, sag: float, radius: float, segs: int = 6) -> void:
	var pts: Array[Vector3] = []
	var denom: float = (exp(1.0) + exp(-1.0)) * 0.5 - 1.0
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var u: float = (t - 0.5) * 2.0
		var c: float = (exp(u) + exp(-u)) * 0.5 - 1.0
		var drop: float = (1.0 - c / denom) * sag
		var pt: Vector3 = p0.lerp(p1, t)
		pt.y -= drop
		pts.append(pt)
	for i: int in range(segs):
		_append_segment_cyl(parts, pts[i], pts[i + 1], radius, radius, 6)


static func _make_claw_trail(node_name: String) -> Node3D:
	if not ClassDB.class_exists("Trail3D"):
		return null
	var tr_node: Node = ClassDB.instantiate("Trail3D")
	if not (tr_node is Node3D):
		if tr_node != null:
			tr_node.free()
		return null
	var t3d: Node3D = tr_node as Node3D
	t3d.name = node_name
	t3d.set("emitting", false)
	t3d.set("lifetime", 0.22)
	t3d.set("width", 0.14)
	t3d.set("color", Color(0.45, 0.03, 0.03, 0.24))
	t3d.set("min_section_length", 0.06)
	var tr_mat: StandardMaterial3D = StandardMaterial3D.new()
	tr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tr_mat.albedo_color = Color(0.48, 0.04, 0.04, 0.24)
	tr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tr_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	tr_mat.vertex_color_use_as_albedo = true
	t3d.set("material", tr_mat)
	return t3d


static func _hero_seg_tube(parts: Array[Dictionary], p0: Vector3, p1: Vector3, r0: float, r1: float, col0: Color, col1: Color, rad_s: int = 10) -> void:
	parts.append({
		"type": "smooth_tube",
		"p0": p0,
		"p1": (p0 + p1) * 0.5,
		"p2": p1,
		"r0": r0,
		"r1": r1,
		"len_segs": 3,
		"rad_segs": rad_s,
		"col0": col0,
		"col1": col1,
	})


static func _hero_bezier_tube(parts: Array[Dictionary], p0: Vector3, p1: Vector3, p2: Vector3, r0: float, r1: float, col0: Color, col1: Color, len_s: int = 8, rad_s: int = 10) -> void:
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


static func _make_hero_segment_mi(parent: Node3D, groups: Array[Dictionary], node_name: String, cast_sh: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MonsterGeometryBuilder.get_or_build_hero_mesh("unit00_" + node_name, groups)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 22.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	parent.add_child(mi)
	return mi


static func create_unit_00_rig() -> Node3D:
	var ext_model: Node3D = Unit00ModelLoader.try_load_external_model()
	if ext_model != null:
		return ext_model

	# Anti-Pixel Smooth Hero UNIT-00: 2.70 m tall, soles at Y = 0.0.
	# LOD0 = EXACTLY 11 MeshInstance3D (12 Draw Calls TOTAL) + 1 LOD2 Silhouette (1 DC > 21.5m), 0 shadow lights.
	var root: Node3D = Node3D.new()
	root.name = "Unit00Rig"

	var c_armor: Color = Color(0.92, 0.88, 0.84)
	var c_rust: Color = Color(0.68, 0.44, 0.30)
	var c_dark: Color = Color(0.22, 0.23, 0.26)
	var c_steel: Color = Color(1.0, 1.0, 1.0)
	var c_blood: Color = Color(0.44, 0.06, 0.06)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	# LOD2 lightweight distant silhouette (> 21.5m, 1 Draw Call)
	var lod2_mi: MeshInstance3D = MeshInstance3D.new()
	lod2_mi.name = "Unit00Lod2Silhouette"
	lod2_mi.mesh = MonsterGeometryBuilder.build_lod2_silhouette()
	lod2_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lod2_mi.visibility_range_begin = 21.5
	lod2_mi.visibility_range_end = 0.0
	lod2_mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	body_pivot.add_child(lod2_mi)

	# 1 & 2. Semi-digitigrade legs (2 MeshInstance3D, 2 DC total) — hip Y=1.24, soles Y=0.0
	for info: Dictionary in [
		{"name": "LeftLegPivot", "x": -0.21, "heavier": false},
		{"name": "RightLegPivot", "x": 0.21, "heavier": true},
	]:
		var side: float = -1.0 if float(info["x"]) < 0.0 else 1.0
		var leg: Node3D = Node3D.new()
		leg.name = str(info["name"])
		leg.position = Vector3(float(info["x"]), 1.24, 0.0)
		root.add_child(leg)

		var thigh_r: float = 0.088 if bool(info["heavier"]) else 0.080
		var leg_parts: Array[Dictionary] = [
			# Beveled armored thigh plate
			{"type": "beveled_plate", "pos": Vector3(0.0, -0.24, -0.12), "size": Vector3(0.118, 0.36, 0.098), "bevel": 0.018, "rot_deg": Vector3(-19.0, 0.0, 0.0), "col": c_armor},
			# Bolted steel ankle bracelet/cuff
			{"type": "cyl", "pos": Vector3(0.0, -1.03, 0.02), "top_r": 0.064, "bot_r": 0.064, "height": 0.095, "segs": 14, "col": c_rust},
			# Circular hip, reverse-knee, and hock joint drums
			{"type": "cyl", "pos": Vector3(0.0, 0.0, 0.0), "top_r": 0.082, "bot_r": 0.082, "height": 0.15, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 14, "col": c_dark},
			{"type": "cyl", "pos": Vector3(0.0, -0.49, -0.17), "top_r": 0.068, "bot_r": 0.068, "height": 0.135, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 14, "col": c_dark},
			{"type": "cyl", "pos": Vector3(0.0, -0.82, 0.13), "top_r": 0.056, "bot_r": 0.056, "height": 0.11, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 12, "col": c_dark},
			# Metatarsal bridge & sole flush at -1.24 (world Y = 0.0)
			{"type": "beveled_plate", "pos": Vector3(0.0, -1.205, -0.075), "size": Vector3(0.155, 0.070, 0.255), "bevel": 0.012, "col": c_dark},
		]
		_hero_seg_tube(leg_parts, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.49, -0.17), thigh_r, 0.060, c_armor, c_rust, 12)
		_hero_seg_tube(leg_parts, Vector3(0.0, -0.49, -0.17), Vector3(0.0, -0.82, 0.13), 0.056, 0.044, c_armor, c_dark, 12)
		_hero_seg_tube(leg_parts, Vector3(0.0, -0.82, 0.13), Vector3(0.0, -1.16, -0.02), 0.042, 0.036, c_armor, c_dark, 12)
		# Sharp backward-pointing knee/calf armor spur
		_hero_seg_tube(leg_parts, Vector3(0.0, -0.80, 0.15), Vector3(0.0, -0.57, 0.27), 0.034, 0.008, c_armor, c_rust, 8)
		# Integrated crimson muscle cords & brushed hydraulic piston rods
		_hero_bezier_tube(leg_parts, Vector3(-side * 0.025, -0.06, 0.075), Vector3(-side * 0.030, -0.28, 0.055), Vector3(-side * 0.02, -0.50, -0.03), 0.024, 0.018, c_blood, c_blood, 6, 8)
		_hero_seg_tube(leg_parts, Vector3(side * 0.062, -0.08, 0.025), Vector3(side * 0.056, -0.49, -0.105), 0.016, 0.016, c_steel, c_steel, 8)
		_hero_seg_tube(leg_parts, Vector3(-side * 0.058, -0.52, -0.115), Vector3(-side * 0.052, -0.86, 0.105), 0.014, 0.014, c_steel, c_steel, 8)
		_hero_seg_tube(leg_parts, Vector3(side * 0.048, -0.84, 0.145), Vector3(side * 0.044, -1.14, 0.015), 0.013, 0.013, c_steel, c_steel, 8)
		# Ankle cuff rivets
		for b_ang: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			leg_parts.append({"type": "sphere", "pos": Vector3(cos(b_ang) * 0.066, -1.03, 0.02 + sin(b_ang) * 0.066), "radius": 0.011, "segs": 8, "rings": 5, "col": c_steel})
		# Rear heel spur + 4 predatory clawed toes touching ground (sole -1.24)
		_hero_seg_tube(leg_parts, Vector3(0.0, -1.185, 0.03), Vector3(0.0, -1.23, 0.23), 0.024, 0.005, c_dark, c_dark, 8)
		for ti: int in range(4):
			var tx: float = -0.066 + float(ti) * 0.044
			var toe_len: float = 0.24 if (ti == 1 or ti == 2) else 0.19
			_hero_bezier_tube(
				leg_parts,
				Vector3(tx * 0.9, -1.19, -0.16),
				Vector3(tx * 1.15, -1.21, -0.16 - toe_len * 0.58),
				Vector3(tx * 1.24, -1.235, -0.16 - toe_len),
				0.021, 0.004, c_armor, c_dark, 6, 8
			)

		_make_hero_segment_mi(leg, [{"parts": leg_parts, "mat": "mat_unit_armor"}], str(info["name"]) + "Mesh", true)

	# 3. TorsoPivot -> TorsoMesh (1 MeshInstance3D, 2 DC: mat_unit_armor + mat_unit_biomech)
	var torso_pivot: Node3D = Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3(0.0, 1.32, 0.0)
	torso_pivot.rotation_degrees = Vector3(-11.0, 0.0, 0.0)
	body_pivot.add_child(torso_pivot)

	var torso_armor: Array[Dictionary] = [
		{"type": "beveled_plate", "pos": Vector3(0.0, 0.64, -0.18), "size": Vector3(0.115, 0.44, 0.068), "bevel": 0.014, "col": c_armor},
		{"type": "beveled_plate", "pos": Vector3(0.0, 0.85, -0.10), "size": Vector3(0.76, 0.098, 0.148), "bevel": 0.018, "col": c_rust},
		# Angular riveted beveled scapulae
		{"type": "beveled_plate", "pos": Vector3(-0.22, 0.72, 0.165), "size": Vector3(0.24, 0.30, 0.064), "bevel": 0.014, "rot_deg": Vector3(8.0, 18.0, -14.0), "col": c_armor},
		{"type": "beveled_plate", "pos": Vector3(0.22, 0.72, 0.165), "size": Vector3(0.24, 0.30, 0.064), "bevel": 0.014, "rot_deg": Vector3(8.0, -18.0, 14.0), "col": c_armor},
		# Rounded shoulder pauldrons
		{"type": "sphere", "pos": Vector3(-0.45, 0.87, -0.05), "radius": 0.155, "segs": 16, "rings": 10, "col": c_rust},
		{"type": "sphere", "pos": Vector3(0.45, 0.87, -0.05), "radius": 0.155, "segs": 16, "rings": 10, "col": c_rust},
		# Broad sculpted pelvis & sacrum base
		{"type": "beveled_plate", "pos": Vector3(0.0, -0.05, 0.01), "size": Vector3(0.48, 0.21, 0.28), "bevel": 0.028, "col": c_armor},
		{"type": "beveled_plate", "pos": Vector3(-0.18, 0.03, -0.02), "size": Vector3(0.18, 0.14, 0.24), "bevel": 0.018, "rot_deg": Vector3(0.0, 0.0, 22.0), "col": c_rust},
		{"type": "beveled_plate", "pos": Vector3(0.18, 0.03, -0.02), "size": Vector3(0.18, 0.14, 0.24), "bevel": 0.018, "rot_deg": Vector3(0.0, 0.0, -22.0), "col": c_rust},
	]
	# Recessed sacrum perforations & chrome pauldron/scapula rivets
	for sp_pt: Vector3 in [Vector3(-0.07, -0.03, 0.145), Vector3(0.07, -0.03, 0.145), Vector3(-0.06, -0.09, 0.140), Vector3(0.06, -0.09, 0.140), Vector3(0.0, -0.06, 0.148)]:
		torso_armor.append({"type": "sphere", "pos": sp_pt, "radius": 0.022, "segs": 8, "rings": 5, "col": c_dark})
	for side: float in [-1.0, 1.0]:
		torso_armor.append({"type": "sphere", "pos": Vector3(side * 0.29, 0.81, 0.195), "radius": 0.014, "segs": 8, "rings": 5, "col": c_steel})
		torso_armor.append({"type": "sphere", "pos": Vector3(side * 0.16, 0.63, 0.195), "radius": 0.014, "segs": 8, "rings": 5, "col": c_steel})
		torso_armor.append({"type": "sphere", "pos": Vector3(side * 0.56, 0.89, -0.05), "radius": 0.018, "segs": 8, "rings": 5, "col": c_steel})
		torso_armor.append({"type": "sphere", "pos": Vector3(side * 0.45, 0.99, -0.05), "radius": 0.015, "segs": 8, "rings": 5, "col": c_steel})

	# 8 pairs of smooth arched Bezier forged iron ribs around the glowing crimson organic core
	for ri: int in range(8):
		var t_r: float = float(ri) / 7.0
		var ry: float = 0.28 + t_r * 0.54
		var arch_w: float = 0.185 + sin(t_r * PI) * 0.185
		var arch_fwd: float = -0.148 - sin(t_r * PI) * 0.088
		for side: float in [-1.0, 1.0]:
			_hero_bezier_tube(
				torso_armor,
				Vector3(side * 0.072, ry + 0.02, 0.145),
				Vector3(side * arch_w * 1.18, ry, -0.015),
				Vector3(side * (arch_w * 0.34), ry - 0.02, arch_fwd),
				0.026, 0.020, c_armor, c_rust, 8, 10
			)

	# 14 sculpted beveled dorsal spine vertebrae & swept jagged blade spikes (nape crest to sacrum)
	for si: int in range(14):
		var st_f: float = float(si) / 13.0
		var sy: float = 0.04 + st_f * 0.96
		var sx: float = sin(float(si) * 0.85) * 0.016
		var sz: float = 0.14 + sin(st_f * PI) * 0.068
		var spike_len: float = 0.095 + smoothstep(0.15, 0.88, st_f) * 0.115
		if si >= 9 and si <= 12:
			spike_len += 0.045
		torso_armor.append({"type": "beveled_plate", "pos": Vector3(sx, sy, sz), "size": Vector3(0.088, 0.052, 0.088), "bevel": 0.010, "rot_deg": Vector3(14.0, 0.0, 0.0), "col": c_armor})
		_hero_seg_tube(torso_armor, Vector3(sx, sy, sz + 0.02), Vector3(sx, sy + 0.055, sz + spike_len), 0.024, 0.004, c_rust, c_dark, 8)
		torso_armor.append({"type": "sphere", "pos": Vector3(sx, sy + 0.015, sz + 0.045), "radius": 0.011, "segs": 8, "rings": 5, "col": c_steel})

	# 4 smooth Bezier sagging dark power cables across back & shoulders
	_hero_bezier_tube(torso_armor, Vector3(-0.42, 0.88, 0.06), Vector3(-0.32, 0.72, 0.18), Vector3(-0.18, 0.82, 0.15), 0.016, 0.015, c_dark, c_dark, 10, 10)
	_hero_bezier_tube(torso_armor, Vector3(0.42, 0.88, 0.06), Vector3(0.32, 0.72, 0.18), Vector3(0.18, 0.82, 0.15), 0.016, 0.015, c_dark, c_dark, 10, 10)
	_hero_bezier_tube(torso_armor, Vector3(-0.32, 0.64, 0.08), Vector3(-0.34, 0.24, 0.19), Vector3(-0.19, 0.04, 0.10), 0.014, 0.014, c_dark, c_dark, 10, 10)
	_hero_bezier_tube(torso_armor, Vector3(0.32, 0.64, 0.08), Vector3(0.34, 0.24, 0.19), Vector3(0.19, 0.04, 0.10), 0.014, 0.014, c_dark, c_dark, 10, 10)

	# Wet emissive crimson biomech core, hourglass waist, muscular neck, and anterior tendons
	var torso_biomech: Array[Dictionary] = [
		{"type": "cyl", "pos": Vector3(0.0, 0.18, -0.01), "top_r": 0.145, "bot_r": 0.095, "height": 0.38, "segs": 14},
		{"type": "cyl", "pos": Vector3(0.0, 0.56, -0.01), "top_r": 0.195, "bot_r": 0.145, "height": 0.44, "segs": 14},
		{"type": "sphere", "pos": Vector3(0.0, 0.62, -0.05), "radius": 0.188, "segs": 16, "rings": 10},
		{"type": "cyl", "pos": Vector3(0.0, 0.94, -0.05), "top_r": 0.072, "bot_r": 0.105, "height": 0.22, "rot_deg": Vector3(14.0, 0.0, 0.0), "segs": 12},
	]
	_hero_bezier_tube(torso_biomech, Vector3(-0.19, 0.34, -0.06), Vector3(-0.22, 0.16, -0.10), Vector3(-0.13, 0.02, -0.08), 0.014, 0.012, Color.WHITE, Color.WHITE, 7, 8)
	_hero_bezier_tube(torso_biomech, Vector3(0.19, 0.34, -0.06), Vector3(0.22, 0.16, -0.10), Vector3(0.13, 0.02, -0.08), 0.014, 0.012, Color.WHITE, Color.WHITE, 7, 8)

	_make_hero_segment_mi(torso_pivot, [
		{"parts": torso_armor, "mat": "mat_unit_armor"},
		{"parts": torso_biomech, "mat": "mat_unit_biomech"},
	], "TorsoMesh", true)

	# 4..7. Slender mechanical arms & hydraulic forearms + curved multi-jointed claws (4 MeshInstance3D, 4 DC total)
	for info: Dictionary in [
		{"arm": "LeftArmPivot", "forearm": "LeftForearmPivot", "hand": "LeftHandPivot", "trail": "LeftClawTrail", "x": -0.49, "y": 0.86, "upper_len": 0.68, "fore_len": 0.74, "side": -1.0},
		{"arm": "RightArmPivot", "forearm": "RightForearmPivot", "hand": "RightHandPivot", "trail": "RightClawTrail", "x": 0.49, "y": 0.86, "upper_len": 0.68, "fore_len": 0.74, "side": 1.0},
	]:
		var side: float = float(info["side"])
		var upper_len: float = float(info["upper_len"])
		var fore_len: float = float(info["fore_len"])
		var arm: Node3D = Node3D.new()
		arm.name = str(info["arm"])
		arm.position = Vector3(float(info["x"]), float(info["y"]), -0.04)
		torso_pivot.add_child(arm)

		var arm_parts: Array[Dictionary] = [
			{"type": "cyl", "pos": Vector3(0.0, -upper_len * 0.5, 0.0), "top_r": 0.056, "bot_r": 0.042, "height": upper_len, "segs": 12, "col": c_armor},
			{"type": "beveled_plate", "pos": Vector3(side * 0.025, -upper_len * 0.42, 0.0), "size": Vector3(0.058, upper_len * 0.52, 0.080), "bevel": 0.012, "col": c_rust},
			{"type": "cyl", "pos": Vector3(-side * 0.040, -upper_len * 0.48, 0.022), "top_r": 0.017, "bot_r": 0.014, "height": upper_len * 0.88, "segs": 8, "col": c_blood},
			{"type": "cyl", "pos": Vector3(side * 0.048, -upper_len * 0.46, -0.026), "top_r": 0.014, "bot_r": 0.014, "height": upper_len * 0.86, "segs": 8, "col": c_steel},
			{"type": "cyl", "pos": Vector3(side * 0.032, -upper_len * 0.52, 0.032), "top_r": 0.011, "bot_r": 0.011, "height": upper_len * 0.72, "segs": 8, "col": c_steel},
			{"type": "cyl", "pos": Vector3(0.0, -upper_len, 0.0), "top_r": 0.062, "bot_r": 0.062, "height": 0.11, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 12, "col": c_dark},
		]
		_make_hero_segment_mi(arm, [{"parts": arm_parts, "mat": "mat_unit_armor"}], str(info["arm"]) + "Mesh", true)

		var forearm: Node3D = Node3D.new()
		forearm.name = str(info["forearm"])
		forearm.position = Vector3(0.0, -upper_len, 0.0)
		arm.add_child(forearm)

		var fore_parts: Array[Dictionary] = [
			{"type": "cyl", "pos": Vector3(0.0, -fore_len * 0.5, -0.02), "top_r": 0.046, "bot_r": 0.028, "height": fore_len, "rot_deg": Vector3(4.0, 0.0, 0.0), "segs": 12, "col": c_steel},
			{"type": "beveled_plate", "pos": Vector3(side * 0.022, -fore_len * 0.34, -0.015), "size": Vector3(0.052, fore_len * 0.42, 0.070), "bevel": 0.010, "col": Color(0.55, 0.50, 0.46)},
			{"type": "cyl", "pos": Vector3(-side * 0.036, -fore_len * 0.46, 0.022), "top_r": 0.013, "bot_r": 0.013, "height": fore_len * 0.84, "rot_deg": Vector3(4.0, 0.0, 0.0), "segs": 8, "col": c_steel},
			{"type": "cyl", "pos": Vector3(side * 0.034, -fore_len * 0.52, -0.038), "top_r": 0.011, "bot_r": 0.011, "height": fore_len * 0.74, "rot_deg": Vector3(4.0, 0.0, 0.0), "segs": 8, "col": c_steel},
			{"type": "sphere", "pos": Vector3(0.0, -fore_len, -0.045), "radius": 0.045, "segs": 12, "rings": 8, "col": c_dark},
			# Seamlessly attached palm at wrist (Y = -fore_len, Z = -0.05)
			{"type": "beveled_plate", "pos": Vector3(0.0, -fore_len - 0.065, -0.068), "size": Vector3(0.118, 0.132, 0.056), "bevel": 0.012, "col": Color(0.52, 0.46, 0.42)},
		]
		# 4 long curved multi-jointed claws + opposing thumb
		for ci: int in range(4):
			var cx: float = -0.048 + float(ci) * 0.032
			var len1: float = 0.165 if (ci == 1 or ci == 2) else 0.130
			var len2: float = 0.155 if (ci == 1 or ci == 2) else 0.120
			var p_k: Vector3 = Vector3(cx, -fore_len - 0.118, -0.070)
			var p_m: Vector3 = Vector3(cx * 1.16, -fore_len - 0.118 - len1 * 0.90, -0.108)
			var p_t: Vector3 = Vector3(cx * 1.08, -fore_len - 0.118 - len1 * 0.90 - len2 * 0.84, -0.202)
			_hero_bezier_tube(fore_parts, p_k, p_m, p_t, 0.016, 0.0025, c_steel, c_dark, 8, 8)
			fore_parts.append({"type": "sphere", "pos": p_m, "radius": 0.014, "segs": 8, "rings": 5, "col": c_dark})
		_hero_bezier_tube(
			fore_parts,
			Vector3(-side * 0.058, -fore_len - 0.062, -0.072),
			Vector3(-side * 0.125, -fore_len - 0.118, -0.106),
			Vector3(-side * 0.112, -fore_len - 0.188, -0.168),
			0.016, 0.0025, c_steel, c_dark, 7, 8
		)
		_make_hero_segment_mi(forearm, [{"parts": fore_parts, "mat": "mat_unit_hydraulics"}], str(info["forearm"]) + "Mesh", true)

		# Keep HandPivot Node3D at wrist for claw trails & EntityVisuals compatibility
		var hand: Node3D = Node3D.new()
		hand.name = str(info["hand"])
		hand.position = Vector3(0.0, -fore_len, -0.05)
		forearm.add_child(hand)

		var trail: Node3D = _make_claw_trail(str(info["trail"]))
		if trail != null:
			trail.position = Vector3(0.0, -0.32, -0.11)
			hand.add_child(trail)

	# 8..11. Head & animated face pivots (4 MeshInstance3D, 4 DC total, 0 shadow lights)
	MonsterFaceBuilder.build_head(torso_pivot)

	var aura: GPUParticles3D = GPUParticles3D.new()
	aura.name = "EntityAuraParticles"
	aura.add_to_group("decor_particles")
	aura.position = Vector3(0.0, 1.45, 0.0)
	aura.amount = 12
	aura.lifetime = 2.4
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.38, 0.95, 0.28)
	pm.gravity = Vector3(0.0, 0.18, 0.0)
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.16
	pm.scale_min = 0.55
	pm.scale_max = 1.15
	pm.color = Color(0.07, 0.086, 0.12, 0.08)
	aura.process_material = pm

	var aura_quad: QuadMesh = QuadMesh.new()
	aura_quad.size = Vector2(1.0, 1.0)
	var aura_mat: StandardMaterial3D = StandardMaterial3D.new()
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.albedo_color = Color(0.07, 0.086, 0.12, 0.85)
	aura_mat.albedo_texture = VFXFactory.get_smoke_puff_texture()
	aura_mat.vertex_color_use_as_albedo = true
	aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	aura_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	aura_mat.billboard_keep_scale = true
	aura_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	aura_mat.distance_fade_min_distance = 1.4
	aura_mat.distance_fade_max_distance = 2.4
	aura_quad.material = aura_mat
	aura.draw_pass_1 = aura_quad
	root.add_child(aura)

	return root

static func get_bollard_mesh() -> ArrayMesh:
	if _bollard_cache != null:
		return _bollard_cache
	_bollard_cache = build_multi_surface_mesh([
		{"parts": [
			{"type": "cyl", "pos": Vector3(0.0, 0.44, 0.0), "top_r": 0.082, "bot_r": 0.088, "height": 0.88, "segs": 8},
		], "mat": "hazard_yellow_black"},
		{"parts": [
			{"pos": Vector3(0.0, 0.03, 0.0), "size": Vector3(0.28, 0.06, 0.28)},
			{"type": "cyl", "pos": Vector3(0.0, 0.90, 0.0), "top_r": 0.072, "bot_r": 0.088, "height": 0.06, "segs": 8},
		], "mat": "dark_steel_trim"},
	])
	return _bollard_cache


static func get_floor_grate_mesh() -> ArrayMesh:
	if _floor_grate_cache != null:
		return _floor_grate_cache
	var bars: Array[Dictionary] = [
		{"pos": Vector3(-0.34, 0.009, 0.0), "size": Vector3(0.05, 0.018, 2.4)},
		{"pos": Vector3(0.34, 0.009, 0.0), "size": Vector3(0.05, 0.018, 2.4)},
	]
	for i: int in range(13):
		bars.append({"pos": Vector3(0.0, 0.010, -1.14 + float(i) * 0.19), "size": Vector3(0.68, 0.016, 0.055)})
	_floor_grate_cache = build_multi_surface_mesh([
		{"parts": [{"pos": Vector3(0.0, 0.004, 0.0), "size": Vector3(0.74, 0.008, 2.42)}], "mat": "dark_steel_trim"},
		{"parts": bars, "mat": "rack_upright_steel"},
	])
	return _floor_grate_cache


static func get_wall_conduit_box_mesh() -> ArrayMesh:
	if _wall_conduit_cache != null:
		return _wall_conduit_cache
	_wall_conduit_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 1.35, 0.06), "size": Vector3(0.34, 0.44, 0.12)},
			{"pos": Vector3(0.0, 0.78, 0.05), "size": Vector3(0.18, 0.16, 0.09)},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(-0.08, 3.0, 0.045), "top_r": 0.025, "bot_r": 0.025, "height": 5.2, "segs": 6},
			{"type": "cyl", "pos": Vector3(0.08, 3.0, 0.045), "top_r": 0.025, "bot_r": 0.025, "height": 5.2, "segs": 6},
		], "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.0, 1.48, 0.125), "size": Vector3(0.12, 0.06, 0.014)}], "mat": "hazard_yellow_black"},
	])
	return _wall_conduit_cache


static func get_overhead_duct_mesh(length: float) -> ArrayMesh:
	var key: String = "%.1f" % length
	if _overhead_duct_cache.has(key):
		return _overhead_duct_cache[key] as ArrayMesh
	var metal: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.95, 0.52, length)},
	]
	var trim: Array[Dictionary] = []
	var steps: int = maxi(2, int(floor(length / 6.0)))
	for i: int in range(steps + 1):
		var z: float = -length * 0.46 + float(i) * (length * 0.92 / float(steps))
		trim.append({"pos": Vector3(0.0, 0.0, z), "size": Vector3(1.03, 0.60, 0.09)})
		trim.append({"type": "cyl", "pos": Vector3(-0.42, 0.55, z), "top_r": 0.018, "bot_r": 0.018, "height": 0.85, "segs": 5})
		trim.append({"type": "cyl", "pos": Vector3(0.42, 0.55, z), "top_r": 0.018, "bot_r": 0.018, "height": 0.85, "segs": 5})
		if i < steps:
			metal.append({"pos": Vector3(0.49, -0.02, z + 1.5), "size": Vector3(0.04, 0.22, 0.65)})
			metal.append({"pos": Vector3(-0.49, -0.02, z + 1.5), "size": Vector3(0.04, 0.22, 0.65)})
	var mesh: ArrayMesh = build_multi_surface_mesh([
		{"parts": metal, "mat": "corrugated_metal"},
		{"parts": trim, "mat": "dark_steel_trim"},
	])
	_overhead_duct_cache[key] = mesh
	return mesh


static func get_extinguisher_cabinet_mesh() -> ArrayMesh:
	if _extinguisher_cache != null:
		return _extinguisher_cache
	_extinguisher_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.42, 0.72, 0.22)},
		], "mat": "red_valve"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(0.0, -0.04, 0.05), "top_r": 0.088, "bot_r": 0.088, "height": 0.48, "segs": 8},
			{"pos": Vector3(0.0, 0.0, 0.115), "size": Vector3(0.32, 0.56, 0.016)},
		], "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.0, 0.29, 0.116), "size": Vector3(0.28, 0.08, 0.014)}], "mat": "hazard_yellow_black"},
	])
	return _extinguisher_cache


static func get_pallet_jack_mesh() -> ArrayMesh:
	if _pallet_jack_cache != null:
		return _pallet_jack_cache
	_pallet_jack_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(-0.22, 0.08, -0.22), "size": Vector3(0.16, 0.08, 1.15)},
			{"pos": Vector3(0.22, 0.08, -0.22), "size": Vector3(0.16, 0.08, 1.15)},
			{"pos": Vector3(0.0, 0.24, 0.36), "size": Vector3(0.56, 0.32, 0.26)},
		], "mat": "rack_beam_orange_rust"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(0.0, 0.68, 0.44), "top_r": 0.028, "bot_r": 0.032, "height": 0.88, "rot_deg": Vector3(16.0, 0.0, 0.0), "segs": 6},
			{"pos": Vector3(0.0, 1.09, 0.56), "size": Vector3(0.32, 0.05, 0.06)},
			{"type": "cyl", "pos": Vector3(-0.22, 0.05, -0.68), "top_r": 0.05, "bot_r": 0.05, "height": 0.12, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 8},
			{"type": "cyl", "pos": Vector3(0.22, 0.05, -0.68), "top_r": 0.05, "bot_r": 0.05, "height": 0.12, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 8},
			{"type": "cyl", "pos": Vector3(0.0, 0.08, 0.42), "top_r": 0.08, "bot_r": 0.08, "height": 0.16, "rot_deg": Vector3(0.0, 0.0, 90.0), "segs": 8},
		], "mat": "dark_steel_trim"},
	])
	return _pallet_jack_cache


static func get_zone_props_mesh(zone_name: String) -> ArrayMesh:
	if _zone_props_cache.has(zone_name):
		return _zone_props_cache[zone_name] as ArrayMesh
	var mesh: ArrayMesh
	match zone_name:
		"security_post":
			mesh = build_multi_surface_mesh([
				{"parts": [
					# Dual-CRT desk extension & steel document safe
					{"pos": Vector3(6.6, 0.42, 2.0), "size": Vector3(1.1, 0.84, 0.78)},
					{"pos": Vector3(1.2, 0.85, 2.0), "size": Vector3(0.85, 1.70, 0.62)},
					# Wall regulation board
					{"pos": Vector3(0.38, 1.85, 5.2), "size": Vector3(0.06, 1.25, 1.8)},
				], "mat": "rack_upright_steel"},
				{"parts": [
					{"pos": Vector3(6.6, 1.06, 1.84), "size": Vector3(0.46, 0.34, 0.38), "rot_deg": Vector3(0.0, 14.0, 0.0)},
					{"pos": Vector3(8.55, 1.06, 1.84), "size": Vector3(0.42, 0.32, 0.34), "rot_deg": Vector3(0.0, -22.0, 0.0)},
					# Guard chair
					{"pos": Vector3(7.4, 0.46, 3.05), "size": Vector3(0.50, 0.07, 0.50)},
					{"pos": Vector3(7.4, 0.82, 3.28), "size": Vector3(0.48, 0.58, 0.07)},
					{"type": "cyl", "pos": Vector3(7.4, 0.24, 3.05), "top_r": 0.04, "bot_r": 0.04, "height": 0.44, "segs": 6},
					{"pos": Vector3(7.4, 0.04, 3.05), "size": Vector3(0.52, 0.06, 0.52)},
				], "mat": "dark_steel_trim"},
				{"parts": [
					{"pos": Vector3(6.6, 1.07, 2.03), "size": Vector3(0.36, 0.24, 0.02), "rot_deg": Vector3(0.0, 14.0, 0.0)},
				], "mat": "target_stripe_b"},
				{"parts": [
					{"pos": Vector3(0.42, 1.85, 5.2), "size": Vector3(0.02, 0.98, 1.52)},
				], "mat": "hazard_yellow_black"},
			])
		"packing_bay":
			mesh = build_multi_surface_mesh([
				{"parts": [
					# Wrap-film rack & floor scale plate
					{"pos": Vector3(44.2, 0.95, 6.2), "size": Vector3(0.10, 1.9, 0.10)},
					{"pos": Vector3(44.2, 0.95, 7.6), "size": Vector3(0.10, 1.9, 0.10)},
					{"pos": Vector3(44.2, 0.08, 16.0), "size": Vector3(1.6, 0.16, 1.6)},
				], "mat": "rack_upright_steel"},
				{"parts": [
					{"type": "cyl", "pos": Vector3(44.2, 1.35, 6.9), "top_r": 0.16, "bot_r": 0.16, "height": 1.30, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
					{"type": "cyl", "pos": Vector3(44.2, 0.72, 6.9), "top_r": 0.16, "bot_r": 0.16, "height": 1.30, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
					# Flat stacked cardboard sheets
					{"pos": Vector3(41.8, 0.22, 6.8), "size": Vector3(1.15, 0.44, 0.95)},
				], "mat": "cardboard_worn"},
				{"parts": [
					{"pos": Vector3(44.2, 0.165, 16.0), "size": Vector3(1.52, 0.02, 1.52)},
				], "mat": "hazard_yellow_black"},
			])
		"breaker_room":
			mesh = build_multi_surface_mesh([
				{"parts": [
					# Heavy ribbed transformer cabinets & overhead busbars
					{"pos": Vector3(2.2, 1.25, 45.8), "size": Vector3(2.1, 2.5, 1.2)},
					{"pos": Vector3(10.8, 1.25, 36.2), "size": Vector3(1.8, 2.5, 1.1)},
					{"pos": Vector3(6.8, 5.1, 41.0), "size": Vector3(11.0, 0.26, 0.42)},
				], "mat": "rack_upright_steel"},
				{"parts": [
					{"pos": Vector3(2.2, 2.58, 45.8), "size": Vector3(1.8, 0.18, 0.9)},
					{"pos": Vector3(10.8, 2.58, 36.2), "size": Vector3(1.5, 0.18, 0.85)},
					# Rubber dielectric mats in front of FuseBox_1 and transformer
					{"pos": Vector3(1.45, 0.015, 41.0), "size": Vector3(1.25, 0.03, 2.2)},
					{"pos": Vector3(2.2, 0.015, 44.5), "size": Vector3(2.1, 0.03, 1.1)},
				], "mat": "dark_steel_trim"},
				{"parts": [
					{"pos": Vector3(2.2, 1.72, 45.18), "size": Vector3(0.55, 0.24, 0.02)},
				], "mat": "hazard_yellow_black"},
			])
		"cold_storage":
			mesh = build_multi_surface_mesh([
				{"parts": [
					# Twin vertical cryo-reservoir tanks + wall heat-exchanger fins
					{"type": "cyl", "pos": Vector3(45.8, 1.85, 45.2), "top_r": 0.95, "bot_r": 0.95, "height": 3.7, "segs": 12},
					{"type": "cyl", "pos": Vector3(43.2, 1.65, 45.4), "top_r": 0.78, "bot_r": 0.78, "height": 3.3, "segs": 12},
					{"pos": Vector3(17.5, 2.6, 47.42), "size": Vector3(2.8, 1.6, 0.28)},
					{"pos": Vector3(40.5, 2.6, 47.42), "size": Vector3(2.8, 1.6, 0.28)},
				], "mat": "pipe_industrial"},
				{"parts": [
					{"type": "cyl", "pos": Vector3(45.8, 3.82, 45.2), "top_r": 0.52, "bot_r": 0.88, "height": 0.28, "segs": 12},
					{"type": "cyl", "pos": Vector3(43.2, 3.40, 45.4), "top_r": 0.42, "bot_r": 0.72, "height": 0.24, "segs": 12},
					{"pos": Vector3(44.5, 2.8, 45.2), "size": Vector3(2.2, 0.16, 0.16)},
				], "mat": "dark_steel_trim"},
				{"parts": [
					{"pos": Vector3(45.8, 2.4, 44.22), "size": Vector3(0.45, 0.18, 0.04)},
				], "mat": "target_stripe_b"},
			])
		_:
			mesh = ArrayMesh.new()
	_zone_props_cache[zone_name] = mesh
	return mesh


static func create_obstacle_mesh(obs_id: String) -> ArrayMesh:
	match obs_id:
		"obs_pallet_west_north":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(0.0, 0.08, 0.0), "size": Vector3(1.5, 0.14, 1.3)},
					{"pos": Vector3(0.08, 0.24, -0.04), "size": Vector3(1.45, 0.14, 1.25), "rot_deg": Vector3(0.0, 8.0, 2.0)},
				], "mat": "wood_pallet"},
				{"parts": [
					{"pos": Vector3(-0.22, 0.66, 0.06), "size": Vector3(0.86, 0.72, 0.78), "rot_deg": Vector3(0.0, -6.0, 0.0)},
					{"pos": Vector3(0.32, 0.62, -0.18), "size": Vector3(0.72, 0.64, 0.68), "rot_deg": Vector3(4.0, 12.0, -6.0)},
					{"pos": Vector3(0.0, 1.20, 0.0), "size": Vector3(0.76, 0.52, 0.64), "rot_deg": Vector3(-4.0, 18.0, 6.0)},
				], "mat": "cardboard_worn"},
				{"parts": [{"pos": Vector3(0.55, 0.18, 0.52), "size": Vector3(0.55, 0.36, 0.34), "rot_deg": Vector3(0.0, 32.0, 0.0)}], "mat": "rack_beam_orange_rust"},
			])
		"obs_crates_a_mid":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(-0.85, 0.42, 0.10), "size": Vector3(1.1, 0.84, 0.95), "rot_deg": Vector3(0.0, 10.0, -4.0)},
					{"pos": Vector3(0.18, 0.48, -0.14), "size": Vector3(1.2, 0.96, 1.05), "rot_deg": Vector3(4.0, -12.0, 6.0)},
					{"pos": Vector3(0.95, 0.38, 0.22), "size": Vector3(0.95, 0.76, 0.88), "rot_deg": Vector3(-3.0, 16.0, 4.0)},
					{"pos": Vector3(-0.22, 1.18, 0.02), "size": Vector3(0.98, 0.72, 0.84), "rot_deg": Vector3(6.0, 22.0, -8.0)},
				], "mat": "cardboard_worn"},
				{"parts": [
					{"pos": Vector3(0.0, 0.08, 0.42), "size": Vector3(2.8, 0.14, 0.95), "rot_deg": Vector3(0.0, -4.0, 0.0)},
					{"pos": Vector3(-0.55, 1.05, -0.35), "size": Vector3(1.2, 0.12, 0.9), "rot_deg": Vector3(18.0, 12.0, -10.0)},
				], "mat": "wood_pallet"},
			])
		"obs_beam_b_north":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(0.0, 0.56, 0.0), "size": Vector3(3.15, 0.28, 0.32), "rot_deg": Vector3(0.0, 14.0, -22.0)},
					{"pos": Vector3(-0.18, 0.28, 0.36), "size": Vector3(2.6, 0.18, 0.22), "rot_deg": Vector3(0.0, -10.0, 8.0)},
				], "mat": "rack_beam_orange_rust"},
				{"parts": [
					{"pos": Vector3(-0.85, 0.48, -0.25), "size": Vector3(0.92, 0.96, 0.86), "rot_deg": Vector3(0.0, -8.0, 12.0)},
					{"pos": Vector3(0.88, 0.36, 0.18), "size": Vector3(0.84, 0.72, 0.78), "rot_deg": Vector3(6.0, 18.0, -6.0)},
				], "mat": "cardboard_worn"},
			])
		"obs_barrels_east":
			return build_multi_surface_mesh([
				{"parts": [
					{"type": "cyl", "pos": Vector3(-0.48, 0.44, -0.22), "top_r": 0.30, "bot_r": 0.30, "height": 0.88, "segs": 10},
					{"type": "cyl", "pos": Vector3(0.28, 0.30, 0.22), "top_r": 0.30, "bot_r": 0.30, "height": 0.92, "rot_deg": Vector3(0.0, 32.0, 90.0), "segs": 10},
					{"type": "cyl", "pos": Vector3(0.18, 0.30, -0.52), "top_r": 0.30, "bot_r": 0.30, "height": 0.92, "rot_deg": Vector3(90.0, 18.0, 0.0), "segs": 10},
					{"type": "cyl", "pos": Vector3(-0.22, 0.88, -0.05), "top_r": 0.30, "bot_r": 0.30, "height": 0.86, "rot_deg": Vector3(22.0, 0.0, 74.0), "segs": 10},
				], "mat": "rack_beam_orange_rust"},
				{"parts": [{"type": "cyl", "pos": Vector3(0.0, 0.015, 0.0), "top_r": 0.98, "bot_r": 0.98, "height": 0.02, "segs": 10}], "mat": "dark_steel_trim"},
			])
		"obs_duct_aisle00_mid":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(0.0, 0.68, 0.0), "size": Vector3(2.15, 1.18, 1.65), "rot_deg": Vector3(4.0, 8.0, -8.0)},
					{"pos": Vector3(-0.18, 1.28, -0.15), "size": Vector3(1.55, 0.42, 1.22), "rot_deg": Vector3(-8.0, -14.0, 14.0)},
				], "mat": "corrugated_metal"},
				{"parts": [
					{"pos": Vector3(0.0, 0.72, 0.0), "size": Vector3(2.26, 1.28, 0.14), "rot_deg": Vector3(4.0, 8.0, -8.0)},
					{"pos": Vector3(-0.78, 0.25, 0.88), "size": Vector3(0.45, 0.42, 0.42), "rot_deg": Vector3(12.0, 20.0, -6.0)},
				], "mat": "dark_steel_trim"},
			])
		"obs_collapse_b_south":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(-0.85, 0.44, 0.0), "size": Vector3(1.05, 0.88, 0.92), "rot_deg": Vector3(4.0, 12.0, -6.0)},
					{"pos": Vector3(0.55, 0.52, -0.12), "size": Vector3(1.15, 1.04, 0.96), "rot_deg": Vector3(-6.0, -15.0, 10.0)},
					{"pos": Vector3(-0.12, 1.14, 0.08), "size": Vector3(1.0, 0.68, 0.82), "rot_deg": Vector3(8.0, 18.0, -12.0)},
				], "mat": "rack_upright_steel"},
				{"parts": [
					{"pos": Vector3(0.1, 0.12, 0.35), "size": Vector3(2.6, 0.16, 0.95), "rot_deg": Vector3(0.0, 6.0, 4.0)},
				], "mat": "wood_pallet"},
			])
		"obs_truss_cold_mid":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(0.0, 0.58, 0.0), "size": Vector3(3.45, 0.48, 0.52), "rot_deg": Vector3(0.0, -8.0, -14.0)},
					{"pos": Vector3(0.2, 0.92, -0.25), "size": Vector3(2.6, 0.22, 0.24), "rot_deg": Vector3(6.0, 12.0, 12.0)},
				], "mat": "dark_steel_trim"},
				{"parts": [
					{"type": "cyl", "pos": Vector3(-0.35, 0.42, 0.45), "top_r": 0.16, "bot_r": 0.16, "height": 2.9, "rot_deg": Vector3(0.0, 14.0, 82.0), "segs": 10},
					{"type": "cyl", "pos": Vector3(0.42, 0.32, -0.45), "top_r": 0.14, "bot_r": 0.14, "height": 2.4, "rot_deg": Vector3(0.0, -18.0, 88.0), "segs": 10},
				], "mat": "pipe_industrial"},
			])
		"obs_collapse_a_south":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(0.0, 0.72, 0.0), "size": Vector3(3.0, 0.14, 1.4), "rot_deg": Vector3(16.0, 8.0, -18.0)},
					{"pos": Vector3(-0.95, 0.55, 0.22), "size": Vector3(0.95, 1.1, 0.85), "rot_deg": Vector3(0.0, -12.0, 14.0)},
				], "mat": "rack_upright_steel"},
				{"parts": [
					{"pos": Vector3(0.45, 0.48, -0.10), "size": Vector3(1.15, 0.96, 0.95), "rot_deg": Vector3(8.0, 18.0, -8.0)},
					{"pos": Vector3(-0.18, 1.18, -0.18), "size": Vector3(0.88, 0.68, 0.78), "rot_deg": Vector3(-6.0, 24.0, 10.0)},
				], "mat": "cardboard_worn"},
			])
		"obs_barricade_pack_south":
			return build_multi_surface_mesh([
				{"parts": [
					{"pos": Vector3(0.0, 0.62, 0.0), "size": Vector3(2.35, 1.18, 1.35), "rot_deg": Vector3(0.0, -10.0, 8.0)},
				], "mat": "rack_upright_steel"},
				{"parts": [
					{"pos": Vector3(-0.62, 0.74, 0.72), "size": Vector3(0.08, 1.24, 0.08)},
					{"pos": Vector3(0.62, 0.74, 0.72), "size": Vector3(0.08, 1.24, 0.08)},
					{"pos": Vector3(0.0, 1.28, 0.72), "size": Vector3(1.36, 0.08, 0.08)},
				], "mat": "dark_steel_trim"},
				{"parts": [{"pos": Vector3(0.0, 0.14, 0.71), "size": Vector3(2.2, 0.14, 0.04)}], "mat": "hazard_yellow_black"},
			])
	return ArrayMesh.new()


static func get_debris_chunk_mesh() -> ArrayMesh:
	if _debris_chunk_cache != null:
		return _debris_chunk_cache
	_debris_chunk_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.04, 0.0), "size": Vector3(0.32, 0.08, 0.24), "rot_deg": Vector3(4.0, 18.0, -2.0)},
			{"pos": Vector3(0.22, 0.03, 0.16), "size": Vector3(0.18, 0.06, 0.14), "rot_deg": Vector3(0.0, -28.0, 6.0)},
		], "mat": "cardboard_worn"},
		{"parts": [
			{"pos": Vector3(-0.18, 0.025, 0.12), "size": Vector3(0.42, 0.045, 0.10), "rot_deg": Vector3(0.0, 34.0, 0.0)},
		], "mat": "wood_pallet"},
	])
	return _debris_chunk_cache


static func get_hanging_cable_mesh() -> ArrayMesh:
	if _hanging_cable_cache != null:
		return _hanging_cable_cache
	var parts: Array[Dictionary] = []
	_append_catenary_cable(parts, Vector3(-0.9, 0.0, 0.0), Vector3(0.9, 0.0, 0.0), 1.65, 0.026, 7)
	_append_catenary_cable(parts, Vector3(-0.4, 0.0, 0.2), Vector3(0.6, 0.0, -0.2), 2.10, 0.018, 7)
	_hanging_cable_cache = merge_primitives_to_mesh(parts, ProceduralMaterials.get_material("dark_steel_trim"))
	return _hanging_cable_cache


static func get_claw_mark_mesh() -> ArrayMesh:
	if _claw_mark_cache != null:
		return _claw_mark_cache
	var parts: Array[Dictionary] = []
	for i: int in range(3):
		var ox: float = (float(i) - 1.0) * 0.11
		var len_m: float = 0.68 - absf(float(i) - 1.0) * 0.12
		parts.append({"pos": Vector3(ox, 0.0, 0.0), "size": Vector3(0.028, len_m, 0.016), "rot_deg": Vector3(0.0, 0.0, -18.0 + float(i) * 4.0)})
	_claw_mark_cache = merge_primitives_to_mesh(parts, ProceduralMaterials.get_material("entity_wet_tissue"))
	return _claw_mark_cache


static func get_bio_vein_mesh() -> ArrayMesh:
	if _bio_vein_cache != null:
		return _bio_vein_cache
	var parts: Array[Dictionary] = []
	_append_catenary_cable(parts, Vector3(-0.8, 0.04, 0.0), Vector3(0.8, 0.04, 0.2), -0.35, 0.042, 6)
	_append_catenary_cable(parts, Vector3(-0.3, 0.04, -0.4), Vector3(0.5, 0.52, 0.0), -0.18, 0.032, 5)
	_bio_vein_cache = merge_primitives_to_mesh(parts, ProceduralMaterials.get_material("entity_wet_tissue"))
	return _bio_vein_cache


static func create_window_crack_mesh(level: int) -> ArrayMesh:
	if level <= 0:
		return ArrayMesh.new()
	var parts: Array[Dictionary] = []
	var origin: Vector3 = Vector3(0.0, 0.12, -0.45) if level == 1 else Vector3(0.0, -0.04, 0.35)
	var rays: int = 6 if level == 1 else 10
	for i: int in range(rays):
		var ang: float = float(i) * (TAU / float(rays)) + float(i % 2) * 0.18
		var len_r: float = 0.38 + float(i % 3) * 0.16
		if level >= 2:
			len_r *= 1.35
		var end_p: Vector3 = origin + Vector3(0.0, sin(ang) * len_r * 0.72, cos(ang) * len_r)
		_append_segment_cyl(parts, origin, end_p, 0.005, 0.007, 4)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.88, 0.92, 0.52)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return merge_primitives_to_mesh(parts, mat)


static func get_floor_hazard_debris_mesh() -> ArrayMesh:
	if _hazard_debris_cache != null:
		return _hazard_debris_cache
	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.80, 0.88, 0.85)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.35
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var parts_glass: Array[Dictionary] = []
	var parts_tin: Array[Dictionary] = []
	for i: int in range(10):
		var a: float = float(i) * TAU / 10.0
		var r: float = 0.25 + float(i % 3) * 0.28
		var sz: float = 0.10 + float(i % 2) * 0.08
		parts_glass.append({"pos": Vector3(cos(a) * r, 0.015, sin(a) * r), "size": Vector3(sz, 0.018, sz * 0.7), "rot_deg": Vector3(0.0, float(i) * 41.0, 4.0)})
	for j: int in range(4):
		var aj: float = float(j) * TAU / 4.0 + 0.4
		parts_tin.append({"type": "cyl", "pos": Vector3(cos(aj) * 0.55, 0.035, sin(aj) * 0.55), "top_r": 0.055, "bot_r": 0.055, "height": 0.14, "rot_deg": Vector3(90.0, float(j) * 53.0, 0.0), "segs": 6})
	var out: ArrayMesh = ArrayMesh.new()
	var st1: SurfaceTool = SurfaceTool.new()
	st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Dictionary in parts_glass:
		var bx: BoxMesh = BoxMesh.new()
		bx.size = p["size"] as Vector3
		var rd: Vector3 = p["rot_deg"] as Vector3
		st1.append_from(bx, 0, Transform3D(Basis.from_euler(Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))), p["pos"] as Vector3))
	st1.commit(out)
	out.surface_set_material(0, glass_mat)
	var st2: SurfaceTool = SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p2: Dictionary in parts_tin:
		var cy: CylinderMesh = CylinderMesh.new()
		cy.top_radius = 0.055
		cy.bottom_radius = 0.055
		cy.height = 0.14
		cy.radial_segments = 6
		var rd2: Vector3 = p2["rot_deg"] as Vector3
		st2.append_from(cy, 0, Transform3D(Basis.from_euler(Vector3(deg_to_rad(rd2.x), deg_to_rad(rd2.y), deg_to_rad(rd2.z))), p2["pos"] as Vector3))
	st2.commit(out)
	out.surface_set_material(1, ProceduralMaterials.get_material("rack_upright_steel"))
	_hazard_debris_cache = out
	return _hazard_debris_cache


static func create_fire_shutter_door_mesh(width: float) -> ArrayMesh:
	var ribs: Array[Dictionary] = []
	for i: int in range(6):
		ribs.append({"pos": Vector3(0.0, 0.45 + float(i) * 0.42, 0.0), "size": Vector3(width - 0.08, 0.07, 0.22)})
	return build_multi_surface_mesh([
		{"parts": [{"pos": Vector3(0.0, 1.45, 0.0), "size": Vector3(width, 2.9, 0.16)}], "mat": "corrugated_metal"},
		{"parts": ribs, "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.0, 0.22, 0.0), "size": Vector3(width - 0.04, 0.30, 0.20)}], "mat": "hazard_yellow_black"},
	])


static func create_shutter_button_mesh() -> ArrayMesh:
	return build_multi_surface_mesh([
		{"parts": [{"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.24, 0.34, 0.10)}], "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.0, 0.0, 0.065), "size": Vector3(0.14, 0.14, 0.04)}], "mat": "emissive_amber"},
	])


static func create_vectra_gear_terminal_mesh() -> ArrayMesh:
	return build_multi_surface_mesh([
		{"parts": [{"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.28, 1.15, 0.78)}], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.15, 0.18, 0.0), "size": Vector3(0.06, 0.48, 0.62)},
			{"pos": Vector3(0.16, -0.32, 0.0), "size": Vector3(0.04, 0.20, 0.62)},
		], "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.185, 0.18, 0.0), "size": Vector3(0.02, 0.38, 0.50)}], "mat": "target_stripe_b"},
		{"parts": [{"pos": Vector3(0.185, -0.45, 0.0), "size": Vector3(0.02, 0.09, 0.58)}], "mat": "hazard_yellow_black"},
	])


static func create_manual_book_shelf() -> Node3D:
	# Wall-mounted steel shelf + industrial contractor manual in 1 batched ArrayMesh (0 lights, 0 shadows)
	var root: Node3D = Node3D.new()
	root.name = "ManualBookShelfVisual"

	var book_yaw: float = 8.0
	var book_pos: Vector3 = Vector3(0.14, 0.046, 0.02)
	var b_basis: Basis = Basis(Vector3.UP, deg_to_rad(book_yaw))
	var to_world := func(lp: Vector3) -> Vector3:
		return book_pos + b_basis * lp

	var mesh: ArrayMesh = build_multi_surface_mesh([
		# Surface 0: steel shelf, diagonal wall brackets, mounting strip, dark charcoal cover
		{"parts": [
			{"pos": Vector3(0.14, 0.0, 0.0), "size": Vector3(0.38, 0.04, 0.62)},
			{"pos": Vector3(0.32, -0.07, 0.0), "size": Vector3(0.03, 0.18, 0.60)},
			{"pos": Vector3(0.17, -0.09, -0.22), "size": Vector3(0.34, 0.032, 0.035), "rot_deg": Vector3(0.0, 0.0, 26.0)},
			{"pos": Vector3(0.17, -0.09, 0.22), "size": Vector3(0.34, 0.032, 0.035), "rot_deg": Vector3(0.0, 0.0, 26.0)},
			# Top & bottom hardcover boards
			{"pos": to_world.call(Vector3(0.0, 0.021, 0.0)), "size": Vector3(0.26, 0.008, 0.34), "rot_deg": Vector3(0.0, book_yaw, 0.0)},
			{"pos": to_world.call(Vector3(0.0, -0.021, 0.0)), "size": Vector3(0.26, 0.008, 0.34), "rot_deg": Vector3(0.0, book_yaw, 0.0)},
		], "mat": "dark_steel_trim"},
		# Surface 1: amber spine stripe & top badge stripe (subtle readability in dim SECURITY POST)
		{"parts": [
			{"pos": to_world.call(Vector3(-0.128, 0.0, 0.0)), "size": Vector3(0.018, 0.050, 0.342), "rot_deg": Vector3(0.0, book_yaw, 0.0)},
			{"pos": to_world.call(Vector3(-0.075, 0.027, 0.0)), "size": Vector3(0.050, 0.006, 0.28), "rot_deg": Vector3(0.0, book_yaw, 0.0)},
		], "mat": "target_stripe_a"},
		# Surface 2: metal binder rings along spine
		{"parts": [
			{"type": "cyl", "pos": to_world.call(Vector3(-0.136, 0.0, -0.10)), "top_r": 0.026, "bot_r": 0.026, "height": 0.014, "rot_deg": Vector3(90.0, book_yaw, 0.0), "segs": 8},
			{"type": "cyl", "pos": to_world.call(Vector3(-0.136, 0.0, 0.0)), "top_r": 0.026, "bot_r": 0.026, "height": 0.014, "rot_deg": Vector3(90.0, book_yaw, 0.0), "segs": 8},
			{"type": "cyl", "pos": to_world.call(Vector3(-0.136, 0.0, 0.10)), "top_r": 0.026, "bot_r": 0.026, "height": 0.014, "rot_deg": Vector3(90.0, book_yaw, 0.0), "segs": 8},
		], "mat": "rack_upright_steel"},
		# Surface 3: thin crimson bookmark ribbon peeking from front edge
		{"parts": [
			{"pos": to_world.call(Vector3(0.145, -0.002, 0.07)), "size": Vector3(0.048, 0.006, 0.020), "rot_deg": Vector3(0.0, book_yaw + 14.0, -10.0)},
		], "mat": "red_valve"},
	])

	# Surface 4: matte light-grey paper block inside the hardcover boards
	var paper_mat: StandardMaterial3D = StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.76, 0.74, 0.69)
	paper_mat.roughness = 0.92
	paper_mat.metallic = 0.0
	var st_paper: SurfaceTool = SurfaceTool.new()
	st_paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paper_box: BoxMesh = BoxMesh.new()
	paper_box.size = Vector3(0.24, 0.036, 0.32)
	st_paper.append_from(paper_box, 0, Transform3D(b_basis, to_world.call(Vector3(0.004, 0.0, 0.0))))
	st_paper.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, paper_mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "ShelfAndManualMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var lbl: Label3D = Label3D.new()
	lbl.name = "ShelfLabel"
	lbl.text = "MANUAL // #09"
	lbl.font_size = 24
	lbl.pixel_size = 0.0038
	lbl.modulate = Color("#f0b53e")
	lbl.outline_modulate = Color(0.04, 0.04, 0.05)
	lbl.outline_size = 6
	lbl.position = Vector3(-0.058, 0.0, 0.0)
	lbl.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	root.add_child(lbl)

	return root


static func create_contractor_avatar(slot_color: Color) -> Node3D:
	# Batched night-contractor silhouette (1.78 m tall, 1 MeshInstance3D, 0 shadow lights)
	var root: Node3D = Node3D.new()
	root.name = "ContractorAvatar"

	var body_mesh: ArrayMesh = build_multi_surface_mesh([
		# Surface 0: dark industrial jumpsuit, boots, arms, waist radio
		{"parts": [
			{"pos": Vector3(-0.11, 0.10, 0.0), "size": Vector3(0.14, 0.20, 0.22)},
			{"pos": Vector3(0.11, 0.10, 0.0), "size": Vector3(0.14, 0.20, 0.22)},
			{"pos": Vector3(-0.11, 0.50, 0.0), "size": Vector3(0.16, 0.62, 0.18)},
			{"pos": Vector3(0.11, 0.50, 0.0), "size": Vector3(0.16, 0.62, 0.18)},
			{"pos": Vector3(0.0, 1.12, 0.0), "size": Vector3(0.42, 0.64, 0.26)},
			{"pos": Vector3(-0.27, 1.10, 0.02), "size": Vector3(0.12, 0.52, 0.14), "rot_deg": Vector3(6.0, 0.0, 6.0)},
			{"pos": Vector3(0.27, 1.14, -0.06), "size": Vector3(0.12, 0.50, 0.14), "rot_deg": Vector3(-24.0, 0.0, -4.0)},
		], "mat": "dark_steel_trim"},
		# Surface 1: safety helmet shell & backpack
		{"parts": [
			{"type": "sphere", "pos": Vector3(0.0, 1.62, 0.0), "radius": 0.155},
			{"pos": Vector3(0.0, 1.54, -0.10), "size": Vector3(0.22, 0.06, 0.12)},
			{"pos": Vector3(0.0, 1.18, 0.20), "size": Vector3(0.32, 0.42, 0.16)},
		], "mat": "rack_upright_steel"},
	])

	# Surface 2: reflective slot-colored chest, back, and shoulder bands
	var stripe_mat: StandardMaterial3D = StandardMaterial3D.new()
	stripe_mat.albedo_color = slot_color
	stripe_mat.emission_enabled = true
	stripe_mat.emission = slot_color
	stripe_mat.emission_energy_multiplier = 0.28
	stripe_mat.roughness = 0.42
	var st_stripe: SurfaceTool = SurfaceTool.new()
	st_stripe.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sp: Dictionary in [
		{"pos": Vector3(0.0, 1.24, -0.135), "size": Vector3(0.38, 0.08, 0.02)},
		{"pos": Vector3(0.0, 1.06, -0.135), "size": Vector3(0.38, 0.06, 0.02)},
		{"pos": Vector3(0.0, 1.24, 0.285), "size": Vector3(0.28, 0.08, 0.02)},
		{"pos": Vector3(-0.27, 1.32, 0.0), "size": Vector3(0.13, 0.06, 0.15)},
		{"pos": Vector3(0.27, 1.32, 0.0), "size": Vector3(0.13, 0.06, 0.15)},
		{"pos": Vector3(0.0, 1.74, 0.0), "size": Vector3(0.18, 0.04, 0.22)},
	]:
		var bx: BoxMesh = BoxMesh.new()
		bx.size = sp["size"] as Vector3
		st_stripe.append_from(bx, 0, Transform3D(Basis.IDENTITY, sp["pos"] as Vector3))
	st_stripe.commit(body_mesh)
	body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, stripe_mat)

	var body_mi: MeshInstance3D = MeshInstance3D.new()
	body_mi.name = "AvatarMesh"
	body_mi.mesh = body_mesh
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body_mi)

	var name_lbl: Label3D = Label3D.new()
	name_lbl.name = "NameLabel"
	name_lbl.text = "CONTRACTOR"
	name_lbl.font_size = 28
	name_lbl.pixel_size = 0.004
	name_lbl.modulate = slot_color
	name_lbl.outline_modulate = Color(0.03, 0.04, 0.06)
	name_lbl.outline_size = 6
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.visibility_range_end = 15.0
	name_lbl.position = Vector3(0.0, 2.02, 0.0)
	root.add_child(name_lbl)

	# Shadowless remote flashlight (strictly 0 extra shadows across all teammates!)
	var rem_fl: SpotLight3D = SpotLight3D.new()
	rem_fl.name = "RemoteFlashlight"
	rem_fl.position = Vector3(0.22, 1.38, -0.25)
	rem_fl.light_color = Color("#f5f0e1")
	rem_fl.light_energy = 1.8
	rem_fl.shadow_enabled = false
	rem_fl.distance_fade_enabled = true
	rem_fl.distance_fade_begin = 22.0
	rem_fl.distance_fade_length = 8.0
	rem_fl.spot_range = 18.0
	rem_fl.spot_angle = 40.0
	rem_fl.visible = false
	root.add_child(rem_fl)

	return root


static func get_crawlway_frame_mesh() -> ArrayMesh:
	if _crawlway_frame_cache != null:
		return _crawlway_frame_cache
	var frame_parts: Array[Dictionary] = [
		{"pos": Vector3(-0.72, 0.66, 0.0), "size": Vector3(0.09, 1.32, 0.42)},
		{"pos": Vector3(0.72, 0.66, 0.0), "size": Vector3(0.09, 1.32, 0.42)},
		{"pos": Vector3(0.0, 1.30, 0.0), "size": Vector3(1.56, 0.10, 0.44)},
		{"pos": Vector3(0.0, 0.025, 0.0), "size": Vector3(1.48, 0.05, 0.42)},
	]
	var grate_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 1.24, 0.24), "size": Vector3(1.30, 0.06, 0.36), "rot_deg": Vector3(-18.0, 0.0, 0.0)},
		{"pos": Vector3(0.0, 1.24, -0.24), "size": Vector3(1.30, 0.06, 0.36), "rot_deg": Vector3(18.0, 0.0, 0.0)},
		{"pos": Vector3(-0.35, 1.18, 0.0), "size": Vector3(0.03, 0.16, 0.46)},
		{"pos": Vector3(0.35, 1.18, 0.0), "size": Vector3(0.03, 0.16, 0.46)},
	]
	var hazard_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 1.38, 0.22), "size": Vector3(1.52, 0.10, 0.03)},
		{"pos": Vector3(0.0, 1.38, -0.22), "size": Vector3(1.52, 0.10, 0.03)},
	]
	var mesh: ArrayMesh = build_multi_surface_mesh([
		{"parts": frame_parts, "mat": "dark_steel_trim"},
		{"parts": grate_parts, "mat": "rack_upright_steel"},
		{"parts": hazard_parts, "mat": "hazard_yellow_black"},
	])
	_crawlway_frame_cache = mesh
	return _crawlway_frame_cache


static func create_sentinel_drone() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SentinelVisual"

	# 1 batched chassis mesh (hull, twin thruster nacelles, camera turret housing, warning trim)
	var hull_mesh: ArrayMesh = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.76, 0.24, 0.88)},
			{"pos": Vector3(-0.46, 0.04, 0.0), "size": Vector3(0.18, 0.14, 0.62)},
			{"pos": Vector3(0.46, 0.04, 0.0), "size": Vector3(0.18, 0.14, 0.62)},
			{"pos": Vector3(0.0, -0.18, -0.26), "size": Vector3(0.32, 0.18, 0.34)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(-0.46, 0.12, 0.0), "top_r": 0.22, "bot_r": 0.24, "height": 0.07, "segs": 10},
			{"type": "cyl", "pos": Vector3(0.46, 0.12, 0.0), "top_r": 0.22, "bot_r": 0.24, "height": 0.07, "segs": 10},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.0, 0.125, -0.34), "size": Vector3(0.64, 0.05, 0.12)},
			{"pos": Vector3(0.0, 0.125, 0.34), "size": Vector3(0.64, 0.05, 0.12)},
		], "mat": "hazard_yellow_black"},
	])
	var hull_mi: MeshInstance3D = MeshInstance3D.new()
	hull_mi.name = "HullMesh"
	hull_mi.mesh = hull_mesh
	hull_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hull_mi)

	# 2nd MI: glowing optic eye lens (recolored by state: cyan/amber/red/off)
	var eye_mi: MeshInstance3D = MeshInstance3D.new()
	eye_mi.name = "EyeLens"
	var eye_sphere: SphereMesh = SphereMesh.new()
	eye_sphere.radius = 0.095
	eye_sphere.height = 0.19
	eye_sphere.radial_segments = 12
	eye_sphere.rings = 8
	eye_mi.mesh = eye_sphere
	var eye_mat: StandardMaterial3D = StandardMaterial3D.new()
	eye_mat.albedo_color = Color("#80e8ff")
	eye_mat.emission_enabled = true
	eye_mat.emission = Color("#80e8ff")
	eye_mat.emission_energy_multiplier = 2.6
	eye_mi.material_override = eye_mat
	eye_mi.position = Vector3(0.0, -0.18, -0.43)
	eye_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(eye_mi)

	# Shadowless ceiling scanner spotlight (strictly 0 extra shadow maps)
	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "ScannerSpot"
	spot.position = Vector3(0.0, -0.22, -0.42)
	spot.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
	spot.light_color = Color("#80e8ff")
	spot.light_energy = 3.2
	spot.spot_range = 10.5
	spot.spot_angle = 26.0
	spot.shadow_enabled = false
	spot.light_projector = LightProjectors.get_industrial_cage_gobo()
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 22.0
	spot.distance_fade_length = 8.0
	root.add_child(spot)

	return root


static func create_freight_elevator_cab() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CabGeometry"

	# Interior: 2.80 m (X:-1.4..+1.4) x 2.70 m (Y:0.0..2.70) x 2.80 m (Z:-1.4..+1.4)
	# Front wall Z=-1.35 has clear window opening X=-1.10..+1.10, Y=0.90..2.30
	# Two thin mullions strictly at X=±0.88 leaving X=-0.85..+0.85 unobstructed!
	var steel_parts: Array[Dictionary] = [
		# Floor slab & ceiling slab
		{"pos": Vector3(0.0, -0.05, 0.0), "size": Vector3(2.90, 0.10, 2.90)},
		{"pos": Vector3(0.0, 2.75, 0.0), "size": Vector3(2.90, 0.10, 2.90)},
		# Back, left, right solid walls
		{"pos": Vector3(0.0, 1.35, 1.39), "size": Vector3(2.90, 2.70, 0.08)},
		{"pos": Vector3(-1.39, 1.35, 0.0), "size": Vector3(0.08, 2.70, 2.86)},
		{"pos": Vector3(1.39, 1.35, 0.0), "size": Vector3(0.08, 2.70, 2.86)},
		# Front wall framing around window X=-1.10..+1.10, Y=0.90..2.30
		{"pos": Vector3(0.0, 0.45, -1.35), "size": Vector3(2.86, 0.90, 0.08)},
		{"pos": Vector3(0.0, 2.50, -1.35), "size": Vector3(2.86, 0.40, 0.08)},
		{"pos": Vector3(-1.25, 1.60, -1.35), "size": Vector3(0.30, 1.40, 0.08)},
		{"pos": Vector3(1.25, 1.60, -1.35), "size": Vector3(0.30, 1.40, 0.08)},
		# Side window mullions at X = -0.88 and +0.88 (center 1.76 m open!)
		{"pos": Vector3(-0.88, 1.60, -1.33), "size": Vector3(0.045, 1.42, 0.05)},
		{"pos": Vector3(0.88, 1.60, -1.33), "size": Vector3(0.045, 1.42, 0.05)},
		# Window horizontal sill & header trim + button panel + lamp cage
		{"pos": Vector3(0.0, 0.91, -1.32), "size": Vector3(2.24, 0.05, 0.11)},
		{"pos": Vector3(0.0, 2.29, -1.32), "size": Vector3(2.24, 0.05, 0.11)},
		{"pos": Vector3(1.08, 1.32, -1.26), "size": Vector3(0.22, 0.42, 0.08)},
		{"pos": Vector3(0.0, 2.66, 0.0), "size": Vector3(0.68, 0.08, 0.34)},
	]
	var hazard_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.06, -1.30), "size": Vector3(2.74, 0.12, 0.04)},
		{"pos": Vector3(-1.33, 0.06, 0.0), "size": Vector3(0.04, 0.12, 2.74)},
		{"pos": Vector3(1.33, 0.06, 0.0), "size": Vector3(0.04, 0.12, 2.74)},
	]
	var amber_parts: Array[Dictionary] = [
		{"pos": Vector3(1.08, 1.43, -1.215), "size": Vector3(0.06, 0.03, 0.02)},
		{"pos": Vector3(0.0, 2.61, 0.0), "size": Vector3(0.56, 0.03, 0.20)},
	]
	var shell_mi: MeshInstance3D = _make_multi_mi(root, [
		{"parts": steel_parts, "mat": "dark_steel_trim"},
		{"parts": hazard_parts, "mat": "hazard_yellow_black"},
		{"parts": amber_parts, "mat": "emissive_amber"},
	], "CabShellMesh")
	shell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Thin smudged glass pane (alpha 0.12, never blurs/blocks view, no shadows)
	var glass_mi: MeshInstance3D = MeshInstance3D.new()
	glass_mi.name = "CabGlass"
	var gbox: BoxMesh = BoxMesh.new()
	gbox.size = Vector3(2.20, 1.40, 0.015)
	glass_mi.mesh = gbox
	glass_mi.position = Vector3(0.0, 1.60, -1.35)
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(0.62, 0.72, 0.78, 0.12)
	gmat.roughness = 0.18
	gmat.metallic = 0.12
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mi.material_override = gmat
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass_mi)

	# Layer 1 colliders ONLY on solid front framing & side mullions (window center X=-0.85..+0.85 is OPEN for RayCast!)
	var col_body: StaticBody3D = StaticBody3D.new()
	col_body.name = "CabSolidCollider"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	var col_defs: Array[Array] = [
		[Vector3(0.0, 0.45, -1.35), Vector3(2.86, 0.90, 0.08)],
		[Vector3(0.0, 2.50, -1.35), Vector3(2.86, 0.40, 0.08)],
		[Vector3(-1.25, 1.60, -1.35), Vector3(0.30, 1.40, 0.08)],
		[Vector3(1.25, 1.60, -1.35), Vector3(0.30, 1.40, 0.08)],
		[Vector3(-0.88, 1.60, -1.33), Vector3(0.045, 1.42, 0.05)],
		[Vector3(0.88, 1.60, -1.33), Vector3(0.045, 1.42, 0.05)],
	]
	for cd: Array in col_defs:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = cd[1] as Vector3
		cs.shape = bs
		cs.position = cd[0] as Vector3
		col_body.add_child(cs)
	root.add_child(col_body)
	return root


static func create_shaft_segment(label_text: String, open_front: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ShaftSegment_" + label_text.replace(" ", "_")

	var wall_parts: Array[Dictionary] = [
		# Left, right, back concrete shaft walls (3.30 x 4.80 x 3.30)
		{"pos": Vector3(-1.65, 2.40, 0.0), "size": Vector3(0.24, 4.80, 3.30)},
		{"pos": Vector3(1.65, 2.40, 0.0), "size": Vector3(0.24, 4.80, 3.30)},
		{"pos": Vector3(0.0, 2.40, 1.65), "size": Vector3(3.54, 4.80, 0.24)},
	]
	var rail_parts: Array[Dictionary] = [
		# Vertical steel guide rails + horizontal crossbeams
		{"pos": Vector3(-1.50, 2.40, -0.45), "size": Vector3(0.09, 4.80, 0.12)},
		{"pos": Vector3(1.50, 2.40, -0.45), "size": Vector3(0.09, 4.80, 0.12)},
		{"pos": Vector3(0.0, 0.18, -1.56), "size": Vector3(3.30, 0.14, 0.14)},
		{"pos": Vector3(0.0, 4.62, -1.56), "size": Vector3(3.30, 0.14, 0.14)},
	]

	var col_body: StaticBody3D = StaticBody3D.new()
	col_body.name = "ShaftCollider"
	col_body.collision_layer = 1
	col_body.collision_mask = 0

	if open_front:
		# SUB-LEVEL 09: open viewing portal X = -2.20..+2.20, Y = 0.0..3.60 on Z = -1.65
		wall_parts.append({"pos": Vector3(0.0, 4.20, -1.65), "size": Vector3(4.80, 1.20, 0.24)})
		wall_parts.append({"pos": Vector3(-2.45, 2.40, -1.65), "size": Vector3(0.50, 4.80, 0.24)})
		wall_parts.append({"pos": Vector3(2.45, 2.40, -1.65), "size": Vector3(0.50, 4.80, 0.24)})
		var lintel_cs: CollisionShape3D = CollisionShape3D.new()
		var lintel_bs: BoxShape3D = BoxShape3D.new()
		lintel_bs.size = Vector3(4.80, 1.20, 0.24)
		lintel_cs.shape = lintel_bs
		lintel_cs.position = Vector3(0.0, 4.20, -1.65)
		col_body.add_child(lintel_cs)
	else:
		# Solid front concrete wall with floor stencil label
		wall_parts.append({"pos": Vector3(0.0, 2.40, -1.65), "size": Vector3(3.54, 4.80, 0.24)})
		rail_parts.append({"pos": Vector3(0.0, 2.40, -1.54), "size": Vector3(3.16, 0.12, 0.08)})
		var fw_cs: CollisionShape3D = CollisionShape3D.new()
		var fw_bs: BoxShape3D = BoxShape3D.new()
		fw_bs.size = Vector3(3.54, 4.80, 0.24)
		fw_cs.shape = fw_bs
		fw_cs.position = Vector3(0.0, 2.40, -1.65)
		col_body.add_child(fw_cs)

		var lbl: Label3D = Label3D.new()
		lbl.name = "FloorStencil"
		lbl.text = label_text
		lbl.font_size = 76
		lbl.pixel_size = 0.0085
		lbl.position = Vector3(0.0, 2.05, -1.51)
		lbl.modulate = Color("#d99b26")
		lbl.outline_modulate = Color(0.03, 0.04, 0.06)
		lbl.outline_size = 10
		root.add_child(lbl)

	var seg_mi: MeshInstance3D = _make_multi_mi(root, [
		{"parts": wall_parts, "mat": "concrete_wall"},
		{"parts": rail_parts, "mat": "dark_steel_trim"},
	], "ShaftMesh")
	seg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(col_body)
	return root


static func create_security_post_props_mesh() -> ArrayMesh:
	# Single multi-surface batched ArrayMesh for atmospheric SECURITY POST interior (0 extra draw calls)
	var steel_parts: Array[Dictionary] = [
		{"pos": Vector3(8.0, 0.855, 2.24), "size": Vector3(0.46, 0.028, 0.16)},
		{"type": "cyl", "pos": Vector3(8.62, 0.895, 2.18), "top_r": 0.042, "bot_r": 0.038, "height": 0.10, "segs": 8},
		{"pos": Vector3(7.38, 0.90, 2.16), "size": Vector3(0.11, 0.12, 0.09)},
		{"type": "cyl", "pos": Vector3(7.38, 1.07, 2.14), "top_r": 0.007, "bot_r": 0.009, "height": 0.24, "segs": 6},
		{"pos": Vector3(1.55, 0.95, 0.72), "size": Vector3(0.76, 1.90, 0.52)},
		{"pos": Vector3(8.0, 0.012, 2.85), "size": Vector3(2.20, 0.024, 1.10)},
		{"pos": Vector3(9.86, 1.80, 3.35), "size": Vector3(0.05, 1.42, 0.06)},
		{"pos": Vector3(9.86, 1.80, 4.65), "size": Vector3(0.05, 1.42, 0.06)},
		{"pos": Vector3(9.78, 1.38, 6.76), "size": Vector3(0.14, 0.26, 0.16)},
	]
	var wood_parts: Array[Dictionary] = [
		{"pos": Vector3(8.0, 2.05, 0.36), "size": Vector3(1.75, 1.08, 0.05)},
		{"pos": Vector3(7.62, 0.855, 2.26), "size": Vector3(0.24, 0.022, 0.32), "rot_deg": Vector3(0.0, 12.0, 0.0)},
	]
	var paper_parts: Array[Dictionary] = [
		{"pos": Vector3(7.45, 2.15, 0.40), "size": Vector3(0.32, 0.40, 0.012)},
		{"pos": Vector3(7.92, 2.08, 0.40), "size": Vector3(0.42, 0.34, 0.012)},
		{"pos": Vector3(8.46, 2.16, 0.40), "size": Vector3(0.30, 0.38, 0.012)},
		{"pos": Vector3(8.0, 1.05, 1.90), "size": Vector3(0.49, 0.30, 0.02)},
	]
	var red_parts: Array[Dictionary] = [
		{"pos": Vector3(9.70, 1.40, 6.76), "size": Vector3(0.06, 0.11, 0.09)},
	]
	var key_parts: Array[Dictionary] = [
		{"pos": Vector3(8.0, 0.872, 2.24), "size": Vector3(0.40, 0.008, 0.11)},
	]
	return build_multi_surface_mesh([
		{"parts": steel_parts, "mat": "dark_steel_trim"},
		{"parts": wood_parts, "mat": "wood_pallet"},
		{"parts": paper_parts, "mat": "hazard_trim"},
		{"parts": red_parts, "mat": "emissive_red"},
		{"parts": key_parts, "mat": "emissive_amber"},
	])


static func get_light_breaker_mesh() -> ArrayMesh:
	if _light_breaker_cache != null:
		return _light_breaker_cache
	_light_breaker_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.08), "size": Vector3(0.32, 0.44, 0.16)},
			{"pos": Vector3(0.0, 0.0, 0.17), "size": Vector3(0.24, 0.34, 0.03)},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.0, 0.04, 0.22), "size": Vector3(0.05, 0.18, 0.09), "rot_deg": Vector3(-28.0, 0.0, 0.0)},
			{"pos": Vector3(0.0, -0.17, 0.175), "size": Vector3(0.28, 0.05, 0.02)},
		], "mat": "hazard_yellow_black"},
		{"parts": [
			{"pos": Vector3(0.0, 0.13, 0.185), "size": Vector3(0.10, 0.04, 0.015)},
		], "mat": "emissive_amber"},
	])
	return _light_breaker_cache


static func get_signal_tap_mesh() -> ArrayMesh:
	if _signal_tap_cache != null:
		return _signal_tap_cache
	_signal_tap_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.12), "size": Vector3(0.56, 0.68, 0.24)},
			{"pos": Vector3(0.0, -0.08, 0.25), "size": Vector3(0.46, 0.26, 0.04)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(-0.18, 0.56, 0.14), "top_r": 0.012, "bot_r": 0.018, "height": 0.46, "segs": 6},
			{"type": "cyl", "pos": Vector3(0.18, 0.52, 0.14), "top_r": 0.010, "bot_r": 0.016, "height": 0.38, "segs": 6},
			{"pos": Vector3(0.0, 0.16, 0.25), "size": Vector3(0.38, 0.18, 0.03)},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.0, 0.16, 0.27), "size": Vector3(0.28, 0.06, 0.016)},
			{"type": "sphere", "pos": Vector3(0.18, 0.72, 0.14), "radius": 0.025},
		], "mat": "emissive_amber"},
	])
	return _signal_tap_cache


static func get_mag_lock_safe_mesh() -> ArrayMesh:
	if _mag_lock_safe_cache != null:
		return _mag_lock_safe_cache
	_mag_lock_safe_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.22), "size": Vector3(0.68, 0.82, 0.44)},
			{"pos": Vector3(-0.04, 0.0, 0.45), "size": Vector3(0.56, 0.70, 0.04)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"pos": Vector3(0.20, 0.08, 0.48), "size": Vector3(0.12, 0.22, 0.03)},
			{"pos": Vector3(-0.14, 0.0, 0.49), "size": Vector3(0.04, 0.26, 0.04)},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.20, 0.24, 0.48), "size": Vector3(0.10, 0.04, 0.02)},
			{"pos": Vector3(0.20, -0.02, 0.495), "size": Vector3(0.09, 0.022, 0.014)},
		], "mat": "emissive_red"},
	])
	return _mag_lock_safe_cache


static func get_keycard_mesh() -> ArrayMesh:
	if _keycard_cache != null:
		return _keycard_cache
	_keycard_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.04, 0.0), "size": Vector3(0.26, 0.024, 0.17)},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.0, 0.056, -0.035), "size": Vector3(0.24, 0.012, 0.055)},
			{"pos": Vector3(0.06, 0.056, 0.035), "size": Vector3(0.07, 0.012, 0.05)},
		], "mat": "emissive_cyan"},
	])
	return _keycard_cache


static func get_bio_canister_mesh() -> ArrayMesh:
	if _bio_canister_cache != null:
		return _bio_canister_cache
	_bio_canister_cache = build_multi_surface_mesh([
		{"parts": [
			{"type": "cyl", "pos": Vector3(0.0, 0.06, 0.0), "top_r": 0.145, "bot_r": 0.145, "height": 0.10, "segs": 10},
			{"type": "cyl", "pos": Vector3(0.0, 0.56, 0.0), "top_r": 0.145, "bot_r": 0.145, "height": 0.10, "segs": 10},
			{"pos": Vector3(0.0, 0.65, 0.0), "size": Vector3(0.22, 0.035, 0.045)},
			{"pos": Vector3(-0.10, 0.62, 0.0), "size": Vector3(0.03, 0.07, 0.04)},
			{"pos": Vector3(0.10, 0.62, 0.0), "size": Vector3(0.03, 0.07, 0.04)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"pos": Vector3(-0.125, 0.31, 0.0), "size": Vector3(0.025, 0.44, 0.03)},
			{"pos": Vector3(0.125, 0.31, 0.0), "size": Vector3(0.025, 0.44, 0.03)},
			{"pos": Vector3(0.0, 0.31, -0.125), "size": Vector3(0.03, 0.44, 0.025)},
			{"pos": Vector3(0.0, 0.31, 0.125), "size": Vector3(0.03, 0.44, 0.025)},
		], "mat": "hazard_yellow_black"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(0.0, 0.31, 0.0), "top_r": 0.105, "bot_r": 0.105, "height": 0.42, "segs": 10},
		], "mat": "emissive_cyan"},
	])
	return _bio_canister_cache


static func get_black_box_wipe_mesh() -> ArrayMesh:
	if _black_box_wipe_cache != null:
		return _black_box_wipe_cache
	_black_box_wipe_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.16), "size": Vector3(0.58, 0.56, 0.32)},
			{"pos": Vector3(0.0, -0.10, 0.34), "size": Vector3(0.44, 0.24, 0.06)},
		], "mat": "rack_beam_orange_rust"},
		{"parts": [
			{"pos": Vector3(0.0, 0.14, 0.33), "size": Vector3(0.44, 0.18, 0.04)},
			{"pos": Vector3(-0.22, 0.0, 0.33), "size": Vector3(0.05, 0.44, 0.05)},
			{"pos": Vector3(0.22, 0.0, 0.33), "size": Vector3(0.05, 0.44, 0.05)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"pos": Vector3(0.0, 0.14, 0.356), "size": Vector3(0.28, 0.06, 0.015)},
		], "mat": "emissive_amber"},
	])
	return _black_box_wipe_cache


static func get_cargo_receiver_mesh() -> ArrayMesh:
	if _cargo_receiver_cache != null:
		return _cargo_receiver_cache
	_cargo_receiver_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.90, 0.0), "size": Vector3(1.85, 1.80, 1.15)},
			{"pos": Vector3(0.0, 0.34, 0.68), "size": Vector3(1.36, 0.14, 0.56), "rot_deg": Vector3(16.0, 0.0, 0.0)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"pos": Vector3(-0.78, 0.95, 0.60), "size": Vector3(0.14, 1.38, 0.10)},
			{"pos": Vector3(0.78, 0.95, 0.60), "size": Vector3(0.14, 1.38, 0.10)},
			{"pos": Vector3(0.0, 1.62, 0.60), "size": Vector3(1.70, 0.16, 0.10)},
			{"pos": Vector3(0.0, 0.18, 0.60), "size": Vector3(1.70, 0.16, 0.10)},
		], "mat": "hazard_yellow_black"},
		{"parts": [
			{"pos": Vector3(0.0, 1.48, 0.66), "size": Vector3(0.46, 0.08, 0.03)},
		], "mat": "emissive_amber"},
		{"parts": [
			{"pos": Vector3(-0.34, 0.88, 0.56), "size": Vector3(0.28, 0.90, 0.03)},
			{"pos": Vector3(0.0, 0.88, 0.56), "size": Vector3(0.28, 0.90, 0.03)},
			{"pos": Vector3(0.34, 0.88, 0.56), "size": Vector3(0.28, 0.90, 0.03)},
		], "mat": "corrugated_metal"},
	])
	return _cargo_receiver_cache


static func get_cryo_air_station_mesh() -> ArrayMesh:
	if _cryo_air_station_cache != null:
		return _cryo_air_station_cache
	_cryo_air_station_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.14), "size": Vector3(0.68, 0.94, 0.28)},
			{"type": "cyl", "pos": Vector3(-0.18, 0.68, 0.16), "top_r": 0.085, "bot_r": 0.085, "height": 0.56, "segs": 8},
			{"type": "cyl", "pos": Vector3(0.18, 0.68, 0.16), "top_r": 0.085, "bot_r": 0.085, "height": 0.56, "segs": 8},
		], "mat": "pipe_industrial"},
		{"parts": [
			{"pos": Vector3(0.0, 0.26, 0.29), "size": Vector3(0.52, 0.26, 0.04)},
			{"type": "cyl", "pos": Vector3(0.0, -0.14, 0.34), "top_r": 0.18, "bot_r": 0.18, "height": 0.06, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
			{"type": "cyl", "pos": Vector3(0.18, 0.30, 0.30), "top_r": 0.075, "bot_r": 0.075, "height": 0.04, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"pos": Vector3(-0.16, 0.26, 0.315), "size": Vector3(0.18, 0.06, 0.02)},
		], "mat": "emissive_cyan"},
	])
	return _cryo_air_station_cache


static func get_optical_relay_mesh() -> ArrayMesh:
	if _optical_relay_cache != null:
		return _optical_relay_cache
	_optical_relay_cache = build_multi_surface_mesh([
		{"parts": [
			{"pos": Vector3(0.0, 0.0, 0.15), "size": Vector3(0.64, 0.78, 0.30)},
			{"pos": Vector3(0.0, 0.12, 0.31), "size": Vector3(0.54, 0.36, 0.04)},
		], "mat": "dark_steel_trim"},
		{"parts": [
			{"type": "cyl", "pos": Vector3(-0.16, 0.12, 0.34), "top_r": 0.065, "bot_r": 0.065, "height": 0.06, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
			{"type": "cyl", "pos": Vector3(0.0, 0.12, 0.34), "top_r": 0.065, "bot_r": 0.065, "height": 0.06, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
			{"type": "cyl", "pos": Vector3(0.16, 0.12, 0.34), "top_r": 0.065, "bot_r": 0.065, "height": 0.06, "rot_deg": Vector3(90.0, 0.0, 0.0), "segs": 10},
		], "mat": "rack_upright_steel"},
		{"parts": [
			{"pos": Vector3(0.0, -0.18, 0.32), "size": Vector3(0.36, 0.06, 0.02)},
		], "mat": "emissive_amber"},
	])
	return _optical_relay_cache
