extends SceneTree

var _orig_settings: Dictionary = {}
var _orig_dyn_res: bool = true
var _orig_mobile_fps: int = 60
var _orig_skip_intro: bool = false


func _initialize() -> void:
	call_deferred("_run_audit")


func _get_autoload(aname: String) -> Node:
	return root.get_node_or_null(aname)


func _save_gm_state(gm: Node) -> void:
	if gm == null:
		return
	var s: Variant = gm.get("settings")
	if s is Dictionary:
		_orig_settings = (s as Dictionary).duplicate(true)
	_orig_dyn_res = bool(gm.get("dynamic_res_enabled"))
	_orig_mobile_fps = int(gm.get("mobile_fps_limit"))
	_orig_skip_intro = bool(gm.get("skip_launch_cutscene"))


func _restore_gm_state(gm: Node) -> void:
	if gm == null:
		return
	gm.set("settings", _orig_settings.duplicate(true))
	gm.set("dynamic_res_enabled", _orig_dyn_res)
	gm.set("mobile_fps_limit", _orig_mobile_fps)
	gm.set("skip_launch_cutscene", _orig_skip_intro)
	gm.call("save_settings")


func _collect_metrics(node: Node, out: Dictionary) -> void:
	if node is MeshInstance3D:
		out["mesh_count"] = int(out["mesh_count"]) + 1
	elif node is OccluderInstance3D:
		out["occluder_count"] = int(out["occluder_count"]) + 1
	elif node is CollisionShape3D:
		var cs: CollisionShape3D = node as CollisionShape3D
		if cs.shape is ConcavePolygonShape3D:
			out["concave_count"] = int(out["concave_count"]) + 1
	elif node is Light3D:
		var lt: Light3D = node as Light3D
		if lt.shadow_enabled and lt.visible:
			out["shadow_lights"] = int(out["shadow_lights"]) + 1
			if lt is OmniLight3D:
				out["omni_shadow_lights"] = int(out["omni_shadow_lights"]) + 1
	for ch: Node in node.get_children():
		_collect_metrics(ch, out)


func _audit_unit00(rig_root: Node, label: String) -> void:
	var mi_count: int = 0
	var surf_lod0: int = 0
	var total_verts: int = 0
	var min_tex_w: int = 999999
	var max_tex_w: int = 0
	var any_nearest: bool = false
	var any_no_mipmap: bool = false
	var checked_tex: int = 0
	var has_lod2: bool = false

	var stack: Array[Node] = [rig_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == "Unit00Lod2Silhouette":
			has_lod2 = true
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi_count += 1
			var mesh: Mesh = mi.mesh
			if mesh != null:
				var is_lod2: bool = (cur.name == "Unit00Lod2Silhouette")
				var sc: int = mesh.get_surface_count()
				if not is_lod2:
					surf_lod0 += sc
				for si: int in range(sc):
					var arr: Array = mesh.surface_get_arrays(si)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
						total_verts += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
					var mat: Material = mi.material_override if mi.material_override != null else mesh.surface_get_material(si)
					if mat is StandardMaterial3D:
						var sm: StandardMaterial3D = mat as StandardMaterial3D
						if sm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST or sm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS:
							any_nearest = true
						for tex_v: Variant in [sm.albedo_texture, sm.normal_texture, sm.roughness_texture, sm.ao_texture]:
							if tex_v is Texture2D:
								var tex: Texture2D = tex_v as Texture2D
								var w: int = tex.get_width()
								if w > 0:
									checked_tex += 1
									if w < min_tex_w:
										min_tex_w = w
									if w > max_tex_w:
										max_tex_w = w
								var img: Image = tex.get_image()
								if img != null and not img.has_mipmaps():
									any_no_mipmap = true
					elif mat is ShaderMaterial:
						var shm: ShaderMaterial = mat as ShaderMaterial
						for pname: String in ["orm_tex", "normal_tex", "albedo_tex"]:
							var tv: Variant = shm.get_shader_parameter(pname)
							if tv is Texture2D:
								var tex2: Texture2D = tv as Texture2D
								var w2: int = tex2.get_width()
								if w2 > 0:
									checked_tex += 1
									if w2 < min_tex_w:
										min_tex_w = w2
									if w2 > max_tex_w:
										max_tex_w = w2
								var img2: Image = tex2.get_image()
								if img2 != null and not img2.has_mipmaps():
									any_no_mipmap = true
		for ch: Node in cur.get_children():
			stack.append(ch)

	if checked_tex == 0:
		min_tex_w = 0

	var torso: Node3D = rig_root.find_child("TorsoPivot", true, false) as Node3D
	var head: Node3D = rig_root.find_child("HeadPivot", true, false) as Node3D
	var face_dot: float = -2.0
	if torso != null and head != null:
		var t_fwd: Vector3 = -torso.global_transform.basis.z.normalized()
		var h_fwd: Vector3 = -head.global_transform.basis.z.normalized()
		face_dot = h_fwd.dot(t_fwd)

	print("UNIT00[%s] meshes=%d surf_lod0=%d verts=%d tex_min=%d tex_max=%d checked_tex=%d any_nearest=%s all_mipmaps=%s has_lod2=%s face_torso_dot=%.4f" % [
		label, mi_count, surf_lod0, total_verts, min_tex_w, max_tex_w, checked_tex,
		str(any_nearest), str(not any_no_mipmap), str(has_lod2), face_dot
	])


func _audit_preset(gm: Node, preset_name: String, apply_fn: Callable, game_scene: PackedScene) -> void:
	apply_fn.call()
	var inst: Node = game_scene.instantiate()
	root.add_child(inst)
	for _i: int in range(6):
		await process_frame

	var wb: Node = inst.get_node_or_null("WarehouseBuilder")
	var static_metrics: Dictionary = {"mesh_count": 0, "occluder_count": 0, "concave_count": 0, "shadow_lights": 0, "omni_shadow_lights": 0}
	if wb != null:
		_collect_metrics(wb, static_metrics)

	var all_lights: Dictionary = {"mesh_count": 0, "occluder_count": 0, "concave_count": 0, "shadow_lights": 0, "omni_shadow_lights": 0}
	_collect_metrics(inst, all_lights)

	var world_env: WorldEnvironment = inst.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var fog_on: bool = false
	var fog_d: float = -1.0
	if world_env != null and world_env.environment != null:
		fog_on = world_env.environment.fog_enabled
		fog_d = world_env.environment.fog_density

	var cam_far: float = -1.0
	var fl_range: float = -1.0
	var fl_angle: float = -1.0
	var pls: Array[Node] = get_nodes_in_group("player")
	if not pls.is_empty():
		var cam: Camera3D = pls[0].find_child("Camera3D", true, false) as Camera3D
		if cam != null:
			cam_far = cam.far
		var fl: SpotLight3D = pls[0].find_child("SpotLight3D", true, false) as SpotLight3D
		if fl != null:
			fl_range = fl.spot_range
			fl_angle = fl.spot_angle

	var sv_mode: int = -1
	var sv: SubViewport = inst.find_child("CctvRadarViewport", true, false) as SubViewport
	if sv != null:
		sv_mode = int(sv.render_target_update_mode)

	var t0: int = Time.get_ticks_usec()
	for _f: int in range(60):
		await physics_frame
	var phys_ms_avg: float = float(Time.get_ticks_usec() - t0) / 60000.0

	print("PRESET[%s] static_meshes=%d occluders=%d concave=%d active_shadow_lights=%d omni_shadows=%d sv_mode=%d fog=%s fog_d=%.4f cam_far=%.1f fl_range=%.1f fl_angle=%.1f phys_wall_ms=%.2f" % [
		preset_name,
		int(static_metrics["mesh_count"]),
		int(static_metrics["occluder_count"]),
		int(static_metrics["concave_count"]),
		int(all_lights["shadow_lights"]),
		int(all_lights["omni_shadow_lights"]),
		sv_mode,
		str(fog_on),
		fog_d,
		cam_far,
		fl_range,
		fl_angle,
		phys_ms_avg,
	])

	var ent: Node = inst.get_node_or_null("Entity")
	if ent != null:
		_audit_unit00(ent, preset_name)

	inst.queue_free()
	for _k: int in range(3):
		await process_frame


func _run_audit() -> void:
	var gm: Node = _get_autoload("GameManager")
	if gm == null:
		printerr("AUDIT ERROR: GameManager autoload missing")
		quit(1)
		return
	_save_gm_state(gm)
	gm.set("skip_launch_cutscene", true)
	gm.set("launch_cutscene_played_this_run", true)

	print("=== AISLE ZERO PARITY & MONSTER AUDIT ===")
	print("PHYSICS ticks=%d max_steps=%d interp=%s" % [
		Engine.physics_ticks_per_second,
		Engine.max_physics_steps_per_frame,
		str(ProjectSettings.get_setting("physics/common/physics_interpolation", false)),
	])

	var game_ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	if game_ps == null:
		printerr("AUDIT ERROR: failed to load game.tscn")
		_restore_gm_state(gm)
		quit(1)
		return

	await _audit_preset(gm, "MAX_FPS", func() -> void:
		gm.call("apply_max_fps_turbo_preset")
	, game_ps)

	await _audit_preset(gm, "FAIR_MED", func() -> void:
		if gm.has_method("apply_fair_play_preset"):
			gm.call("apply_fair_play_preset")
		else:
			gm.call("set_graphics_quality", 1, true)
	, game_ps)

	await _audit_preset(gm, "ULTRA", func() -> void:
		gm.call("set_graphics_quality", 2, true)
	, game_ps)

	var mm_ps: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	if mm_ps != null:
		var mm: Node = mm_ps.instantiate()
		root.add_child(mm)
		for _i: int in range(5):
			await process_frame
		var app: Node = mm.find_child("ApparitionUnit00", true, false)
		if app != null:
			_audit_unit00(app, "MAIN_MENU")
		else:
			print("UNIT00[MAIN_MENU] MISSING")
		mm.queue_free()
		await process_frame

	_restore_gm_state(gm)
	print("=== AUDIT DONE ===")
	quit(0)
