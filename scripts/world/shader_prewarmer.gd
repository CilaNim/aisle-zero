class_name ShaderPrewarmer
extends CanvasLayer

signal prewarm_finished()

var _frames_left: int = 6
var _crt_mat: ShaderMaterial = null
var _curtain: ColorRect = null
var _status_lbl: Label = null
var _prewarm_rig: Node3D = null
var _done: bool = false
var _fading: bool = false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_curtain = ColorRect.new()
	_curtain.color = Color(0.02, 0.027, 0.039, 1.0)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

	_status_lbl = Label.new()
	_status_lbl.text = LocalizationManager.t("prewarm_label")
	_status_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 18)
	_status_lbl.add_theme_color_override("font_color", Color("#d99b26"))
	_status_lbl.position = Vector2(-240.0, -14.0)
	_status_lbl.size = Vector2(480.0, 28.0)
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_lbl)


func start_prewarm(crt_mat: ShaderMaterial) -> void:
	_crt_mat = crt_mat
	_frames_left = 6
	_done = false
	_fading = false
	visible = true
	if _crt_mat != null:
		# Pulse dread/signal branches once under black curtain so pipeline cache compiles them
		_crt_mat.set_shader_parameter("dread_aberration", 0.05)
		_crt_mat.set_shader_parameter("signal_lost_amount", 0.05)
	_mount_prewarm_rig()


func _mount_prewarm_rig() -> void:
	if _prewarm_rig != null:
		_prewarm_rig.queue_free()
		_prewarm_rig = null
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return
	_prewarm_rig = Node3D.new()
	_prewarm_rig.name = "PrewarmRig"
	var quad_mesh: BoxMesh = BoxMesh.new()
	quad_mesh.size = Vector3(0.08, 0.08, 0.08)

	# Prebake all 4 ORM+NormalMap pairs + Hero UNIT-00 PBR materials and warm all world PBR materials
	ORMTextureBaker.prebake_all()
	var mat_names: Array[String] = [
		"concrete_floor", "concrete_wall", "rack_beam_orange_rust", "wood_pallet",
	]
	for i: int in range(mat_names.size()):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad_mesh
		mi.position = Vector3(-0.48 + float(i) * 0.12, 0.0, -1.6)
		mi.material_override = ProceduralMaterials.get_material(mat_names[i])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prewarm_rig.add_child(mi)
	var hero_mats: Array[StandardMaterial3D] = MonsterTextureBaker.get_all_hero_materials()
	for hi: int in range(hero_mats.size()):
		var hmi: MeshInstance3D = MeshInstance3D.new()
		hmi.mesh = quad_mesh
		hmi.position = Vector3(-0.36 + float(hi) * 0.12, 0.14, -1.6)
		hmi.material_override = hero_mats[hi]
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prewarm_rig.add_child(hmi)

	var shaft_mi: MeshInstance3D = MeshInstance3D.new()
	shaft_mi.mesh = quad_mesh
	shaft_mi.position = Vector3(0.0, -0.14, -1.6)
	shaft_mi.material_override = ProceduralMaterials.make_light_shaft_material(Color(0.72, 0.85, 0.81, 0.032))
	shaft_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prewarm_rig.add_child(shaft_mi)

	# Warm v2.5 UV fluorescence shader and floor-hazard debris material
	var uv_mat: ShaderMaterial = ShaderMaterial.new()
	uv_mat.shader = load("res://shaders/uv_fluoresce.gdshader") as Shader
	uv_mat.set_shader_parameter("glow_color", Color(0.616, 0.302, 1.0, 0.9))
	uv_mat.set_shader_parameter("uv_active", 1.0)
	var uv_mi: MeshInstance3D = MeshInstance3D.new()
	uv_mi.mesh = quad_mesh
	uv_mi.position = Vector3(-0.16, -0.14, -1.6)
	uv_mi.material_override = uv_mat
	uv_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prewarm_rig.add_child(uv_mi)

	var debris_mi: MeshInstance3D = MeshInstance3D.new()
	debris_mi.mesh = MeshFactory.get_floor_hazard_debris_mesh()
	debris_mi.position = Vector3(0.16, -0.14, -1.6)
	debris_mi.scale = Vector3.ONE * 0.08
	debris_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prewarm_rig.add_child(debris_mi)

	# Warm v4.0 CrawlwayFrame & SentinelDrone materials/meshes
	var cw_mi: MeshInstance3D = MeshInstance3D.new()
	cw_mi.mesh = MeshFactory.get_crawlway_frame_mesh()
	cw_mi.position = Vector3(-0.32, -0.14, -1.6)
	cw_mi.scale = Vector3.ONE * 0.05
	cw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prewarm_rig.add_child(cw_mi)

	var dr_node: Node3D = MeshFactory.create_sentinel_drone()
	dr_node.position = Vector3(0.32, -0.14, -1.6)
	dr_node.scale = Vector3.ONE * 0.06
	var dr_spot: SpotLight3D = dr_node.find_child("ScannerSpot", true, false) as SpotLight3D
	if dr_spot != null:
		dr_spot.visible = false
	_prewarm_rig.add_child(dr_node)

	# Warm v5.0 horror_stage=1.0 shader branch & 6 new cached device meshes under curtain
	ProceduralMaterials.set_entity_horror_stage(1.0)
	var v5_meshes: Array[ArrayMesh] = [
		MeshFactory.get_light_breaker_mesh(),
		MeshFactory.get_signal_tap_mesh(),
		MeshFactory.get_mag_lock_safe_mesh(),
		MeshFactory.get_keycard_mesh(),
		MeshFactory.get_bio_canister_mesh(),
		MeshFactory.get_black_box_wipe_mesh(),
		MeshFactory.get_cargo_receiver_mesh(),
		MeshFactory.get_cryo_air_station_mesh(),
		MeshFactory.get_optical_relay_mesh(),
	]
	for vi: int in range(v5_meshes.size()):
		var vmi: MeshInstance3D = MeshInstance3D.new()
		vmi.mesh = v5_meshes[vi]
		vmi.position = Vector3(-0.40 + float(vi) * 0.16, 0.28, -1.6)
		vmi.scale = Vector3.ONE * 0.05
		vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prewarm_rig.add_child(vmi)

	# Touch cached LightProjectors gobos so they are ready before first frame
	LightProjectors.get_flashlight_gobo()
	LightProjectors.get_fluorescent_tube_gobo()
	LightProjectors.get_industrial_cage_gobo()

	# Warm v4.5 horror button UI shader & v4.9 guide_line + VFX particles under curtain (0 mid-shift Vulkan PSO hitch)
	var gl_sh: Shader = load("res://shaders/guide_line.gdshader") as Shader
	if gl_sh != null:
		var gl_mat: ShaderMaterial = ShaderMaterial.new()
		gl_mat.shader = gl_sh
		var gl_mi: MeshInstance3D = MeshInstance3D.new()
		gl_mi.mesh = quad_mesh
		gl_mi.position = Vector3(0.0, 0.24, -1.6)
		gl_mi.material_override = gl_mat
		gl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prewarm_rig.add_child(gl_mi)

	var dust_p: GPUParticles3D = VFXFactory.create_ambient_dust_particles()
	dust_p.position = Vector3(0.18, 0.22, -1.6)
	dust_p.amount = 4
	dust_p.scale = Vector3.ONE * 0.05
	_prewarm_rig.add_child(dust_p)

	var ui_sh: Shader = load("res://shaders/ui_horror_button.gdshader") as Shader
	if ui_sh != null:
		var warm_ui: ColorRect = ColorRect.new()
		warm_ui.name = "WarmHorrorBtnShader"
		warm_ui.size = Vector2(8.0, 8.0)
		warm_ui.modulate = Color(1.0, 1.0, 1.0, 0.02)
		warm_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var uim: ShaderMaterial = ShaderMaterial.new()
		uim.shader = ui_sh
		uim.set_shader_parameter("hover_amount", 1.0)
		warm_ui.material = uim
		add_child(warm_ui)

	if ClassDB.class_exists("Trail3D"):
		var tr_node: Node = ClassDB.instantiate("Trail3D")
		if tr_node is Node3D:
			var t3d: Node3D = tr_node as Node3D
			t3d.position = Vector3(0.0, 0.14, -1.6)
			t3d.set("emitting", true)
			t3d.set("lifetime", 0.10)
			_prewarm_rig.add_child(t3d)

	cam.add_child(_prewarm_rig)


func _cleanup_prewarm_rig() -> void:
	if _prewarm_rig != null:
		_prewarm_rig.queue_free()
		_prewarm_rig = null


func _process(_delta: float) -> void:
	if _done or _fading:
		return
	_frames_left -= 1
	if _frames_left == 2 and _crt_mat != null:
		_crt_mat.set_shader_parameter("dread_aberration", 0.0)
		_crt_mat.set_shader_parameter("signal_lost_amount", 0.0)
	if _frames_left <= 0:
		_finish_prewarm()


func _finish_prewarm() -> void:
	_fading = true
	_cleanup_prewarm_rig()
	var s_lvl: int = GameManager.shift_level if GameManager != null else 1
	ProceduralMaterials.set_entity_horror_stage(clampf(float(s_lvl - 1) / 9.0, 0.0, 1.0))
	if _crt_mat != null:
		_crt_mat.set_shader_parameter("dread_aberration", 0.0)
		_crt_mat.set_shader_parameter("signal_lost_amount", 0.0)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(_curtain, "modulate:a", 0.0, 0.25)
	tw.tween_property(_status_lbl, "modulate:a", 0.0, 0.20)
	tw.chain().tween_callback(func() -> void:
		_done = true
		visible = false
		prewarm_finished.emit()
	)


func is_prewarm_done() -> bool:
	return _done


func set_status_text(txt: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = txt
