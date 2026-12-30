extends Control

signal boot_completed(stats: Dictionary)

enum BootStage {
	START_CACHE_OR_BAKE = 0,
	WAIT_TEXTURE_TASK = 1,
	UPLOAD_VRAM_ORM = 2,
	UPLOAD_VRAM_HERO = 3,
	BUILD_MESHES_AND_SCENES = 4,
	PREWARM_AUDIO = 5,
	COMPILE_SHADERS = 6,
	WAIT_SHADERS = 7,
	CACHE_NAVMESH = 8,
	DONE = 9,
}

const PRELOAD_SCENE_PATHS: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/game.tscn",
	"res://scenes/cutscene/engine_intro_cutscene.tscn",
]

@export var auto_transition_on_complete: bool = true

var _stage: BootStage = BootStage.START_CACHE_OR_BAKE
var _boot_t0_usec: int = 0
var _tex_task_id: int = -1
var _raw_images: Dictionary = {}
var _cache_hit: bool = false
var _orm_upload_idx: int = 0
var _hero_upload_idx: int = 0
var _meshes_built: bool = false
var _scene_load_idx: int = 0
var _scene_req_active: bool = false
var _audio_idx: int = 0
var _pso_bundle: Dictionary = {}
var _pso_frames_left: int = 0
var _compiled_shaders_count: int = 0
var _target_progress: float = 0.0
var _display_progress: float = 0.0
var _spin_angle: float = 0.0

var _bar: ProgressBar = null
var _stage_lbl: Label = null
var _pct_lbl: Label = null
var _spinner: Control = null


func _ready() -> void:
	_build_ui()
	_boot_t0_usec = Time.get_ticks_usec()
	_set_stage_text("BOOT_STAGE_CACHE", 2.0)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.02, 0.027, 0.039, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center: VBoxContainer = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.custom_minimum_size = Vector2(560.0, 180.0)
	center.position = Vector2(-280.0, -90.0)
	center.add_theme_constant_override("separation", 16)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(center)

	var brand: Label = Label.new()
	brand.text = "VECTRA LOGISTICS // SUB-LEVEL 09"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 14)
	brand.add_theme_color_override("font_color", Color("#8fa3bc"))
	center.add_child(brand)

	var title: Label = Label.new()
	title.text = "AISLE ZERO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#f2f4f7"))
	center.add_child(title)

	_spinner = Control.new()
	_spinner.custom_minimum_size = Vector2(36.0, 36.0)
	_spinner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_spinner.draw.connect(_on_draw_spinner)
	center.add_child(_spinner)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(520.0, 10.0)
	var bar_bg: StyleBoxFlat = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	bar_bg.set_corner_radius_all(3)
	var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
	bar_fill.bg_color = Color("#d99b26")
	bar_fill.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", bar_bg)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	center.add_child(_bar)

	var row: HBoxContainer = HBoxContainer.new()
	center.add_child(row)

	_stage_lbl = Label.new()
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.add_theme_font_size_override("font_size", 15)
	_stage_lbl.add_theme_color_override("font_color", Color("#d99b26"))
	row.add_child(_stage_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.add_theme_font_size_override("font_size", 15)
	_pct_lbl.add_theme_color_override("font_color", Color("#c8d0db"))
	row.add_child(_pct_lbl)


func _on_draw_spinner() -> void:
	var c: Vector2 = _spinner.size * 0.5
	var r: float = 14.0
	_spinner.draw_arc(c, r, 0.0, TAU, 24, Color(0.20, 0.26, 0.34, 0.55), 3.0)
	_spinner.draw_arc(c, r, _spin_angle, _spin_angle + PI * 0.65, 16, Color("#f5c256"), 3.5)


func _set_stage_text(key: String, pct: float) -> void:
	_target_progress = pct
	if _stage_lbl != null:
		var lm: Node = get_node_or_null("/root/LocalizationManager")
		var txt: String = key
		if lm != null and lm.has_method("t"):
			txt = str(lm.call("t", key))
		_stage_lbl.text = txt


func _worker_prepare_textures(cache_key: String, expected_keys: Array[String], orm_q: int, hero_sz: int) -> void:
	var loaded: Dictionary = GlobalAssetVault.load_raw_images_from_disk_cpu(cache_key, expected_keys)
	if not loaded.is_empty():
		_raw_images = loaded
		_cache_hit = true
		return
	_cache_hit = false
	var baked: Dictionary = {}
	var orm_raw: Dictionary = ORMTextureBaker.bake_raw_images_cpu(orm_q)
	for k_v: Variant in orm_raw.keys():
		baked[str(k_v)] = orm_raw[k_v]
	var hero_raw: Dictionary = MonsterTextureBaker.bake_raw_images_cpu(hero_sz)
	for hk_v: Variant in hero_raw.keys():
		baked[str(hk_v)] = hero_raw[hk_v]
	_raw_images = baked


func _process(delta: float) -> void:
	_spin_angle = fmod(_spin_angle + delta * 5.2, TAU)
	if _spinner != null:
		_spinner.queue_redraw()
	_display_progress = lerpf(_display_progress, _target_progress, minf(1.0, delta * 12.0))
	if _bar != null:
		_bar.value = _display_progress
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % int(round(_display_progress))

	match _stage:
		BootStage.START_CACHE_OR_BAKE:
			_set_stage_text("BOOT_STAGE_CACHE", 8.0)
			var cache_key: String = GlobalAssetVault.get_cache_key()
			var expected_keys: Array[String] = GlobalAssetVault.get_expected_texture_keys()
			var orm_q: int = ORMTextureBaker.texture_quality
			var hero_sz: int = MonsterTextureBaker.get_hero_texture_size()
			_scene_load_idx = 0
			_scene_req_active = false
			_tex_task_id = WorkerThreadPool.add_task(func() -> void:
				_worker_prepare_textures(cache_key, expected_keys, orm_q, hero_sz)
			, true, "BootTexturePrep")
			_stage = BootStage.WAIT_TEXTURE_TASK

		BootStage.WAIT_TEXTURE_TASK:
			if _tex_task_id == -1 or WorkerThreadPool.is_task_completed(_tex_task_id):
				if _tex_task_id != -1:
					WorkerThreadPool.wait_for_task_completion(_tex_task_id)
					_tex_task_id = -1
				GlobalAssetVault.last_cache_hit = _cache_hit
				if not _cache_hit and not _raw_images.is_empty():
					var ck: String = GlobalAssetVault.get_cache_key()
					var save_copy: Dictionary = GlobalAssetVault.duplicate_image_dict_for_save(_raw_images)
					GlobalAssetVault.wait_for_disk_write()
					GlobalAssetVault.disk_cache_write_task_id = WorkerThreadPool.add_task(func() -> void:
						GlobalAssetVault.save_raw_images_to_disk_cpu(ck, save_copy)
					, false, "BootCacheWrite")
				_orm_upload_idx = 0
				_hero_upload_idx = 0
				_set_stage_text("BOOT_STAGE_TEXTURES", 26.0)
				_stage = BootStage.UPLOAD_VRAM_ORM

		BootStage.UPLOAD_VRAM_ORM:
			var kinds: Array[String] = ORMTextureBaker.get_all_kinds()
			if _orm_upload_idx < kinds.size():
				var k: String = kinds[_orm_upload_idx]
				if not ORMTextureBaker.upload_kind_from_flat_dict(k, _raw_images):
					ORMTextureBaker.get_pair(k)
				_orm_upload_idx += 1
				_target_progress = 26.0 + (float(_orm_upload_idx) / float(kinds.size())) * 9.0
			else:
				_stage = BootStage.UPLOAD_VRAM_HERO

		BootStage.UPLOAD_VRAM_HERO:
			var hero_sz: int = MonsterTextureBaker.get_hero_texture_size()
			var done_hero: bool = MonsterTextureBaker.upload_material_group_step(_hero_upload_idx, _raw_images, hero_sz)
			_hero_upload_idx += 1
			_target_progress = 35.0 + minf(1.0, float(_hero_upload_idx) / 5.0) * 10.0
			if done_hero:
				_raw_images.clear()
				GlobalAssetVault.register_core_materials()
				_set_stage_text("BOOT_STAGE_MESHES", 48.0)
				_stage = BootStage.BUILD_MESHES_AND_SCENES

		BootStage.BUILD_MESHES_AND_SCENES:
			if not _meshes_built:
				GlobalAssetVault.prebuild_warehouse_meshes()
				GlobalAssetVault.prebuild_unit00_meshes()
				_meshes_built = true
			# Load scenes strictly ONE at a time to avoid Godot 4.8 overlapping ResourceLoader deadlock
			if _scene_load_idx >= PRELOAD_SCENE_PATHS.size():
				_audio_idx = 0
				_set_stage_text("BOOT_STAGE_AUDIO", 65.0)
				_stage = BootStage.PREWARM_AUDIO
				return
			var sp: String = PRELOAD_SCENE_PATHS[_scene_load_idx]
			if GlobalAssetVault.cached_scenes.has(sp):
				_scene_load_idx += 1
				_scene_req_active = false
				_target_progress = 48.0 + (float(_scene_load_idx) / float(PRELOAD_SCENE_PATHS.size())) * 17.0
				return
			if not _scene_req_active:
				var req_err: Error = ResourceLoader.load_threaded_request(sp, "PackedScene", false)
				if req_err != OK:
					GlobalAssetVault.cached_scenes[sp] = load(sp) as PackedScene
					_scene_load_idx += 1
					return
				_scene_req_active = true
				return
			var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(sp)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				var res: Resource = ResourceLoader.load_threaded_get(sp)
				if res is PackedScene:
					GlobalAssetVault.cached_scenes[sp] = res as PackedScene
				_scene_req_active = false
				_scene_load_idx += 1
				_target_progress = 48.0 + (float(_scene_load_idx) / float(PRELOAD_SCENE_PATHS.size())) * 17.0
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				GlobalAssetVault.cached_scenes[sp] = load(sp) as PackedScene
				_scene_req_active = false
				_scene_load_idx += 1
				_target_progress = 48.0 + (float(_scene_load_idx) / float(PRELOAD_SCENE_PATHS.size())) * 17.0

		BootStage.PREWARM_AUDIO:
			if AudioManager != null and AudioManager.has_method("prewarm_dispatch_chunk"):
				AudioManager.prewarm_dispatch_chunk(_audio_idx, 7)
				_audio_idx += 7
				var total_d: int = AudioManager.DISPATCH_VO_IDS.size()
				_target_progress = 65.0 + minf(1.0, float(_audio_idx) / float(maxi(1, total_d))) * 15.0
				if _audio_idx >= total_d:
					_set_stage_text("BOOT_STAGE_SHADERS", 81.0)
					_stage = BootStage.COMPILE_SHADERS
			else:
				_set_stage_text("BOOT_STAGE_SHADERS", 81.0)
				_stage = BootStage.COMPILE_SHADERS

		BootStage.COMPILE_SHADERS:
			_pso_bundle = ShaderPrewarmer.mount_full_pso_rig(self)
			_compiled_shaders_count = int(_pso_bundle.get("count", 0))
			GlobalAssetVault.last_compiled_shaders = _compiled_shaders_count
			_pso_frames_left = 7
			_stage = BootStage.WAIT_SHADERS

		BootStage.WAIT_SHADERS:
			_pso_frames_left -= 1
			_target_progress = 82.0 + (float(7 - _pso_frames_left) / 7.0) * 12.0
			if _pso_frames_left <= 0:
				var rig: Node = _pso_bundle.get("rig") as Node
				var ui_n: Node = _pso_bundle.get("ui") as Node
				if rig != null and is_instance_valid(rig):
					rig.queue_free()
				if ui_n != null and is_instance_valid(ui_n):
					ui_n.queue_free()
				_pso_bundle.clear()
				_set_stage_text("BOOT_STAGE_NAV", 96.0)
				_stage = BootStage.CACHE_NAVMESH

		BootStage.CACHE_NAVMESH:
			# Ensure disk cache write is complete before finalizing
			GlobalAssetVault.wait_for_disk_write()
			if GlobalAssetVault.cached_nav_mesh == null:
				var nm: NavigationMesh = NavigationMesh.new()
				nm.agent_radius = 0.45
				nm.agent_height = 2.4
				nm.cell_size = 0.25
				nm.cell_height = 0.25
				nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
				nm.geometry_collision_mask = 1
				GlobalAssetVault.cached_nav_mesh = nm
			GlobalAssetVault.is_precompiled = true
			var boot_ms: float = float(Time.get_ticks_usec() - _boot_t0_usec) / 1000.0
			GlobalAssetVault.last_boot_ms = boot_ms
			_set_stage_text("BOOT_STAGE_READY", 100.0)
			_display_progress = 100.0
			if _bar != null:
				_bar.value = 100.0
			if _pct_lbl != null:
				_pct_lbl.text = "100%"
			print("BootPreloader finished in %.1f ms (cache_hit=%s, shaders=%d)" % [boot_ms, str(_cache_hit), _compiled_shaders_count])
			_stage = BootStage.DONE
			var stats: Dictionary = {
				"boot_ms": boot_ms,
				"cache_hit": _cache_hit,
				"compiled_shaders": _compiled_shaders_count,
			}
			boot_completed.emit(stats)
			if auto_transition_on_complete:
				var next_key: String = "intro_cutscene" if GameManager.should_auto_play_launch_cutscene() else "main_menu"
				SceneTransitionManager.transition_to(next_key)

		BootStage.DONE:
			pass
