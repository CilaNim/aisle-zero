class_name WarehouseBuilder
extends Node3D

signal fuse_box_requested(fuse_box: FuseBox)
signal lore_terminal_requested(log_id: String)
signal upload_ready_requested(task_id: String)
signal clamp_warning_changed(active: bool)
signal security_console_requested(console: SecurityConsole)
signal vectra_terminal_requested()
signal manual_book_requested()

const WORLD_SIZE: float = 48.0
const WALL_HEIGHT: float = 6.5
const OUTER_THICKNESS: float = 0.6

var nav_region: NavigationRegion3D
var security_shutter: AnimatableBody3D
var fuse_boxes: Array[FuseBox] = []
var active_obstacles: Array[Dictionary] = []
var _decay_cfg: Dictionary = {}
var _shutter_open: bool = false

var _wall_parts: Array[Dictionary] = []
var _metal_prop_parts: Array[Dictionary] = []
var _decor_crate_transforms: Array[Transform3D] = []
var _plastic_crate_transforms: Array[Transform3D] = []
var _drum_transforms: Array[Transform3D] = []


func _ready() -> void:
	_decay_cfg = ShiftDecayData.get_decay_config(GameManager.shift_level)
	ProceduralMaterials.apply_shift_decay(float(_decay_cfg.get("decay_level", 0.0)), float(_decay_cfg.get("bio_residue", 0.0)))

	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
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
	_build_layout_obstacles()
	_flush_batched_static_geometry()
	_build_decay_decor()
	_build_lockers()
	_build_crates()
	_build_v23_mechanics()
	_build_v25_systems()
	_build_crawlways()
	_build_sentinel_drones()
	_build_zone_labels()
	_build_ceiling_structure()
	_build_lore_terminals()
	_build_occluders()

	# Synchronous NavMesh bake of all Layer 1 world geometry + shift obstacles
	nav_region.bake_navigation_mesh(false)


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
	if not _wall_parts.is_empty():
		var walls_mi: MeshInstance3D = MeshInstance3D.new()
		walls_mi.name = "BatchedWalls"
		walls_mi.mesh = MeshFactory.merge_box_primitives_to_mesh(_wall_parts, ProceduralMaterials.get_material("concrete_wall"))
		add_child(walls_mi)
	if not _metal_prop_parts.is_empty():
		var metal_mi: MeshInstance3D = MeshInstance3D.new()
		metal_mi.name = "BatchedMetalProps"
		metal_mi.mesh = MeshFactory.merge_box_primitives_to_mesh(_metal_prop_parts, ProceduralMaterials.get_material("rack_upright_steel"))
		add_child(metal_mi)
	if not _decor_crate_transforms.is_empty():
		var mmi_dc: MultiMeshInstance3D = _create_multimesh("MultiMesh_DecorCrates", MeshFactory.get_decor_crate_mesh(), _decor_crate_transforms)
		mmi_dc.visibility_range_end = 36.0
		mmi_dc.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi_dc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _plastic_crate_transforms.is_empty():
		var mmi_pc: MultiMeshInstance3D = _create_multimesh("MultiMesh_PlasticCrates", MeshFactory.get_plastic_crate_mesh(), _plastic_crate_transforms)
		mmi_pc.visibility_range_end = 36.0
		mmi_pc.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi_pc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _drum_transforms.is_empty():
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
	desk.position = Vector3(42.0, 0.0, 12.0)
	desk.rotation = Vector3(0.0, -PI * 0.5, 0.0)
	add_child(desk)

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

	var fuse_defs: Array[Dictionary] = [
		{"name": "FuseBox_1", "id": "fuse_1", "pos": Vector3(0.45, 1.5, 41.0)},
		{"name": "FuseBox_2", "id": "fuse_2", "pos": Vector3(0.45, 1.5, 22.0)},
		{"name": "FuseBox_3", "id": "fuse_3", "pos": Vector3(0.45, 1.5, 14.5)},
	]
	for fd: Dictionary in fuse_defs:
		if not TaskManager.is_task_active(str(fd["id"])):
			continue
		var fb: FuseBox = FuseBox.new()
		fb.name = str(fd["name"])
		fb.task_id = str(fd["id"])
		fb.position = fd["pos"] as Vector3
		fb.minigame_requested.connect(_on_fuse_box_requested)
		add_child(fb)
		fuse_boxes.append(fb)


func _on_fuse_box_requested(fuse_box: FuseBox) -> void:
	fuse_box_requested.emit(fuse_box)


func _build_cold_storage() -> void:
	_add_batched_static_box(nav_region, "ColdPillar_1", Vector3(24.0, 3.25, 39.0), Vector3(1.5, 6.5, 1.5), "concrete_wall")
	_add_batched_static_box(nav_region, "ColdPillar_2", Vector3(36.0, 3.25, 40.0), Vector3(1.5, 6.5, 1.5), "concrete_wall")

	var vent_defs: Array[Dictionary] = [
		{"name": "CoolingValve_1", "id": "vent_1", "pos": Vector3(24.0, 1.2, 47.4), "rot_y": PI},
		{"name": "CoolingValve_2", "id": "vent_2", "pos": Vector3(47.4, 1.2, 38.0), "rot_y": -PI * 0.5},
		{"name": "CoolingValve_3", "id": "vent_3", "pos": Vector3(34.0, 1.2, 47.4), "rot_y": PI},
	]
	for vd: Dictionary in vent_defs:
		if not TaskManager.is_task_active(str(vd["id"])):
			continue
		var v: CoolingValve = CoolingValve.new()
		v.name = str(vd["name"])
		v.task_id = str(vd["id"])
		v.position = vd["pos"] as Vector3
		v.rotation = Vector3(0.0, float(vd["rot_y"]), 0.0)
		add_child(v)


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

	# Industrial cooling/ventilation pipes with ring flanges along COLD STORAGE & BREAKER ROOM walls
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

	# 1 merged multi-surface ArrayMesh per unique zone furniture set
	for zname: String in ["security_post", "packing_bay", "breaker_room", "cold_storage"]:
		var zmi: MeshInstance3D = MeshInstance3D.new()
		zmi.name = "ZoneProps_" + zname
		zmi.mesh = MeshFactory.get_zone_props_mesh(zname)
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
	for ldef: Dictionary in locker_defs:
		var locker: HidingLocker = HidingLocker.new()
		locker.name = str(ldef["name"])
		locker.position = ldef["pos"] as Vector3
		locker.rotation = Vector3(0.0, float(ldef["rot_y"]), 0.0)
		add_child(locker)


func _build_crates() -> void:
	var target_defs: Array[Dictionary] = [
		{"name": "Crate_A14", "id": "box_a14", "code": "[A-14]", "stripe": "target_stripe_a", "pos": Vector3(18.0, 0.85, 6.9)},
		{"name": "Crate_B07", "id": "box_b07", "code": "[B-07]", "stripe": "target_stripe_b", "pos": Vector3(28.0, 0.85, 24.9)},
		{"name": "Crate_C03", "id": "box_c03", "code": "[C-03]", "stripe": "target_stripe_c", "pos": Vector3(18.0, 0.85, 24.9)},
		{"name": "Crate_D11", "id": "box_d11", "code": "[D-11]", "stripe": "target_stripe_d", "pos": Vector3(28.0, 0.85, 12.9)},
	]
	for td: Dictionary in target_defs:
		if not TaskManager.is_task_active(str(td["id"])):
			continue
		var c: CargoCrate = CargoCrate.new()
		c.name = str(td["name"])
		c.task_id = str(td["id"])
		c.crate_code = str(td["code"])
		c.stripe_material_name = str(td["stripe"])
		c.position = td["pos"] as Vector3
		add_child(c)

	var decoy_positions: Array[Vector3] = [
		Vector3(14.0, 0.35, 15.0),
		Vector3(23.2, 0.35, 21.0),
		Vector3(32.5, 0.35, 9.0),
		Vector3(19.0, 0.35, 32.5),
	]
	for i: int in range(decoy_positions.size()):
		var decoy: CargoCrate = CargoCrate.new()
		decoy.name = "DecoyCrate_%d" % (i + 1)
		decoy.position = decoy_positions[i]
		add_child(decoy)


func _build_v23_mechanics() -> void:
	# Data Upload Terminals
	var upload_defs: Array[Dictionary] = [
		{"name": "UploadTerminal_Sec", "id": "upload_sec", "label": "UPLINK-A", "pos": Vector3(16.5, 0.0, 2.2), "rot_y": 0.0},
		{"name": "UploadTerminal_Pack", "id": "upload_pack", "label": "UPLINK-P", "pos": Vector3(38.5, 0.0, 17.5), "rot_y": -PI * 0.5},
		{"name": "UploadTerminal_Cold", "id": "upload_cold", "label": "UPLINK-C", "pos": Vector3(30.5, 0.0, 44.5), "rot_y": PI},
	]
	for ud: Dictionary in upload_defs:
		if not TaskManager.is_task_active(str(ud["id"])):
			continue
		var term: DataUploadTerminal = DataUploadTerminal.new()
		term.name = str(ud["name"])
		term.task_id = str(ud["id"])
		term.terminal_label = str(ud["label"])
		term.position = ud["pos"] as Vector3
		term.rotation = Vector3(0.0, float(ud["rot_y"]), 0.0)
		term.upload_ready_requested.connect(func(tid: String) -> void: upload_ready_requested.emit(tid))
		add_child(term)

	# Backup Generators
	var gen_defs: Array[Dictionary] = [
		{"name": "BackupGen_Breaker", "id": "gen_breaker", "label": "GEN-BRK", "pos": Vector3(6.5, 0.0, 44.8), "rot_y": PI},
		{"name": "BackupGen_Packing", "id": "gen_packing", "label": "GEN-PCK", "pos": Vector3(43.0, 0.0, 22.0), "rot_y": -PI * 0.5},
	]
	for gd: Dictionary in gen_defs:
		if not TaskManager.is_task_active(str(gd["id"])):
			continue
		var gen: BackupGenerator = BackupGenerator.new()
		gen.name = str(gd["name"])
		gen.task_id = str(gd["id"])
		gen.gen_label = str(gd["label"])
		gen.position = gd["pos"] as Vector3
		gen.rotation = Vector3(0.0, float(gd["rot_y"]), 0.0)
		add_child(gen)

	# Beacon Sockets + matching BeaconModules on stand inside SECURITY POST
	var beacon_defs: Array[Dictionary] = [
		{"name": "BeaconSocket_A", "id": "beacon_a", "label": "BCN-A", "pos": Vector3(20.0, 1.25, 0.55), "rot_y": 0.0},
		{"name": "BeaconSocket_B", "id": "beacon_b", "label": "BCN-B", "pos": Vector3(24.0, 1.25, 38.05), "rot_y": PI},
		{"name": "BeaconSocket_C", "id": "beacon_c", "label": "BCN-C", "pos": Vector3(36.0, 1.25, 39.05), "rot_y": PI},
	]
	var active_beacons: int = 0
	for bd: Dictionary in beacon_defs:
		if not TaskManager.is_task_active(str(bd["id"])):
			continue
		var sock: BeaconSocket = BeaconSocket.new()
		sock.name = str(bd["name"])
		sock.task_id = str(bd["id"])
		sock.socket_label = str(bd["label"])
		sock.position = bd["pos"] as Vector3
		sock.rotation = Vector3(0.0, float(bd["rot_y"]), 0.0)
		add_child(sock)
		active_beacons += 1

	if active_beacons > 0:
		_add_static_box(self, "BeaconStand", Vector3(6.1, 0.25, 8.8), Vector3(2.2, 0.50, 0.72), "rack_upright_steel", 1)
		for bi: int in range(active_beacons):
			var mod: BeaconModule = BeaconModule.new()
			mod.name = "BeaconModule_%d" % (bi + 1)
			mod.beacon_label = "BCN-%d" % (bi + 1)
			mod.position = Vector3(5.4 + float(bi) * 0.7, 0.50, 8.8)
			add_child(mod)

	# Cryo Pipe Clamps
	var clamp_defs: Array[Dictionary] = [
		{"name": "CryoClamp_1", "id": "clamp_1", "label": "CLAMP-1", "pos": Vector3(20.0, 1.25, 47.25), "rot_y": PI},
		{"name": "CryoClamp_2", "id": "clamp_2", "label": "CLAMP-2", "pos": Vector3(47.25, 1.25, 32.0), "rot_y": -PI * 0.5},
	]
	for cd: Dictionary in clamp_defs:
		if not TaskManager.is_task_active(str(cd["id"])):
			continue
		var clmp: CryoPipeClamp = CryoPipeClamp.new()
		clmp.name = str(cd["name"])
		clmp.task_id = str(cd["id"])
		clmp.clamp_label = str(cd["label"])
		clmp.position = cd["pos"] as Vector3
		clmp.rotation = Vector3(0.0, float(cd["rot_y"]), 0.0)
		clmp.clamp_warning_changed.connect(func(act: bool) -> void: clamp_warning_changed.emit(act))
		add_child(clmp)


func _build_v25_systems() -> void:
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
	var hazard_pts: Array[Vector2] = [
		Vector2(14.5, 9.0), Vector2(23.25, 8.5), Vector2(32.5, 13.5), Vector2(14.5, 22.5),
		Vector2(23.25, 25.5), Vector2(32.5, 23.0), Vector2(20.0, 38.0), Vector2(38.0, 35.5),
	]
	if hazard_count > 0:
		var hxforms: Array[Transform3D] = []
		for i: int in range(mini(hazard_count, hazard_pts.size())):
			var hp: Vector2 = hazard_pts[i]
			var hz: NoisyFloorHazard = NoisyFloorHazard.new()
			hz.name = "FloorHazard_%d" % (i + 1)
			hz.position = Vector3(hp.x, 0.0, hp.y)
			add_child(hz)
			hxforms.append(Transform3D(Basis(Vector3.UP, float(i) * 1.1), Vector3(hp.x, 0.0, hp.y)))
		var mmi_hz: MultiMeshInstance3D = _create_multimesh("MultiMesh_FloorHazards", MeshFactory.get_floor_hazard_debris_mesh(), hxforms)
		mmi_hz.visibility_range_end = 34.0
		mmi_hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(security_shutter, "position:y", 2.85, 0.85)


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
	for entry: Dictionary in LoreDatabase.get_all_entries():
		var unlock_s: int = int(entry.get("unlock_shift", 1))
		if GameManager.shift_level < unlock_s and GameManager.max_unlocked_shift < unlock_s:
			continue
		var term: LoreTerminal = LoreTerminal.new()
		term.name = "LoreTerminal_%s" % str(entry["id"])
		term.log_id = str(entry["id"])
		term.needs_stand = bool(entry.get("needs_stand", false))
		term.position = entry["pos"] as Vector3
		term.rotation = Vector3(0.0, float(entry.get("rot_y", 0.0)), 0.0)
		term.lore_requested.connect(func(lid: String) -> void: lore_terminal_requested.emit(lid))
		add_child(term)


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


func _build_occluders() -> void:
	# 5 solid wall segment occluders (bottom raised above Y = 1.35 on crawlway walls)
	_add_box_occluder("Occ_SecWall_South", Vector3(5.0, 3.90, 10.0), Vector3(10.0, 5.10, 0.24))
	_add_box_occluder("Occ_SecWall_N", Vector3(10.0, 3.25, 1.0), Vector3(0.24, 6.4, 1.9))
	_add_box_occluder("Occ_BreakerWallN_W", Vector3(4.0, 3.90, 34.0), Vector3(7.8, 5.10, 0.24))
	_add_box_occluder("Occ_BreakerWallN_E", Vector3(12.5, 3.25, 34.0), Vector3(2.8, 6.4, 0.24))
	_add_box_occluder("Occ_BreakerWallE_S", Vector3(14.0, 3.25, 44.0), Vector3(0.24, 6.4, 7.8))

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
