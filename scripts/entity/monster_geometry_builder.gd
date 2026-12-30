class_name MonsterGeometryBuilder
extends RefCounted

# Smooth SurfaceTool geometry builder for Hero UNIT-00.
# Generates continuous smooth normals, tangent frames for 1024/512 PBR normal maps,
# beveled armor plates, lofted Bezier tubes (ribs/cables/claws/mandibles), and a 24x16 anatomical cranium.


static func _append_colored_mesh(st: SurfaceTool, src: Mesh, xform: Transform3D, col: Color, smooth_grp: int = 0) -> void:
	if src == null or src.get_surface_count() == 0:
		return
	var arr: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array
	if verts.is_empty():
		return
	var nb: Basis = xform.basis.inverse().transposed()
	var has_norm: bool = norms.size() == verts.size()
	var has_uv: bool = uvs.size() == verts.size()
	st.set_smooth_group(smooth_grp)
	st.set_color(col)
	if indices.is_empty():
		for i: int in range(verts.size()):
			if has_uv:
				st.set_uv(uvs[i])
			if has_norm:
				st.set_normal((nb * norms[i]).normalized())
			st.add_vertex(xform * verts[i])
	else:
		for idx: int in indices:
			if has_uv:
				st.set_uv(uvs[idx])
			if has_norm:
				st.set_normal((nb * norms[idx]).normalized())
			st.add_vertex(xform * verts[idx])


static func _append_smooth_tube(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	r_start: float,
	r_end: float,
	len_segs: int,
	rad_segs: int,
	col_start: Color,
	col_end: Color,
	cap_ends: bool = true
) -> void:
	# Quadratic Bezier lofted tube with smooth ring normals & continuous UVs
	var rings: Array[Array] = []
	var prev_up: Vector3 = Vector3.UP
	for i: int in range(len_segs + 1):
		var t: float = float(i) / float(len_segs)
		var omt: float = 1.0 - t
		var pos: Vector3 = omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2
		var tang: Vector3 = (2.0 * omt * (p1 - p0) + 2.0 * t * (p2 - p1))
		if tang.length_squared() < 1e-6:
			tang = (p2 - p0)
		tang = tang.normalized()
		if absf(tang.dot(prev_up)) > 0.96:
			prev_up = Vector3.RIGHT if absf(tang.x) < 0.8 else Vector3.FORWARD
		var side: Vector3 = tang.cross(prev_up).normalized()
		var up_n: Vector3 = side.cross(tang).normalized()
		prev_up = up_n
		var rad: float = lerpf(r_start, r_end, t)
		var ring: Array[Vector3] = []
		var ring_n: Array[Vector3] = []
		for j: int in range(rad_segs + 1):
			var ang: float = (float(j) / float(rad_segs)) * TAU
			var nrm: Vector3 = (side * cos(ang) + up_n * sin(ang)).normalized()
			ring.append(pos + nrm * rad)
			ring_n.append(nrm)
		rings.append([ring, ring_n, t, pos, col_start.lerp(col_end, t)])

	st.set_smooth_group(0)
	for i: int in range(len_segs):
		var r0: Array = rings[i] as Array
		var r1: Array = rings[i + 1] as Array
		var p_a: Array[Vector3] = r0[0] as Array[Vector3]
		var n_a: Array[Vector3] = r0[1] as Array[Vector3]
		var t_a: float = float(r0[2])
		var c_a: Color = r0[4] as Color
		var p_b: Array[Vector3] = r1[0] as Array[Vector3]
		var n_b: Array[Vector3] = r1[1] as Array[Vector3]
		var t_b: float = float(r1[2])
		var c_b: Color = r1[4] as Color
		for j: int in range(rad_segs):
			var u0: float = float(j) / float(rad_segs)
			var u1: float = float(j + 1) / float(rad_segs)
			# Tri 1
			st.set_color(c_a); st.set_uv(Vector2(u0, t_a)); st.set_normal(n_a[j]); st.add_vertex(p_a[j])
			st.set_color(c_b); st.set_uv(Vector2(u0, t_b)); st.set_normal(n_b[j]); st.add_vertex(p_b[j])
			st.set_color(c_b); st.set_uv(Vector2(u1, t_b)); st.set_normal(n_b[j + 1]); st.add_vertex(p_b[j + 1])
			# Tri 2
			st.set_color(c_a); st.set_uv(Vector2(u0, t_a)); st.set_normal(n_a[j]); st.add_vertex(p_a[j])
			st.set_color(c_b); st.set_uv(Vector2(u1, t_b)); st.set_normal(n_b[j + 1]); st.add_vertex(p_b[j + 1])
			st.set_color(c_a); st.set_uv(Vector2(u1, t_a)); st.set_normal(n_a[j + 1]); st.add_vertex(p_a[j + 1])

	if cap_ends and rad_segs >= 3:
		var first_r: Array = rings[0] as Array
		var fp: Array[Vector3] = first_r[0] as Array[Vector3]
		var fc: Vector3 = first_r[3] as Vector3
		var fcol: Color = first_r[4] as Color
		var fn: Vector3 = (p0 - p1).normalized()
		if fn.length_squared() < 1e-5:
			fn = (p0 - p2).normalized()
		st.set_color(fcol)
		for j: int in range(rad_segs):
			st.set_normal(fn); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(fc)
			st.set_normal(fn); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(fp[j + 1])
			st.set_normal(fn); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(fp[j])
		var last_r: Array = rings[rings.size() - 1] as Array
		var lp: Array[Vector3] = last_r[0] as Array[Vector3]
		var lc: Vector3 = last_r[3] as Vector3
		var lcol: Color = last_r[4] as Color
		var ln: Vector3 = (p2 - p1).normalized()
		if ln.length_squared() < 1e-5:
			ln = (p2 - p0).normalized()
		st.set_color(lcol)
		for j: int in range(rad_segs):
			st.set_normal(ln); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(lc)
			st.set_normal(ln); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(lp[j])
			st.set_normal(ln); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(lp[j + 1])


static func _append_beveled_plate(st: SurfaceTool, xform: Transform3D, size: Vector3, bevel: float, col: Color) -> void:
	# Rounded chamfered armor plate (3-ring profile lofted along Z)
	var hx: float = maxf(0.008, size.x * 0.5)
	var hy: float = maxf(0.008, size.y * 0.5)
	var hz: float = maxf(0.006, size.z * 0.5)
	var bv: float = clampf(bevel, 0.003, minf(hx, minf(hy, hz)) * 0.65)
	var ix: float = maxf(0.004, hx - bv)
	var iy: float = maxf(0.004, hy - bv)
	var iz: float = maxf(0.003, hz - bv * 0.5)

	var make_ring := func(rx: float, ry: float, rz: float) -> Array[Vector3]:
		return [
			Vector3(-rx, -ry, rz), Vector3(rx, -ry, rz),
			Vector3(rx, ry, rz), Vector3(-rx, ry, rz),
		]

	var rings: Array[Array] = [
		make_ring.call(ix * 0.85, iy * 0.85, -hz),
		make_ring.call(hx, hy, -iz),
		make_ring.call(hx, hy, iz),
		make_ring.call(ix * 0.85, iy * 0.85, hz),
	]

	var emit_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var wa: Vector3 = xform * a
		var wb: Vector3 = xform * b
		var wc: Vector3 = xform * c
		var wd: Vector3 = xform * d
		var n: Vector3 = (wb - wa).cross(wc - wa).normalized()
		if n.length_squared() < 1e-6:
			n = Vector3.UP
		st.set_smooth_group(0)
		st.set_color(col)
		st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(wa)
		st.set_normal(n); st.set_uv(Vector2(1, 0)); st.add_vertex(wb)
		st.set_normal(n); st.set_uv(Vector2(1, 1)); st.add_vertex(wc)
		st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(wa)
		st.set_normal(n); st.set_uv(Vector2(1, 1)); st.add_vertex(wc)
		st.set_normal(n); st.set_uv(Vector2(0, 1)); st.add_vertex(wd)

	for ri: int in range(rings.size() - 1):
		var r0: Array[Vector3] = rings[ri] as Array[Vector3]
		var r1: Array[Vector3] = rings[ri + 1] as Array[Vector3]
		for k: int in range(4):
			var kn: int = (k + 1) % 4
			emit_quad.call(r0[k], r0[kn], r1[kn], r1[k])

	var back: Array[Vector3] = rings[0] as Array[Vector3]
	var front: Array[Vector3] = rings[3] as Array[Vector3]
	emit_quad.call(back[3], back[2], back[1], back[0])
	emit_quad.call(front[0], front[1], front[2], front[3])


static func _append_cranium_24x16(st: SurfaceTool, center: Vector3, col_bone: Color, col_blood: Color, col_socket: Color, col_crack: Color) -> void:
	# Sculpted 24x16 anatomical cranium facing -Z (+X right, -X left) with fractured left temple!
	var segs_u: int = 24
	var segs_v: int = 16
	var grid: Array[Array] = []
	var cols: Array[Array] = []

	for v: int in range(segs_v + 1):
		var vf: float = float(v) / float(segs_v)
		var phi: float = vf * PI # 0 = crown (+Y), PI = base (-Y)
		var sp: float = sin(phi)
		var cp: float = cos(phi)
		var row_p: Array[Vector3] = []
		var row_c: Array[Color] = []
		for u: int in range(segs_u + 1):
			var uf: float = float(u) / float(segs_u)
			var theta: float = uf * TAU # 0 = +Z back, PI = -Z face
			var dir: Vector3 = Vector3(sp * sin(theta), cp, sp * cos(theta))

			# Base anatomical elongated oval skull dimensions
			var rx: float = 0.145
			var ry: float = 0.188
			var rz: float = 0.168
			# Narrow jaw/maxilla taper below equator
			if dir.y < 0.0:
				var lower_t: float = clampf(-dir.y, 0.0, 1.0)
				rx *= lerpf(1.0, 0.72, lower_t)
				if dir.z < 0.0:
					rz *= lerpf(1.0, 0.92, lower_t)
				else:
					rz *= lerpf(1.0, 0.80, lower_t)
			else:
				# Slight occipital bulge at back (+Z)
				if dir.z > 0.2:
					rz *= 1.0 + dir.z * 0.08

			var p: Vector3 = Vector3(dir.x * rx, dir.y * ry, dir.z * rz)
			var vc: Color = col_bone

			# Pronounced brow ridge overhang above eye sockets (front -Z)
			if dir.z < -0.35 and dir.y > 0.04 and dir.y < 0.34:
				var brow_w: float = exp(-pow((dir.y - 0.19) / 0.11, 2.0)) * clampf((-dir.z - 0.35) / 0.45, 0.0, 1.0)
				p.z -= brow_w * 0.028

			# Sunken right (+X) and left (-X) orbital eye cavities
			var r_eye_d: float = Vector2((dir.x - 0.44) / 0.24, (dir.y + 0.02) / 0.19).length()
			var l_eye_d: float = Vector2((dir.x + 0.44) / 0.26, (dir.y + 0.02) / 0.20).length()
			if dir.z < -0.25:
				if r_eye_d < 1.15:
					var pit_r: float = clampf(1.0 - r_eye_d / 1.15, 0.0, 1.0)
					pit_r = pit_r * pit_r
					p.z += pit_r * 0.056
					if r_eye_d < 0.82:
						vc = vc.lerp(col_socket, clampf((0.82 - r_eye_d) * 3.0, 0.0, 1.0))
				if l_eye_d < 1.15:
					var pit_l: float = clampf(1.0 - l_eye_d / 1.15, 0.0, 1.0)
					pit_l = pit_l * pit_l
					p.z += pit_l * 0.058
					if l_eye_d < 0.86:
						vc = vc.lerp(col_socket, clampf((0.86 - l_eye_d) * 3.0, 0.0, 1.0))

			# Nasal ridge & inverted-heart nasal hollow
			if dir.z < -0.45 and absf(dir.x) < 0.18 and dir.y > -0.45 and dir.y < 0.05:
				var nose_d: float = Vector2(dir.x / 0.14, (dir.y + 0.26) / 0.16).length()
				if nose_d < 1.0:
					p.z += (1.0 - nose_d) * 0.042
					vc = vc.lerp(col_socket, clampf((1.0 - nose_d) * 1.8, 0.0, 0.95))
				elif dir.y > -0.14:
					p.z -= (1.0 - absf(dir.x) / 0.18) * 0.016

			# Sculpted cheekbones
			if dir.z < -0.15 and dir.y < -0.12 and dir.y > -0.48:
				var cheek_w: float = exp(-pow((absf(dir.x) - 0.56) / 0.18, 2.0)) * exp(-pow((dir.y + 0.28) / 0.14, 2.0))
				p.x += signf(dir.x) * cheek_w * 0.018
				p.z -= cheek_w * 0.016

			# Fractured jagged left temple breach (-X side) exposing wet dark-crimson muscle!
			var temple_d: float = Vector2((dir.x + 0.72) / 0.42, (dir.y - 0.22) / 0.36).length()
			if dir.x < -0.25 and dir.z < 0.35 and temple_d < 1.05:
				var jag: float = 0.12 * sin(theta * 9.0 + phi * 7.0)
				var breach: float = clampf((1.05 - temple_d + jag) * 1.35, 0.0, 1.0)
				if breach > 0.22:
					p.x += breach * 0.026
					vc = vc.lerp(col_blood, clampf((breach - 0.22) * 1.6, 0.0, 0.95))
				elif breach > 0.0:
					vc = vc.lerp(col_crack, breach * 3.0)

			# Subtle bone aging & fracture seam across forehead/occiput
			var seam: float = absf(dir.x + dir.y * 0.35 - 0.08)
			if seam < 0.022 and dir.y > 0.15:
				vc = vc.lerp(col_crack, 0.72)

			row_p.append(center + p)
			row_c.append(vc)
		grid.append(row_p)
		cols.append(row_c)

	st.set_smooth_group(0)
	for v: int in range(segs_v):
		var pa: Array[Vector3] = grid[v] as Array[Vector3]
		var pb: Array[Vector3] = grid[v + 1] as Array[Vector3]
		var ca: Array[Color] = cols[v] as Array[Color]
		var cb: Array[Color] = cols[v + 1] as Array[Color]
		var v0: float = float(v) / float(segs_v)
		var v1: float = float(v + 1) / float(segs_v)
		for u: int in range(segs_u):
			var u0: float = float(u) / float(segs_u)
			var u1: float = float(u + 1) / float(segs_u)
			var p00: Vector3 = pa[u]; var p10: Vector3 = pa[u + 1]
			var p01: Vector3 = pb[u]; var p11: Vector3 = pb[u + 1]
			var c00: Color = ca[u]; var c10: Color = ca[u + 1]
			var c01: Color = cb[u]; var c11: Color = cb[u + 1]
			# Outward-facing winding
			var n1: Vector3 = (p10 - p00).cross(p11 - p00).normalized()
			if n1.length_squared() > 1e-6:
				st.set_color(c00); st.set_uv(Vector2(u0, v0)); st.set_normal(n1); st.add_vertex(p00)
				st.set_color(c10); st.set_uv(Vector2(u1, v0)); st.set_normal(n1); st.add_vertex(p10)
				st.set_color(c11); st.set_uv(Vector2(u1, v1)); st.set_normal(n1); st.add_vertex(p11)
			var n2: Vector3 = (p11 - p00).cross(p01 - p00).normalized()
			if n2.length_squared() > 1e-6:
				st.set_color(c00); st.set_uv(Vector2(u0, v0)); st.set_normal(n2); st.add_vertex(p00)
				st.set_color(c11); st.set_uv(Vector2(u1, v1)); st.set_normal(n2); st.add_vertex(p11)
				st.set_color(c01); st.set_uv(Vector2(u0, v1)); st.set_normal(n2); st.add_vertex(p01)


static var _hero_mesh_cache: Dictionary = {}


static func get_or_build_hero_mesh(cache_key: String, groups: Array[Dictionary]) -> ArrayMesh:
	if _hero_mesh_cache.has(cache_key):
		return _hero_mesh_cache[cache_key] as ArrayMesh
	var m: ArrayMesh = build_hero_mesh(groups)
	_hero_mesh_cache[cache_key] = m
	var vault: Node = Engine.get_main_loop().root.get_node_or_null("GlobalAssetVault") if (Engine.get_main_loop() is SceneTree) else null
	if vault != null and vault.has_method("set_cached_mesh"):
		vault.call("set_cached_mesh", cache_key, m)
	return m


static func build_hero_mesh(groups: Array[Dictionary]) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	var surf_idx: int = 0
	for g: Dictionary in groups:
		var parts: Array = g.get("parts", []) as Array
		if parts.is_empty():
			continue
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var has_custom_normals: bool = false
		for p_var: Variant in parts:
			var p: Dictionary = p_var as Dictionary
			var ptype: String = str(p.get("type", "beveled_plate"))
			var col: Color = p.get("col", Color.WHITE) as Color
			var xform: Transform3D
			if p.has("xform"):
				xform = p["xform"] as Transform3D
			else:
				var pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
				var rot_deg: Vector3 = p.get("rot_deg", Vector3.ZERO) as Vector3
				xform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), pos)

			if ptype == "cranium":
				has_custom_normals = true
				_append_cranium_24x16(
					st,
					p.get("pos", Vector3.ZERO) as Vector3,
					p.get("col_bone", Color(0.96, 0.94, 0.90)) as Color,
					p.get("col_blood", Color(0.46, 0.06, 0.06)) as Color,
					p.get("col_socket", Color(0.06, 0.05, 0.05)) as Color,
					p.get("col_crack", Color(0.16, 0.13, 0.12)) as Color
				)
			elif ptype == "smooth_tube":
				_append_smooth_tube(
					st,
					p["p0"] as Vector3,
					p["p1"] as Vector3,
					p["p2"] as Vector3,
					float(p.get("r0", 0.02)),
					float(p.get("r1", 0.02)),
					int(p.get("len_segs", 8)),
					int(p.get("rad_segs", 10)),
					p.get("col0", col) as Color,
					p.get("col1", col) as Color,
					bool(p.get("cap", true))
				)
			elif ptype == "beveled_plate":
				_append_beveled_plate(
					st,
					xform,
					p.get("size", Vector3(0.1, 0.1, 0.1)) as Vector3,
					float(p.get("bevel", 0.014)),
					col
				)
			elif ptype == "cyl":
				var cyl: CylinderMesh = CylinderMesh.new()
				cyl.top_radius = float(p.get("top_r", 0.05))
				cyl.bottom_radius = float(p.get("bot_r", 0.05))
				cyl.height = float(p.get("height", 0.2))
				cyl.radial_segments = int(p.get("segs", 12))
				cyl.rings = 1
				_append_colored_mesh(st, cyl, xform, col, 0)
			elif ptype == "sphere":
				var sph: SphereMesh = SphereMesh.new()
				var r: float = float(p.get("radius", 0.08))
				sph.radius = r
				sph.height = r * 2.0
				sph.radial_segments = int(p.get("segs", 16))
				sph.rings = int(p.get("rings", 10))
				_append_colored_mesh(st, sph, xform, col, 0)
			else:
				_append_beveled_plate(st, xform, p.get("size", Vector3.ONE) as Vector3, 0.012, col)

		if has_custom_normals:
			st.generate_normals()
		st.generate_tangents()
		st.index()
		st.optimize_indices_for_cache()
		st.commit(out)
		var mat_key: String = str(g.get("mat", ""))
		if mat_key != "":
			var mat: Material = MonsterTextureBaker.get_material(mat_key) if mat_key.begins_with("mat_unit_") else ProceduralMaterials.get_material(mat_key)
			out.surface_set_material(surf_idx, mat)
		surf_idx += 1
	return out


static func build_lod2_silhouette() -> ArrayMesh:
	if _hero_mesh_cache.has("unit00_lod2"):
		return _hero_mesh_cache["unit00_lod2"] as ArrayMesh
	# Ultra-lightweight 1-surface humanoid silhouette for distance > 21.5m (1 Draw Call!)
	var parts: Array[Dictionary] = [
		# Hunched torso & pelvis
		{"type": "cyl", "pos": Vector3(0.0, 1.72, -0.04), "top_r": 0.28, "bot_r": 0.16, "height": 0.92, "rot_deg": Vector3(-14.0, 0.0, 0.0), "segs": 8, "col": Color(0.28, 0.26, 0.25)},
		# Skull silhouette
		{"type": "sphere", "pos": Vector3(0.0, 2.48, -0.18), "radius": 0.17, "segs": 8, "rings": 5, "col": Color(0.55, 0.50, 0.45)},
		# Legs
		{"type": "cyl", "pos": Vector3(-0.20, 0.64, 0.0), "top_r": 0.09, "bot_r": 0.05, "height": 1.24, "segs": 6, "col": Color(0.22, 0.20, 0.20)},
		{"type": "cyl", "pos": Vector3(0.20, 0.64, 0.0), "top_r": 0.09, "bot_r": 0.05, "height": 1.24, "segs": 6, "col": Color(0.22, 0.20, 0.20)},
		# Long arms
		{"type": "cyl", "pos": Vector3(-0.46, 1.48, -0.08), "top_r": 0.06, "bot_r": 0.04, "height": 1.32, "segs": 6, "col": Color(0.25, 0.23, 0.22)},
		{"type": "cyl", "pos": Vector3(0.46, 1.48, -0.08), "top_r": 0.06, "bot_r": 0.04, "height": 1.32, "segs": 6, "col": Color(0.25, 0.23, 0.22)},
	]
	var mesh: ArrayMesh = build_hero_mesh([{"parts": parts, "mat": "mat_unit_armor"}])
	_hero_mesh_cache["unit00_lod2"] = mesh
	return mesh
