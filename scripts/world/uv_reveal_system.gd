class_name UVRevealSystem
extends Node3D

const MAX_TRACKS: int = 24
const TRACK_LIFETIME: float = 16.0

var _tracks_mmi: MultiMeshInstance3D
var _tracks_mm: MultiMesh
var _marks_mmi: MultiMeshInstance3D
var _uv_track_mat: ShaderMaterial
var _uv_mark_mat: ShaderMaterial

var _track_ages: PackedFloat32Array = PackedFloat32Array()
var _track_xforms: Array[Transform3D] = []
var _write_idx: int = 0
var _step_side: float = 1.0
var _uv_active: bool = false
var _hidden_xform: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -50.0, 0.0))


func _ready() -> void:
	add_to_group("uv_reveal")
	_build_shader_mats()
	_build_tracks_multimesh()
	_build_static_marks_multimesh()
	visible = false


func _build_shader_mats() -> void:
	var sh: Shader = load("res://shaders/uv_fluoresce.gdshader") as Shader
	_uv_track_mat = ShaderMaterial.new()
	_uv_track_mat.shader = sh
	_uv_track_mat.set_shader_parameter("glow_color", Color(0.616, 0.302, 1.0, 0.92))
	_uv_track_mat.set_shader_parameter("uv_active", 0.0)

	_uv_mark_mat = ShaderMaterial.new()
	_uv_mark_mat.shader = sh
	_uv_mark_mat.set_shader_parameter("glow_color", Color(0.38, 0.85, 1.0, 0.88))
	_uv_mark_mat.set_shader_parameter("uv_active", 0.0)


func _build_tracks_multimesh() -> void:
	# 24-slot ring buffer, 2 clawed imprint strips per footprint -> 0 runtime allocations
	var parts: Array[Dictionary] = [
		{"pos": Vector3(-0.07, 0.0, 0.0), "size": Vector3(0.045, 0.012, 0.34), "rot_deg": Vector3(0.0, -6.0, 0.0)},
		{"pos": Vector3(0.0, 0.0, -0.02), "size": Vector3(0.045, 0.012, 0.38)},
		{"pos": Vector3(0.07, 0.0, 0.0), "size": Vector3(0.045, 0.012, 0.34), "rot_deg": Vector3(0.0, 6.0, 0.0)},
	]
	var mesh: ArrayMesh = MeshFactory.merge_primitives_to_mesh(parts, _uv_track_mat)
	_tracks_mm = MultiMesh.new()
	_tracks_mm.transform_format = MultiMesh.TRANSFORM_3D
	_tracks_mm.instance_count = MAX_TRACKS
	_tracks_mm.mesh = mesh

	_track_ages.resize(MAX_TRACKS)
	_track_xforms.clear()
	for i: int in range(MAX_TRACKS):
		_track_ages[i] = TRACK_LIFETIME + 1.0
		_track_xforms.append(_hidden_xform)
		_tracks_mm.set_instance_transform(i, _hidden_xform)

	_tracks_mmi = MultiMeshInstance3D.new()
	_tracks_mmi.name = "MultiMesh_UVTracks"
	_tracks_mmi.multimesh = _tracks_mm
	_tracks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracks_mmi.extra_cull_margin = 48.0
	add_child(_tracks_mmi)


func _build_static_marks_multimesh() -> void:
	# Kalinin chalk arrows near all 4 lockers, AISLE 00 exits, and UV crosses near LOG-01..10
	var arrow_parts: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.06, 0.014, 0.56)},
		{"pos": Vector3(-0.11, 0.0, -0.18), "size": Vector3(0.055, 0.014, 0.28), "rot_deg": Vector3(0.0, -40.0, 0.0)},
		{"pos": Vector3(0.11, 0.0, -0.18), "size": Vector3(0.055, 0.014, 0.28), "rot_deg": Vector3(0.0, 40.0, 0.0)},
	]
	var mark_mesh: ArrayMesh = MeshFactory.merge_primitives_to_mesh(arrow_parts, _uv_mark_mat)

	var xforms: Array[Transform3D] = [
		# Locker hints
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(12.2, 0.025, 14.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(33.8, 0.025, 26.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(11.8, 0.025, 45.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(38.0, 0.025, 6.2)),
		# AISLE 00 exit arrows
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(23.25, 0.025, 5.2)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(23.25, 0.025, 31.8)),
	]
	for entry: Dictionary in LoreDatabase.get_all_entries():
		var ep: Vector3 = entry["pos"] as Vector3
		xforms.append(Transform3D(Basis(Vector3.UP, float(entry.get("rot_y", 0.0))), Vector3(ep.x, 0.03, ep.z)))

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = mark_mesh
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	_marks_mmi = MultiMeshInstance3D.new()
	_marks_mmi.name = "MultiMesh_UVMarks"
	_marks_mmi.multimesh = mm
	_marks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks_mmi.extra_cull_margin = 48.0
	add_child(_marks_mmi)


func add_dynamic_uv_marks(positions: Array[Vector3]) -> void:
	if positions.is_empty() or _marks_mmi == null or _marks_mmi.multimesh == null:
		return
	var old_mm: MultiMesh = _marks_mmi.multimesh
	var old_cnt: int = old_mm.instance_count
	var new_mm: MultiMesh = MultiMesh.new()
	new_mm.transform_format = MultiMesh.TRANSFORM_3D
	new_mm.mesh = old_mm.mesh
	new_mm.instance_count = old_cnt + positions.size()
	for i: int in range(old_cnt):
		new_mm.set_instance_transform(i, old_mm.get_instance_transform(i))
	for j: int in range(positions.size()):
		var p: Vector3 = positions[j]
		new_mm.set_instance_transform(old_cnt + j, Transform3D(Basis(Vector3.UP, float(j) * 0.8), Vector3(p.x, 0.03, p.z)))
	_marks_mmi.multimesh = new_mm


func _process(delta: float) -> void:
	for i: int in range(MAX_TRACKS):
		if _track_ages[i] < TRACK_LIFETIME:
			_track_ages[i] += delta
			if _track_ages[i] >= TRACK_LIFETIME:
				_track_xforms[i] = _hidden_xform
				_tracks_mm.set_instance_transform(i, _hidden_xform)


func record_monster_step(world_pos: Vector3, forward_dir: Vector3) -> void:
	var f: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	if f.length_squared() < 0.001:
		f = Vector3.FORWARD
	f = f.normalized()
	var right: Vector3 = Vector3(-f.z, 0.0, f.x)
	var foot_pos: Vector3 = Vector3(world_pos.x, 0.022, world_pos.z) + right * (0.20 * _step_side)
	_step_side = -_step_side
	var yaw: float = atan2(-f.x, -f.z)
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), foot_pos)
	_track_xforms[_write_idx] = xf
	_track_ages[_write_idx] = 0.0
	_tracks_mm.set_instance_transform(_write_idx, xf)
	_write_idx = (_write_idx + 1) % MAX_TRACKS


func update_uv_beam(active: bool, origin: Vector3, dir: Vector3) -> void:
	_uv_active = active
	visible = active
	var act_f: float = 1.0 if active else 0.0
	if _uv_track_mat != null:
		_uv_track_mat.set_shader_parameter("uv_active", act_f)
		if active:
			_uv_track_mat.set_shader_parameter("uv_light_pos", origin)
			_uv_track_mat.set_shader_parameter("uv_light_dir", dir)
	if active and get_active_track_count() > 0:
		GameManager.note_uv_tracks_seen()
	if _uv_mark_mat != null:
		_uv_mark_mat.set_shader_parameter("uv_active", act_f)
		if active:
			_uv_mark_mat.set_shader_parameter("uv_light_pos", origin)
			_uv_mark_mat.set_shader_parameter("uv_light_dir", dir)


func is_uv_visible() -> bool:
	return visible


func get_active_track_count() -> int:
	var c: int = 0
	for i: int in range(MAX_TRACKS):
		if _track_ages[i] < TRACK_LIFETIME:
			c += 1
	return c
