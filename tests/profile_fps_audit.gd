extends SceneTree

func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _count_tree(node: Node, stats: Dictionary) -> void:
	if node is SubViewport:
		stats["subviewports"] = int(stats["subviewports"]) + 1
		var sv: SubViewport = node as SubViewport
		if sv.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			stats["sv_always"] = int(stats["sv_always"]) + 1
		elif sv.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			stats["sv_disabled"] = int(stats["sv_disabled"]) + 1
		else:
			stats["sv_once"] = int(stats["sv_once"]) + 1
	if node is Light3D:
		var lt: Light3D = node as Light3D
		if lt is OmniLight3D:
			stats["omni"] = int(stats["omni"]) + 1
		elif lt is SpotLight3D:
			stats["spot"] = int(stats["spot"]) + 1
		elif lt is DirectionalLight3D:
			stats["dir"] = int(stats["dir"]) + 1
		if lt.shadow_enabled:
			stats["shadow_total"] = int(stats["shadow_total"]) + 1
			if lt.is_visible_in_tree():
				stats["shadow_vis"] = int(stats["shadow_vis"]) + 1
		if lt.is_visible_in_tree():
			stats["lights_vis"] = int(stats["lights_vis"]) + 1
	if node is MeshInstance3D:
		stats["mesh_inst"] = int(stats["mesh_inst"]) + 1
	if node is MultiMeshInstance3D:
		stats["multimesh"] = int(stats["multimesh"]) + 1
	if node is OccluderInstance3D:
		stats["occluders"] = int(stats["occluders"]) + 1
	if node is CollisionShape3D:
		var cs: CollisionShape3D = node as CollisionShape3D
		if cs.shape is ConcavePolygonShape3D:
			stats["concave"] = int(stats["concave"]) + 1
	if node is ColorRect:
		var cr: ColorRect = node as ColorRect
		if cr.material is ShaderMaterial and cr.is_visible_in_tree():
			stats["fs_shaders"] = int(stats["fs_shaders"]) + 1
	for ch: Node in node.get_children():
		_count_tree(ch, stats)


func _profile_preset(label: String, qual: int) -> void:
	var gm: Node = root.get_node("GameManager")
	gm.call("set_graphics_quality", qual)
	var game_sc: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var game: Node = game_sc.instantiate()
	root.add_child(game)
	await _wait_frames(60)

	var wb: Node = game.get_node_or_null("WarehouseBuilder")
	var wb_static_mi: int = 0
	if wb != null:
		for ch: Node in wb.get_children():
			if ch is MeshInstance3D:
				wb_static_mi += 1

	var stats: Dictionary = {
		"subviewports": 0, "sv_always": 0, "sv_once": 0, "sv_disabled": 0,
		"omni": 0, "spot": 0, "dir": 0, "lights_vis": 0,
		"shadow_total": 0, "shadow_vis": 0,
		"mesh_inst": 0, "multimesh": 0, "occluders": 0, "concave": 0, "fs_shaders": 0,
	}
	_count_tree(game, stats)

	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prim: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objs: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var phys_objs: int = int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	var t_proc_ms: float = float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var t_phys_ms: float = float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var r_scale: float = root.scaling_3d_scale

	print("=== PROFILE [%s] (qual=%d) ===" % [label, qual])
	print("  draw_calls=%d primitives=%d nodes=%d phys_active=%d proc_ms=%.3f phys_ms=%.3f scale=%.2f" % [dc, prim, objs, phys_objs, t_proc_ms, t_phys_ms, r_scale])
	print("  subviewports=%d (always=%d once=%d disabled=%d)" % [stats["subviewports"], stats["sv_always"], stats["sv_once"], stats["sv_disabled"]])
	print("  lights: omni=%d spot=%d dir=%d vis=%d | shadow_total=%d shadow_vis=%d" % [stats["omni"], stats["spot"], stats["dir"], stats["lights_vis"], stats["shadow_total"], stats["shadow_vis"]])
	print("  wb_static_mi=%d total_mi=%d multimesh=%d occluders=%d concave=%d fs_shaders=%d" % [wb_static_mi, stats["mesh_inst"], stats["multimesh"], stats["occluders"], stats["concave"], stats["fs_shaders"]])

	root.remove_child(game)
	game.queue_free()
	await _wait_frames(3)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _wait_frames(2)
	var gm: Node = root.get_node("GameManager")
	var saved: Dictionary = (gm.get("settings") as Dictionary).duplicate(true)
	await _profile_preset("LOW", 0)
	await _profile_preset("HIGH_ULTRA", 2)
	gm.set("settings", saved)
	quit(0)
