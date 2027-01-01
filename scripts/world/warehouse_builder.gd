class_name WarehouseBuilder
extends Node3D

signal fuse_box_requested(fuse_box: FuseBox)
signal scan_math_requested(desk: ScanningDesk, crate: CargoCrate)
signal beacon_wire_cut_requested(socket: BeaconSocket, player: Node, series: String)
signal lore_terminal_requested(log_id: String)
signal upload_ready_requested(task_id: String)
signal clamp_warning_changed(active: bool)
signal security_console_requested(console: SecurityConsole)
signal vectra_terminal_requested()
signal manual_book_requested()
signal signal_spike_changed(active: bool)
signal black_box_ready_requested(task_id: String)

const WORLD_SIZE: float = 48.0
const WALL_HEIGHT: float = 6.5
const OUTER_THICKNESS: float = 0.6

var nav_region: NavigationRegion3D
var security_shutter: AnimatableBody3D
var fuse_boxes: Array[FuseBox] = []
var active_obstacles: Array[Dictionary] = []
var _decay_cfg: Dictionary = {}
var _shift_layout: Dictionary = {}
var _shutter_open: bool = false
var _light_breakers: Array[LocalLightBreaker] = []
var _breaker_mmi: MultiMeshInstance3D = null
var _uv_mark_positions: Array[Vector3] = []
var _dynamic_task_nodes: Array[Node3D] = []
var _roving_locker_nodes: Array[Node3D] = []
var _dynamic_reset_nodes: Array[Node] = []
var _next_crate_id: int = 1
var _shutter_tween: Tween = null

var _wall_parts: Array[Dictionary] = []
var _metal_prop_parts: Array[Dictionary] = []
var _decor_crate_transforms: Array[Transform3D] = []
var _plastic_crate_transforms: Array[Transform3D] = []
var _drum_transforms: Array[Transform3D] = []
var last_build_total_ms: float = 0.0
var last_navmesh_bake_ms: float = 0.0
var nav_rebake_count: int = 0


func _ready() -> void:
	var t_wb0: int = Time.get_ticks_usec()
	_decay_cfg = ShiftDecayData.get_decay_config(GameManager.shift_level)
	ProceduralMaterials.apply_shift_decay(float(_decay_cfg.get("decay_level", 0.0)), float(_decay_cfg.get("bio_residue", 0.0)))

	# Ensure shift layout exists and matches current shift_level
	var need_layout: bool = GameManager.current_shift_layout.is_empty() or int(GameManager.current_shift_layout.get("shift_level", -1)) != GameManager.shift_level
	if need_layout:
		_shift_layout = ShiftRandomizer.generate_shift_layout(GameManager.shift_level, GameManager.current_shift_seed, GameManager.active_mutators)
		GameManager.current_shift_layout = _shift_layout
		TaskManager.configure_from_layout(_shift_layout)
	else:
		_shift_layout = GameManager.current_shift_layout

	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	var vault: Node = get_node_or_null("/root/GlobalAssetVault")
	var cached_nm: NavigationMesh = vault.get("cached_nav_mesh") as NavigationMesh if vault != null else null
	if cached_nm != null and cached_nm.get_polygon_count() > 0:
		nav_region.navigation_mesh = cached_nm
	else:
		var nav_mesh: NavigationMesh = NavigationMesh.new()
		nav_mesh.agent_radius = 0.45
		nav_mesh.agent_height = 2.4
		nav_mesh.cell_size = 0.25
		nav_mesh.cell_height = 0.25
		nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nav_mesh.geometry_collision_mask = 1
		nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)

	_build_shell()
	_build_security_post()
	_build_aisles_and_racks()
	_build_packing_bay()
	_build_breaker_room()
	_build_cold_storage()
	_build_architecture_multimeshes()
	_build_zone_details()
	_build_floor_safety_markings()
	var _wb_pre_dyn: Dictionary = {}
	for _c: Node in get_children():
		_wb_pre_dyn[_c.get_instance_id()] = true
	var _nav_pre_dyn: Dictionary = {}
	for _cn: Node in nav_region.get_children():
		_nav_pre_dyn[_cn.get_instance_id()] = true
	_build_layout_obstacles()
	_flush_batched_static_geometry()
	_build_decay_decor()
	_build_lockers()
	_build_crates()
	_build_v23_mechanics()
	_build_v50_dynamic_tasks_and_breakers()
	_build_v25_systems()
	_build_crawlways()
	_build_sentinel_drones()
	for _c2: Node in get_children():
		if not _wb_pre_dyn.has(_c2.get_instance_id()) and not _is_static_preserved_node(_c2):
			_dynamic_reset_nodes.append(_c2)
	for _cn2: Node in nav_region.get_children():
		if not _nav_pre_dyn.has(_cn2.get_instance_id()):
			_dynamic_reset_nodes.append(_cn2)
	_build_zone_labels()
	_build_ceiling_structure()
	_build_lore_terminals()
	_build_occluders()

	# Reuse cached NavMesh from GlobalAssetVault (< 1ms) instead of synchronous rebake every shift!
	var t_nav0: int = Time.get_ticks_usec()
	var vault_nav: Node = get_node_or_null("/root/GlobalAssetVault")
	var v_nm: NavigationMesh = vault_nav.get("cached_nav_mesh") as NavigationMesh if vault_nav != null else null
	if v_nm != null and v_nm.get_polygon_count() > 0:
		nav_region.navigation_mesh = v_nm
		nav_rebake_count = 0
		if not active_obstacles.is_empty():
			# Async background rebake for dynamic obstacle shifts — never freezes main thread!
			nav_region.bake_navigation_mesh(true)
	else:
		nav_region.bake_navigation_mesh(false)
		nav_rebake_count = 1
		if vault_nav != null:
			vault_nav.set("cached_nav_mesh", nav_region.navigation_mesh)
			vault_nav.set("nav_bake_count", int(vault_nav.get("nav_bake_count")) + 1)
	last_navmesh_bake_ms = float(Time.get_ticks_usec() - t_nav0) / 1000.0
	_validate_dynamic_navmesh_reachability()
	call_deferred("_push_dynamic_uv_marks")
	last_build_total_ms = float(Time.get_ticks_usec() - t_wb0) / 1000.0


func _exit_tree() -> void:
	if _shutter_tween != null and _shutter_tween.is_valid():
		_shutter_tween.kill()
		_shutter_tween = null


func _is_static_preserved_node(n: Node) -> bool:
	var nm: String = str(n.name)
	return (
		nm == "BatchedWalls"
		or nm == "BatchedMetalProps"
		or nm == "MultiMesh_DecorCrates"
		or nm == "MultiMesh_PlasticCrates"
		or nm == "MultiMesh_IndustrialDrums"
		or nm == "MultiMesh_LockerBodies"
		or nm == "MultiMesh_CrawlwayFrames"
		or nm == "ScanningDesk"
		or nm == "ManualBook"
		or nm == "ChargingDock"
		or nm == "SecurityConsole"
		or nm == "VectraGearTerminal"
		or nm == "FireShutter_West"
		or nm == "FireShutter_East"
		or nm.begins_with("Locker_")
		or nm.begins_with("RovingLocker_")
		or nm.begins_with("Crawlway")
	)


func reset_shift_dynamic_props(new_shift_level: int, new_layout: Dictionary) -> void:
	_decay_cfg = ShiftDecayData.get_decay_config(new_shift_level)
	ProceduralMaterials.apply_shift_decay(float(_decay_cfg.get("decay_level", 0.0)), float(_decay_cfg.get("bio_residue", 0.0)))
	_shift_layout = new_layout
	_shutter_open = false
	if _shutter_tween != null and _shutter_tween.is_valid():
		_shutter_tween.kill()
		_shutter_tween = null
	if security_shutter != null and is_instance_valid(security_shutter):
		security_shutter.position.y = 0.0

	# Reset ScanningDesk and CargoReceiver nodes cleanly BEFORE freeing crates
	_next_crate_id = 1
	var desk: Node = get_node_or_null("ScanningDesk")
	if desk != null and desk.has_method("reset_desk_hard"):
		desk.call("reset_desk_hard")
	elif desk != null and desk.has_method("cancel_scan"):
		desk.call("cancel_scan")
	for ch_r: Node in get_children():
		if str(ch_r.name).begins_with("CargoReceiver_") and ch_r.has_method("reset_receiver_state"):
			ch_r.call("reset_receiver_state")

	# Detach and free dynamic nodes synchronously BEFORE respawning so names & crate_ids never collide!
	var freed_ids: Dictionary = {}
	for dn: Node in _dynamic_reset_nodes:
		if is_instance_valid(dn) and not freed_ids.has(dn.get_instance_id()) and not _is_static_preserved_node(dn):
			freed_ids[dn.get_instance_id()] = true
			if dn.is_in_group("cargo_crates"):
				dn.remove_from_group("cargo_crates")
			if dn.get_parent() != null:
				dn.get_parent().remove_child(dn)
			dn.queue_free()
	_dynamic_reset_nodes.clear()
	for n: Node3D in _dynamic_task_nodes:
		if is_instance_valid(n) and not freed_ids.has(n.get_instance_id()):
			freed_ids[n.get_instance_id()] = true
			if n.is_in_group("cargo_crates"):
				n.remove_from_group("cargo_crates")
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	_dynamic_task_nodes.clear()
	fuse_boxes.clear()
	active_obstacles.clear()
	_light_breakers.clear()
	_uv_mark_positions.clear()
	_breaker_mmi = null

	var pre_wb: Dictionary = {}
	for c_old: Node in get_children():
		pre_wb[c_old.get_instance_id()] = true
	var pre_nav: Dictionary = {}
	for cn_old: Node in nav_region.get_children():
		pre_nav[cn_old.get_instance_id()] = true

	_build_layout_obstacles()
	_build_decay_decor()
	_build_crates()
	_build_v50_dynamic_tasks_and_breakers()
	_build_floor_hazards()
	_build_sentinel_drones()

	for c_new: Node in get_children():
		if not pre_wb.has(c_new.get_instance_id()) and not _is_static_preserved_node(c_new):
			_dynamic_reset_nodes.append(c_new)
	for cn_new: Node in nav_region.get_children():
		if not pre_nav.has(cn_new.get_instance_id()):
			_dynamic_reset_nodes.append(cn_new)
	if not active_obstacles.is_empty() and not nav_region.is_baking():
		nav_region.bake_navigation_mesh(true)
	call_deferred("_push_dynamic_uv_marks")


func get_active_obstacles() -> Array[Dictionary]:
	return active_obstacles.duplicate(true)


func get_decay_config() -> Dictionary:
	return _decay_cfg.duplicate(true)


func get_fuse_boxes() -> Array[FuseBox]:
	return fuse_boxes


func _add_batched_static_box(parent: Node, node_name: String, pos: Vector3, size: Vector3, mat_name: String, layer: int = 1) -> StaticBody3D:
	if mat_name == "concrete_wall":
		_wall_parts.append({"pos": pos, "size": size})
		return _add_collider_only(parent, node_name, pos, size, layer)
	elif mat_name == "rack_metal" or mat_name == "rack_upright_steel":
		_metal_prop_parts.append({"pos": pos, "size": size})
		return _add_collider_only(parent, node_name, pos, size, layer)
	return _add_static_box(parent, node_name, pos, size, mat_name, layer)


func _add_static_box(parent: Node, node_name: String, pos: Vector3, size: Vector3, mat_name: String, layer: int = 1) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = layer
	body.collision_mask = 0

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = ProceduralMaterials.get_material(mat_name)
	body.add_child(mesh_inst)

	if layer != 0:
		var col: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)

	parent.add_child(body)
	return body


func _add_collider_only(parent: Node, node_name: String, pos: Vector3, size: Vector3, layer: int = 1) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = layer
	body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


func _add_visual_box(parent: Node, pos: Vector3, size: Vector3, mat_name: String) -> MeshInstance3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.material_override = ProceduralMaterials.get_material(mat_name)
	parent.add_child(mesh_inst)
	return mesh_inst


func _create_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	mmi.multimesh = mm
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(mmi)
	if GameManager.is_mobile_ui() and node_name != "MultiMesh_RackMetal" and node_name != "MultiMesh_RackTrim" and node_name != "MultiMesh_CeilingBeams":
		mmi.visibility_range_end = 26.0
	return mmi


func _flush_batched_static_geometry() -> void:
	var vault: Node = get_node_or_null("/root/GlobalAssetVault")
	if not _wall_parts.is_empty():
		var walls_mi: MeshInstance3D = MeshInstance3D.new()
		walls_mi.name = "BatchedWalls"
		var w_mesh: ArrayMesh = vault.call("get_cached_mesh", "batched_walls") as ArrayMesh if vault != null else null
		if w_mesh == null:
			w_mesh = MeshFactory.merge_box_primitives_to_mesh(_wall_parts, ProceduralMaterials.get_material("concrete_wall"))
			if vault != null:
				vault.call("set_cached_mesh", "batched_walls", w_mesh)
		walls_mi.mesh = w_mesh
		add_child(walls_mi)
	if not _metal_prop_parts.is_empty():
		var metal_mi: MeshInstance3D = MeshInstance3D.new()
		metal_mi.name = "BatchedMetalProps"
		var m_mesh: ArrayMesh = vault.call("get_cached_mesh", "batched_metal_props") as ArrayMesh if vault != null else null
		if m_mesh == null:
			m_mesh = MeshFactory.merge_box_primitives_to_mesh(_metal_prop_parts, ProceduralMaterials.get_material("rack_upright_steel"))
			if vault != null:
				vault.call("set_cached_mesh", "batched_metal_props", m_mesh)
		metal_mi.mesh = m_mesh
		add_child(metal_mi)
	var is_mob_decor: bool = GameManager.is_mobile_ui()
	if not is_mob_decor and not _decor_crate_transforms.is_empty():
		var mmi_dc: MultiMeshInstance3D = _create_multimesh("MultiMesh_DecorCrates", MeshFactory.get_decor_crate_mesh(), _decor_crate_transforms)
		mmi_dc.visibility_range_end = 36.0
		mmi_dc.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi_dc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not is_mob_decor and not _plastic_crate_transforms.is_empty():
		var mmi_pc: MultiMeshInstance3D = _create_multimesh("MultiMesh_PlasticCrates", MeshFactory.get_plastic_crate_mesh(), _plastic_crate_transforms)
		mmi_pc.visibility_range_end = 36.0
		mmi_pc.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi_pc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not is_mob_decor and not _drum_transforms.is_empty():
		var mmi_dr: MultiMeshInstance3D = _create_multimesh("MultiMesh_IndustrialDrums", MeshFactory.get_industrial_drum_mesh(), _drum_transforms)
		mmi_dr.visibility_range_end = 36.0
		mmi_dr.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi_dr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_label(text: String, pos: Vector3, rot_deg: Vector3, color: Color = Color(0.9, 0.86, 0.72), font_size: int = 72) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees = rot_deg
	lbl.font_size = font_size
	lbl.pixel_size = 0.0085
	lbl.modulate = color
	lbl.outline_modulate = Color(0.05, 0.06, 0.08)
	lbl.outline_size = 10
	lbl.double_sided = true
	add_child(lbl)


func _build_shell() -> void:
	# Seamless Layer 1 physics colliders for Floor & Ceiling inside nav_region
	_add_collider_only(nav_region, "Floor", Vector3(24.0, -0.25, 24.0), Vector3(WORLD_SIZE, 0.5, WORLD_SIZE))
	_add_collider_only(nav_region, "Ceiling", Vector3(24.0, 6.75, 24.0), Vector3(WORLD_SIZE, 0.5, WORLD_SIZE))

	# 1 Floor + 1 Ceiling mesh (keeps static MeshInstance3D strictly < 75; ZoneLightCuller caps mobile lights <= 3)
	var floor_root: Node3D = Node3D.new()
	floor_root.name = "FloorTiles"
	add_child(floor_root)
	var ceil_root: Node3D = Node3D.new()
	ceil_root.name = "CeilingTiles"
	add_child(ceil_root)

	var tile_size: float = WORLD_SIZE
	var floor_tile_mesh: BoxMesh = BoxMesh.new()
	floor_tile_mesh.size = Vector3(tile_size, 0.5, tile_size)
	floor_tile_mesh.material = ProceduralMaterials.get_material("concrete_floor")
	var ceil_tile_mesh: BoxMesh = BoxMesh.new()
	ceil_tile_mesh.size = Vector3(tile_size, 0.5, tile_size)
	ceil_tile_mesh.material = ProceduralMaterials.get_material("ceiling_dark")

	for tx: int in range(1):
		for tz: int in range(1):
			var cx: float = (float(tx) + 0.5) * tile_size
			var cz: float = (float(tz) + 0.5) * tile_size
			var ft: MeshInstance3D = MeshInstance3D.new()
			ft.name = "FloorTile_%d_%d" % [tx, tz]
			ft.mesh = floor_tile_mesh
			ft.position = Vector3(cx, -0.25, cz)
			ft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			floor_root.add_child(ft)

			var ct: MeshInstance3D = MeshInstance3D.new()
			ct.name = "CeilingTile_%d_%d" % [tx, tz]
			ct.mesh = ceil_tile_mesh
			ct.position = Vector3(cx, 6.75, cz)
			ct.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ceil_root.add_child(ct)

	# Outer walls (thickness 0.6) — batched visually, colliders kept in nav_region
	_add_batched_static_box(nav_region, "WallWest", Vector3(0.0, WALL_HEIGHT * 0.5, 24.0), Vector3(OUTER_THICKNESS, WALL_HEIGHT, WORLD_SIZE), "concrete_wall")
	_add_batched_static_box(nav_region, "WallEast", Vector3(48.0, WALL_HEIGHT * 0.5, 24.0), Vector3(OUTER_THICKNESS, WALL_HEIGHT, WORLD_SIZE), "concrete_wall")
	_add_batched_static_box(nav_region, "WallNorth", Vector3(24.0, WALL_HEIGHT * 0.5, 0.0), Vector3(WORLD_SIZE, WALL_HEIGHT, OUTER_THICKNESS), "concrete_wall")
	_add_batched_static_box(nav_region, "WallSouth", Vector3(24.0, WALL_HEIGHT * 0.5, 48.0), Vector3(WORLD_SIZE, WALL_HEIGHT, OUTER_THICKNESS), "concrete_wall")

	# Baseboard steel bumper guards merged into BatchedMetalProps (0 extra draw calls)
	_metal_prop_parts.append({"pos": Vector3(0.36, 0.14, 24.0), "size": Vector3(0.12, 0.28, 47.2)})
	_metal_prop_parts.append({"pos": Vector3(47.64, 0.14, 24.0), "size": Vector3(0.12, 0.28, 47.2)})
	_metal_prop_parts.append({"pos": Vector3(24.0, 0.14, 0.36), "size": Vector3(47.2, 0.28, 0.12)})
	_metal_prop_parts.append({"pos": Vector3(24.0, 0.14, 47.64), "size": Vector3(47.2, 0.28, 0.12)})


func _build_security_post() -> void:
	var t: float = 0.30
	_add_batched_static_box(nav_region, "SecWall_N", Vector3(10.0, 3.25, 1.0), Vector3(t, 6.5, 2.0), "concrete_wall")
	_add_batched_static_box(nav_region, "SecWall_Mid", Vector3(10.0, 3.25, 6.5), Vector3(t, 6.5, 1.0), "concrete_wall")
	_add_batched_static_box(nav_region, "SecWall_S", Vector3(10.0, 3.25, 9.6), Vector3(t, 6.5, 0.8), "concrete_wall")
	_add_batched_static_box(nav_region, "SecWin_Bottom", Vector3(10.0, 0.55, 4.0), Vector3(t, 1.1, 4.0), "concrete_wall")
	_add_batched_static_box(nav_region, "SecWin_Top", Vector3(10.0, 4.5, 4.0), Vector3(t, 4.0, 4.0), "concrete_wall")
	_add_static_box(nav_region, "SecWin_Glass", Vector3(10.0, 1.8, 4.0), Vector3(0.06, 1.4, 4.0), "glass_booth", 1)
	_add_batched_static_box(nav_region, "SecDoor_Lintel", Vector3(10.0, 4.65, 8.1), Vector3(t, 3.7, 2.2), "concrete_wall")
	# Protective steel door frame & window mullions for SECURITY POST
	_metal_prop_parts.append({"pos": Vector3(10.0, 1.4, 7.0), "size": Vector3(0.38, 2.8, 0.14)})
	_metal_prop_parts.append({"pos": Vector3(10.0, 1.4, 9.2), "size": Vector3(0.38, 2.8, 0.14)})
	_metal_prop_parts.append({"pos": Vector3(10.0, 2.86, 8.1), "size": Vector3(0.38, 0.16, 2.34)})
	_metal_prop_parts.append({"pos": Vector3(10.0, 1.8, 2.04), "size": Vector3(0.34, 1.45, 0.10)})
	_metal_prop_parts.append({"pos": Vector3(10.0, 1.8, 5.96), "size": Vector3(0.34, 1.45, 0.10)})
	_metal_prop_parts.append({"pos": Vector3(10.0, 1.12, 4.0), "size": Vector3(0.36, 0.08, 4.04)})
	_metal_prop_parts.append({"pos": Vector3(10.0, 2.52, 4.0), "size": Vector3(0.36, 0.08, 4.04)})
	_build_security_shutter()
	# Crawlway 1 cutout at Z=10.0, X=3.0..4.4 (1.40 x 1.28 m; solid lintel Y=1.28..6.50)
	_add_batched_static_box(nav_region, "SecWall_South_W", Vector3(1.425, 3.25, 10.0), Vector3(3.15, 6.5, t), "concrete_wall")
	_add_batched_static_box(nav_region, "SecWall_South_Lintel", Vector3(3.70, 3.89, 10.0), Vector3(1.40, 5.22, t), "concrete_wall")
	_add_batched_static_box(nav_region, "SecWall_South_E", Vector3(7.275, 3.25, 10.0), Vector3(5.75, 6.5, t), "concrete_wall")

	# Desk + monitor prop + atmospheric interior props merged into 1 single ArrayMesh!
	_add_batched_static_box(nav_region, "SecDesk", Vector3(8.0, 0.42, 2.0), Vector3(1.6, 0.84, 0.8), "rack_upright_steel")
	_metal_prop_parts.append({"pos": Vector3(8.0, 1.05, 1.85), "size": Vector3(0.55, 0.36, 0.06)})
	_metal_prop_parts.append({"pos": Vector3(8.0, 0.86, 1.85), "size": Vector3(0.12, 0.08, 0.12)})
	var sec_props_mi: MeshInstance3D = MeshInstance3D.new()
	sec_props_mi.name = "SecurityPostPropsMesh"
	sec_props_mi.mesh = MeshFactory.create_security_post_props_mesh()
	sec_props_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sec_props_mi)

	var airlock: ExitAirlock = ExitAirlock.new()
	airlock.name = "ExitAirlock"
	airlock.position = Vector3(5.0, 0.0, 0.5)
	add_child(airlock)

	var dock: ChargingDock = ChargingDock.new()
	dock.name = "ChargingDock"
	dock.position = Vector3(1.2, 0.0, 8.5)
	dock.rotation = Vector3(0.0, PI * 0.5, 0.0)
	add_child(dock)

	# Wall-mounted Contractor Field Manual shelf strictly between window (Z=6.0) and doorway (Z=7.0), outside nav_region
	var manual: ManualBook = ManualBook.new()
	manual.name = "ManualBook"
	manual.position = Vector3(9.52, 1.15, 6.50)
	manual.rotation = Vector3.ZERO
	manual.manual_opened.connect(func() -> void: manual_book_requested.emit())
	add_child(manual)


func _build_aisles_and_racks() -> void:
	var row_zs: Array[float] = [6.0, 12.0, 18.0, 24.0, 30.0]
	var rack_defs: Array[Dictionary] = [
		{"x_min": 14.5, "x_max": 21.5, "side": "A"},
		{"x_min": 24.5, "x_max": 31.5, "side": "B"},
	]
	var rack_xforms: Array[Transform3D] = []
	var pallet_xforms: Array[Transform3D] = []
	var tilted_indices: Array = _decay_cfg.get("tilted_rack_indices", []) as Array
	var rack_counter: int = 0
	var slot_counter: int = 0

	for rz_idx: int in range(row_zs.size()):
		var rz: float = row_zs[rz_idx]
		for rdef: Dictionary in rack_defs:
			var x_min: float = float(rdef["x_min"])
			var x_max: float = float(rdef["x_max"])
			var side: String = str(rdef["side"])
			var length: float = x_max - x_min
			var cx: float = (x_min + x_max) * 0.5
			var depth: float = 1.6
			var height: float = 4.6
			var rack_name: String = "Rack_%s_%d" % [side, rz_idx]

			var r_basis: Basis = Basis.IDENTITY
			if rack_counter in tilted_indices:
				var tilt_deg: float = 3.6 + float(rack_counter % 3) * 1.4
				var sign_t: float = -1.0 if (rack_counter % 2 == 0) else 1.0
				r_basis = Basis(Vector3.RIGHT, deg_to_rad(tilt_deg * sign_t))
			rack_xforms.append(Transform3D(r_basis, Vector3(cx, 0.0, rz)))
			rack_counter += 1

			# Upper-tier pallets & varied cargo stacks (boxes / plastic totes / 200L drums)
			for px: float in [-2.2, 0.0, 2.2]:
				var y_rot: float = float((slot_counter % 4) - 1) * 0.06
				var p_basis: Basis = Basis(Vector3.UP, y_rot)
				pallet_xforms.append(Transform3D(p_basis, Vector3(cx + px, 2.14, rz)))
				var variant: int = slot_counter % 3
				if variant == 0:
					_decor_crate_transforms.append(Transform3D(p_basis, Vector3(cx + px, 2.48, rz + 0.02)))
				elif variant == 1:
					_plastic_crate_transforms.append(Transform3D(p_basis, Vector3(cx + px, 2.46, rz)))
				else:
					_drum_transforms.append(Transform3D(p_basis, Vector3(cx + px, 2.46, rz)))
				slot_counter += 1

				if absf(px) > 1.0:
					var top_basis: Basis = Basis(Vector3.UP, -y_rot)
					pallet_xforms.append(Transform3D(top_basis, Vector3(cx + px * 0.95, 3.59, rz)))
					var top_var: int = (slot_counter + rz_idx) % 3
					if top_var == 0:
						_decor_crate_transforms.append(Transform3D(top_basis, Vector3(cx + px * 0.95, 3.92, rz - 0.02)))
					elif top_var == 1:
						_plastic_crate_transforms.append(Transform3D(top_basis, Vector3(cx + px * 0.95, 3.90, rz)))
					else:
						_drum_transforms.append(Transform3D(top_basis, Vector3(cx + px * 0.95, 3.90, rz)))
					slot_counter += 1

			# Exact Layer 1 colliders inside NavigationRegion3D (open center bay)
			for x_off: float in [-length * 0.48, length * 0.48]:
				for z_off: float in [-depth * 0.44, depth * 0.44]:
					_add_collider_only(
						nav_region,
						"%s_Post" % rack_name,
						Vector3(cx + x_off, height * 0.5, rz + z_off),
						Vector3(0.14, height, 0.14)
					)

			var shelf_ys: Array[float] = [0.585, 2.05, 3.50]
			for s_idx: int in range(shelf_ys.size()):
				var sy: float = shelf_ys[s_idx]
				_add_collider_only(
					nav_region,
					"%s_Shelf_%d" % [rack_name, s_idx],
					Vector3(cx, sy, rz),
					Vector3(length, 0.08, depth)
				)

	# MultiMesh batches covering all 10 racks & 50 euro-pallets
	_create_multimesh("MultiMesh_RackMetal", MeshFactory.get_rack_metal_mesh(7.0), rack_xforms)
	_create_multimesh("MultiMesh_RackTrim", MeshFactory.get_rack_trim_mesh(7.0), rack_xforms)
	var mmi_pal: MultiMeshInstance3D = _create_multimesh("MultiMesh_Pallets", MeshFactory.get_pallet_mesh(), pallet_xforms)
	mmi_pal.visibility_range_end = 36.0
	mmi_pal.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	mmi_pal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Small steel support ledges under exact target crate positions so they sit flush at Y = 0.85
	_add_batched_static_box(nav_region, "CratePedestal_A14", Vector3(18.0, 0.3125, 6.9), Vector3(0.95, 0.625, 0.90), "rack_upright_steel")
	_add_batched_static_box(nav_region, "CratePedestal_B07", Vector3(28.0, 0.3125, 24.9), Vector3(0.95, 0.625, 0.90), "rack_upright_steel")
	_add_batched_static_box(nav_region, "CratePedestal_C03", Vector3(18.0, 0.3125, 24.9), Vector3(0.95, 0.625, 0.90), "rack_upright_steel")
	_add_batched_static_box(nav_region, "CratePedestal_D11", Vector3(28.0, 0.3125, 12.9), Vector3(0.95, 0.625, 0.90), "rack_upright_steel")


func _build_packing_bay() -> void:
	var desk: ScanningDesk = ScanningDesk.new()
	desk.name = "ScanningDesk"
	desk.desk_id = 1
	desk.position = Vector3(42.0, 0.0, 12.0)
	desk.rotation = Vector3(0.0, -PI * 0.5, 0.0)
	desk.scan_math_requested.connect(func(d: ScanningDesk, c: CargoCrate) -> void: scan_math_requested.emit(d, c))
	add_child(desk)

	var recv_defs: Array = _shift_layout.get("cargo_receivers", []) as Array
	for ri: int in range(recv_defs.size()):
		var rd: Dictionary = recv_defs[ri] as Dictionary
		var recv: CargoReceiver = CargoReceiver.new()
		recv.name = "CargoReceiver_%d" % ri
		recv.position = rd.get("pos", Vector3(36.2, 0.0, 6.2)) as Vector3
		recv.rotation = Vector3(0.0, float(rd.get("rot_y", -PI * 0.5)), 0.0)
		add_child(recv)

	# Decorative conveyor along X = 46.5, Z = 4..20
	_add_batched_static_box(nav_region, "ConveyorBelt", Vector3(46.5, 0.45, 12.0), Vector3(1.1, 0.9, 16.0), "rack_upright_steel")
	var cb_basis: Basis = Basis.IDENTITY.scaled(Vector3(0.68, 0.68, 0.68))
	for i: int in range(6):
		var cz: float = 5.2 + float(i) * 2.6
		if i % 2 == 0:
			_decor_crate_transforms.append(Transform3D(cb_basis, Vector3(46.5, 1.09, cz)))
		else:
			_plastic_crate_transforms.append(Transform3D(cb_basis, Vector3(46.5, 1.09, cz)))


func _build_breaker_room() -> void:
	var t: float = 0.30
	# Crawlway 2 cutout at Z=34.0, X=3.0..4.4 (1.40 x 1.28 m; solid lintel Y=1.28..6.50)
	_add_batched_static_box(nav_region, "BreakerWallN_W_West", Vector3(1.50, 3.25, 34.0), Vector3(3.0, 6.5, t), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallN_CrawlLintel", Vector3(3.70, 3.89, 34.0), Vector3(1.40, 5.22, t), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallN_W_East", Vector3(6.20, 3.25, 34.0), Vector3(3.6, 6.5, t), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallN_Lintel", Vector3(9.5, 4.65, 34.0), Vector3(3.0, 3.7, t), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallN_E", Vector3(12.5, 3.25, 34.0), Vector3(3.0, 6.5, t), "concrete_wall")

	# Crawlway 3 cutout at X=14.0, Z=34.8..36.2 (1.40 x 1.28 m; solid lintel Y=1.28..6.50)
	_add_batched_static_box(nav_region, "BreakerWallE_N_North", Vector3(14.0, 3.25, 34.40), Vector3(t, 6.5, 0.80), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallE_CrawlLintel", Vector3(14.0, 3.89, 35.50), Vector3(t, 5.22, 1.40), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallE_N_South", Vector3(14.0, 3.25, 36.60), Vector3(t, 6.5, 0.80), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallE_Lintel", Vector3(14.0, 4.65, 38.5), Vector3(t, 3.7, 3.0), "concrete_wall")
	_add_batched_static_box(nav_region, "BreakerWallE_S", Vector3(14.0, 3.25, 44.0), Vector3(t, 6.5, 8.0), "concrete_wall")

	# Protective steel door frames for BREAKER ROOM entrances
	_metal_prop_parts.append({"pos": Vector3(8.0, 1.4, 34.0), "size": Vector3(0.16, 2.8, 0.38)})
	_metal_prop_parts.append({"pos": Vector3(11.0, 1.4, 34.0), "size": Vector3(0.16, 2.8, 0.38)})
	_metal_prop_parts.append({"pos": Vector3(9.5, 2.86, 34.0), "size": Vector3(3.16, 0.16, 0.38)})
	_metal_prop_parts.append({"pos": Vector3(14.0, 1.4, 37.0), "size": Vector3(0.38, 2.8, 0.16)})
	_metal_prop_parts.append({"pos": Vector3(14.0, 1.4, 40.0), "size": Vector3(0.38, 2.8, 0.16)})
	_metal_prop_parts.append({"pos": Vector3(14.0, 2.86, 38.5), "size": Vector3(0.38, 0.16, 3.16)})

	# Classic fuse boxes are now spawned via _build_v50_dynamic_tasks_and_breakers() from _shift_layout
	return


func _on_fuse_box_requested(fuse_box: FuseBox) -> void:
	fuse_box_requested.emit(fuse_box)


func _build_cold_storage() -> void:
	_add_batched_static_box(nav_region, "ColdPillar_1", Vector3(24.0, 3.25, 39.0), Vector3(1.5, 6.5, 1.5), "concrete_wall")
	_add_batched_static_box(nav_region, "ColdPillar_2", Vector3(36.0, 3.25, 40.0), Vector3(1.5, 6.5, 1.5), "concrete_wall")

	# Classic cooling valves are now spawned via _build_v50_dynamic_tasks_and_breakers() from _shift_layout
	return


func _build_architecture_multimeshes() -> void:
	# Structural steel I-beam wall columns on concrete plinths
	var col_xforms: Array[Transform3D] = []
	for z_pos: float in [6.0, 18.0, 30.0, 42.0]:
		col_xforms.append(Transform3D(Basis.IDENTITY, Vector3(0.55, 0.0, z_pos)))
		col_xforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(47.45, 0.0, z_pos)))
	for x_pos: float in [16.0, 30.0, 42.0]:
		col_xforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x_pos, 0.0, 0.55)))
		col_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x_pos, 0.0, 47.45)))
	var mmi_col: MultiMeshInstance3D = _create_multimesh("MultiMesh_StructuralColumns", MeshFactory.get_i_beam_column_mesh(), col_xforms)
	mmi_col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Industrial cooling/ventilation pipes with ring flanges along COLD STORAGE & BREAKER ROOM walls (skipped on mobile TBDR)
	if not GameManager.is_mobile_ui():
		var pipe_xforms: Array[Transform3D] = [
			Transform3D(Basis.IDENTITY, Vector3(31.0, 4.9, 47.30)),
			Transform3D(Basis.IDENTITY, Vector3(31.0, 4.2, 47.30)),
			Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(47.30, 4.9, 34.0)),
			Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.72, 4.7, 34.0)),
		]
		var mmi_pipes: MultiMeshInstance3D = _create_multimesh("MultiMesh_IndustrialPipes", MeshFactory.get_flanged_pipe_mesh(28.0), pipe_xforms)
		mmi_pipes.visibility_range_end = 36.0
		mmi_pipes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_zone_details() -> void:
	if not GameManager.is_mobile_ui():
		# Corner bumper bollards protecting rack ends & doorway jambs
		var bollard_xforms: Array[Transform3D] = []
		for rz: float in [6.0, 12.0, 18.0, 24.0, 30.0]:
			bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(22.0, 0.0, rz - 0.9)))
			bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(24.0, 0.0, rz - 0.9)))
		bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(10.7, 0.0, 6.9)))
		bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(10.7, 0.0, 9.3)))
		bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(14.7, 0.0, 36.9)))
		bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(14.7, 0.0, 40.1)))
		var mmi_bol: MultiMeshInstance3D = _create_multimesh("MultiMesh_Bollards", MeshFactory.get_bollard_mesh(), bollard_xforms)
		mmi_bol.visibility_range_end = 36.0
		mmi_bol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Drainage floor grates along AISLE 00 & COLD STORAGE
		var grate_xforms: Array[Transform3D] = []
		for gz: float in [6.0, 12.0, 18.0, 24.0, 30.0]:
			grate_xforms.append(Transform3D(Basis.IDENTITY, Vector3(23.0, 0.0, gz)))
		for gx: float in [20.0, 27.0, 34.0]:
			grate_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(gx, 0.0, 45.2)))
		var mmi_grate: MultiMeshInstance3D = _create_multimesh("MultiMesh_FloorGrates", MeshFactory.get_floor_grate_mesh(), grate_xforms)
		mmi_grate.visibility_range_end = 34.0
		mmi_grate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Wall conduit boxes & twin pipes
		var cond_xforms: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.32, 0.0, 12.0)),
			Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.32, 0.0, 28.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(47.68, 0.0, 16.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(47.68, 0.0, 28.0)),
			Transform3D(Basis.IDENTITY, Vector3(14.0, 0.0, 0.32)),
			Transform3D(Basis.IDENTITY, Vector3(34.0, 0.0, 0.32)),
		]
		var mmi_cond: MultiMeshInstance3D = _create_multimesh("MultiMesh_WallConduits", MeshFactory.get_wall_conduit_box_mesh(), cond_xforms)
		mmi_cond.visibility_range_end = 36.0
		mmi_cond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Overhead ventilation ducts
		var duct_xforms: Array[Transform3D] = [
			Transform3D(Basis.IDENTITY, Vector3(18.0, 5.72, 24.0)),
			Transform3D(Basis.IDENTITY, Vector3(28.0, 5.72, 24.0)),
		]
		var mmi_duct: MultiMeshInstance3D = _create_multimesh("MultiMesh_OverheadDucts", MeshFactory.get_overhead_duct_mesh(44.0), duct_xforms)
		mmi_duct.visibility_range_end = 38.0
		mmi_duct.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Wall fire extinguisher cabinets
		var ext_xforms: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.42, 1.35, 7.2)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(47.58, 1.35, 9.0)),
			Transform3D(Basis(Vector3.UP, PI), Vector3(12.2, 1.35, 33.74)),
			Transform3D(Basis(Vector3.UP, PI), Vector3(28.0, 1.35, 47.58)),
		]
		var mmi_ext: MultiMeshInstance3D = _create_multimesh("MultiMesh_Extinguishers", MeshFactory.get_extinguisher_cabinet_mesh(), ext_xforms)
		mmi_ext.visibility_range_end = 34.0
		mmi_ext.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# 2 parked manual pallet jacks (clear of NavMesh main lanes)
		var jack_xforms: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP, deg_to_rad(18.0)), Vector3(36.2, 0.0, 8.2)),
			Transform3D(Basis(Vector3.UP, deg_to_rad(-14.0)), Vector3(12.5, 0.0, 31.2)),
		]
		var mmi_jack: MultiMeshInstance3D = _create_multimesh("MultiMesh_PalletJacks", MeshFactory.get_pallet_jack_mesh(), jack_xforms)
		mmi_jack.visibility_range_end = 34.0
		mmi_jack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 1 merged multi-surface ArrayMesh combining all 4 unique zone furniture sets (saves 3 MIs)
	var zp_merged_st_groups: Array[Dictionary] = []
	for zname: String in ["security_post", "packing_bay", "breaker_room", "cold_storage"]:
		var zm: ArrayMesh = MeshFactory.get_zone_props_mesh(zname)
		for si: int in range(zm.get_surface_count()):
			zp_merged_st_groups.append({"mesh": zm, "surf": si, "mat": zm.surface_get_material(si)})
	var zp_out: ArrayMesh = ArrayMesh.new()
	for gi: int in range(zp_merged_st_groups.size()):
		var grp: Dictionary = zp_merged_st_groups[gi]
		var st_z: SurfaceTool = SurfaceTool.new()
		st_z.create_from(grp["mesh"] as ArrayMesh, int(grp["surf"]))
		st_z.commit(zp_out)
		if grp["mat"] != null:
			zp_out.surface_set_material(zp_out.get_surface_count() - 1, grp["mat"] as Material)
	var zmi: MeshInstance3D = MeshInstance3D.new()
	zmi.name = "ZoneProps_Merged"
	zmi.mesh = zp_out
	zmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(zmi)

	# Row signs A-01..A-05 and B-01..B-05 on AISLE 00 rack faces
	var row_zs: Array[float] = [6.0, 12.0, 18.0, 24.0, 30.0]
	for i: int in range(row_zs.size()):
		var rz: float = row_zs[i]
		_add_label("A-0%d" % (i + 1), Vector3(21.62, 3.25, rz), Vector3(0.0, 90.0, 0.0), Color("#e0b000"), 40)
		_add_label("B-0%d" % (i + 1), Vector3(24.38, 3.25, rz), Vector3(0.0, -90.0, 0.0), Color("#00a8d6"), 40)


func _build_layout_obstacles() -> void:
	active_obstacles.clear()
	var obs_ids: Array = _decay_cfg.get("obstacle_ids", []) as Array
	for oid_v: Variant in obs_ids:
		var oid: String = str(oid_v)
		var spec: Dictionary = ShiftDecayData.get_obstacle_spec(oid)
		if spec.is_empty():
			continue
		var pos: Vector3 = spec["pos"] as Vector3
		var sz: Vector3 = spec["size"] as Vector3

		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Obstacle_" + oid
		body.position = pos
		body.collision_layer = 1
		body.collision_mask = 0

		var col: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = sz
		col.shape = bx
		col.position = Vector3(0.0, sz.y * 0.5, 0.0)
		body.add_child(col)

		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = MeshFactory.create_obstacle_mesh(oid)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)

		# Added INSIDE nav_region BEFORE bake_navigation_mesh(false)
		nav_region.add_child(body)
		active_obstacles.append({"id": oid, "pos": pos, "size": sz})


func _build_decay_decor() -> void:
	var debris_cnt: int = int(_decay_cfg.get("debris_count", 0))
	var cables_cnt: int = int(_decay_cfg.get("hanging_cables_count", 0))
	var claws_cnt: int = int(_decay_cfg.get("claw_marks_count", 0))
	var bio_cnt: int = int(_decay_cfg.get("bio_veins_count", 0))
	var crack_lvl: int = int(_decay_cfg.get("window_crack_level", 0))

	if debris_cnt > 0:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 24001
		var xforms: Array[Transform3D] = []
		for i: int in range(debris_cnt):
			var px: float = rng.randf_range(11.5, 44.0)
			var pz: float = rng.randf_range(2.5, 45.5)
			var rot_y: float = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(0.75, 1.45)
			xforms.append(Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc, sc)), Vector3(px, 0.0, pz)))
		var mmi_deb: MultiMeshInstance3D = _create_multimesh("MultiMesh_DecayDebris", MeshFactory.get_debris_chunk_mesh(), xforms)
		mmi_deb.visibility_range_end = 34.0
		mmi_deb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if cables_cnt > 0:
		var cable_slots: Array[Vector3] = [
			Vector3(16.0, 5.9, 9.0), Vector3(23.25, 5.9, 13.0), Vector3(28.0, 5.9, 15.0),
			Vector3(18.0, 5.9, 21.0), Vector3(23.25, 5.9, 26.0), Vector3(34.0, 5.9, 12.0),
			Vector3(38.0, 5.9, 19.0), Vector3(28.0, 5.9, 36.0), Vector3(22.0, 5.9, 41.0),
			Vector3(8.5, 5.9, 38.0), Vector3(13.0, 5.9, 22.0), Vector3(32.0, 5.9, 29.0),
		]
		var cxforms: Array[Transform3D] = []
		for i: int in range(mini(cables_cnt, cable_slots.size())):
			cxforms.append(Transform3D(Basis(Vector3.UP, float(i) * 0.72), cable_slots[i]))
		var mmi_cab: MultiMeshInstance3D = _create_multimesh("MultiMesh_HangingCables", MeshFactory.get_hanging_cable_mesh(), cxforms)
		mmi_cab.visibility_range_end = 36.0
		mmi_cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if claws_cnt > 0:
		var claw_slots: Array[Dictionary] = [
			{"pos": Vector3(10.18, 1.8, 7.2), "rot_y": PI * 0.5},
			{"pos": Vector3(21.4, 1.7, 6.82), "rot_y": 0.0},
			{"pos": Vector3(24.6, 1.6, 11.18), "rot_y": PI},
			{"pos": Vector3(21.4, 1.9, 18.82), "rot_y": 0.0},
			{"pos": Vector3(24.6, 1.5, 23.18), "rot_y": PI},
			{"pos": Vector3(0.32, 1.7, 25.0), "rot_y": PI * 0.5},
			{"pos": Vector3(14.18, 1.6, 35.8), "rot_y": PI * 0.5},
			{"pos": Vector3(24.78, 1.8, 39.0), "rot_y": PI * 0.5},
			{"pos": Vector3(35.22, 1.7, 40.0), "rot_y": -PI * 0.5},
			{"pos": Vector3(47.68, 1.8, 14.0), "rot_y": -PI * 0.5},
			{"pos": Vector3(22.0, 1.6, 47.68), "rot_y": PI},
			{"pos": Vector3(31.0, 1.7, 47.68), "rot_y": PI},
			{"pos": Vector3(11.6, 1.6, 14.0), "rot_y": PI * 0.5},
			{"pos": Vector3(34.4, 1.8, 26.0), "rot_y": -PI * 0.5},
		]
		var cl_xforms: Array[Transform3D] = []
		for i: int in range(mini(claws_cnt, claw_slots.size())):
			var cs: Dictionary = claw_slots[i]
			cl_xforms.append(Transform3D(Basis(Vector3.UP, float(cs["rot_y"])), cs["pos"] as Vector3))
		var mmi_cl: MultiMeshInstance3D = _create_multimesh("MultiMesh_ClawMarks", MeshFactory.get_claw_mark_mesh(), cl_xforms)
		mmi_cl.visibility_range_end = 34.0
		mmi_cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if bio_cnt > 0:
		var bio_slots: Array[Vector3] = [
			Vector3(23.25, 0.0, 10.5), Vector3(23.25, 0.0, 22.0), Vector3(23.25, 0.0, 32.5),
			Vector3(25.0, 0.0, 38.0), Vector3(34.5, 0.0, 41.0), Vector3(18.0, 0.0, 45.0),
			Vector3(14.5, 0.0, 38.5), Vector3(41.5, 0.0, 45.5), Vector3(29.0, 0.0, 46.8),
			Vector3(20.0, 0.0, 35.0),
		]
		var bxforms: Array[Transform3D] = []
		for i: int in range(mini(bio_cnt, bio_slots.size())):
			bxforms.append(Transform3D(Basis(Vector3.UP, float(i) * 0.9), bio_slots[i]))
		var mmi_bio: MultiMeshInstance3D = _create_multimesh("MultiMesh_BioVeins", MeshFactory.get_bio_vein_mesh(), bxforms)
		mmi_bio.visibility_range_end = 34.0
		mmi_bio.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if crack_lvl > 0:
		var cracks: MeshInstance3D = MeshInstance3D.new()
		cracks.name = "WindowCracks"
		cracks.position = Vector3(10.04, 1.8, 4.0)
		cracks.mesh = MeshFactory.create_window_crack_mesh(crack_lvl)
		cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cracks)


func _build_floor_safety_markings() -> void:
	# Embedded hazard plates & AISLE 00 lane markings combined into 1 single ArrayMesh
	var hazard_parts: Array[Dictionary] = [
		{"pos": Vector3(5.0, 0.008, 1.55), "size": Vector3(2.8, 0.012, 0.32)},
		{"pos": Vector3(40.6, 0.008, 12.0), "size": Vector3(0.32, 0.012, 3.0)},
		{"pos": Vector3(9.5, 0.008, 33.4), "size": Vector3(3.1, 0.012, 0.28)},
		{"pos": Vector3(14.6, 0.008, 38.5), "size": Vector3(0.28, 0.012, 3.1)},
		{"pos": Vector3(10.6, 0.008, 8.1), "size": Vector3(0.28, 0.012, 2.3)},
	]
	var lane_parts: Array[Dictionary] = [
		{"pos": Vector3(21.95, 0.008, 18.0), "size": Vector3(0.11, 0.01, 29.0)},
		{"pos": Vector3(24.05, 0.008, 18.0), "size": Vector3(0.11, 0.01, 29.0)},
		{"pos": Vector3(23.0, 0.008, 33.2), "size": Vector3(2.2, 0.01, 0.14)},
	]
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "FloorSafetyMarkings"
	mi.mesh = MeshFactory.build_multi_surface_mesh([
		{"parts": hazard_parts, "mat": "hazard_yellow_black"},
		{"parts": lane_parts, "mat": "hazard_trim"},
	])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_lockers() -> void:
	var locker_defs: Array[Dictionary] = [
		{"name": "Locker_1", "pos": Vector3(11.0, 0.0, 14.0), "rot_y": PI * 0.5},
		{"name": "Locker_2", "pos": Vector3(35.0, 0.0, 26.0), "rot_y": -PI * 0.5},
		{"name": "Locker_3", "pos": Vector3(13.0, 0.0, 45.0), "rot_y": -PI * 0.5},
		{"name": "Locker_4", "pos": Vector3(38.0, 0.0, 5.0), "rot_y": 0.0},
	]
	var roving: Array = _shift_layout.get("roving_lockers", []) as Array
	for ri: int in range(roving.size()):
		var rl: Dictionary = roving[ri] as Dictionary
		var rpos: Vector3 = rl["pos"] as Vector3
		locker_defs.append({
			"name": "RovingLocker_%d" % (ri + 1),
			"pos": rpos,
			"rot_y": float(rl.get("rot_y", 0.0)),
			"roving": true,
		})
		_uv_mark_positions.append(rpos)

	var body_xforms: Array[Transform3D] = []
	var body_mesh: Mesh = null
	for ldef: Dictionary in locker_defs:
		var locker: HidingLocker = HidingLocker.new()
		locker.name = str(ldef["name"])
		locker.batch_body = true
		locker.position = ldef["pos"] as Vector3
		locker.rotation = Vector3(0.0, float(ldef["rot_y"]), 0.0)
		add_child(locker)
		if bool(ldef.get("roving", false)):
			_roving_locker_nodes.append(locker)
		if body_mesh == null and locker.has_meta("locker_body_mesh"):
			body_mesh = locker.get_meta("locker_body_mesh") as Mesh
		body_xforms.append(Transform3D(Basis(Vector3.UP, float(ldef["rot_y"])), ldef["pos"] as Vector3))

	if body_mesh != null and not body_xforms.is_empty():
		var mmi_lb: MultiMeshInstance3D = _create_multimesh("MultiMesh_LockerBodies", body_mesh, body_xforms)
		mmi_lb.visibility_range_end = 36.0
		mmi_lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_crates() -> void:
	var decoy_positions: Array = _shift_layout.get("decoy_positions", []) as Array
	if decoy_positions.is_empty():
		decoy_positions = [
			Vector3(14.0, 0.35, 15.0),
			Vector3(23.2, 0.35, 21.0),
			Vector3(32.5, 0.35, 9.0),
			Vector3(19.0, 0.35, 32.5),
		]
	for i: int in range(decoy_positions.size()):
		var decoy: CargoCrate = CargoCrate.new()
		decoy.name = "DecoyCrate_%d" % (i + 1)
		decoy.crate_id = _next_crate_id
		_next_crate_id += 1
		decoy.position = decoy_positions[i] as Vector3
		add_child(decoy)


func _build_v23_mechanics() -> void:
	# All 11 task types are now spawned dynamically from _shift_layout in _build_v50_dynamic_tasks_and_breakers()
	return


func _build_v50_dynamic_tasks_and_breakers() -> void:
	var task_defs: Array = _shift_layout.get("tasks", []) as Array
	var active_beacons: int = 0
	var extra_pedestals: Array[Transform3D] = []
	var classic_pedestals: Array[Vector2] = [
		Vector2(18.0, 6.9), Vector2(28.0, 24.9), Vector2(18.0, 24.9), Vector2(28.0, 12.9),
	]

	for td_v: Variant in task_defs:
		var td: Dictionary = td_v as Dictionary
		var tid: String = str(td.get("id", ""))
		var ttype: String = str(td.get("type", ""))
		var pos: Vector3 = td.get("pos", Vector3.ZERO) as Vector3
		var ry: float = float(td.get("rot_y", 0.0))
		var lbl: String = str(td.get("label", tid.to_upper()))

		if ttype == "box" or ttype == "bio_canister":
			var on_classic: bool = false
			for cp: Vector2 in classic_pedestals:
				if cp.distance_to(Vector2(pos.x, pos.z)) < 0.35:
					on_classic = true
					break
			if not on_classic:
				extra_pedestals.append(Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.3125, pos.z)))

		var spawned: Node3D = null
		match ttype:
			"box":
				var c: CargoCrate = CargoCrate.new()
				c.name = "Crate_%s" % tid
				c.crate_id = _next_crate_id
				_next_crate_id += 1
				c.task_id = tid
				c.crate_code = str(td.get("code", lbl))
				c.stripe_material_name = str(td.get("stripe", "target_stripe_a"))
				c.position = pos
				add_child(c)
				spawned = c
			"fuse":
				var fb: FuseBox = FuseBox.new()
				fb.name = "FuseBox_%s" % tid
				fb.task_id = tid
				fb.position = pos
				fb.rotation = Vector3(0.0, ry, 0.0)
				fb.minigame_requested.connect(_on_fuse_box_requested)
				add_child(fb)
				fuse_boxes.append(fb)
				spawned = fb
			"optical_relay":
				var rel: OpticalRelay = OpticalRelay.new()
				rel.name = "OpticalRelay_%s" % tid
				rel.task_id = tid
				rel.relay_label = lbl
				rel.position = pos
				rel.rotation = Vector3(0.0, ry, 0.0)
				add_child(rel)
				spawned = rel
			"vent":
				var v: CoolingValve = CoolingValve.new()
				v.name = "CoolingValve_%s" % tid
				v.task_id = tid
				v.is_cooling_station = false
				v.position = pos
				v.rotation = Vector3(0.0, ry, 0.0)
				add_child(v)
				spawned = v
			"upload":
				var term: DataUploadTerminal = DataUploadTerminal.new()
				term.name = "UploadTerminal_%s" % tid
				term.task_id = tid
				term.terminal_label = lbl
				term.position = pos
				term.rotation = Vector3(0.0, ry, 0.0)
				term.upload_ready_requested.connect(func(id_s: String) -> void: upload_ready_requested.emit(id_s))
				add_child(term)
				spawned = term
			"gen":
				var gen: BackupGenerator = BackupGenerator.new()
				gen.name = "BackupGen_%s" % tid
				gen.task_id = tid
				gen.gen_label = lbl
				gen.position = pos
				gen.rotation = Vector3(0.0, ry, 0.0)
				add_child(gen)
				spawned = gen
			"beacon":
				var sock: BeaconSocket = BeaconSocket.new()
				sock.name = "BeaconSocket_%s" % tid
				sock.task_id = tid
				sock.socket_label = lbl
				sock.position = pos
				sock.rotation = Vector3(0.0, ry, 0.0)
				sock.wire_cut_requested.connect(func(sk: BeaconSocket, pl: Node, ser: String) -> void: beacon_wire_cut_requested.emit(sk, pl, ser))
				add_child(sock)
				spawned = sock
				active_beacons += 1
			"clamp":
				var clmp: CryoPipeClamp = CryoPipeClamp.new()
				clmp.name = "CryoClamp_%s" % tid
				clmp.task_id = tid
				clmp.clamp_label = lbl
				clmp.position = pos
				clmp.rotation = Vector3(0.0, ry, 0.0)
				clmp.clamp_warning_changed.connect(func(act: bool) -> void: clamp_warning_changed.emit(act))
				add_child(clmp)
				spawned = clmp
			"signal_tap":
				var st: SignalTap = SignalTap.new()
				st.name = "SignalTap_%s" % tid
				st.task_id = tid
				st.tap_label = lbl
				st.position = pos
				st.rotation = Vector3(0.0, ry, 0.0)
				st.signal_spike_changed.connect(func(act: bool) -> void: signal_spike_changed.emit(act))
				add_child(st)
				spawned = st
			"mag_safe":
				var ms: MagLockSafe = MagLockSafe.new()
				ms.name = "MagSafe_%s" % tid
				ms.task_id = tid
				ms.required_card_id = tid
				ms.safe_label = lbl
				ms.position = pos
				ms.rotation = Vector3(0.0, ry, 0.0)
				add_child(ms)
				spawned = ms
			"bio_canister":
				var bc: BioContainmentCanister = BioContainmentCanister.new()
				bc.name = "BioCanister_%s" % tid
				bc.task_id = tid
				bc.canister_label = lbl
				bc.position = Vector3(pos.x, 0.625, pos.z)
				add_child(bc)
				spawned = bc
			"black_box":
				var bb: BlackBoxWipe = BlackBoxWipe.new()
				bb.name = "BlackBox_%s" % tid
				bb.task_id = tid
				bb.box_label = lbl
				bb.position = pos
				bb.rotation = Vector3(0.0, ry, 0.0)
				bb.black_box_ready_requested.connect(func(id_s: String) -> void: black_box_ready_requested.emit(id_s))
				add_child(bb)
				spawned = bb
		if spawned != null:
			spawned.set_meta("task_id", tid)
			_dynamic_task_nodes.append(spawned)

	# Spawn paired keycards in different sectors + UV chalk crosses
	var keycards: Array = _shift_layout.get("keycards", []) as Array
	for kc_v: Variant in keycards:
		var kc: Dictionary = kc_v as Dictionary
		var kpos: Vector3 = kc["pos"] as Vector3
		var k_on_classic: bool = false
		for cp: Vector2 in classic_pedestals:
			if cp.distance_to(Vector2(kpos.x, kpos.z)) < 0.35:
				k_on_classic = true
				break
		if not k_on_classic:
			extra_pedestals.append(Transform3D(Basis.IDENTITY, Vector3(kpos.x, 0.3125, kpos.z)))
		var kcp: KeycardPickup = KeycardPickup.new()
		kcp.name = "Keycard_%s" % str(kc["card_id"])
		kcp.card_id = str(kc["card_id"])
		kcp.sector_hint = str(kc.get("sector", ""))
		kcp.position = Vector3(kpos.x, 0.625, kpos.z)
		add_child(kcp)
		_dynamic_task_nodes.append(kcp)
		_uv_mark_positions.append(kpos)

	if not extra_pedestals.is_empty():
		var ped_box: BoxMesh = BoxMesh.new()
		ped_box.size = Vector3(0.95, 0.625, 0.90)
		ped_box.material = ProceduralMaterials.get_material("rack_upright_steel")
		var mmi_ped: MultiMeshInstance3D = _create_multimesh("MultiMesh_TaskPedestals", ped_box, extra_pedestals)
		mmi_ped.visibility_range_end = 36.0
		mmi_ped.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for pi: int in range(extra_pedestals.size()):
			_add_collider_only(self, "TaskPedestalCol_%d" % pi, extra_pedestals[pi].origin, Vector3(0.95, 0.625, 0.90), 1)

	# 3 permanent reusable CryoAirVentValve cooling stations (NOT quests!)
	var cryo_defs: Array = _shift_layout.get("cryo_stations", []) as Array
	for ci: int in range(cryo_defs.size()):
		var cd: Dictionary = cryo_defs[ci] as Dictionary
		var cs: CoolingValve = CoolingValve.new()
		cs.name = "CryoStation_%d" % (ci + 1)
		cs.task_id = ""
		cs.is_cooling_station = true
		cs.position = cd.get("pos", Vector3(13.8, 1.25, 2.2)) as Vector3
		cs.rotation = Vector3(0.0, float(cd.get("rot_y", PI * 0.5)), 0.0)
		add_child(cs)

	var scattered_b: Array = _shift_layout.get("scattered_beacons", []) as Array
	if not scattered_b.is_empty():
		for bi: int in range(scattered_b.size()):
			var sb_d: Dictionary = scattered_b[bi] as Dictionary
			var bpos: Vector3 = sb_d["pos"] as Vector3
			var mod: BeaconModule = BeaconModule.new()
			mod.name = "BeaconModule_%d" % (bi + 1)
			mod.beacon_label = str(sb_d.get("label", "BCN-%d" % (bi + 1)))
			mod.beacon_series = str(sb_d.get("series", "ALPHA"))
			mod.position = bpos
			add_child(mod)
	elif active_beacons > 0:
		var fallback_pts: Array[Vector3] = [Vector3(18.0, 0.85, 12.9), Vector3(28.0, 0.85, 18.9), Vector3(29.0, 0.85, 36.2)]
		var ser_pool: Array[String] = ["ALPHA", "BETA", "GAMMA", "DELTA"]
		for bi: int in range(active_beacons):
			var mod: BeaconModule = BeaconModule.new()
			mod.name = "BeaconModule_%d" % (bi + 1)
			mod.beacon_label = "BCN-%d" % (bi + 1)
			mod.beacon_series = ser_pool[bi % ser_pool.size()]
			mod.position = fallback_pts[bi % fallback_pts.size()]
			add_child(mod)

	# 6 LocalLightBreakers with 1 shared MultiMeshInstance3D (0 extra MIs!)
	var breaker_defs: Array = _shift_layout.get("light_breakers", []) as Array
	var br_xforms: Array[Transform3D] = []
	_light_breakers.clear()
	for i: int in range(breaker_defs.size()):
		var bd: Dictionary = breaker_defs[i] as Dictionary
		var bpos: Vector3 = bd["pos"] as Vector3
		var bry: float = float(bd.get("rot_y", 0.0))
		var lb: LocalLightBreaker = LocalLightBreaker.new()
		lb.name = "LightBreaker_%d" % (i + 1)
		lb.breaker_id = str(bd.get("id", "lb_%d" % (i + 1)))
		lb.sector_id = str(bd.get("sector", ""))
		lb.use_batched_visual = true
		lb.batched_index = i
		lb.position = bpos
		lb.rotation = Vector3(0.0, bry, 0.0)
		lb.breaker_toggled.connect(_on_light_breaker_toggled)
		add_child(lb)
		_light_breakers.append(lb)
		br_xforms.append(Transform3D(Basis(Vector3.UP, bry), bpos))

	if not br_xforms.is_empty():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = MeshFactory.get_light_breaker_mesh()
		mm.instance_count = br_xforms.size()
		for bi: int in range(br_xforms.size()):
			mm.set_instance_transform(bi, br_xforms[bi])
			mm.set_instance_color(bi, Color.WHITE)
		_breaker_mmi = MultiMeshInstance3D.new()
		_breaker_mmi.name = "MultiMesh_LightBreakers"
		_breaker_mmi.multimesh = mm
		_breaker_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_breaker_mmi.visibility_range_end = 36.0
		add_child(_breaker_mmi)


func _on_light_breaker_toggled(_breaker_id: String, active_darkness: bool, batched_index: int) -> void:
	if _breaker_mmi != null and _breaker_mmi.multimesh != null and batched_index >= 0 and batched_index < _breaker_mmi.multimesh.instance_count:
		_breaker_mmi.multimesh.set_instance_color(batched_index, Color(0.55, 0.55, 0.65) if active_darkness else Color.WHITE)


func _validate_dynamic_navmesh_reachability() -> void:
	if get_world_3d() == null or not get_world_3d().navigation_map.is_valid():
		return
	var nav_map: RID = get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return
	for node: Node3D in _dynamic_task_nodes:
		if not is_instance_valid(node):
			continue
		var closest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, Vector3(node.global_position.x, 0.0, node.global_position.z))
		var dist_xz: float = Vector2(closest.x - node.global_position.x, closest.z - node.global_position.z).length()
		if dist_xz > 1.8:
			node.global_position = Vector3(closest.x, node.global_position.y, closest.z)


func _push_dynamic_uv_marks() -> void:
	if _uv_mark_positions.is_empty() or get_tree() == null:
		return
	for uvn: Node in get_tree().get_nodes_in_group("uv_reveal"):
		if uvn.has_method("add_dynamic_uv_marks"):
			uvn.call("add_dynamic_uv_marks", _uv_mark_positions)


func _build_floor_hazards() -> void:
	# 1. Noisy floor hazards (0 S01-02, 2 S03-04, 4 S05-06, 6 S07-08, 8 S09-10+)
	var s: int = GameManager.shift_level
	var hazard_count: int = 0
	if GameManager.has_mutator("mut_glass_floor") or s >= 9:
		hazard_count = 8
	elif s >= 7:
		hazard_count = 6
	elif s >= 5:
		hazard_count = 4
	elif s >= 3:
		hazard_count = 2
	var hazard_pts: Array = _shift_layout.get("hazard_positions", []) as Array
	if hazard_pts.is_empty():
		hazard_pts = [
			Vector2(14.5, 9.0), Vector2(23.25, 8.5), Vector2(32.5, 13.5), Vector2(14.5, 22.5),
			Vector2(23.25, 25.5), Vector2(32.5, 23.0), Vector2(20.0, 38.0), Vector2(38.0, 35.5),
		]
	if hazard_count > 0:
		var hxforms: Array[Transform3D] = []
		for i: int in range(mini(hazard_count, hazard_pts.size())):
			var hp: Vector2 = hazard_pts[i] as Vector2
			var hz: NoisyFloorHazard = NoisyFloorHazard.new()
			hz.name = "FloorHazard_%d" % (i + 1)
			hz.position = Vector3(hp.x, 0.0, hp.y)
			add_child(hz)
			hxforms.append(Transform3D(Basis(Vector3.UP, float(i) * 1.1), Vector3(hp.x, 0.0, hp.y)))
		var mmi_hz: MultiMeshInstance3D = _create_multimesh("MultiMesh_FloorHazards", MeshFactory.get_floor_hazard_debris_mesh(), hxforms)
		mmi_hz.visibility_range_end = 34.0
		mmi_hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_v25_systems() -> void:
	_build_floor_hazards()

	# 2. FireShutter doors (STRICTLY OUTSIDE nav_region so NavMesh stays intact!)
	var fs_w: FireShutter = FireShutter.new()
	fs_w.name = "FireShutter_West"
	fs_w.position = Vector3(12.5, 0.0, 28.0)
	fs_w.door_width = 4.2
	fs_w.button_north_pos = Vector3(-2.0, 1.3, -1.2)
	fs_w.button_south_pos = Vector3(-2.0, 1.3, 1.2)
	add_child(fs_w)

	var fs_e: FireShutter = FireShutter.new()
	fs_e.name = "FireShutter_East"
	fs_e.position = Vector3(34.0, 0.0, 33.0)
	fs_e.door_width = 4.8
	fs_e.button_north_pos = Vector3(-2.2, 1.3, -1.2)
	fs_e.button_south_pos = Vector3(-2.2, 1.3, 1.2)
	add_child(fs_e)

	# 3. SecurityConsole (2D 5-FPS CCTV radar + 3-sector intercom)
	var console: SecurityConsole = SecurityConsole.new()
	console.name = "SecurityConsole"
	console.position = Vector3(7.9, 1.0, 2.15)
	console.console_requested.connect(func(c: SecurityConsole) -> void: security_console_requested.emit(c))
	add_child(console)

	# 4. VectraGearTerminal in SECURITY POST
	var gear: VectraGearTerminal = VectraGearTerminal.new()
	gear.name = "VectraGearTerminal"
	gear.position = Vector3(0.45, 1.35, 5.0)
	gear.terminal_requested.connect(func() -> void: vectra_terminal_requested.emit())
	add_child(gear)


func _build_security_shutter() -> void:
	security_shutter = AnimatableBody3D.new()
	security_shutter.name = "SecurityShutter"
	security_shutter.position = Vector3(10.0, 0.0, 8.1)
	security_shutter.collision_layer = 1
	security_shutter.collision_mask = 0
	security_shutter.sync_to_physics = true

	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(0.18, 2.8, 2.2)
	col.shape = sh
	col.position = Vector3(0.0, 1.4, 0.0)
	security_shutter.add_child(col)

	var rib_parts: Array[Dictionary] = []
	for i: int in range(6):
		rib_parts.append({"pos": Vector3(0.0, 0.55 + float(i) * 0.36, 0.0), "size": Vector3(0.18, 0.06, 2.16)})
	var shutter_mi: MeshInstance3D = MeshInstance3D.new()
	shutter_mi.mesh = MeshFactory.build_multi_surface_mesh([
		{"parts": [{"pos": Vector3(0.0, 1.4, 0.0), "size": Vector3(0.14, 2.8, 2.2)}], "mat": "corrugated_metal"},
		{"parts": rib_parts, "mat": "dark_steel_trim"},
		{"parts": [{"pos": Vector3(0.0, 0.22, 0.0), "size": Vector3(0.19, 0.24, 2.18)}], "mat": "hazard_yellow_black"},
	])
	security_shutter.add_child(shutter_mi)

	var lbl: Label3D = Label3D.new()
	lbl.text = "LOCKDOWN"
	lbl.font_size = 56
	lbl.pixel_size = 0.0055
	lbl.position = Vector3(-0.12, 1.62, 0.0)
	lbl.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	lbl.modulate = Color("#d99b26")
	lbl.outline_modulate = Color(0.05, 0.05, 0.06)
	lbl.outline_size = 8
	security_shutter.add_child(lbl)

	add_child(security_shutter)


func open_security_shutter() -> void:
	if security_shutter == null or _shutter_open:
		return
	_shutter_open = true
	AudioManager.play_sfx_3d("shutter_open", Vector3(10.0, 1.5, 8.1), 24.0, 1.0, 1.0)
	if _shutter_tween != null and _shutter_tween.is_valid():
		_shutter_tween.kill()
	_shutter_tween = create_tween()
	_shutter_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_shutter_tween.tween_property(security_shutter, "position:y", 2.85, 0.85)


func _build_zone_labels() -> void:
	_add_label("SECURITY POST", Vector3(10.22, 3.6, 8.1), Vector3(0.0, 90.0, 0.0), Color("#e6c07b"))
	_add_label("AISLE 00", Vector3(23.25, 4.8, 3.0), Vector3(0.0, 0.0, 0.0), Color("#d99b26"), 92)
	_add_label("SECTOR A", Vector3(18.0, 4.9, 3.0), Vector3(0.0, 0.0, 0.0), Color("#e0b000"))
	_add_label("SECTOR B", Vector3(28.0, 4.9, 3.0), Vector3(0.0, 0.0, 0.0), Color("#00a8d6"))
	_add_label("PACKING BAY", Vector3(36.2, 4.2, 12.0), Vector3(0.0, -90.0, 0.0), Color("#b8c8d8"))
	_add_label("BREAKER ROOM", Vector3(9.5, 3.6, 33.75), Vector3(0.0, 180.0, 0.0), Color("#d93226"))
	_add_label("COLD STORAGE", Vector3(32.0, 4.6, 34.0), Vector3(0.0, 180.0, 0.0), Color("#5896d6"))


func _build_ceiling_structure() -> void:
	# Detailed steel ceiling trusses every 6 m
	var beam_xforms: Array[Transform3D] = []
	for bz: float in [6.0, 12.0, 18.0, 24.0, 30.0, 36.0, 42.0]:
		beam_xforms.append(Transform3D(Basis.IDENTITY, Vector3(24.0, 6.26, bz)))
	var mmi_beams: MultiMeshInstance3D = _create_multimesh("MultiMesh_CeilingBeams", MeshFactory.get_ceiling_truss_mesh(47.4), beam_xforms)
	mmi_beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Suspended cable trays at Y = 5.6 m
	var tray_xforms: Array[Transform3D] = []
	for bx: float in [11.5, 23.25, 35.0, 42.0]:
		tray_xforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, 5.6, 24.0)))
	var mmi_trays: MultiMeshInstance3D = _create_multimesh("MultiMesh_CeilingTrays", MeshFactory.get_cable_tray_mesh(46.8), tray_xforms)
	mmi_trays.visibility_range_end = 36.0
	mmi_trays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rail_mesh: BoxMesh = BoxMesh.new()
	rail_mesh.size = Vector3(0.05, 0.10, 36.0)
	rail_mesh.material = ProceduralMaterials.get_material("dark_steel_trim")
	var rail_xforms: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(23.01, 6.06, 20.0)),
		Transform3D(Basis.IDENTITY, Vector3(23.49, 6.06, 20.0)),
	]
	var mmi_rails: MultiMeshInstance3D = _create_multimesh("MultiMesh_AisleRails", rail_mesh, rail_xforms)
	mmi_rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_lore_terminals() -> void:
	var body_xforms: Array[Transform3D] = []
	var stand_xforms: Array[Transform3D] = []
	var led_xforms: Array[Transform3D] = []
	var led_colors: Array[Color] = []
	var led_mm_ref: Array = [null]

	var body_mesh: ArrayMesh = MeshFactory.merge_box_primitives_to_mesh([
		{"pos": Vector3(0.0, 0.03, 0.0), "size": Vector3(0.38, 0.05, 0.28)},
		{"pos": Vector3(0.0, 0.07, -0.02), "size": Vector3(0.30, 0.03, 0.20), "rot_deg": Vector3(-22.0, 0.0, 0.0)},
	], ProceduralMaterials.get_material("dark_steel_trim"))
	var stand_mesh: ArrayMesh = MeshFactory.merge_box_primitives_to_mesh([
		{"pos": Vector3(0.0, -0.46, 0.0), "size": Vector3(0.08, 0.92, 0.08)},
		{"pos": Vector3(0.0, -0.90, 0.0), "size": Vector3(0.28, 0.04, 0.24)},
	], ProceduralMaterials.get_material("dark_steel_trim"))
	var led_mesh: BoxMesh = BoxMesh.new()
	led_mesh.size = Vector3(0.24, 0.015, 0.14)
	var led_mat: StandardMaterial3D = StandardMaterial3D.new()
	led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led_mat.vertex_color_use_as_albedo = true
	led_mesh.material = led_mat
	var led_local: Transform3D = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-22.0), 0.0, 0.0)), Vector3(0.0, 0.088, -0.016))

	var idx: int = 0
	for entry: Dictionary in LoreDatabase.get_all_entries():
		var unlock_s: int = int(entry.get("unlock_shift", 1))
		if GameManager.shift_level < unlock_s and GameManager.max_unlocked_shift < unlock_s:
			continue
		var pos: Vector3 = entry["pos"] as Vector3
		var ry: float = float(entry.get("rot_y", 0.0))
		var base_xf: Transform3D = Transform3D(Basis(Vector3.UP, ry), pos)
		var term: LoreTerminal = LoreTerminal.new()
		term.name = "LoreTerminal_%s" % str(entry["id"])
		term.log_id = str(entry["id"])
		term.needs_stand = bool(entry.get("needs_stand", false))
		term.use_batched_visual = true
		term.batched_index = idx
		term.position = pos
		term.rotation = Vector3(0.0, ry, 0.0)
		term.lore_requested.connect(func(lid: String) -> void: lore_terminal_requested.emit(lid))
		term.led_state_changed.connect(func(bi: int, col_flag: bool) -> void:
			var mm_ref: MultiMesh = led_mm_ref[0] as MultiMesh
			if mm_ref != null and bi >= 0 and bi < mm_ref.instance_count:
				mm_ref.set_instance_color(bi, Color("#26e06a") if col_flag else Color("#ffba44"))
		)
		add_child(term)
		body_xforms.append(base_xf)
		if term.needs_stand:
			stand_xforms.append(base_xf)
		led_xforms.append(base_xf * led_local)
		led_colors.append(Color("#26e06a") if GameManager.is_lore_collected(term.log_id) else Color("#ffba44"))
		idx += 1

	if not body_xforms.is_empty():
		var mmi_lb: MultiMeshInstance3D = _create_multimesh("MultiMesh_LoreBodies", body_mesh, body_xforms)
		mmi_lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_lb.visibility_range_end = 36.0
	if not stand_xforms.is_empty():
		var mmi_ls: MultiMeshInstance3D = _create_multimesh("MultiMesh_LoreStands", stand_mesh, stand_xforms)
		mmi_ls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_ls.visibility_range_end = 36.0
	if not led_xforms.is_empty():
		var lmm: MultiMesh = MultiMesh.new()
		lmm.transform_format = MultiMesh.TRANSFORM_3D
		lmm.use_colors = true
		lmm.mesh = led_mesh
		lmm.instance_count = led_xforms.size()
		for i: int in range(led_xforms.size()):
			lmm.set_instance_transform(i, led_xforms[i])
			lmm.set_instance_color(i, led_colors[i])
		led_mm_ref[0] = lmm
		var mmi_led: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_led.name = "MultiMesh_LoreScreens"
		mmi_led.multimesh = lmm
		mmi_led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_led.visibility_range_end = 36.0
		add_child(mmi_led)


func _add_box_occluder(node_name: String, pos: Vector3, size: Vector3) -> OccluderInstance3D:
	var occ: OccluderInstance3D = OccluderInstance3D.new()
	occ.name = node_name
	occ.position = pos
	var box_occ: BoxOccluder3D = BoxOccluder3D.new()
	box_occ.size = size
	occ.occluder = box_occ
	add_child(occ)
	return occ


func _build_sentinel_drones() -> void:
	var drones_root: Node3D = Node3D.new()
	drones_root.name = "SentinelDrones"
	add_child(drones_root)

	var double_mut: bool = GameManager.has_method("has_mutator") and bool(GameManager.call("has_mutator", "mut_double_drones"))
	var count: int = 0
	if double_mut or GameManager.shift_level >= 8:
		count = 2
	elif GameManager.shift_level >= 4:
		count = 1
	if count <= 0:
		return

	var route_a: Array[Vector3] = [
		Vector3(23.25, SentinelDrone.PATROL_HEIGHT, 6.0),
		Vector3(23.25, SentinelDrone.PATROL_HEIGHT, 31.0),
		Vector3(34.5, SentinelDrone.PATROL_HEIGHT, 31.0),
		Vector3(34.5, SentinelDrone.PATROL_HEIGHT, 6.0),
	]
	var da: SentinelDrone = SentinelDrone.new()
	da.name = "SentinelDrone_A"
	da.drone_id = "sentinel_a"
	da.route_waypoints = route_a
	drones_root.add_child(da)

	if count >= 2:
		var route_b: Array[Vector3] = [
			Vector3(16.5, SentinelDrone.PATROL_HEIGHT, 37.5),
			Vector3(41.5, SentinelDrone.PATROL_HEIGHT, 37.5),
			Vector3(41.5, SentinelDrone.PATROL_HEIGHT, 44.0),
			Vector3(16.5, SentinelDrone.PATROL_HEIGHT, 44.0),
		]
		var db: SentinelDrone = SentinelDrone.new()
		db.name = "SentinelDrone_B"
		db.drone_id = "sentinel_b"
		db.route_waypoints = route_b
		drones_root.add_child(db)


func _build_crawlways() -> void:
	var cw_defs: Array[Dictionary] = [
		{"id": "cw_sec_west", "pos": Vector3(3.70, 0.0, 10.0), "rot_y": 0.0},
		{"id": "cw_west_breaker", "pos": Vector3(3.70, 0.0, 34.0), "rot_y": 0.0},
		{"id": "cw_breaker_cold", "pos": Vector3(14.0, 0.0, 35.5), "rot_y": PI * 0.5},
	]
	var xforms: Array[Transform3D] = []
	for cd: Dictionary in cw_defs:
		var pos: Vector3 = cd["pos"] as Vector3
		var ry: float = float(cd["rot_y"])
		xforms.append(Transform3D(Basis(Vector3.UP, ry), pos))

		var grate: CrawlwayGrate = CrawlwayGrate.new()
		grate.name = "CrawlwayGrate_%s" % str(cd["id"])
		grate.crawlway_id = str(cd["id"])
		grate.position = pos
		grate.rotation = Vector3(0.0, ry, 0.0)
		add_child(grate)

		var nrm: Vector3 = Basis(Vector3.UP, ry) * Vector3(0.0, 0.0, 0.26)
		_add_label("SERVICE DUCT", pos + Vector3(0.0, 1.56, 0.0) + nrm, Vector3(0.0, rad_to_deg(ry), 0.0), Color("#e6b83a"), 26)
		_add_label("SERVICE DUCT", pos + Vector3(0.0, 1.56, 0.0) - nrm, Vector3(0.0, rad_to_deg(ry) + 180.0, 0.0), Color("#e6b83a"), 26)

	var mmi_cw: MultiMeshInstance3D = _create_multimesh("MultiMesh_CrawlwayFrames", MeshFactory.get_crawlway_frame_mesh(), xforms)
	mmi_cw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi_cw.visibility_range_end = 36.0


func apply_lod_distances(low_mode: bool) -> void:
	var decor_end: float = 14.0 if low_mode else 24.0
	for ch: Node in get_children():
		if ch is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
			var n: String = str(mmi.name)
			if n == "MultiMesh_RackMetal" or n == "MultiMesh_RackTrim" or n == "MultiMesh_CeilingBeams":
				continue
			mmi.visibility_range_end = decor_end
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_occluders() -> void:
	# 8 solid wall segment occluders (bottom raised above Y = 1.35 on crawlway walls)
	_add_box_occluder("Occ_SecWall_South", Vector3(5.0, 3.90, 10.0), Vector3(10.0, 5.10, 0.24))
	_add_box_occluder("Occ_SecWall_N", Vector3(10.0, 3.25, 1.0), Vector3(0.24, 6.4, 1.9))
	_add_box_occluder("Occ_BreakerWallN_W", Vector3(4.0, 3.90, 34.0), Vector3(7.8, 5.10, 0.24))
	_add_box_occluder("Occ_BreakerWallN_E", Vector3(12.5, 3.25, 34.0), Vector3(2.8, 6.4, 0.24))
	_add_box_occluder("Occ_BreakerWallE_S", Vector3(14.0, 3.25, 44.0), Vector3(0.24, 6.4, 7.8))
	_add_box_occluder("Occ_ColdDivider_W", Vector3(21.0, 3.25, 34.0), Vector3(8.0, 6.4, 0.24))
	_add_box_occluder("Occ_ColdDivider_E", Vector3(41.0, 3.25, 34.0), Vector3(10.0, 6.4, 0.24))
	_add_box_occluder("Occ_PackingWall_W", Vector3(36.0, 3.25, 16.0), Vector3(0.24, 6.4, 12.0))

	# 4 additional interior solid occluders (total = 22 >= 20)
	_add_box_occluder("Occ_ColdPillar_1", Vector3(24.0, 3.25, 39.0), Vector3(1.4, 6.4, 1.4))
	_add_box_occluder("Occ_ColdPillar_2", Vector3(36.0, 3.25, 40.0), Vector3(1.4, 6.4, 1.4))
	_add_box_occluder("Occ_SecWall_Mid", Vector3(10.0, 3.25, 6.5), Vector3(0.24, 6.4, 0.95))
	_add_box_occluder("Occ_Conveyor", Vector3(46.5, 0.45, 12.0), Vector3(1.0, 0.85, 15.8))

	# 10 rack core occluders (bottom at Y = 1.35 so low shelf sightlines stay clean)
	var row_zs: Array[float] = [6.0, 12.0, 18.0, 24.0, 30.0]
	for rz_idx: int in range(row_zs.size()):
		var rz: float = row_zs[rz_idx]
		_add_box_occluder("Occ_Rack_A_%d" % rz_idx, Vector3(18.0, 2.8, rz), Vector3(6.6, 2.9, 1.1))
		_add_box_occluder("Occ_Rack_B_%d" % rz_idx, Vector3(28.0, 2.8, rz), Vector3(6.6, 2.9, 1.1))


static func _make_showcase_mmi(parent: Node3D, node_name: String, mesh: Mesh, transforms: Array[Transform3D], is_mobile: bool) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if is_mobile:
		mmi.visibility_range_end = 26.0
	parent.add_child(mmi)
	return mmi


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch: Node in node.get_children():
		_disable_shadows_recursive(ch)


static func build_aisle_00_showcase(parent: Node3D, is_mobile: bool) -> Dictionary:
	ORMTextureBaker.warm_up()
	ProceduralMaterials.apply_shift_decay(0.0, 0.0)

	# Concrete floor, ceiling & enclosing corridor walls (4 MI total, zero NavMesh bake)
	var shell_specs: Array[Array] = [
		["ShowcaseFloor", Vector3(0.0, -0.15, -14.5), Vector3(14.0, 0.30, 28.0), "concrete_floor"],
		["ShowcaseCeiling", Vector3(0.0, 6.65, -14.5), Vector3(14.0, 0.30, 28.0), "ceiling_dark"],
		["ShowcaseWallL", Vector3(-6.4, 3.25, -14.5), Vector3(0.40, 6.60, 28.0), "concrete_wall"],
		["ShowcaseWallR", Vector3(6.4, 3.25, -14.5), Vector3(0.40, 6.60, 28.0), "concrete_wall"],
		["ShowcaseBackWall", Vector3(0.0, 3.25, -27.2), Vector3(13.2, 6.60, 0.40), "concrete_wall"],
	]
	for sp: Array in shell_specs:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = str(sp[0])
		var bm: BoxMesh = BoxMesh.new()
		bm.size = sp[2] as Vector3
		mi.mesh = bm
		mi.position = sp[1] as Vector3
		mi.material_override = ProceduralMaterials.get_material(str(sp[3]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

	# 8 real industrial racks (4 left X=-4.6, 4 right X=+4.6) batched into 2 MultiMeshInstance3D
	var rack_xforms: Array[Transform3D] = []
	var pallet_xforms: Array[Transform3D] = []
	var crate_xforms: Array[Transform3D] = []
	var plastic_xforms: Array[Transform3D] = []
	var bollard_xforms: Array[Transform3D] = []
	var rot_90: Basis = Basis(Vector3.UP, PI * 0.5)
	for rz: float in [-5.0, -11.2, -17.4, -23.6]:
		for side: float in [-1.0, 1.0]:
			var rx: float = side * 4.6
			rack_xforms.append(Transform3D(rot_90, Vector3(rx, 0.0, rz)))
			pallet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, 0.08, rz - 1.2)))
			pallet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, 1.72, rz + 1.2)))
			crate_xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, 0.42, rz - 1.2)))
			plastic_xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, 2.04, rz + 1.2)))
			bollard_xforms.append(Transform3D(Basis.IDENTITY, Vector3(side * 3.35, 0.0, rz - 2.6)))

	_make_showcase_mmi(parent, "Showcase_RackMetal", MeshFactory.get_rack_metal_mesh(5.8), rack_xforms, false)
	_make_showcase_mmi(parent, "Showcase_RackTrim", MeshFactory.get_rack_trim_mesh(5.8), rack_xforms, false)
	_make_showcase_mmi(parent, "Showcase_Pallets", MeshFactory.get_pallet_mesh(), pallet_xforms, is_mobile)
	_make_showcase_mmi(parent, "Showcase_DecorCrates", MeshFactory.get_decor_crate_mesh(), crate_xforms, is_mobile)
	_make_showcase_mmi(parent, "Showcase_PlasticCrates", MeshFactory.get_plastic_crate_mesh(), plastic_xforms, is_mobile)
	_make_showcase_mmi(parent, "Showcase_Bollards", MeshFactory.get_bollard_mesh(), bollard_xforms, is_mobile)

	# Overhead ceiling trusses, pipes & cable trays batched in MultiMesh
	var truss_xforms: Array[Transform3D] = []
	for tz: float in [-4.5, -10.5, -16.5, -22.5]:
		truss_xforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.95, tz)))
	_make_showcase_mmi(parent, "Showcase_Trusses", MeshFactory.get_ceiling_truss_mesh(12.8), truss_xforms, false)

	var pipe_xforms: Array[Transform3D] = [
		Transform3D(rot_90, Vector3(-5.95, 4.75, -14.2)),
		Transform3D(rot_90, Vector3(5.95, 4.75, -14.2)),
	]
	_make_showcase_mmi(parent, "Showcase_Pipes", MeshFactory.get_flanged_pipe_mesh(25.0), pipe_xforms, is_mobile)
	var tray_xforms: Array[Transform3D] = [
		Transform3D(rot_90, Vector3(-2.6, 5.52, -14.2)),
		Transform3D(rot_90, Vector3(2.6, 5.52, -14.2)),
	]
	_make_showcase_mmi(parent, "Showcase_CableTrays", MeshFactory.get_cable_tray_mesh(25.0), tray_xforms, is_mobile)

	# Floor safety markings merged into 1 MI
	var stripe_parts: Array[Dictionary] = [
		{"pos": Vector3(-3.05, 0.006, -14.0), "size": Vector3(0.11, 0.012, 24.0)},
		{"pos": Vector3(3.05, 0.006, -14.0), "size": Vector3(0.11, 0.012, 24.0)},
		{"pos": Vector3(0.0, 0.006, -3.2), "size": Vector3(6.2, 0.012, 0.14)},
	]
	var stripe_mi: MeshInstance3D = MeshInstance3D.new()
	stripe_mi.name = "ShowcaseSafetyMarkings"
	stripe_mi.mesh = MeshFactory.merge_box_primitives_to_mesh(stripe_parts, ProceduralMaterials.get_material("safety_yellow"))
	stripe_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(stripe_mi)

	# Iconic target cargo crates [A-14] and [B-07] + 2 HidingLockers (all cast_shadow=OFF)
	var crate_a: Node3D = MeshFactory.create_cargo_crate("target_a")
	crate_a.position = Vector3(-3.2, 0.0, -5.2)
	_disable_shadows_recursive(crate_a)
	parent.add_child(crate_a)

	var crate_b: Node3D = MeshFactory.create_cargo_crate("target_b")
	crate_b.position = Vector3(3.2, 0.0, -8.8)
	_disable_shadows_recursive(crate_b)
	parent.add_child(crate_b)

	var locker_l: Node3D = MeshFactory.create_hiding_locker()
	locker_l.position = Vector3(-3.55, 0.0, -3.2)
	locker_l.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_disable_shadows_recursive(locker_l)
	parent.add_child(locker_l)

	var locker_r: Node3D = MeshFactory.create_hiding_locker()
	locker_r.position = Vector3(3.55, 0.0, -10.8)
	locker_r.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	_disable_shadows_recursive(locker_r)
	parent.add_child(locker_r)

	# 2 real overhead fluorescent fixtures with gobo projection & soft volumetric shafts (0 shadows!)
	var lamp_zs: Array[float] = [-6.4, -15.0]
	var spots: Array[SpotLight3D] = []
	var bounces: Array[OmniLight3D] = []
	var tubes: Array[MeshInstance3D] = []
	var cone_mats: Array[ShaderMaterial] = []
	var cones: Array[MeshInstance3D] = []
	var gobo: Texture2D = LightProjectors.get_fluorescent_tube_gobo()
	for i: int in range(lamp_zs.size()):
		var lz: float = lamp_zs[i]
		var hood: MeshInstance3D = MeshInstance3D.new()
		hood.name = "ShowcaseLampHood_%d" % i
		hood.mesh = MeshFactory.get_lamp_fixture_mesh()
		hood.position = Vector3(0.0, 6.18, lz)
		hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(hood)

		var tube: MeshInstance3D = MeshInstance3D.new()
		tube.name = "ShowcaseLampTube_%d" % i
		var tbox: BoxMesh = BoxMesh.new()
		tbox.size = Vector3(1.74, 0.048, 0.14)
		tube.mesh = tbox
		tube.position = Vector3(0.0, 6.10, lz)
		tube.material_override = ProceduralMaterials.get_material("emissive_fluorescent")
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(tube)
		tubes.append(tube)

		var sp: SpotLight3D = SpotLight3D.new()
		sp.name = "ShowcaseSpot_%d" % i
		sp.position = Vector3(0.0, 6.02, lz)
		sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		sp.light_color = Color(0.76, 0.87, 0.84)
		sp.light_energy = 4.6
		sp.spot_range = 16.0
		sp.spot_angle = 62.0
		sp.spot_angle_attenuation = 1.35
		sp.shadow_enabled = false
		sp.light_projector = gobo
		parent.add_child(sp)
		spots.append(sp)

		var bn: OmniLight3D = OmniLight3D.new()
		bn.name = "ShowcaseBounce_%d" % i
		bn.position = Vector3(0.0, 4.95, lz)
		bn.light_color = Color(0.70, 0.84, 0.80)
		bn.light_energy = 0.85
		bn.omni_range = 11.0
		bn.shadow_enabled = false
		parent.add_child(bn)
		bounces.append(bn)

		var c_mi: MeshInstance3D = MeshInstance3D.new()
		c_mi.name = "ShowcaseLightCone_%d" % i
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 3.0
		cyl.height = 4.6
		cyl.radial_segments = 14
		cyl.cap_top = false
		cyl.cap_bottom = false
		c_mi.mesh = cyl
		c_mi.position = Vector3(0.0, 3.72, lz)
		var cmat: ShaderMaterial = ProceduralMaterials.make_light_shaft_material(Color(0.72, 0.85, 0.81, 0.036))
		c_mi.material_override = cmat
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(c_mi)
		cones.append(c_mi)
		cone_mats.append(cmat)

	# Portal & arch stencil labels
	var portal_lbl: Label3D = Label3D.new()
	portal_lbl.name = "PortalStencil"
	portal_lbl.text = "SUB-LEVEL 09 // AISLE ZERO"
	portal_lbl.font_size = 64
	portal_lbl.pixel_size = 0.008
	portal_lbl.position = Vector3(0.0, 3.15, -1.85)
	portal_lbl.modulate = Color("#d99b26")
	portal_lbl.outline_modulate = Color(0.03, 0.04, 0.06)
	portal_lbl.outline_size = 10
	parent.add_child(portal_lbl)

	var arch_lbl: Label3D = Label3D.new()
	arch_lbl.name = "ArchStencil"
	arch_lbl.text = "AISLE 00"
	arch_lbl.font_size = 92
	arch_lbl.pixel_size = 0.011
	arch_lbl.position = Vector3(0.0, 4.60, -11.5)
	arch_lbl.modulate = Color("#d99b26")
	arch_lbl.outline_modulate = Color(0.03, 0.04, 0.06)
	arch_lbl.outline_size = 12
	parent.add_child(arch_lbl)

	return {
		"near_spot": spots[0],
		"near_bounce": bounces[0],
		"near_tube": tubes[0],
		"near_cone_mat": cone_mats[0],
		"far_spot": spots[1],
		"cones": cones,
	}
